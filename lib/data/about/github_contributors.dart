import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hatucampushub/data/about/github_api.dart';

/// 开发者本人（仓库维护者）的 GitHub 账号，关于页固定展示，不依赖网络。
const githubDeveloperLogin = 'fireflymeow';

/// 开发者本人条目的博底：写死真实账号信息，拉取成功后由接口返回的同账号记录
/// 覆盖昵称、头像与提交数。
const githubDeveloperContributor = GithubContributor(
  login: githubDeveloperLogin,
  displayName: 'Firefly',
  avatarUrl: 'https://avatars.githubusercontent.com/u/108409318?v=4',
  profileUrl: 'https://github.com/fireflymeow',
  contributions: 0,
);

const _githubContributorsPath =
    '/repos/$githubRepoOwner/$githubRepoName/contributors?per_page=30';

const githubContributorApiBaseUrls = githubApiBaseUrls;

List<String> get githubContributorApiUrls =>
    githubApiUrlsForPath(_githubContributorsPath);

/// 单条 GitHub 贡献者信息。
@immutable
class GithubContributor {
  const GithubContributor({
    required this.login,
    this.displayName = '',
    required this.avatarUrl,
    required this.profileUrl,
    required this.contributions,
  });

  final String login;
  final String displayName;
  final String avatarUrl;
  final String profileUrl;
  final int contributions;

  /// 优先展示 GitHub 公开昵称（如 Firefly），未设置时回退为用户名。
  String get title => displayName.isNotEmpty ? displayName : login;

  /// 公开昵称与用户名不同时，副标题一并展示 `@login`。
  bool get hasDistinctDisplayName =>
      displayName.isNotEmpty &&
      displayName.toLowerCase() != login.toLowerCase();

  GithubContributor copyWith({String? displayName}) => GithubContributor(
    login: login,
    displayName: displayName ?? this.displayName,
    avatarUrl: avatarUrl,
    profileUrl: profileUrl,
    contributions: contributions,
  );

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is GithubContributor &&
          login == other.login &&
          displayName == other.displayName &&
          avatarUrl == other.avatarUrl &&
          profileUrl == other.profileUrl &&
          contributions == other.contributions;

  @override
  int get hashCode =>
      Object.hash(login, displayName, avatarUrl, profileUrl, contributions);
}

typedef GithubContributorsFetcher = Future<List<GithubContributor>> Function();

bool _isHttpsUrl(String value) {
  final uri = Uri.tryParse(value);
  return uri != null && uri.scheme == 'https' && uri.host.isNotEmpty;
}

/// 解析 GitHub `/contributors` 响应，仅保留 HTTPS 链接且过滤 Bot 账号。
List<GithubContributor> parseGithubContributors(Object? raw) {
  if (raw is! List) return const <GithubContributor>[];
  final result = <GithubContributor>[];
  for (final item in raw) {
    if (item is! Map) continue;
    final type = item['type']?.toString() ?? 'User';
    if (type != 'User') continue;
    final login = item['login']?.toString().trim() ?? '';
    final displayName = item['name']?.toString().trim() ?? '';
    final avatarUrl = item['avatar_url']?.toString().trim() ?? '';
    final profileUrl = item['html_url']?.toString().trim() ?? '';
    final contributionsRaw = item['contributions'];
    final contributions = contributionsRaw is num
        ? contributionsRaw.toInt()
        : 0;
    if (login.isEmpty || !_isHttpsUrl(profileUrl)) continue;
    result.add(
      GithubContributor(
        login: login,
        displayName: displayName,
        avatarUrl: _isHttpsUrl(avatarUrl) ? avatarUrl : '',
        profileUrl: profileUrl,
        contributions: contributions < 0 ? 0 : contributions,
      ),
    );
  }
  result.sort((a, b) => b.contributions.compareTo(a.contributions));
  return List<GithubContributor>.unmodifiable(result);
}

Future<String> _fetchGithubUserDisplayName(
  Dio client,
  String apiBase,
  String login,
) async {
  try {
    final encoded = Uri.encodeComponent(login);
    final response = await client.get<Object?>('$apiBase/users/$encoded');
    if (response.statusCode == 200 && response.data is Map) {
      final map = response.data! as Map;
      return map['name']?.toString().trim() ?? '';
    }
  } on Object {
    // 单个用户资料补充失败不影响贡献者主列表展示。
  }
  return '';
}

/// 从 GitHub 公开 API 实时拉取贡献者列表（含开发者本人，便于用真实提交数覆盖固定条目），
/// 并为前 10 位补充公开昵称（name）。
Future<List<GithubContributor>> fetchGithubContributors({Dio? dio}) {
  return withGithubApiClient((client) async {
    final resolved = await fetchGithubApiJson(client, _githubContributorsPath);
    final contributors = parseGithubContributors(resolved.payload);
    if (contributors.isEmpty) {
      return const <GithubContributor>[];
    }
    final enrichLimit = contributors.length < 10 ? contributors.length : 10;
    final names = await Future.wait<String>([
      for (var i = 0; i < enrichLimit; i++)
        contributors[i].displayName.isNotEmpty
            ? Future<String>.value(contributors[i].displayName)
            : _fetchGithubUserDisplayName(
                client,
                resolved.base,
                contributors[i].login,
              ),
    ]);
    return List<GithubContributor>.unmodifiable([
      for (var i = 0; i < contributors.length; i++)
        i < enrichLimit && names[i].isNotEmpty
            ? contributors[i].copyWith(displayName: names[i])
            : contributors[i],
    ]);
  }, dio: dio);
}

/// 可在测试中覆写的贡献者拉取函数。
final githubContributorsFetcherProvider = Provider<GithubContributorsFetcher>(
  (ref) => fetchGithubContributors,
);

/// 关于页实时贡献者列表 Provider（支持 `ref.invalidate` 重试刷新）。
final githubContributorsProvider =
    FutureProvider.autoDispose<List<GithubContributor>>((ref) async {
      final fetcher = ref.watch(githubContributorsFetcherProvider);
      return fetcher();
    }, retry: (_, _) => null);
