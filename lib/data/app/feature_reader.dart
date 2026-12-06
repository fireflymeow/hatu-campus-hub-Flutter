import 'package:dio/dio.dart';

import '../core/feature_cache.dart';
import '../core/feature_response.dart';

abstract interface class FeatureReader {
  int get featureGeneration;
  Future<FeatureResponse?> cachedFeature(
    String path,
    Map<String, String> params, {
    required ValidateFeature validate,
  });
  Future<FeatureResponse> requestFeature(
    String path,
    Map<String, String> params, {
    required ValidateFeature validate,
    bool allowFallback = true,
    CancelToken? cancelToken,
  });
}
