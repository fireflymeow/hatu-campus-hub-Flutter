import 'dart:async';
import 'dart:convert';
import 'dart:ui' show Locale;

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';

import '../../l10n/l10n.dart';
import '../app/app_store.dart';
import '../login/school_origin.dart';
import 'homework_plugin.dart';
import 'homework_time.dart';
import 'homework_transport.dart';
import 'homework_vault_store.dart';

/// 作业平台登出时按源清理 WebView 的超时上限，确保异常或挂起不会阻塞注销流程。
const homeworkWebClearTimeout = Duration(seconds: 5);

typedef DeleteHomeworkOriginStorage = Future<void> Function(String origin);
typedef ReadHomeworkOriginCookies = Future<List<Cookie>> Function(WebUri url);
typedef ExpireHomeworkOriginCookie = Future<bool> Function({
  required WebUri url,
  required String name,
  required String path,
  String? domain,
  required bool isSecure,
});
typedef DeleteHomeworkOriginCookies = Future<bool> Function({
  required WebUri url,
  required String path,
  String? domain,
});

/// 按指定 Origin 列表清理作业平台对应的 WebView WebStorage 与 Cookie。
/// 全程带超时与异常兜底，且严禁独立调用底层 Cookie 刷盘接口。
Future<void> clearHomeworkWebOrigins(
  Iterable<String> rawOrigins, {
  Iterable<String> extraCookieDomains = const [],
  DeleteHomeworkOriginStorage? deleteOrigin,
  ReadHomeworkOriginCookies? getCookies,
  ExpireHomeworkOriginCookie? expireCookie,
  DeleteHomeworkOriginCookies? deleteCookies,
  Duration timeout = homeworkWebClearTimeout,
}) async {
  final origins = <String>{};
  for (final raw in rawOrigins) {
    final uri = httpsWebLoginUrl(raw);
    if (uri != null) {
      origins.add(uri.origin);
    }
  }
  if (origins.isEmpty) return;

  final normalizedExtraDomains = <String>{
    for (final domain in extraCookieDomains)
      if (domain.trim().isNotEmpty) domain.trim().toLowerCase(),
  };

  Future<void> run() async {
    for (final origin in origins) {
      final originUri = WebUri(origin);
      final host = Uri.parse(origin).host.toLowerCase();
      try {
        final removeStorage =
            deleteOrigin ??
            (String value) =>
                WebStorageManager.instance().deleteOrigin(origin: value);
        await removeStorage(origin);
      } on Object {
        // 测试环境或平台未初始化 WebView 时优雅降级。
      }

      try {
        final readCookies =
            getCookies ??
            (WebUri url) => CookieManager.instance().getCookies(url: url);
        final expire =
            expireCookie ??
            ({
              required WebUri url,
              required String name,
              required String path,
              String? domain,
              required bool isSecure,
            }) => CookieManager.instance().setCookie(
              url: url,
              name: name,
              value: '',
              path: path,
              domain: domain,
              maxAge: 0,
              isSecure: isSecure,
            );
        final removeCookies =
            deleteCookies ??
            ({required WebUri url, required String path, String? domain}) =>
                CookieManager.instance().deleteCookies(
                  url: url,
                  path: path,
                  domain: domain,
                );

        // Android 插件的 setCookie / deleteCookies 内部已同步落盘，严禁独立调用底层 flush。
        final cookies = await readCookies(originUri);
        for (final cookie in cookies) {
          final name = cookie.name.trim();
          if (name.isEmpty) continue;
          final hostOnly = name.startsWith('__Host-');
          final isSecure =
              hostOnly ||
              (cookie.isSecure ?? false) ||
              name.startsWith('__Secure-');
          if (hostOnly) {
            await expire(url: originUri, name: name, path: '/', isSecure: true);
            continue;
          }
          final path = (cookie.path?.isNotEmpty == true) ? cookie.path! : '/';
          final domain = cookie.domain?.trim();
          if (domain != null && domain.isNotEmpty) {
            await expire(
              url: originUri,
              name: name,
              path: path,
              domain: domain,
              isSecure: isSecure,
            );
          } else {
            await expire(
              url: originUri,
              name: name,
              path: path,
              isSecure: isSecure,
            );
            await expire(
              url: originUri,
              name: name,
              path: path,
              domain: host,
              isSecure: isSecure,
            );
            await expire(
              url: originUri,
              name: name,
              path: path,
              domain: '.$host',
              isSecure: isSecure,
            );
            for (final extraDomain in normalizedExtraDomains) {
              final suffix = extraDomain.startsWith('.')
                  ? extraDomain.substring(1)
                  : extraDomain;
              if (host == suffix || host.endsWith('.$suffix')) {
                await expire(
                  url: originUri,
                  name: name,
                  path: path,
                  domain: extraDomain,
                  isSecure: isSecure,
                );
              }
            }
          }
        }
        await removeCookies(url: originUri, path: '/');
      } on Object {
        // 平台不可用或单源失败不阻断作业平台登出。
      }
    }
  }

  try {
    await run().timeout(timeout);
  } on Object {
    // 超时或平台异常兜底，避免阻塞注销。
  }
}

/// 作业平台运行时统一接口：
/// `HomeworkView`、`AccountView`、`ProfileDetailView` 与 `HomeworkAggregator`
/// 只依赖本接口，彻底解除对具体平台 Controller 的硬编码耦合。
abstract class HomeworkPlatformSession extends ChangeNotifier {
  HomeworkPluginManifest get manifest;

  bool get loading;
  bool get loaded;
  bool get needLogin;
  bool get isLoggedIn => !needLogin && (hasActiveSession || loaded);
  bool get hasActiveSession;
  int get syncedAt;
  Object? get error;

  List<UnifiedHomeworkCourse> get courses;
  List<UnifiedHomeworkTask> get todos;
  bool get dueSoon;

  /// 平台自己的墙钟来源；测试与可注入平台时钟必须经这里参与截止判断。
  DateTime wallClock() => DateTime.now();

  int get failedCourseCount => courses.where((c) => c.failed).length;
  HomeworkAccountInfo get accountInfo;

  /// 平台级账号保存提示（例如传智账密验证失败提示）；无提示时为 null。
  String? get accountNoticeMessage => null;

  HomeworkCoverProvider? get coverProvider => null;

  void attachMetaStore(AppStore store);

  /// 绑定本次登录页的会话回调，确保旧登录页关闭不会覆盖新会话。
  Future<void> Function(String session) beginLoginCallback();

  /// 登录页准备钩子（例如清理旧 Cookie）。
  Future<void> prepareWebLogin(HomeworkWebPort port) async {}

  /// 登录页自动检测会话完成；返回 null 表示采用手动点击「登录完成」模式。
  Future<String?> waitForWebLogin(
    HomeworkWebPort port,
    Uri? Function() address,
    CancelToken token,
  ) async => null;

  /// 手动点击「登录完成」时提取会话。
  Future<String?> captureWebSession(HomeworkWebPort port) async => null;

  bool isValidSession(String rawSession);

  Future<void> refresh({String? replacement});

  Future<void> refreshCourse(UnifiedHomeworkCourse course);

  Future<void> openTaskDetail(
    HomeworkWebPort port,
    UnifiedHomeworkCourse course,
    UnifiedHomeworkTask task,
  );

  Future<bool> saveCredentials(String username, String password) async => false;

  Future<void> clearSavedCredentials() async {}

  Future<void> logout();

  void dismissAccountNotice() {}
}

/// 通用作业平台状态机：任意实现了 [HomeworkPlugin] 的新平台（如雨课堂、智慧树、MOOC 或测试 Mock 插件）
/// 只需交给本类托管，即可立即获得完整并发取消、单信封安全存储、元信息持久化、单课刷新与可选自动重登能力。
class GenericHomeworkPlatformRunner extends HomeworkPlatformSession {
  GenericHomeworkPlatformRunner(
    this.plugin, {
    HomeworkVaultStore? vault,
    this.clock = DateTime.now,
    AppStore? metaStore,
    this.clearWebSession,
  }) : _vault = vault ?? HomeworkVaultStore() {
    if (metaStore != null) {
      attachMetaStore(metaStore);
    }
  }

  final HomeworkPlugin plugin;
  final HomeworkVaultStore _vault;
  final DateTime Function() clock;
  final Future<void> Function()? clearWebSession;

  @override
  DateTime wallClock() => clock();

  CancelToken _owner = CancelToken();
  CancelToken _sessionToken = CancelToken();
  final _singles = <String, CancelToken>{};

  AppStore? _metaStore;
  bool _metaLoaded = false;
  bool _disposed = false;
  int _loginPage = 0;

  String? _session;
  bool _hadStoredSession = false;
  bool _loading = false;
  bool _loaded = false;
  bool _needLogin = false;
  int _syncedAt = 0;
  Object? _error;
  List<UnifiedHomeworkCourse> _courses = const [];
  List<UnifiedHomeworkCourse>? _todoSource;
  List<UnifiedHomeworkTask> _todoCache = const [];

  String? _displayName;
  String? _accountId;
  String? _savedUsername;
  bool _hasSavedCredentials = false;
  String? _accountNotice;

  String get _metaKey => 'homework-plugin-meta-${manifest.id}';

  @override
  HomeworkPluginManifest get manifest => plugin.manifest;

  @override
  bool get loading => _loading;

  @override
  bool get loaded => _loaded;

  @override
  bool get needLogin => _needLogin;

  @override
  bool get hasActiveSession => _session != null && _session!.isNotEmpty;

  @override
  int get syncedAt => _syncedAt;

  @override
  Object? get error => _error;

  @override
  List<UnifiedHomeworkCourse> get courses => _courses;

  @override
  List<UnifiedHomeworkTask> get todos {
    if (identical(_courses, _todoSource)) return _todoCache;
    final items =
        [
          for (final course in _courses)
            for (final task in course.tasks)
              if (task.isPending) task,
        ]..sort((a, b) {
          final date = compareDeadline(a.deadline, b.deadline);
          if (date != 0) return date;
          final course = a.courseTitle.compareTo(b.courseTitle);
          return course == 0 ? a.title.compareTo(b.title) : course;
        });
    _todoSource = _courses;
    return _todoCache = List.unmodifiable(items);
  }

  @override
  bool get dueSoon {
    final now = schoolWallTime(clock());
    return _courses.any((c) => c.tasks.any((t) => t.isDueSoon(now)));
  }

  @override
  HomeworkAccountInfo get accountInfo => HomeworkAccountInfo(
    pluginId: manifest.id,
    loggedIn: isLoggedIn,
    displayName: _displayName,
    accountId: _accountId,
    savedUsername: _savedUsername,
    hasSavedCredentials: _hasSavedCredentials,
    courseCount: _courses.length,
  );

  @override
  String? get accountNoticeMessage => _accountNotice;

  @override
  HomeworkCoverProvider? get coverProvider => plugin.coverProvider;

  @override
  bool isValidSession(String rawSession) => plugin.isValidSession(rawSession);

  @override
  void attachMetaStore(AppStore store) {
    if (identical(_metaStore, store)) return;
    _metaStore = store;
    if (!_metaLoaded) {
      _metaLoaded = true;
      unawaited(_loadPersistedMeta(store));
    } else if (_displayName != null || _accountId != null) {
      unawaited(_persistMeta());
    }
  }

  Future<void> _loadPersistedMeta(AppStore store) async {
    try {
      final raw = await store.readDevicePreference(_metaKey);
      if (_disposed || raw == null || raw.trim().isEmpty) return;
      final decoded = jsonDecode(raw);
      if (decoded is! Map<String, dynamic>) return;
      var changed = false;
      final name = decoded['displayName'];
      final account = decoded['accountId'];
      if (_displayName == null && name is String && name.trim().isNotEmpty) {
        _displayName = name.trim();
        changed = true;
      }
      if (_accountId == null &&
          account is String &&
          account.trim().isNotEmpty) {
        _accountId = account.trim();
        changed = true;
      }
      if (changed && !_disposed) notifyListeners();
    } on Object {
      // 忽略损坏的元信息缓存。
    }
  }

  Future<void> _persistMeta() async {
    final store = _metaStore;
    if (store == null) return;
    try {
      if ((_displayName == null || _displayName!.isEmpty) &&
          (_accountId == null || _accountId!.isEmpty)) {
        await store.deleteDevicePreference(_metaKey);
      } else {
        await store.writeDevicePreference(
          _metaKey,
          jsonEncode({
            if (_displayName != null && _displayName!.isNotEmpty)
              'displayName': _displayName,
            if (_accountId != null && _accountId!.isNotEmpty)
              'accountId': _accountId,
          }),
        );
      }
    } on Object {
      // 元信息持久化失败不阻断同步主流程。
    }
  }

  void _recordMeta({String? displayName, String? accountId}) {
    var changed = false;
    final nextName = displayName?.trim();
    if (nextName != null && nextName.isNotEmpty && nextName != _displayName) {
      _displayName = nextName;
      changed = true;
    }
    final nextAccount = accountId?.trim();
    if (nextAccount != null &&
        nextAccount.isNotEmpty &&
        nextAccount != _accountId) {
      _accountId = nextAccount;
      changed = true;
    }
    if (changed) unawaited(_persistMeta());
  }

  CancelToken _begin({bool endSession = false}) {
    if (endSession) {
      _sessionToken.cancel();
      _sessionToken = CancelToken();
    }
    _owner.cancel();
    for (final token in _singles.values) {
      token.cancel();
    }
    _singles.clear();
    return _owner = CancelToken();
  }

  @override
  Future<void> Function(String session) beginLoginCallback() {
    final sessionToken = _sessionToken;
    final page = ++_loginPage;
    return (raw) async {
      if (page != _loginPage) {
        throw DioException.requestCancelled(
          requestOptions: RequestOptions(),
          reason: 'Replaced login page',
        );
      }
      checkActive(sessionToken);
      if (!isValidSession(raw)) {
        throw const FormatException('Invalid platform session');
      }
      await refresh(replacement: raw);
    };
  }

  @override
  Future<void> prepareWebLogin(HomeworkWebPort port) =>
      plugin.prepareLogin(port);

  @override
  Future<String?> waitForWebLogin(
    HomeworkWebPort port,
    Uri? Function() address,
    CancelToken token,
  ) => plugin.waitForWebLogin(port, address, token);

  @override
  Future<String?> captureWebSession(HomeworkWebPort port) =>
      plugin.captureWebSession(port);

  Future<String?> _resolveSession(CancelToken token) async {
    final bucket = await _vault.readBucket(manifest.id);
    checkActive(token);
    _hasSavedCredentials = bucket?.hasCredentials ?? false;
    _savedUsername = bucket?.username;
    if (_session case final current?) {
      _hadStoredSession = true;
      return current;
    }
    final stored = bucket?.session;
    _hadStoredSession = stored != null;
    if (stored != null && isValidSession(stored)) {
      return stored;
    }
    if (manifest.supports(HomeworkPluginCapability.autoRelogin) &&
        bucket != null &&
        bucket.hasCredentials) {
      return _reloginWithBucket(bucket, token);
    }
    return null;
  }

  Future<String> _reloginWithBucket(
    HomeworkVaultBucket bucket,
    CancelToken token,
  ) async {
    final renewed = await plugin.reloginWithCredentials(
      bucket.username!,
      bucket.password!,
      cancelToken: token,
    );
    checkActive(token);
    if (renewed == null || !isValidSession(renewed.session)) {
      throw const HomeworkAuthentication();
    }
    _recordMeta(displayName: renewed.displayName, accountId: renewed.accountId);
    try {
      await _vault.writeSession(manifest.id, renewed.session);
    } on Object {
      // 落盘失败不阻断本次刷新。
    }
    checkActive(token);
    return _session = renewed.session;
  }

  @override
  Future<void> refresh({String? replacement}) async {
    if (_disposed) return;
    if (replacement != null && !isValidSession(replacement)) {
      throw const FormatException('Invalid platform session');
    }
    final token = _begin(endSession: replacement != null);
    _loading = true;
    _error = null;
    if (replacement != null) {
      _session = replacement;
      _loaded = false;
      _needLogin = false;
      _courses = const [];
      _syncedAt = 0;
    }
    final hadBefore = replacement != null || _session != null;
    _hadStoredSession = hadBefore;
    if (!_disposed) notifyListeners();
    try {
      if (replacement != null) {
        try {
          await _vault.writeSession(manifest.id, replacement);
        } on Object {
          checkActive(token);
        }
      }
      var raw = await _resolveSession(token);
      checkActive(token);
      if (raw == null) throw const HomeworkAuthentication();
      _hadStoredSession = true;
      _session = raw;
      HomeworkPlatformSnapshot snap;
      try {
        snap = await plugin.fetchSnapshot(
          raw,
          now: schoolWallTime(clock()),
          cancelToken: token,
        );
      } on HomeworkAuthentication {
        checkActive(token);
        final bucket = await _vault.readBucket(manifest.id);
        checkActive(token);
        if (manifest.supports(HomeworkPluginCapability.autoRelogin) &&
            bucket != null &&
            bucket.hasCredentials) {
          raw = await _reloginWithBucket(bucket, token);
          snap = await plugin.fetchSnapshot(
            raw,
            now: schoolWallTime(clock()),
            cancelToken: token,
          );
        } else {
          rethrow;
        }
      }
      checkActive(token);
      _courses = List.unmodifiable(snap.courses);
      _recordMeta(displayName: snap.displayName, accountId: snap.accountId);
      _loaded = true;
      _needLogin = false;
      _syncedAt = clock().millisecondsSinceEpoch;
    } on HomeworkAuthentication {
      checkActive(token);
      _session = null;
      _courses = const [];
      _syncedAt = 0;
      _loaded = false;
      _needLogin = true;
      if (hadBefore || _hadStoredSession) {
        try {
          await _vault.writeSession(manifest.id, null);
        } on Object catch (e) {
          checkActive(token);
          _error = e;
        }
      }
      _hadStoredSession = false;
    } on Object catch (e) {
      checkActive(token);
      _error = e;
    } finally {
      if (!token.isCancelled && !_disposed) {
        _loading = false;
        notifyListeners();
      }
    }
  }

  @override
  Future<void> refreshCourse(UnifiedHomeworkCourse course) async {
    if (!manifest.supports(HomeworkPluginCapability.singleCourseRefresh)) {
      return;
    }
    final raw = _session;
    if (raw == null || _loading) return;
    _singles[course.courseId]?.cancel();
    final token = _singles[course.courseId] = CancelToken();
    try {
      final fresh = await plugin.refreshSingleCourse(
        raw,
        course,
        now: schoolWallTime(clock()),
        cancelToken: token,
      );
      checkActive(token);
      if (fresh != null && !_disposed) {
        _courses = List.unmodifiable([
          for (final item in _courses)
            item.courseId == course.courseId ? fresh : item,
        ]);
        notifyListeners();
      }
    } on Exception {
      checkActive(token);
    } finally {
      if (identical(_singles[course.courseId], token)) {
        _singles.remove(course.courseId);
      }
    }
  }

  @override
  Future<void> openTaskDetail(
    HomeworkWebPort port,
    UnifiedHomeworkCourse course,
    UnifiedHomeworkTask task,
  ) => plugin.openTaskDetail(port, course, task, session: _session);

  @override
  Future<bool> saveCredentials(String username, String password) async {
    final l10n = lookupAppLocalizations(const Locale('zh'));
    final normalizedUser = username.trim();
    if (_disposed || normalizedUser.isEmpty || password.isEmpty) return false;
    final token = _sessionToken;
    _accountNotice = null;
    if (manifest.supports(HomeworkPluginCapability.autoRelogin)) {
      try {
        final result = await plugin.reloginWithCredentials(
          normalizedUser,
          password,
          cancelToken: token,
        );
        if (token.isCancelled) return false;
        if (result == null || !isValidSession(result.session)) {
          _accountNotice = l10n.homeworkAccountPasswordWrong(manifest.name);
          if (!_disposed) notifyListeners();
          return false;
        }
        final ok = await _vault.writeCredentials(
          manifest.id,
          normalizedUser,
          password,
          isCancelled: () => token.isCancelled,
        );
        if (token.isCancelled) return false;
        if (!ok) {
          _accountNotice = l10n.homeworkCredentialSaveFailed;
          if (!_disposed) notifyListeners();
          return false;
        }
        _hasSavedCredentials = true;
        _savedUsername = normalizedUser;
        _recordMeta(
          displayName: result.displayName,
          accountId: result.accountId ?? normalizedUser,
        );
        await refresh(replacement: result.session);
        return !_disposed;
      } on HomeworkAuthentication {
        if (token.isCancelled) return false;
        _accountNotice = l10n.homeworkAccountPasswordWrong(manifest.name);
        if (!_disposed) notifyListeners();
        return false;
      } on Object {
        if (_disposed || token.isCancelled) return false;
        _accountNotice = l10n.homeworkAccountVerifyUnavailable(manifest.name);
        if (!_disposed) notifyListeners();
        return false;
      }
    }
    final ok = await _vault.writeCredentials(
      manifest.id,
      normalizedUser,
      password,
      isCancelled: () => token.isCancelled,
    );
    if (token.isCancelled) return false;
    if (ok && !_disposed) {
      _hasSavedCredentials = true;
      _savedUsername = normalizedUser;
      notifyListeners();
    }
    return ok;
  }

  @override
  Future<void> clearSavedCredentials() async {
    if (_disposed) return;
    await _vault.clearCredentials(manifest.id);
    if (!_disposed) {
      _hasSavedCredentials = false;
      _savedUsername = null;
      _accountNotice = null;
      notifyListeners();
    }
  }

  Future<void> _clearWebSessionSafely() async {
    try {
      final custom = clearWebSession;
      if (custom != null) {
        await custom().timeout(homeworkWebClearTimeout);
        return;
      }
      final origins = <String>[
        manifest.loginUrl,
        for (final host in manifest.trustedHttpHosts)
          if (host.trim().isNotEmpty) 'https://${host.trim()}',
      ];
      final extraDomains = <String>[
        for (final host in manifest.trustedHttpHosts)
          if (host.trim().isNotEmpty) '.${host.trim()}',
      ];
      await clearHomeworkWebOrigins(origins, extraCookieDomains: extraDomains);
    } on Object {
      // 清理失败或超时不阻塞注销流程。
    }
  }

  @override
  Future<void> logout() async {
    if (_disposed) return;
    _begin(endSession: true);
    _session = null;
    _courses = const [];
    _loaded = false;
    _needLogin = true;
    _loading = false;
    _syncedAt = 0;
    _error = null;
    _displayName = null;
    _accountId = null;
    _savedUsername = null;
    _hasSavedCredentials = false;
    _accountNotice = null;
    if (!_disposed) notifyListeners();
    await Future.wait([
      _vault.clearPlugin(manifest.id),
      _persistMeta(),
      _clearWebSessionSafely(),
    ]);
  }

  @override
  void dismissAccountNotice() {
    if (_accountNotice == null) return;
    _accountNotice = null;
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _session = null;
    _begin(endSession: true).cancel();
    _sessionToken.cancel();
    super.dispose();
  }
}
