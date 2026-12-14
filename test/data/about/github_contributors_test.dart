import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hatucampushub/data/about/github_api.dart';
import 'package:hatucampushub/data/about/github_contributors.dart';

import 'github_test_utils.dart';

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

void main() {
  setUp(resetGithubEndpointPreferencesForTest);
  tearDown(resetGithubEndpointPreferencesForTest);

  test('端点列表按官方优先、全部为 HTTPS 且指向同一贡献者接口', () {
    final urls = githubContributorApiUrls;

    expect(urls, hasLength(githubContributorApiBaseUrls.length));
    expect(githubContributorApiBaseUrls.first, 'https://api.github.com');
    expect(
      githubContributorApiBaseUrls,
      contains('https://ghfast.top/https://api.github.com'),
    );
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

  test('官方端点不可达时由国内端点竞速胜出，并用胜出源补充公开昵称', () async {
    final adapter = GithubFakeAdapter((options) {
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
        return githubJsonResponse({
          'name': login == 'fireflymeow' ? 'Firefly' : 'Helper',
        });
      }
      return githubJsonResponse(_contributorsPayload);
    });

    final contributors = await fetchGithubContributors(
      dio: githubTestClient(adapter),
    );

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
    final userRequests = adapter.requests.where(
      (item) => item.uri.path.contains('/users/'),
    );
    expect(userRequests, hasLength(2));
    expect(
      userRequests.map((item) => item.uri.host),
      everyElement(successful.uri.host),
    );
  });

  test('全部端点失败时抛出异常，交由 UI 展示重试入口', () async {
    final adapter = GithubFakeAdapter((options) {
      throw DioException(
        requestOptions: options,
        type: DioExceptionType.connectionError,
        error: 'offline',
      );
    });

    await expectLater(
      fetchGithubContributors(dio: githubTestClient(adapter)),
      throwsA(isA<StateError>()),
    );
    expect(adapter.requests, hasLength(githubContributorApiBaseUrls.length));
  });

  test('端点返回非 200 时不视为有效响应', () async {
    final adapter = GithubFakeAdapter((options) {
      if (options.uri.host == 'api.github.com') {
        return ResponseBody.fromString('', 403);
      }
      if (options.uri.path.contains('/users/')) {
        return githubJsonResponse({'name': ''});
      }
      return githubJsonResponse(_contributorsPayload);
    });

    final contributors = await fetchGithubContributors(
      dio: githubTestClient(adapter),
    );

    expect(contributors.map((item) => item.login).toList(), [
      'fireflymeow',
      'campus-helper',
    ]);
  });

  test('parseGithubContributors 严格校验 login、profileUrl 与 avatarUrl 域名', () {
    final parsed = parseGithubContributors([
      {
        'login': 'valid-user01',
        'type': 'User',
        'avatar_url': 'https://avatars.githubusercontent.com/u/123?v=4',
        'html_url': 'https://github.com/valid-user01',
        'contributions': 10,
      },
      {
        'login': 'github-avatar-user',
        'type': 'User',
        'avatar_url': 'https://github.com/github-avatar-user.png',
        'html_url': 'https://github.com/github-avatar-user',
        'contributions': 8,
      },
      {
        'login': 'evil-avatar-user',
        'type': 'User',
        'avatar_url': 'https://evil.example/a.png',
        'html_url': 'https://github.com/evil-avatar-user',
        'contributions': 5,
      },
      {
        'login': '-invalid-leading-dash',
        'type': 'User',
        'avatar_url': 'https://avatars.githubusercontent.com/u/2',
        'html_url': 'https://github.com/a',
        'contributions': 99,
      },
      {
        'login': 'a' * 40,
        'type': 'User',
        'avatar_url': 'https://avatars.githubusercontent.com/u/3',
        'html_url': 'https://github.com/b',
        'contributions': 99,
      },
      {
        'login': '../traversal',
        'type': 'User',
        'avatar_url': 'https://avatars.githubusercontent.com/u/4',
        'html_url': 'https://github.com/c',
        'contributions': 99,
      },
      {
        'login': 'evil-profile',
        'type': 'User',
        'avatar_url': 'https://avatars.githubusercontent.com/u/5',
        'html_url': 'https://evil.example/evil-profile',
        'contributions': 99,
      },
      {
        'login': 'userinfo-profile',
        'type': 'User',
        'avatar_url': 'https://avatars.githubusercontent.com/u/6',
        'html_url': 'https://user@github.com/userinfo-profile',
        'contributions': 99,
      },
    ]);

    expect(parsed.map((item) => item.login).toList(), [
      'valid-user01',
      'github-avatar-user',
      'evil-avatar-user',
    ]);
    expect(
      parsed[0].avatarUrl,
      'https://avatars.githubusercontent.com/u/123?v=4',
    );
    expect(parsed[1].avatarUrl, 'https://github.com/github-avatar-user.png');
    expect(parsed[2].avatarUrl, isEmpty);
  });
}
