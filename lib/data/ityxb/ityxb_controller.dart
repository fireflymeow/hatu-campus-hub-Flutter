import 'dart:async';
import 'dart:convert';

import 'package:dio/dio.dart';

import '../app/app_store.dart';
import '../homework/homework_controller.dart';
import '../homework/homework_platform_runner.dart';
import '../homework/homework_time.dart';
import '../homework/homework_transport.dart';
import '../homework/homework_vault_store.dart';
import '../security/password_protection.dart';
import '../security/secure_secret_store.dart';
import 'ityxb_repository.dart';

enum AccountNotice { invalidCredentials, verificationUnavailable, saveFailed }

class ItyxbController extends HomeworkController<ItyxbCourseHomework> {
  ItyxbController({
    ItyxbRepository? repository,
    SecretStorage storage = const FlutterSecretStorage(),
    KeySecurityLevelProbe? probe,
    HomeworkVaultStore? homeworkVault,
    DateTime Function() clock = DateTime.now,
    AppStore? metaStore,
    this.clearWebSession,
  }) : repo = repository ?? ItyxbRepository(clock: clock),
       super(
         'ityxb',
         homeworkVault ?? HomeworkVaultStore(storage: storage, probe: probe),
         clock,
       ) {
    if (metaStore != null) {
      attachMetaStore(metaStore);
    }
  }

  static const metaPreferenceKey = 'ityxb-account-meta';

  @override
  bool validCookie(String raw) => ItyxbRepository.cookiePattern.hasMatch(raw);
  final ItyxbRepository repo;
  final Future<void> Function()? clearWebSession;
  AppStore? _metaStore;
  bool _metaLoaded = false;
  bool _disposed = false;
  String? username;
  String? displayName;
  bool canRelogin = false;
  AccountNotice? accountNotice;
  static Future<void> _pending = Future.value();

  bool get isLoggedIn => !needLogin && (cookie != null || loaded);
  bool get hasSavedCredentials => canRelogin;

  void attachMetaStore(AppStore store) {
    if (identical(_metaStore, store)) return;
    _metaStore = store;
    if (!_metaLoaded) {
      _metaLoaded = true;
      unawaited(_loadPersistedMeta(store));
    } else if (username != null || displayName != null) {
      unawaited(_persistMeta());
    }
  }

  Future<void> _loadPersistedMeta(AppStore store) async {
    try {
      final raw = await store.readDevicePreference(metaPreferenceKey);
      if (_disposed || raw == null || raw.trim().isEmpty) return;
      final decoded = jsonDecode(raw);
      if (decoded is! Map<String, dynamic>) return;
      final storedUser = decoded['username'];
      final storedName = decoded['displayName'];
      var changed = false;
      if (username == null &&
          storedUser is String &&
          storedUser.trim().isNotEmpty) {
        username = storedUser.trim();
        changed = true;
      }
      if (displayName == null &&
          storedName is String &&
          storedName.trim().isNotEmpty) {
        displayName = storedName.trim();
        changed = true;
      }
      if (changed && !_disposed) notifyListeners();
    } on Object {
      // 忽略损坏的账号元信息，下次登录会重新记录。
    }
  }

  Future<void> _persistMeta() async {
    final store = _metaStore;
    if (store == null) return;
    try {
      if ((username == null || username!.isEmpty) &&
          (displayName == null || displayName!.isEmpty)) {
        await store.deleteDevicePreference(metaPreferenceKey);
      } else {
        await store.writeDevicePreference(
          metaPreferenceKey,
          jsonEncode({
            if (username != null && username!.isNotEmpty) 'username': username,
            if (displayName != null && displayName!.isNotEmpty)
              'displayName': displayName,
          }),
        );
      }
    } on Object {
      // 元信息持久化失败不影响主流程。
    }
  }

  void _recordAccountMeta({String? user, String? name}) {
    var changed = false;
    final trimmedUser = user?.trim();
    if (trimmedUser != null &&
        trimmedUser.isNotEmpty &&
        trimmedUser != username) {
      username = trimmedUser;
      changed = true;
    }
    final trimmedName = name?.trim();
    if (trimmedName != null &&
        trimmedName.isNotEmpty &&
        trimmedName != displayName) {
      displayName = trimmedName;
      changed = true;
    }
    if (changed) unawaited(_persistMeta());
  }

  Future<T> _account<T>(CancelToken token, Future<T> Function() action) {
    final result = _pending.then((_) {
      checkActive(token);
      return action();
    });
    _pending = result.then<void>((_) {}, onError: (Object _, StackTrace _) {});
    return result;
  }

  @override
  Future<void> persist(String? value, CancelToken token) =>
      _account(token, () => super.persist(value, token));

  Future<(String, String)?> _saved(CancelToken token) async {
    final account = await _account(
      token,
      () => vault.readCredentials(pluginId),
    );
    checkActive(token);
    canRelogin = account != null;
    if (account != null) {
      _recordAccountMeta(user: account.$1);
    }
    return account;
  }

  Future<String> _renew(CancelToken token) async {
    final account = await _saved(token);
    if (account == null) throw const HomeworkAuthentication();
    final raw = await repo.login(account.$1, account.$2, token);
    final name = repo.lastUserName;
    await remember(raw, token);
    checkActive(token);
    _recordAccountMeta(user: account.$1, name: name);
    return cookie = raw;
  }

  bool _renewed = false;
  @override
  Future<String?> resolveCookie(CancelToken token) async {
    final raw = await super.resolveCookie(token);
    checkActive(token);
    _renewed = raw == null;
    if (raw == null) return _renew(token);
    await _saved(token);
    return raw;
  }

  @override
  Future<List<ItyxbCourseHomework>> snapshot(
    String raw,
    CancelToken token,
  ) async {
    try {
      return await repo.snapshot(raw, token);
    } on HomeworkAuthentication {
      checkActive(token);
      if (_renewed) rethrow;
      cookie = null;
      await persist(null, token);
      return repo.snapshot(await _renew(token), token);
    }
  }

  // 普通刷新和复验可并行；替换会话必须使旧账号的保存操作失效。
  CancelToken _saving = CancelToken();
  @override
  Future<void> refresh({String? replacement}) {
    if (replacement != null && validCookie(replacement)) _saving.cancel();
    return super.refresh(replacement: replacement);
  }

  Future<void> saveAccount(String user, String password) async {
    await saveCredentials(user, password);
  }

  Future<bool> saveCredentials(String user, String password) async {
    _saving.cancel();
    final token = _saving = CancelToken();
    accountNotice = null;
    final String verified;
    try {
      verified = await repo.login(user, password, token);
    } on Object catch (e) {
      checkActive(token);
      accountNotice = e is HomeworkAuthentication
          ? AccountNotice.invalidCredentials
          : AccountNotice.verificationUnavailable;
      notifyListeners();
      return false;
    }
    final verifiedName = repo.lastUserName;
    final (saved, reload) = await _account(token, () async {
      final saved = await vault.writeCredentials(
        pluginId,
        user,
        password,
        verifiedSession: verified,
        isCancelled: () => token.isCancelled,
      );
      final previousUser = saved
          ? null
          : (await vault.readCredentials(pluginId))?.$1;
      checkActive(token);
      accountNotice = saved ? null : AccountNotice.saveFailed;
      final normalizedUser = user.trim();
      if (!saved &&
          ((previousUser != null && previousUser != normalizedUser) ||
              (isLoggedIn && username != normalizedUser))) {
        notifyListeners();
        return (false, null);
      }
      _recordAccountMeta(user: user, name: verifiedName);
      canRelogin = saved || previousUser != null;
      // 先结束旧刷新，再让它排队的会话写入获得执行机会。
      return (
        saved,
        runRefresh(
          begin(endSession: true),
          replacement: verified,
          persistReplacement: false,
        ),
      );
    });
    await reload;
    return saved;
  }

  Future<void> clearSavedCredentials() async {
    _saving.cancel();
    final clearAccount = _pending.then((_) => vault.clearCredentials(pluginId));
    _pending = clearAccount.then<void>(
      (_) {},
      onError: (Object _, StackTrace _) {},
    );
    canRelogin = false;
    accountNotice = null;
    if (!_disposed) notifyListeners();
    await clearAccount;
  }

  void dismissAccountNotice() {
    accountNotice = null;
    notifyListeners();
  }

  Future<void> _clearWebSessionSafely() async {
    try {
      final custom = clearWebSession;
      if (custom != null) {
        await custom().timeout(homeworkWebClearTimeout);
        return;
      }
      await clearHomeworkWebOrigins(
        const ['https://${ItyxbRepository.host}', 'https://ityxb.com'],
        extraCookieDomains: const ['.${ItyxbRepository.host}', '.ityxb.com'],
      );
    } on Object {
      // WebView 清理失败或超时不阻塞注销。
    }
  }

  Future<void> logout() async {
    begin(endSession: true);
    _saving.cancel();
    cookie = null;
    courses = [];
    loaded = false;
    needLogin = true;
    loading = false;
    canRelogin = false;
    accountNotice = null;
    syncedAt = 0;
    error = null;
    username = null;
    displayName = null;
    // 登出清理立即占据队列位置，后一次刷新必须在清理之后读取。
    final clearVault = _pending.then((_) => vault.clearPlugin(pluginId));
    _pending = clearVault.then<void>(
      (_) {},
      onError: (Object _, StackTrace _) {},
    );
    final clearMeta = _persistMeta();
    final clearWeb = _clearWebSessionSafely();
    notifyListeners();
    await Future.wait([clearVault, clearMeta, clearWeb]);
  }

  @override
  Object key(ItyxbCourseHomework c) => c.course.id;
  @override
  Future<ItyxbCourseHomework> loadCourse(
    String raw,
    ItyxbCourseHomework previous,
    CancelToken token,
  ) => repo.course(raw, previous.course, token);
  List<ItyxbCourseHomework>? _todoCourses;
  int _todoMinute = -1;
  List<ItyxbTask> _todoCache = const [];

  List<ItyxbTask> get todo {
    final now = schoolWallTime(clock());
    final minute = now.millisecondsSinceEpoch ~/ 60000;
    if (identical(courses, _todoCourses) && minute == _todoMinute) {
      return _todoCache;
    }
    final items = [
      for (final c in courses)
        for (final t in c.tasks)
          if (!t.done) t,
    ]..sort((a, b) => compareItyxb(a, b, now, global: true));
    _todoCourses = courses;
    _todoMinute = minute;
    return _todoCache = List.unmodifiable(items);
  }

  bool get dueSoon {
    final now = schoolWallTime(clock());
    return courses.any(
      (c) => c.tasks.any((t) => !t.done && dueWithin48(t.endAt, now)),
    );
  }

  @override
  void dispose() {
    _disposed = true;
    _saving.cancel();
    super.dispose();
  }
}
