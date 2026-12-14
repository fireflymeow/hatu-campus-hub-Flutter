import 'dart:async';
import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';

const githubRepoOwner = 'fireflymeow';
const githubRepoName = 'hatu-campus-hub-Flutter';

/// GitHub 官方 API 与国内可达的公共只读反代。反代仅拼接
/// `api.github.com` 路径，不改写响应；实际请求会对这些端点并发竞速。
const githubApiBaseUrls = <String>[
  'https://api.github.com',
  'https://gh-proxy.com/https://api.github.com',
  'https://hk.gh-proxy.com/https://api.github.com',
  'https://cdn.gh-proxy.com/https://api.github.com',
  'https://ghfast.top/https://api.github.com',
];

/// 仓库静态 JSON 的 CDN / 反代入口，用于绕开 GitHub API 的匿名限流。
const githubRepoJsonBaseUrls = <String>[
  'https://cdn.jsdelivr.net/gh/$githubRepoOwner/$githubRepoName@main',
  'https://fastly.jsdelivr.net/gh/$githubRepoOwner/$githubRepoName@main',
  'https://gcore.jsdelivr.net/gh/$githubRepoOwner/$githubRepoName@main',
  'https://ghfast.top/https://raw.githubusercontent.com/$githubRepoOwner/$githubRepoName/main',
  'https://gh-proxy.com/https://raw.githubusercontent.com/$githubRepoOwner/$githubRepoName/main',
  'https://raw.githubusercontent.com/$githubRepoOwner/$githubRepoName/main',
];

/// 单个端点的网络超时；多源并发竞速，故取值偏紧。
const githubApiEndpointTimeout = Duration(seconds: 5);

typedef GithubApiResponse = ({String base, Object? payload});

typedef _GithubEndpoint = ({String base, String url});

String? _preferredGithubApiBase;
String? _preferredGithubRepoJsonBase;

@visibleForTesting
void resetGithubEndpointPreferencesForTest() {
  _preferredGithubApiBase = null;
  _preferredGithubRepoJsonBase = null;
}

List<String> githubApiUrlsForPath(String path) => [
  for (final base in githubApiBaseUrls) '$base$path',
];

Dio createGithubApiDio() => Dio(
  BaseOptions(
    connectTimeout: githubApiEndpointTimeout,
    receiveTimeout: githubApiEndpointTimeout,
    followRedirects: false,
    maxRedirects: 0,
    headers: const <String, String>{
      'Accept': 'application/vnd.github+json',
      'User-Agent': 'hatu-campus-hub',
    },
  ),
);

Future<T> withGithubApiClient<T>(
  Future<T> Function(Dio client) action, {
  Dio? dio,
}) async {
  final ownsDio = dio == null;
  final client = dio ?? createGithubApiDio();
  try {
    return await action(client);
  } finally {
    if (ownsDio) {
      client.close();
    }
  }
}

bool _hasHtmlContentType(Response<Object?> response) {
  final values =
      response.headers[Headers.contentTypeHeader] ?? const <String>[];
  return values.any((value) => value.toLowerCase().contains('text/html'));
}

bool _looksLikeHtml(String body) {
  final head = body.trimLeft().toLowerCase();
  final sample = head.length > 512 ? head.substring(0, 512) : head;
  return sample.startsWith('<!doctype') ||
      sample.startsWith('<html') ||
      sample.contains('<html');
}

bool _isGithubRateLimitPayload(Map<dynamic, dynamic> payload) {
  final message = payload['message']?.toString().toLowerCase() ?? '';
  return message.contains('rate limit');
}

Object? _decodeJsonPayload(
  Response<Object?> response, {
  required bool requireNonEmpty,
  required bool rejectGithubRateLimit,
}) {
  final statusCode = response.statusCode ?? 0;
  if (statusCode != 200) {
    throw StateError('GitHub endpoint status $statusCode');
  }
  if (_hasHtmlContentType(response)) {
    throw const FormatException('GitHub endpoint returned HTML');
  }
  var payload = response.data;
  if (payload is String) {
    final body = payload.trim();
    if (body.isEmpty || _looksLikeHtml(body)) {
      throw const FormatException('GitHub endpoint returned empty/HTML body');
    }
    try {
      payload = jsonDecode(body);
    } on Object {
      throw const FormatException('GitHub endpoint returned invalid JSON');
    }
  }
  if (payload is Map) {
    if (requireNonEmpty && payload.isEmpty) {
      throw const FormatException('GitHub endpoint returned empty object');
    }
    if (rejectGithubRateLimit && _isGithubRateLimitPayload(payload)) {
      throw StateError('GitHub API rate limit reached');
    }
    return payload;
  }
  if (payload is List) {
    if (requireNonEmpty && payload.isEmpty) {
      throw const FormatException('GitHub endpoint returned empty array');
    }
    return payload;
  }
  throw const FormatException('GitHub endpoint returned non-object JSON');
}

Future<GithubApiResponse> _requestEndpoint(
  Dio client,
  _GithubEndpoint endpoint, {
  required bool requireNonEmpty,
  required bool rejectGithubRateLimit,
  CancelToken? cancelToken,
}) async {
  final response = await client.get<Object?>(
    endpoint.url,
    cancelToken: cancelToken,
    options: Options(followRedirects: false, maxRedirects: 0),
  );
  return (
    base: endpoint.base,
    payload: _decodeJsonPayload(
      response,
      requireNonEmpty: requireNonEmpty,
      rejectGithubRateLimit: rejectGithubRateLimit,
    ),
  );
}

Future<GithubApiResponse> _raceEndpoints(
  Dio client,
  List<_GithubEndpoint> endpoints, {
  required bool requireNonEmpty,
  required bool rejectGithubRateLimit,
  required String unreachableLabel,
}) {
  if (endpoints.isEmpty) {
    throw ArgumentError.value(endpoints, 'endpoints', 'must not be empty');
  }
  final tokens = [for (final _ in endpoints) CancelToken()];
  final tasks = <Future<void>>[];
  final winner = Completer<GithubApiResponse>();
  var active = endpoints.length;
  Object? lastError;

  Future<void> run(int index) async {
    try {
      final result = await _requestEndpoint(
        client,
        endpoints[index],
        requireNonEmpty: requireNonEmpty,
        rejectGithubRateLimit: rejectGithubRateLimit,
        cancelToken: tokens[index],
      );
      if (!winner.isCompleted) {
        winner.complete(result);
        for (var i = 0; i < tokens.length; i++) {
          if (i != index) {
            tokens[i].cancel('another endpoint won');
          }
        }
      }
    } on Object catch (error) {
      if (error is! DioException || !CancelToken.isCancel(error)) {
        lastError = error;
      }
    } finally {
      active -= 1;
      if (active == 0 && !winner.isCompleted) {
        winner.completeError(
          StateError(
            '$unreachableLabel unreachable on all endpoints: $lastError',
          ),
        );
      }
    }
  }

  for (var i = 0; i < endpoints.length; i++) {
    tasks.add(run(i));
  }
  return winner.future.then((result) async {
    await Future.wait(tasks);
    return result;
  });
}

List<String> _orderedBases(List<String> bases, String? preferred) {
  if (preferred == null || !bases.contains(preferred)) return bases;
  return [
    preferred,
    for (final base in bases)
      if (base != preferred) base,
  ];
}

Future<GithubApiResponse> _fetchWithEndpointMemory(
  Dio client, {
  required List<String> bases,
  required String? preferredBase,
  required void Function(String? base) rememberBase,
  required String Function(String base) urlForBase,
  required bool requireNonEmpty,
  required bool rejectGithubRateLimit,
  required String unreachableLabel,
}) async {
  final preferred = preferredBase;
  final ordered = _orderedBases(bases, preferred);
  var retriedPreferred = false;
  if (preferred != null && bases.contains(preferred)) {
    retriedPreferred = true;
    try {
      return await _requestEndpoint(
        client,
        (base: preferred, url: urlForBase(preferred)),
        requireNonEmpty: requireNonEmpty,
        rejectGithubRateLimit: rejectGithubRateLimit,
      );
    } on Object {
      rememberBase(null);
    }
  }

  final raceBases = retriedPreferred
      ? ordered.where((base) => base != preferred).toList(growable: false)
      : ordered;
  final result = await _raceEndpoints(
    client,
    [for (final base in raceBases) (base: base, url: urlForBase(base))],
    requireNonEmpty: requireNonEmpty,
    rejectGithubRateLimit: rejectGithubRateLimit,
    unreachableLabel: unreachableLabel,
  );
  rememberBase(result.base);
  return result;
}

/// 请求 GitHub API。首次调用对所有候选端点并发竞速，首个通过状态码、
/// JSON 与限流校验的端点胜出；后续请求先复用内存中的优选端点，
/// 优选端点失效时再重新竞速并自动更新记忆。
Future<GithubApiResponse> fetchGithubApiJson(Dio client, String path) {
  return _fetchWithEndpointMemory(
    client,
    bases: githubApiBaseUrls,
    preferredBase: _preferredGithubApiBase,
    rememberBase: (base) => _preferredGithubApiBase = base,
    urlForBase: (base) => '$base$path',
    requireNonEmpty: true,
    rejectGithubRateLimit: true,
    unreachableLabel: 'GitHub API',
  );
}

String _normalizeRepoRelativePath(String repoRelativePath) {
  final trimmed = repoRelativePath.trim().replaceFirst(RegExp('^/+'), '');
  if (trimmed.isEmpty ||
      trimmed.contains('\\') ||
      trimmed.contains(':') ||
      trimmed
          .split('/')
          .any(
            (segment) => segment.isEmpty || segment == '.' || segment == '..',
          )) {
    throw ArgumentError.value(
      repoRelativePath,
      'repoRelativePath',
      'must be a safe repository-relative path',
    );
  }
  return trimmed.split('/').map(Uri.encodeComponent).join('/');
}

/// 多源竞速读取仓库 `main` 分支上的静态 JSON 文件。返回值中的 `base`
/// 是胜出的 CDN / 反代前缀，`payload` 为已解码 JSON 对象或数组。
Future<GithubApiResponse> fetchRepoJson(
  String repoRelativePath, {
  Dio? dio,
}) async {
  final normalizedPath = _normalizeRepoRelativePath(repoRelativePath);
  return withGithubApiClient(
    (client) => _fetchWithEndpointMemory(
      client,
      bases: githubRepoJsonBaseUrls,
      preferredBase: _preferredGithubRepoJsonBase,
      rememberBase: (base) => _preferredGithubRepoJsonBase = base,
      urlForBase: (base) => '$base/$normalizedPath',
      requireNonEmpty: false,
      rejectGithubRateLimit: false,
      unreachableLabel: 'GitHub repository JSON',
    ),
    dio: dio,
  );
}
