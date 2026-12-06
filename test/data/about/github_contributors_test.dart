import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hatucampushub/data/about/github_contributors.dart';

class _FakeAdapter implements HttpClientAdapter {
  _FakeAdapter(this.respond);

  final FutureOr<ResponseBody> Function(RequestOptions) respond;
  final requests = <RequestOptions>[];

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    requests.add(options);
    return respond(options);
  }

  @override
  void close({bool force = false}) {}
}

ResponseBody _json(Object data) => ResponseBody.fromString(
  jsonEncode(data),
  200,
  headers: {
    Headers.contentTypeHeader: [Headers.jsonContentType],
  },
);

const _contributorsPayload = <Map<String, Object>>[
  {
    'login': 'fireflymeow',
    'type': 'User',
    'avatar_url': 'https://avatars.githubusercontent.com/u/1',
    'html_url': 'https://github.com/fireflymeow',
    'contributions': 120,
  },
  {
    'login': 'campus-helper',
    'type': 'User',
    'avatar_url': 'https://avatars.githubusercontent.com/u/2',
    'html_url': 'https://github.com/campus-helper',
    'contributions': 7,
  },
];

Dio _client(_FakeAdapter adapter) => Dio()..httpClientAdapter = adapter;

void main() {
  test('端点列表按官方优先、全部为 HTTPS 且指向同一贡献者接口', () {
    final urls = githubContributorApiUrls;

    expect(urls, hasLength(githubContributorApiBaseUrls.length));
    expect(githubContributorApiBaseUrls.first, 'https://api.github.com');
    expect(urls.first, startsWith('https://api.github.com/repos/'));
    for (final url in urls) {
      expect(Uri.parse(url).scheme, 'https');
      expect(url, endsWith('contributors?per_page=30'));
      expect(url, contains('fireflymeow/hatu-campus-hub-Flutter'));
    }
    expect(
      githubContributorApiBaseUrls.where(
        (base) => base != 'https://api.github.com',
      ),
      isNotEmpty,
    );
  });

  test('首选端点不可达时自动回退到下一端点，并保留开发者本人供 UI 覆盖固定条目', () async {
    final adapter = _FakeAdapter((options) {
      if (options.uri.host == 'api.github.com') {
        throw DioException(
          requestOptions: options,
          type: DioExceptionType.connectionError,
          error: 'blocked',
        );
      }
      final path = options.uri.path;
      if (path.contains('/users/')) {
        final login = path.split('/users/').last;
        return _json({'name': login == 'fireflymeow' ? 'Firefly' : 'Helper'});
      }
      return _json(_contributorsPayload);
    });

    final contributors = await fetchGithubContributors(dio: _client(adapter));

    expect(contributors.map((item) => item.login).toList(), [
      'fireflymeow',
      'campus-helper',
    ]);
    expect(contributors.first.displayName, 'Firefly');
    expect(contributors.first.contributions, 120);
    expect(contributors.last.displayName, 'Helper');
    final hosts = adapter.requests.map((item) => item.uri.host).toList();
    expect(hosts.first, 'api.github.com');
    expect(hosts.toSet().length, greaterThan(1));
    final successful = adapter.requests.firstWhere(
      (item) => item.uri.host != 'api.github.com',
    );
    expect(
      successful.uri.path,
      contains('fireflymeow/hatu-campus-hub-Flutter/contributors'),
    );
  });

  test('全部端点失败时抛出异常，交由 UI 展示重试入口', () async {
    final adapter = _FakeAdapter((options) {
      throw DioException(
        requestOptions: options,
        type: DioExceptionType.connectionError,
        error: 'offline',
      );
    });

    await expectLater(
      fetchGithubContributors(dio: _client(adapter)),
      throwsA(isA<StateError>()),
    );
    expect(adapter.requests, hasLength(githubContributorApiBaseUrls.length));
  });

  test('端点返回非 200 时继续尝试下一端点', () async {
    final adapter = _FakeAdapter((options) {
      if (options.uri.host == 'api.github.com') {
        return ResponseBody.fromString('', 403);
      }
      if (options.uri.path.contains('/users/')) {
        return _json({'name': ''});
      }
      return _json(_contributorsPayload);
    });

    final contributors = await fetchGithubContributors(dio: _client(adapter));

    expect(contributors.map((item) => item.login).toList(), [
      'fireflymeow',
      'campus-helper',
    ]);
  });
}
