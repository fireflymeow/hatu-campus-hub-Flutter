import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/feature_cache.dart';
import '../core/feature_response.dart';
import '../core/school_errors.dart';
import 'app_controller.dart';
import 'app_providers.dart';
import 'feature_reader.dart';

/// 按当前账号、会话代际与过渡状态返回作用域隔离的 [FeatureReader]。
///
/// 应用仍在恢复或切号过渡期间返回 `null`，避免只读控制器在构造期误发请求。
FeatureReader? watchFeatureReader(Ref ref, AppController app) {
  if (!ref.mounted) throw StateError('Feature provider disposed');
  (String, int, bool, bool) scope() => (
    app.state.account,
    app.featureGeneration,
    app.accountTransitioning,
    app.state.restoring,
  );
  final current = ref.watch(appStateProvider.select((_) => scope()));
  if (current.$3 || current.$4) {
    return null;
  }
  return _ScopedFeatureReader(
    app,
    current.$2,
    () =>
        !app.accountTransitioning && !app.state.restoring && scope() == current,
  );
}

class _ScopedFeatureReader implements FeatureReader {
  _ScopedFeatureReader(this._app, this._generation, this._isCurrent);

  final AppController _app;
  final int _generation;
  final bool Function() _isCurrent;

  @override
  int get featureGeneration => _isCurrent() ? _generation : ~_generation;

  @override
  Future<FeatureResponse?> cachedFeature(
    String path,
    Map<String, String> params, {
    required ValidateFeature validate,
  }) {
    if (!_isCurrent()) throw const SchoolRequestCancelled();
    return _app.cachedFeature(path, params, validate: validate);
  }

  @override
  Future<FeatureResponse> requestFeature(
    String path,
    Map<String, String> params, {
    required ValidateFeature validate,
    bool allowFallback = true,
    CancelToken? cancelToken,
  }) {
    if (!_isCurrent()) throw const SchoolRequestCancelled();
    return _app.requestFeature(
      path,
      params,
      validate: validate,
      allowFallback: allowFallback,
      cancelToken: cancelToken,
    );
  }
}
