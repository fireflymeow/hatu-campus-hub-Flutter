import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hatucampushub/data/core/feature_cache.dart';
import 'package:hatucampushub/data/core/feature_response.dart';
import 'package:hatucampushub/data/core/school_cache_database.dart';
import 'package:hatucampushub/data/core/school_errors.dart';

const _account = 'synthetic-account';
const _path = '/student/termGPA';

void _validate(JsonObject response) {
  if (response['data'] is! List<Object?>) {
    throw const FormatException('Expected list');
  }
}

void main() {
  late FeatureCache cache;
  setUp(() {
    final db = SchoolCacheDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    cache = FeatureCache(
      db,
      now: () => DateTime.fromMillisecondsSinceEpoch(1000),
    );
  });

  test('canonicalizesQueryAndKeepsEmptyValueSeparateFromMissingKey', () async {
    final key = FeatureCacheKey(_account, _path, {'type': '1', 'semester': ''});
    final response = FeatureResponse({'code': 1, 'data': []});
    final version = (await cache.version(key))!;
    expect(
      await cache.save(
        key,
        response,
        validate: _validate,
        expectedVersion: version,
      ),
      isTrue,
    );
    final reordered = FeatureCacheKey(_account, _path, {
      'semester': '',
      'type': '1',
    });
    final loaded = await cache.load(reordered, validate: _validate);
    expect(loaded!.body, response.body);
    expect(loaded.meta.cachedAt, 1000);
    expect(loaded.meta.authenticationFailed, isFalse);
    expect(loaded.meta.refreshFailed, isFalse);
    expect(
      await cache.load(
        FeatureCacheKey(_account, _path, {'type': '1'}),
        validate: _validate,
      ),
      isNull,
    );
    expect(
      await cache.load(
        FeatureCacheKey('other', _path, key.params),
        validate: _validate,
      ),
      isNull,
    );
  });

  test('rejectsInvalidResponseCredentialsAndLateWrites', () async {
    final key = FeatureCacheKey(_account, _path);
    final original = FeatureResponse({
      'code': '1',
      'data': ['valid'],
    });
    final initial = (await cache.version(key))!;
    await cache.save(
      key,
      original,
      validate: _validate,
      expectedVersion: initial,
    );
    final revised = (await cache.version(key))!;
    await expectLater(
      cache.save(
        key,
        FeatureResponse({'code': 1, 'data': null}),
        validate: _validate,
        expectedVersion: revised,
      ),
      throwsFormatException,
    );
    await expectLater(
      cache.save(
        key,
        FeatureResponse({
          'code': 1,
          'data': [
            {'token': 'synthetic'},
          ],
        }),
        validate: _validate,
        expectedVersion: revised,
      ),
      throwsA(isA<SchoolResponseException>()),
    );
    expect(
      await cache.save(
        key,
        original,
        validate: _validate,
        expectedVersion: initial,
      ),
      isFalse,
    );
    expect((await cache.load(key, validate: _validate))!.body, original.body);
    await cache.clear(_account);
    expect(
      await cache.save(
        key,
        original,
        validate: _validate,
        expectedVersion: revised,
      ),
      isFalse,
    );
    expect(await cache.load(key, validate: _validate), isNull);
  });

  test('prohibitsCacheForRealtimeEndpoints', () async {
    final response = FeatureResponse({'code': 1, 'data': []});
    const endpoints = <(String, Map<String, String>)>[
      ('/student/getIdleClassroom', {'date': '2099-01-01', 'nodeId': '12'}),
      ('/nodeLIst', {}),
      ('/selectReviewer', {'jsbh': 'TEST-ROOM-01', 'ywcode': '007'}),
      ('/student/xsXjxx_ck', {}),
    ];
    for (final (endpoint, params) in endpoints) {
      final key = FeatureCacheKey(_account, endpoint, params);
      expect(await cache.version(key), isNull);
      expect(
        await cache.save(
          key,
          response,
          validate: _validate,
          expectedVersion: (epoch: 0, revision: 0),
        ),
        isFalse,
      );
      expect(await cache.load(key, validate: _validate), isNull);
    }
  });
}
