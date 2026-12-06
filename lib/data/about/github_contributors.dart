import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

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

const _githubApiOwner = 'fireflymeow';
const _githubApiRepo = 'hatu-campus-hub-Flutter';
const _githubContributorsPath =
    '/repos/$_githubApiOwner/$_githubApiRepo/contributors?per_page=30';

/// GitHub 官方 API 与国内可达的公共只读反代，按顺序回退，首个成功即采用。
/// 反代均实测可返回 contributors JSON（仅拼接 `api.github.com` 路径，不改写响应）。
const githubContributorApiBaseUrls = <String>[
  'https://api.github.com',
  'https://gh-proxy.com/https://api.github.com',
  'https://hk.gh-proxy.com/https://api.github.com',
  'https://cdn.gh-proxy.com/https://api.github.com',
];

/// 按回退优先级展开的贡献者接口完整地址（仅 HTTPS）。
List<String> get githubContributorApiUrls => [
  for (final base in githubContributorApiBaseUrls)
    '$base$_githubContributorsPath',
];

/// 单个端点的网络超时；多个端点串行回退，故取值偏紧。
const _endpointTimeout = Duration(seconds: 5);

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

/// 依次尝试各端点，返回首个可用端点的基址与其响应体。
Future<({String base, Object? payload})> _fetchFirstReachableContributors(
  Dio client,
) async {
  Object? lastError;
  for (final base in githubContributorApiBaseUrls) {
    try {
      final response = await client.get<Object?>(
        '$base$_githubContributorsPath',
      );
      if (response.statusCode != 200) {
        throw StateError('GitHub API status ${response.statusCode}');
      }
      return (base: base, payload: response.data);
    } on Object catch (error) {
      lastError = error;
    }
  }
  throw StateError('GitHub API unreachable on all endpoints: $lastError');
}

/// 从 GitHub 公开 API 实时拉取贡献者列表（含开发者本人，便于用真实提交数覆盖固定条目），
/// 并为前 10 位补充公开昵称（name）。
Future<List<GithubContributor>> fetchGithubContributors({Dio? dio}) async {
  final ownsDio = dio == null;
  final client =
      dio ??
      Dio(
        BaseOptions(
          connectTimeout: _endpointTimeout,
          receiveTimeout: _endpointTimeout,
          headers: const <String, String>{
            'Accept': 'application/vnd.github+json',
            'User-Agent': 'hatu-campus-hub',
          },
        ),
      );
  try {
    final resolved = await _fetchFirstReachableContributors(client);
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
  } finally {
    if (ownsDio) {
      client.close();
    }
  }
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
