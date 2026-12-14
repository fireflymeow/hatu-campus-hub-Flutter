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
import 'chaoxing_parser.dart';
import 'chaoxing_repository.dart';
import 'chaoxing_web_session.dart';

class ChaoxingController extends HomeworkController<HomeworkCourse> {
  ChaoxingController({
    ChaoxingRepository? repository,
    SecretStorage storage = const FlutterSecretStorage(),
    KeySecurityLevelProbe? probe,
    HomeworkVaultStore? homeworkVault,
    DateTime Function() clock = DateTime.now,
    AppStore? metaStore,
    this.clearWebSession,
  }) : repo = repository ?? ChaoxingRepository(),
       super(
         'chaoxing',
         homeworkVault ?? HomeworkVaultStore(storage: storage, probe: probe),
         clock,
       ) {
    if (metaStore != null) {
      attachMetaStore(metaStore);
    }
  }

  static const metaPreferenceKey = 'chaoxing-account-meta';

  final ChaoxingRepository repo;
  final Future<void> Function()? clearWebSession;
  static final _newlinePattern = RegExp(r'[\r\n]');

  AppStore? _metaStore;
  bool _metaLoaded = false;
  int _identityRevision = 0;
  Future<void> _metaWrites = Future.value();
  bool _disposed = false;
  String? uid;
  String? displayName;
  bool hasSavedCredentials = false;
  String? savedUsername;
  List<HomeworkCourse>? _todoCourses;
  List<CxTask> _todoCache = const [];

  bool get isLoggedIn => !needLogin && (cookie != null || loaded);

  void attachMetaStore(AppStore store) {
    if (identical(_metaStore, store)) return;
    _metaStore = store;
    if (!_metaLoaded) {
      _metaLoaded = true;
      unawaited(_loadPersistedMeta(store));
    } else if (uid != null || displayName != null) {
      unawaited(_persistMeta());
    }
  }

  Future<void> _loadPersistedMeta(AppStore store) async {
    final revision = _identityRevision;
    try {
      final raw = await store.readDevicePreference(metaPreferenceKey);
      if (_disposed ||
          !identical(_metaStore, store) ||
          revision != _identityRevision ||
          raw == null ||
          raw.trim().isEmpty) {
        return;
      }
      final decoded = jsonDecode(raw);
      if (decoded is! Map<String, dynamic>) return;
      final storedUid = decoded['uid'];
      final storedName = decoded['displayName'];
      var changed = false;
      if (uid == null && storedUid is String && storedUid.trim().isNotEmpty) {
        uid = storedUid.trim();
        changed = true;
      }
      if (uid != null &&
          uid == storedUid &&
          displayName == null &&
          storedName is String &&
          storedName.trim().isNotEmpty) {
        displayName = storedName.trim();
        changed = true;
      }
      if (changed && !_disposed) notifyListeners();
    } on Object {
      // 忽略损坏的账号元信息，下次刷新会重新提取。
    }
  }

  Future<void> _persistMeta() {
    final store = _metaStore;
    if (store == null) return Future.value();
    final account = uid;
    final name = displayName;
    return _metaWrites = _metaWrites.then((_) async {
      try {
        if (account == null) {
          await store.deleteDevicePreference(metaPreferenceKey);
        } else {
          await store.writeDevicePreference(
            metaPreferenceKey,
            jsonEncode({'uid': account, 'displayName': ?name}),
          );
        }
      } on Object {
        // 元信息持久化失败不影响主流程。
      }
    });
  }

  void _syncUidFromCookie(String? raw) {
    final parsed = parseCxCookieUid(raw);
    if (parsed != null && parsed != uid) {
      _identityRevision++;
      uid = parsed;
      displayName = null;
      unawaited(_persistMeta());
    }
  }

  Future<void> loadSavedCredentialsState() async {
    try {
      final parsed = await vault.readCredentials(pluginId);
      final nextSaved = parsed != null;
      final nextUser = parsed?.$1;
      if (!_disposed &&
          (hasSavedCredentials != nextSaved || savedUsername != nextUser)) {
        hasSavedCredentials = nextSaved;
        savedUsername = nextUser;
        notifyListeners();
      }
    } on Object {
      // 读取凭据状态失败时保持现状。
    }
  }

  Future<bool> saveCredentials(String user, String password) async {
    final normalizedUser = user.trim();
    if (normalizedUser.isEmpty || password.isEmpty) return false;
    final ok = await vault.writeCredentials(pluginId, normalizedUser, password);
    if (!_disposed && ok) {
      hasSavedCredentials = true;
      savedUsername = normalizedUser;
      notifyListeners();
    }
    return ok;
  }

  Future<void> clearSavedCredentials() async {
    await vault.clearCredentials(pluginId);
    if (!_disposed) {
      hasSavedCredentials = false;
      savedUsername = null;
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
      await clearHomeworkWebOrigins(
        [for (final host in cxHosts) 'https://$host'],
        extraCookieDomains: const ['.chaoxing.com'],
      );
    } on Object {
      // WebView 清理失败或超时不阻塞注销。
    }
  }

  Future<void> logout() async {
    begin(endSession: true);
    _identityRevision++;
    cookie = null;
    courses = [];
    loaded = false;
    needLogin = true;
    loading = false;
    syncedAt = 0;
    error = null;
    uid = null;
    displayName = null;
    hasSavedCredentials = false;
    savedUsername = null;
    final clearVault = vault.clearPlugin(pluginId);
    final clearMeta = _persistMeta();
    final clearWeb = _clearWebSessionSafely();
    if (!_disposed) notifyListeners();
    await Future.wait([clearVault, clearMeta, clearWeb]);
  }

  @override
  Future<void> refresh({String? replacement}) {
    if (replacement != null && validCookie(replacement)) {
      _syncUidFromCookie(replacement);
    }
    return super.refresh(replacement: replacement);
  }

  @override
  bool validCookie(String raw) {
    final names = {
      for (final part in raw.split(';'))
        if (part.indexOf('=') case final i when i > 0)
          if (part.substring(i + 1).trim().isNotEmpty)
            part.substring(0, i).trim(),
    };
    return names.containsAll(cxSessionCookies) &&
        !_newlinePattern.hasMatch(raw);
  }

  @override
  Future<String?> resolveCookie(CancelToken token) async {
    final raw = await super.resolveCookie(token);
    checkActive(token);
    if (raw != null) _syncUidFromCookie(raw);
    unawaited(loadSavedCredentialsState());
    return raw;
  }

  @override
  Object key(HomeworkCourse c) => (c.course.courseId, c.course.classId);

  @override
  Future<List<HomeworkCourse>> snapshot(String raw, CancelToken token) async {
    final result = await repo.snapshot(raw, schoolWallTime(clock()), token);
    checkActive(token);
    final name = result.displayName?.trim();
    if (name != null && name.isNotEmpty && name != displayName) {
      displayName = name;
      unawaited(_persistMeta());
    }
    return result.courses;
  }

  @override
  Future<HomeworkCourse> loadCourse(
    String raw,
    HomeworkCourse previous,
    CancelToken token,
  ) => repo.course(raw, previous.course, schoolWallTime(clock()), token);

  int get failedCount => courses.where((c) => c.failed).length;
  List<CxTask> get todo {
    if (identical(courses, _todoCourses)) return _todoCache;
    final items =
        [
          for (final c in courses) ...[
            for (final t in c.works)
              if (!t.done) t,
            for (final t in c.exams)
              if (!t.done) t,
          ],
        ]..sort((a, b) {
          final date = compareDeadline(a.deadline, b.deadline);
          if (date != 0) return date;
          final course = a.course.title.compareTo(b.course.title);
          return course == 0 ? a.title.compareTo(b.title) : course;
        });
    _todoCourses = courses;
    return _todoCache = List.unmodifiable(items);
  }

  bool get dueSoon {
    final now = schoolWallTime(clock());
    return courses.any(
      (c) =>
          c.works.any((t) => !t.done && dueWithin48(t.deadline, now)) ||
          c.exams.any((t) => !t.done && dueWithin48(t.deadline, now)),
    );
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
