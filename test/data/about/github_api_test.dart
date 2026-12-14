import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hatucampushub/data/about/github_api.dart';

import 'github_test_utils.dart';

void main() {
  setUp(resetGithubEndpointPreferencesForTest);
  tearDown(resetGithubEndpointPreferencesForTest);

  test('API 与仓库静态 JSON 端点均包含官方源和国内加速源', () {
    expect(githubApiBaseUrls.first, 'https://api.github.com');
    expect(
      githubApiBaseUrls,
      contains('https://ghfast.top/https://api.github.com'),
    );
    expect(githubApiBaseUrls, hasLength(5));

    expect(githubRepoJsonBaseUrls, hasLength(6));
    expect(
      githubRepoJsonBaseUrls.first,
      'https://cdn.jsdelivr.net/gh/fireflymeow/hatu-campus-hub-Flutter@main',
    );
    expect(
      githubRepoJsonBaseUrls.last,
      'https://raw.githubusercontent.com/fireflymeow/hatu-campus-hub-Flutter/main',
    );
  });

  test('API 请求并发竞速，首个合法响应胜出且其余请求被取消', () async {
    final pending = <String, Completer<ResponseBody>>{};
    final adapter = GithubFakeAdapter((options) {
      return pending
          .putIfAbsent(options.uri.toString(), () => Completer<ResponseBody>())
          .future;
    });
    final client = githubTestClient(adapter);

    final future = fetchGithubApiJson(client, '/repos/test');
    await pumpEventQueue();

    expect(adapter.requests, hasLength(githubApiBaseUrls.length));
    expect(
      adapter.requests.map((request) => request.uri.host).toSet(),
      hasLength(githubApiBaseUrls.length),
    );

    final winnerBase = githubApiBaseUrls[1];
    final winnerUrl = '$winnerBase/repos/test';
    pending[winnerUrl]!.complete(
      githubJsonResponse([
        {'ok': true},
      ]),
    );

    final result = await future;
    expect(result.base, winnerBase);
    expect(result.payload, [
      {'ok': true},
    ]);
    expect(adapter.cancellations, hasLength(githubApiBaseUrls.length - 1));
    expect(adapter.cancellations, isNot(contains(winnerUrl)));
  });

  test('HTML 拦截页、限流错误体与空 JSON 不会赢得竞速', () async {
    final adapter = GithubFakeAdapter((options) {
      final host = options.uri.host;
      if (host == 'api.github.com') {
        return githubJsonResponse({'message': 'API rate limit exceeded'});
      }
      if (host == 'gh-proxy.com') {
        return githubTextResponse(
          '<html><body>proxy blocked</body></html>',
          contentType: 'text/html',
        );
      }
      if (host == 'hk.gh-proxy.com') {
        return githubJsonResponse([
          {'ok': true},
        ]);
      }
      return githubJsonResponse(const <Object?>[]);
    });

    final result = await fetchGithubApiJson(
      githubTestClient(adapter),
      '/repos/test',
    );

    expect(result.base, 'https://hk.gh-proxy.com/https://api.github.com');
    expect(result.payload, [
      {'ok': true},
    ]);
  });

  test('胜出端点被记忆，后续请求优先单路复用', () async {
    final firstAdapter = GithubFakeAdapter((options) {
      if (options.uri.host == 'gh-proxy.com') {
        return githubJsonResponse([
          {'ok': true},
        ]);
      }
      throw DioException(
        requestOptions: options,
        type: DioExceptionType.connectionError,
        error: 'blocked',
      );
    });
    final first = await fetchGithubApiJson(
      githubTestClient(firstAdapter),
      '/repos/test',
    );
    expect(first.base, 'https://gh-proxy.com/https://api.github.com');

    final secondAdapter = GithubFakeAdapter((_) => githubJsonResponse([1]));
    final second = await fetchGithubApiJson(
      githubTestClient(secondAdapter),
      '/repos/test',
    );

    expect(second.base, first.base);
    expect(secondAdapter.requests, hasLength(1));
    expect(secondAdapter.requests.single.uri.host, 'gh-proxy.com');
  });

  test('全部 API 端点失败时抛出异常且所有候选均已尝试', () async {
    final adapter = GithubFakeAdapter((options) {
      throw DioException(
        requestOptions: options,
        type: DioExceptionType.connectionError,
        error: 'offline',
      );
    });

    await expectLater(
      fetchGithubApiJson(githubTestClient(adapter), '/repos/test'),
      throwsA(isA<StateError>()),
    );
    expect(adapter.requests, hasLength(githubApiBaseUrls.length));
  });

  test('仓库静态 JSON 多源竞速读取合法 JSON，并记忆胜出 CDN', () async {
    final adapter = GithubFakeAdapter((options) {
      if (options.uri.host == 'cdn.jsdelivr.net') {
        return githubTextResponse(
          '<html>blocked</html>',
          contentType: 'text/html',
        );
      }
      if (options.uri.host == 'fastly.jsdelivr.net') {
        return githubJsonResponse({'updatedAt': '2026-12-07', 'sponsors': []});
      }
      throw DioException(
        requestOptions: options,
        type: DioExceptionType.connectionError,
        error: 'blocked',
      );
    });

    final result = await fetchRepoJson(
      'docs/meta/sponsors.json',
      dio: githubTestClient(adapter),
    );

    expect(
      result.base,
      'https://fastly.jsdelivr.net/gh/fireflymeow/hatu-campus-hub-Flutter@main',
    );
    expect(result.payload, {'updatedAt': '2026-12-07', 'sponsors': []});
    expect(adapter.requests, hasLength(githubRepoJsonBaseUrls.length));
    expect(
      adapter.requests.map((request) => request.uri.path),
      everyElement(contains('docs/meta/sponsors.json')),
    );

    final secondAdapter = GithubFakeAdapter(
      (_) => githubJsonResponse({'updatedAt': '2026-12-07', 'sponsors': []}),
    );
    await fetchRepoJson(
      'docs/meta/sponsors.json',
      dio: githubTestClient(secondAdapter),
    );
    expect(secondAdapter.requests, hasLength(1));
    expect(secondAdapter.requests.single.uri.host, 'fastly.jsdelivr.net');
  });

  test('仓库静态 JSON 路径拒绝穿越与绝对地址', () async {
    final adapter = GithubFakeAdapter((_) => githubJsonResponse({}));
    for (final path in ['../secret.json', 'https://evil.example/a.json', '']) {
      await expectLater(
        fetchRepoJson(path, dio: githubTestClient(adapter)),
        throwsA(isA<ArgumentError>()),
      );
    }
    expect(adapter.requests, isEmpty);
  });

  test('createGithubApiDio 禁用重定向并拒绝 3xx 反代跳转响应', () async {
    final dio = createGithubApiDio();
    addTearDown(dio.close);
    expect(dio.options.followRedirects, isFalse);
    expect(dio.options.maxRedirects, 0);

    final adapter = GithubFakeAdapter((options) {
      expect(options.followRedirects, isFalse);
      expect(options.maxRedirects, 0);
      if (options.uri.host == 'api.github.com') {
        return ResponseBody.fromString(
          '',
          302,
          headers: const {
            'location': ['http://127.0.0.1/internal'],
          },
        );
      }
      if (options.uri.host == 'gh-proxy.com') {
        return githubJsonResponse([
          {'ok': true},
        ]);
      }
      return ResponseBody.fromString('', 301);
    });

    final result = await fetchGithubApiJson(
      githubTestClient(adapter),
      '/repos/test',
    );
    expect(result.base, 'https://gh-proxy.com/https://api.github.com');
  });
}
