import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';

import '../../l10n/generated/app_localizations.dart';
import '../core/feature_response.dart';
import '../core/response_meta.dart';
import '../core/school_errors.dart';
import 'feature_reader.dart';

enum ReadIssue { refreshFailed, cachedOnly, authentication }

/// 每个页面实例绑定创建时的账号代际。页面销毁时同时取消两个读取。
abstract class FeatureQuery<Q, T, S> extends ChangeNotifier {
  FeatureQuery(this.reader, this._query, this._version)
    : _generation = reader.featureGeneration;
  final FeatureReader reader;
  final int _generation;
  Q _query;
  Q get query => _query;
  int _version;
  CancelToken? _main, _picker;
  T? _result;
  T? get result => _valid ? _result : null;
  List<S> _semesters = const [];
  List<S> get semesters => _valid ? _semesters : const [];
  int _timestamp = 0;
  int get timestamp => _valid ? _timestamp : 0;
  bool _cached = false, _loading = false, _semesterError = false;
  bool get fromCache => _valid && _cached;
  bool get loading => _valid && _loading;
  bool get semesterError => _valid && _semesterError;
  ReadIssue? _issue;
  ReadIssue? get issue => _valid ? _issue : null;
  Object? _cause;
  Object? get cause => _valid ? _cause : null;
  bool _disposed = false;
  bool get _valid => !_disposed && reader.featureGeneration == _generation;
  Q? get loadedQuery => result == null ? null : query;

  String failureMessage(AppLocalizations strings);
  String? errorMessage(AppLocalizations strings) => switch (issue) {
    ReadIssue.authentication => strings.schoolErrorSessionExpired,
    ReadIssue.cachedOnly => strings.coreSchoolErrorUnavailable,
    ReadIssue.refreshFailed => failureMessage(strings),
    null => null,
  };
  String get path;
  Map<String, String> parameters(Q selection);
  T parse(JsonObject body);
  List<S> Function(JsonObject)? get parseSemesters => null;
  bool get gradeSnapshot => false;
  bool get pickerAuthRequiresLogin => false;
  bool _pickerAuth = false;

  late Future<void> pending;
  void initialize() {
    pending = _load(refreshPicker: true);
  }

  void select(Q selected) {
    if (selected == query) return;
    _query = selected;
    _result = null;
    _timestamp = 0;
    _cached = false;
    pending = _load(refreshPicker: !gradeSnapshot);
  }

  void refresh() {
    if (gradeSnapshot && loading) return;
    pending = _load(refreshPicker: true);
  }

  void applyExternalReloadVersion(int version) {
    if (version <= _version) return;
    _version = version;
    pending = _load(refreshPicker: true);
  }

  Future<void> _load({required bool refreshPicker}) async {
    if (!_valid) return;
    _main?.cancel();
    final token = _main = CancelToken();
    _loading = true;
    _issue = null;
    _cause = null;
    final params = parameters(query);
    final parser = parseSemesters;
    Future<void>? picker;
    if (refreshPicker && parser != null) {
      _picker?.cancel();
      _pickerAuth = false;
      picker = _loadPicker(_picker = CancelToken(), parser);
    }
    JsonObject? lastBody;
    T? lastValue;
    var hasLast = false;
    T parseCached(JsonObject body) {
      if (hasLast && identical(body, lastBody)) return lastValue as T;
      final parsed = parse(body);
      lastBody = body;
      lastValue = parsed;
      hasLast = true;
      return parsed;
    }

    notifyListeners();
    try {
      if (gradeSnapshot && _result == null) {
        try {
          final saved = await reader.cachedFeature(
            path,
            params,
            validate: parseCached,
          );
          if (!_current(token)) return;
          if (saved != null) {
            _publish(parseCached(saved.body), saved.meta);
            notifyListeners();
          }
        } on Exception {
          /* 无效快照不阻止在线读取。 */
        }
      }
      if (!_current(token)) return;
      final response = await reader.requestFeature(
        path,
        params,
        validate: parseCached,
        cancelToken: token,
        allowFallback: !gradeSnapshot,
      );
      if (!_current(token)) return;
      _publish(parseCached(response.body), response.meta);
      _issue = response.meta.authenticationFailed
          ? ReadIssue.authentication
          : gradeSnapshot && _cached
          ? ReadIssue.cachedOnly
          : response.meta.refreshFailed
          ? ReadIssue.refreshFailed
          : null;
    } on SchoolRequestCancelled {
      // 请求可能由应用会话层取消。
    } on Object catch (e) {
      if (_current(token)) {
        _issue = e is SchoolAuthenticationException
            ? ReadIssue.authentication
            : ReadIssue.refreshFailed;
        _cause = e;
      }
    } finally {
      if (!gradeSnapshot && picker != null && _current(token)) {
        notifyListeners();
        await picker;
      }
      if (_current(token)) {
        if (_pickerAuth) _issue = ReadIssue.authentication;
        _loading = false;
        notifyListeners();
      }
    }
    await picker;
  }

  void _publish(T data, ResponseMeta meta) {
    _result = data;
    _cached = meta.cachedAt > 0;
    _timestamp = gradeSnapshot && !_cached
        ? DateTime.now().millisecondsSinceEpoch
        : meta.cachedAt;
  }

  bool _current(CancelToken token) => _valid && !token.isCancelled;
  Future<void> _loadPicker(
    CancelToken token,
    List<S> Function(JsonObject) parser,
  ) async {
    JsonObject? lastBody;
    List<S>? lastSemesters;
    List<S> parseCached(JsonObject body) {
      if (lastSemesters != null && identical(body, lastBody)) {
        return lastSemesters!;
      }
      final parsed = parser(body);
      lastBody = body;
      lastSemesters = parsed;
      return parsed;
    }

    try {
      final response = await reader.requestFeature(
        '/semesterList',
        {},
        validate: parseCached,
        cancelToken: token,
      );
      if (!_current(token)) return;
      _semesters = parseCached(response.body);
      _semesterError = response.meta.refreshFailed;
      _pickerAuth =
          pickerAuthRequiresLogin && response.meta.authenticationFailed;
    } on Object catch (e) {
      if (!_current(token)) return;
      _semesterError = true;
      _pickerAuth =
          pickerAuthRequiresLogin && e is SchoolAuthenticationException;
    }
    if (_pickerAuth) _issue = ReadIssue.authentication;
    notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _main?.cancel();
    _picker?.cancel();
    super.dispose();
  }
}
