import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hatucampushub/data/about/github_api.dart';
import 'package:hatucampushub/data/about/github_sponsors.dart';

import 'github_test_utils.dart';

void main() {
  setUp(resetGithubEndpointPreferencesForTest);
  tearDown(resetGithubEndpointPreferencesForTest);

  test('捐赠者 Schema 支持昵称、档位、寄语与日期，拒绝缺失必填昵称', () {
    final snapshot = AppSponsorsSnapshot.parse({
      'updatedAt': '2026-12-07',
      'sponsors': [
        {
          'name': 'tester-one',
          'tier': 'supporter',
          'note': 'keep going',
          'date': '2026-12-01',
        },
      ],
    });

    expect(snapshot.updatedAt, '2026-12-07');
    expect(snapshot.sponsors, hasLength(1));
    expect(snapshot.sponsors.single.name, 'tester-one');
    expect(snapshot.sponsors.single.tier, 'supporter');
    expect(snapshot.sponsors.single.note, 'keep going');
    expect(snapshot.sponsors.single.date, '2026-12-01');
    expect(
      () => AppSponsorsSnapshot.parse({
        'updatedAt': '2026-12-07',
        'sponsors': [
          {'note': 'missing name'},
        ],
      }),
      throwsA(isA<FormatException>()),
    );
    expect(
      () => AppSponsorsSnapshot.parse({'updatedAt': '2026-12-07'}),
      throwsA(isA<FormatException>()),
    );
  });

  test('优先通过仓库静态 JSON 多源竞速读取捐赠者名单', () async {
    final adapter = GithubFakeAdapter((options) {
      if (options.uri.host == 'fastly.jsdelivr.net') {
        return githubJsonResponse({
          'updatedAt': '2026-12-07',
          'sponsors': [
            {'name': 'remote-friend', 'note': 'cheers', 'date': '2026-12-02'},
          ],
        });
      }
      throw DioException(
        requestOptions: options,
        type: DioExceptionType.connectionError,
        error: 'blocked',
      );
    });
    var assetReads = 0;

    final snapshot = await fetchGithubSponsors(
      dio: githubTestClient(adapter),
      assetReader: (_) async {
        assetReads += 1;
        throw StateError('asset should not be read');
      },
    );

    expect(snapshot.sponsors.single.name, 'remote-friend');
    expect(snapshot.sponsors.single.note, 'cheers');
    expect(assetReads, 0);
    expect(adapter.requests, hasLength(githubRepoJsonBaseUrls.length));
    expect(
      adapter.requests.map((request) => request.uri.path),
      everyElement(contains('docs/meta/sponsors.json')),
    );
  });

  test('全部镜像不可达时优雅回退到内置离线兜底 JSON', () async {
    final adapter = GithubFakeAdapter((options) {
      throw DioException(
        requestOptions: options,
        type: DioExceptionType.connectionError,
        error: 'offline',
      );
    });
    final assetPaths = <String>[];

    final snapshot = await fetchGithubSponsors(
      dio: githubTestClient(adapter),
      assetReader: (path) async {
        assetPaths.add(path);
        return jsonEncode({
          'updatedAt': '2026-12-07',
          'sponsors': [
            {'name': 'bundled-friend', 'tier': 'offline'},
          ],
        });
      },
    );

    expect(assetPaths, [appSponsorsAssetPath]);
    expect(snapshot.sponsors.single.name, 'bundled-friend');
    expect(snapshot.sponsors.single.tier, 'offline');
  });

  test('远端 JSON 不符合捐赠者 Schema 时同样回退内置文件', () async {
    final adapter = GithubFakeAdapter(
      (_) => githubJsonResponse({'updatedAt': '2026-12-07'}),
    );

    final snapshot = await fetchGithubSponsors(
      dio: githubTestClient(adapter),
      assetReader: (_) async => jsonEncode({
        'updatedAt': '2026-12-07',
        'sponsors': const <Object?>[],
      }),
    );

    expect(snapshot.updatedAt, '2026-12-07');
    expect(snapshot.sponsors, isEmpty);
  });
}
