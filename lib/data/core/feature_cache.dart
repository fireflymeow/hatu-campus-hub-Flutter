import 'dart:collection';
import 'dart:convert';

import 'feature_response.dart';
import 'response_meta.dart';
import 'school_cache_database.dart';
import 'school_endpoints.dart';
import 'school_errors.dart';
import 'school_parser.dart';

class FeatureCacheKey {
  FeatureCacheKey(
    this.account,
    this.path, [
    Map<String, String> params = const {},
  ]) : params = Map.unmodifiable(SplayTreeMap<String, String>.of(params)) {
    if (account.trim().isEmpty) throw ArgumentError('Missing feature account');
    SchoolEndpoints.checkFeature(path, params);
  }

  final String account;
  final String path;
  final Map<String, String> params;

  String get _entry => 'feature:$path${jsonEncode(params)}';
  bool get _cacheable => !SchoolEndpoints.realtimeOnly.contains(path);
}

typedef FeatureCacheVersion = ({int epoch, int revision});
typedef ValidateFeature = void Function(JsonObject response);

class FeatureCache {
  FeatureCache(this._database, {DateTime Function()? now})
    : _now = now ?? DateTime.now;

  static const _epoch = 'feature-epoch';
  static final _secretSubstringPattern = RegExp(
    r'token|secret|password|passwd|cookie|authorization|session|api[-_]?key|sfzh|id[-_]?card',
    caseSensitive: false,
  );
  static final _pwdBoundaryPattern = RegExp(
    r'(?:^|[-_])pwd(?:$|[-_])',
    caseSensitive: false,
  );
  static final _pwdCamelCasePattern = RegExp(
    r'(?:^|[a-z0-9])Pwd(?:$|[A-Z0-9])|^pwd(?=[A-Z0-9])',
  );

  final SchoolCacheEntries _database;
  final DateTime Function() _now;

  Future<FeatureCacheVersion?> version(FeatureCacheKey key) => key._cacheable
      ? _database.transaction(() => _version(key))
      : Future.value();

  Future<FeatureCacheVersion> _version(FeatureCacheKey key) async {
    final epoch = await _database.readRevision(key.account, _epoch);
    final revision = await _database.readRevision(key.account, key._entry);
    return (epoch: epoch, revision: revision);
  }

  Future<FeatureResponse?> load(
    FeatureCacheKey key, {
    required ValidateFeature validate,
  }) async {
    if (!key._cacheable) return null;
    try {
      final entry = await _database.readEntry(key.account, key._entry);
      if (entry.body == null) return null;
      final envelope = jsonDecode(entry.body!) as JsonObject;
      final body = envelope['response'] as JsonObject;
      _validate(body, validate);
      return FeatureResponse(
        body,
        meta: ResponseMeta(cachedAt: envelope['savedAt'] as int),
      );
    } on Exception {
      return null;
    } on TypeError {
      return null;
    } on StateError {
      return null;
    }
  }

  Future<bool> save(
    FeatureCacheKey key,
    FeatureResponse response, {
    required ValidateFeature validate,
    required FeatureCacheVersion expectedVersion,
    bool Function()? isCurrent,
  }) async {
    if (!key._cacheable) return false;
    _validate(response.body, validate);
    final body = jsonEncode(response.body);
    return _database.transaction(() async {
      if (await _version(key) != expectedVersion ||
          !(isCurrent?.call() ?? true)) {
        return false;
      }
      await _database.replaceEntry(
        key.account,
        key._entry,
        '{"savedAt":${_now().millisecondsSinceEpoch},"response":$body}',
      );
      return true;
    });
  }

  Future<void> clear(String account) => _database.transaction(() async {
    if (account.trim().isEmpty) throw ArgumentError('Missing feature account');
    await _database.replaceEntry(account, _epoch, null);
    await _database.clearFeatureEntries(account);
  });

  Future<void> invalidate(FeatureCacheKey key) async {
    if (key._cacheable) {
      await _database.replaceEntry(key.account, key._entry, null);
    }
  }

  static void _validate(JsonObject body, ValidateFeature validate) {
    if (!SchoolParser.isSuccess(body) || _containsSecret(body)) {
      throw const SchoolResponseException.incomplete();
    }
    validate(body);
  }

  static bool _isSecretKey(String key) =>
      _secretSubstringPattern.hasMatch(key) ||
      _pwdBoundaryPattern.hasMatch(key) ||
      _pwdCamelCasePattern.hasMatch(key);

  static bool _containsSecret(Object? value) => switch (value) {
    JsonObject() => value.entries.any(
      (entry) => _isSecretKey(entry.key) || _containsSecret(entry.value),
    ),
    List<Object?>() => value.any(_containsSecret),
    _ => false,
  };
}
