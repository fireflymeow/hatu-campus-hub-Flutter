import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';

import 'homework_transport.dart';
import 'homework_vault_store.dart';

abstract class HomeworkController<C> extends ChangeNotifier {
  HomeworkController(this.pluginId, this.vault, this.clock);
  final String pluginId;
  final HomeworkVaultStore vault;
  final DateTime Function() clock;
  CancelToken _owner = CancelToken();
  // 平台会话的生命周期：只在替换会话、登出和销毁时结束，普通刷新不影响登录页回调。
  CancelToken _session = CancelToken();
  final _singles = <Object, CancelToken>{};
  String? cookie;
  bool _hadStoredCookie = false;
  List<C> courses = const [];
  bool loading = false, loaded = false, needLogin = false;
  int syncedAt = 0;
  Object? error;

  CancelToken begin({bool endSession = false}) {
    if (endSession) {
      _session.cancel();
      _session = CancelToken();
    }
    _owner.cancel();
    for (final token in _singles.values) {
      token.cancel();
    }
    _singles.clear();
    return _owner = CancelToken();
  }

  Future<String?> resolveCookie(CancelToken token) async {
    if (cookie case final raw?) {
      _hadStoredCookie = true;
      return raw;
    }
    final String? stored;
    try {
      stored = (await vault.readBucket(pluginId))?.session;
    } on Object {
      // 存储信封损坏或不可读时，仍需清理残留密文。
      _hadStoredCookie = true;
      return null;
    }
    _hadStoredCookie = stored != null;
    return stored != null && validCookie(stored) ? stored : null;
  }

  Future<void> persist(String? value, CancelToken token) async {
    checkActive(token);
    await vault.writeSession(
      pluginId,
      value,
      shouldRollbackOnCancel: () =>
          token.isCancelled && value != null && cookie != value,
    );
    checkActive(token);
  }

  // 密文落盘失败时不阻断本次会话加载，Cookie 仅在当前进程内有效。
  Future<void> remember(String value, CancelToken token) async {
    try {
      await persist(value, token);
    } on Object {
      checkActive(token);
    }
  }

  Future<List<C>> snapshot(String raw, CancelToken token);
  Future<C> loadCourse(String raw, C previous, CancelToken token);
  Object key(C course);
  int _loginPage = 0;
  // 必须在打开登录页时取得回调，避免旧页面关闭时替换新会话。
  Future<void> Function(String) loginCallback() {
    final session = _session;
    final page = ++_loginPage;
    return (raw) async {
      if (page != _loginPage) {
        throw DioException.requestCancelled(
          requestOptions: RequestOptions(),
          reason: 'Replaced login page',
        );
      }
      checkActive(session);
      if (!validCookie(raw)) {
        throw const FormatException('Invalid platform cookie');
      }
      await refresh(replacement: raw);
    };
  }

  bool validCookie(String raw);
  Future<void> refresh({String? replacement}) async {
    if (replacement != null && !validCookie(replacement)) {
      throw const FormatException('Invalid platform cookie');
    }
    final token = begin(endSession: replacement != null);
    await runRefresh(token, replacement: replacement);
  }

  Future<void> runRefresh(
    CancelToken token, {
    String? replacement,
    bool persistReplacement = true,
  }) async {
    checkActive(token);
    loading = true;
    error = null;
    if (replacement != null) {
      cookie = replacement;
      loaded = false;
      needLogin = false;
      courses = [];
      syncedAt = 0;
    }
    final hadBefore = replacement != null || cookie != null;
    _hadStoredCookie = hadBefore;
    notifyListeners();
    try {
      if (replacement != null && persistReplacement) {
        await remember(replacement, token);
      }
      final raw = await resolveCookie(token);
      checkActive(token);
      if (raw == null) throw const HomeworkAuthentication();
      _hadStoredCookie = true;
      cookie = raw;
      final result = await snapshot(raw, token);
      checkActive(token);
      courses = List.unmodifiable(result);
      loaded = true;
      needLogin = false;
      syncedAt = clock().millisecondsSinceEpoch;
    } on HomeworkAuthentication {
      checkActive(token);
      cookie = null;
      courses = [];
      syncedAt = 0;
      loaded = false;
      needLogin = true;
      if (hadBefore || _hadStoredCookie) {
        try {
          await persist(null, token);
        } on Object catch (e) {
          checkActive(token);
          error = e;
        }
      }
      _hadStoredCookie = false;
    } on Object catch (e) {
      checkActive(token);
      error = e;
    } finally {
      if (!token.isCancelled) {
        loading = false;
        notifyListeners();
      }
    }
  }

  Future<void> refreshCourse(C previous) async {
    final id = key(previous);
    final raw = cookie;
    if (raw == null || loading || !courses.contains(previous)) return;
    _singles[id]?.cancel();
    final token = _singles[id] = CancelToken();
    try {
      final fresh = await loadCourse(raw, previous, token);
      checkActive(token);
      courses = List.unmodifiable([
        for (final c in courses) key(c) == id ? fresh : c,
      ]);
      notifyListeners();
    } on Exception {
      checkActive(token);
    } finally {
      if (identical(_singles[id], token)) _singles.remove(id);
    }
  }

  @override
  void dispose() {
    cookie = null;
    begin(endSession: true).cancel();
    super.dispose();
  }
}
