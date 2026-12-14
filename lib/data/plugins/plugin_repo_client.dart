import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';
import 'dart:ui' show Locale;

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:pointycastle/digests/sha256.dart';

import '../../l10n/l10n.dart';
import '../core/semantic_version.dart';

import 'plugin_package.dart';

/// 计算字节序列的 lowercase SHA-256 十六进制摘要。
String sha256Hex(List<int> bytes) {
  final digest = SHA256Digest().process(Uint8List.fromList(bytes));
  final buffer = StringBuffer();
  for (final byte in digest) {
    buffer.write(byte.toRadixString(16).padLeft(2, '0'));
  }
  return buffer.toString();
}

/// 计算 UTF-8 字符串的 lowercase SHA-256 十六进制摘要。
String sha256StringHex(String text) => sha256Hex(utf8.encode(text));

/// 仓库索引格式版本号（与套组包 Schema 各自独立版本化）。
const int hatuPluginRepoIndexVersion = 1;

final _sha256HexPattern = RegExp(r'^[0-9a-fA-F]{64}$');

AppLocalizations get _l10n => lookupAppLocalizations(const Locale('zh'));

/// 插件仓库索引条目。
class PluginRepoIndexEntry {
  const PluginRepoIndexEntry({
    required this.id,
    required this.name,
    required this.author,
    required this.version,
    required this.description,
    required this.downloadUrl,
    required this.sha256,
    this.category,
    this.summary,
    this.contributesSummary = const [],
    this.sizeBytes,
    this.schemaVersion = hatuPluginSchemaVersion,
  });

  final String id;
  final String name;
  final String author;
  final String version;
  final String description;
  final String downloadUrl;
  final String sha256;
  final String? category;
  final String? summary;
  final List<String> contributesSummary;
  final int? sizeBytes;
  final int schemaVersion;

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'author': author,
    'version': version,
    'description': description,
    'downloadUrl': downloadUrl,
    'sha256': sha256,
    if (category != null && category!.isNotEmpty) 'category': category,
    if (summary != null && summary!.isNotEmpty) 'summary': summary,
    if (contributesSummary.isNotEmpty) 'contributesSummary': contributesSummary,
    if (sizeBytes != null) 'sizeBytes': sizeBytes,
    'schemaVersion': schemaVersion,
  };

  static ({PluginRepoIndexEntry? entry, String? error}) tryParse(
    Object? raw, {
    required String indexUrl,
  }) {
    if (raw is! Map) {
      return (entry: null, error: _l10n.pluginRepoEntryMustBeObject);
    }
    final id = (raw['id'] as String?)?.trim() ?? '';
    final name = (raw['name'] as String?)?.trim() ?? '';
    final author =
        (raw['author'] as String?)?.trim() ??
        _l10n.pluginRepoCommunityAuthorFallback;
    final version = (raw['version'] as String?)?.trim() ?? '';
    final description = (raw['description'] as String?)?.trim() ?? '';
    final rawDownload = (raw['downloadUrl'] as String?)?.trim() ?? '';
    if (id.isEmpty || name.isEmpty || version.isEmpty || rawDownload.isEmpty) {
      return (entry: null, error: _l10n.pluginRepoEntryMissingRequiredFields);
    }

    // 支持相对路径基于 indexUrl 解析，并强制解析结果仍为合法 https://。
    final String resolvedUrl;
    if (isValidHttpsUrl(rawDownload)) {
      resolvedUrl = rawDownload;
    } else {
      final parsedCandidate = Uri.tryParse(rawDownload);
      if (parsedCandidate != null && parsedCandidate.hasScheme) {
        return (
          entry: null,
          error: _l10n.pluginRepoDownloadUrlInvalidHttps(id, rawDownload),
        );
      }
      final base = Uri.parse(indexUrl);
      resolvedUrl = base.resolve(rawDownload).toString();
      if (!isValidHttpsUrl(resolvedUrl)) {
        return (
          entry: null,
          error: _l10n.pluginRepoResolvedDownloadUrlInvalidHttps(
            id,
            resolvedUrl,
          ),
        );
      }
    }

    final shaRaw = raw['sha256'];
    final sha256 = shaRaw is String ? shaRaw.trim().toLowerCase() : '';
    if (!_sha256HexPattern.hasMatch(sha256)) {
      return (entry: null, error: _l10n.pluginRepoEntrySha256Invalid(id));
    }

    final schemaVersion = raw['schemaVersion'] is int
        ? raw['schemaVersion'] as int
        : hatuPluginSchemaVersion;
    final category = (raw['category'] as String?)?.trim();
    final summary = (raw['summary'] as String?)?.trim();
    final contributesSummary = List<String>.unmodifiable([
      if (raw['contributesSummary'] is List)
        for (final item in raw['contributesSummary'] as List)
          if (item is String && item.trim().isNotEmpty) item.trim(),
    ]);
    final sizeBytesRaw = raw['sizeBytes'];
    final sizeBytes = sizeBytesRaw is int && sizeBytesRaw > 0
        ? sizeBytesRaw
        : null;

    return (
      entry: PluginRepoIndexEntry(
        id: id,
        name: name,
        author: author,
        version: version,
        description: description,
        downloadUrl: resolvedUrl,
        sha256: sha256,
        category: category == null || category.isEmpty ? null : category,
        summary: summary == null || summary.isEmpty ? null : summary,
        contributesSummary: contributesSummary,
        sizeBytes: sizeBytes,
        schemaVersion: schemaVersion,
      ),
      error: null,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is PluginRepoIndexEntry &&
          other.id == id &&
          other.name == name &&
          other.author == author &&
          other.version == version &&
          other.description == description &&
          other.downloadUrl == downloadUrl &&
          other.sha256 == sha256 &&
          other.category == category &&
          other.summary == summary &&
          listEquals(other.contributesSummary, contributesSummary) &&
          other.sizeBytes == sizeBytes &&
          other.schemaVersion == schemaVersion;

  @override
  int get hashCode => Object.hash(
    id,
    name,
    author,
    version,
    description,
    downloadUrl,
    sha256,
    category,
    summary,
    Object.hashAll(contributesSummary),
    sizeBytes,
    schemaVersion,
  );
}

/// 在线插件仓库索引。
class PluginRepoIndex {
  const PluginRepoIndex({
    required this.name,
    required this.url,
    this.updatedAt,
    required this.plugins,
  });

  final String name;
  final String url;
  final String? updatedAt;
  final List<PluginRepoIndexEntry> plugins;

  static ({PluginRepoIndex? index, String? error}) tryParse(
    Object? raw, {
    required String indexUrl,
  }) {
    if (raw is! Map) {
      return (index: null, error: _l10n.pluginRepoIndexMustBeObject);
    }
    final schemaVersion = raw['schemaVersion'];
    if (schemaVersion is! int || schemaVersion != hatuPluginRepoIndexVersion) {
      return (
        index: null,
        error: _l10n.pluginRepoIndexSchemaVersionUnsupported(
          '$schemaVersion',
          '$hatuPluginRepoIndexVersion',
        ),
      );
    }
    final name = (raw['name'] as String?)?.trim();
    final updatedAt = (raw['updatedAt'] as String?)?.trim();
    final rawPlugins = raw['plugins'];
    if (rawPlugins is! List) {
      return (index: null, error: _l10n.pluginRepoIndexMissingPlugins);
    }
    final entries = <PluginRepoIndexEntry>[];
    for (final item in rawPlugins) {
      final parsed = PluginRepoIndexEntry.tryParse(item, indexUrl: indexUrl);
      if (parsed.error != null || parsed.entry == null) {
        return (index: null, error: parsed.error);
      }
      entries.add(parsed.entry!);
    }
    return (
      index: PluginRepoIndex(
        name: name != null && name.isNotEmpty
            ? name
            : _l10n.pluginRepoDefaultName,
        url: indexUrl,
        updatedAt: updatedAt != null && updatedAt.isNotEmpty ? updatedAt : null,
        plugins: List.unmodifiable(entries),
      ),
      error: null,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is PluginRepoIndex &&
          other.name == name &&
          other.url == url &&
          other.updatedAt == updatedAt &&
          listEquals(other.plugins, plugins);

  @override
  int get hashCode =>
      Object.hash(name, url, updatedAt, Object.hashAll(plugins));
}

/// 安全的 HTTPS 插件包与订阅仓库客户端。
class PluginRepoClient {
  PluginRepoClient({Dio? dio})
    : _dio =
          dio ??
          Dio(
            BaseOptions(
              connectTimeout: const Duration(seconds: 12),
              receiveTimeout: const Duration(seconds: 15),
              followRedirects: false,
              maxRedirects: 0,
            ),
          );

  static const int maxPackageBytes = 2 * 1024 * 1024;

  final Dio _dio;

  /// 下载并校验单个 `.hatuplugin` / `.json` 套组包。
  Future<HatuPluginSuite> fetchPackageFromUrl(
    String url, {
    String? expectedSha256,
  }) async {
    final trimmedUrl = url.trim();
    if (!isValidHttpsUrl(trimmedUrl)) {
      throw FormatException(_l10n.pluginRepoPackageUrlInvalidHttps);
    }
    final cleanSha = expectedSha256?.trim().toLowerCase();
    if (cleanSha != null &&
        cleanSha.isNotEmpty &&
        !_sha256HexPattern.hasMatch(cleanSha)) {
      throw FormatException(_l10n.pluginRepoExpectedSha256Invalid);
    }

    final bytes = await _downloadBytes(trimmedUrl);
    final actualSha = sha256Hex(bytes);
    if (cleanSha != null && cleanSha.isNotEmpty && actualSha != cleanSha) {
      throw FormatException(_l10n.pluginRepoPackageSha256Mismatch(actualSha));
    }

    final text = utf8.decode(bytes);
    final parsed = HatuPluginSuite.parseJson(text);
    if (parsed.error != null || parsed.suite == null) {
      throw FormatException(parsed.error ?? _l10n.pluginRepoPackageInvalid);
    }
    final suite = parsed.suite!;
    if (suite.sha256 != null && suite.sha256 != actualSha) {
      throw FormatException(_l10n.pluginRepoEmbeddedSha256Mismatch(actualSha));
    }
    return suite.copyWith(
      sourceUrl: suite.sourceUrl ?? trimmedUrl,
      sha256: suite.sha256 ?? actualSha,
    );
  }

  /// 拉取并解析仓库索引 JSON。
  Future<PluginRepoIndex> fetchRepositoryIndex(String indexUrl) async {
    final trimmedUrl = indexUrl.trim();
    if (!isValidHttpsUrl(trimmedUrl)) {
      throw FormatException(_l10n.pluginRepoIndexUrlInvalidHttps);
    }
    final bytes = await _downloadBytes(trimmedUrl);
    final text = utf8.decode(bytes);
    if (exceedsJsonNestingDepth(text)) {
      throw FormatException(_l10n.pluginRepoIndexJsonInvalid);
    }
    Object? decoded;
    try {
      decoded = jsonDecode(text);
    } on FormatException {
      throw FormatException(_l10n.pluginRepoIndexJsonInvalid);
    }
    final parsed = PluginRepoIndex.tryParse(decoded, indexUrl: trimmedUrl);
    if (parsed.error != null || parsed.index == null) {
      throw FormatException(parsed.error ?? _l10n.pluginRepoIndexInvalid);
    }
    return parsed.index!;
  }

  Future<List<int>> _downloadBytes(String url) async {
    final cancelToken = CancelToken();
    final Response<ResponseBody> response;
    try {
      response = await _dio.get<ResponseBody>(
        url,
        cancelToken: cancelToken,
        options: Options(
          responseType: ResponseType.stream,
          followRedirects: false,
          maxRedirects: 0,
          validateStatus: (_) => true,
        ),
      );
    } on DioException catch (e) {
      throw FormatException(
        _l10n.pluginRepoNetworkFailed(e.message ?? e.type.name),
      );
    }
    final body = response.data;
    void abortStream(String reason) {
      if (!cancelToken.isCancelled) {
        cancelToken.cancel(reason);
      }
      if (body != null) {
        unawaited(
          body.stream
              .listen((_) {}, onError: (Object _) {})
              .cancel()
              .catchError((Object _) {}),
        );
      }
    }

    final code = response.statusCode ?? 0;
    if (code >= 300 && code < 400) {
      abortStream('redirect rejected');
      throw FormatException(_l10n.pluginRepoRedirectRejected(code));
    }
    if (code < 200 || code >= 300) {
      abortStream('http error $code');
      throw FormatException(_l10n.pluginRepoHttpError(code));
    }
    final contentLengthRaw = response.headers
        .value(Headers.contentLengthHeader)
        ?.trim();
    final declaredLength = contentLengthRaw == null
        ? null
        : int.tryParse(contentLengthRaw);
    if (declaredLength != null && declaredLength > maxPackageBytes) {
      abortStream('content-length exceeded');
      throw FormatException(_l10n.pluginRepoDownloadTooLarge);
    }
    if (body == null) {
      throw FormatException(_l10n.pluginRepoEmptyResponse);
    }

    final builder = BytesBuilder(copy: false);
    var totalBytes = 0;
    final completer = Completer<List<int>>();
    late final StreamSubscription<Uint8List> subscription;
    subscription = body.stream.listen(
      (chunk) {
        totalBytes += chunk.length;
        if (totalBytes > maxPackageBytes) {
          if (!completer.isCompleted) {
            completer.completeError(
              FormatException(_l10n.pluginRepoDownloadTooLarge),
            );
          }
          if (!cancelToken.isCancelled) {
            cancelToken.cancel('maxPackageBytes exceeded');
          }
          unawaited(subscription.cancel().catchError((Object _) {}));
          return;
        }
        builder.add(chunk);
      },
      onDone: () {
        if (!completer.isCompleted) {
          completer.complete(builder.takeBytes());
        }
      },
      onError: (Object error, StackTrace stackTrace) {
        if (!completer.isCompleted) {
          if (error is DioException) {
            completer.completeError(
              FormatException(
                _l10n.pluginRepoNetworkFailed(error.message ?? error.type.name),
              ),
              stackTrace,
            );
          } else {
            completer.completeError(error, stackTrace);
          }
        }
      },
      cancelOnError: true,
    );

    final bytes = await completer.future;
    if (bytes.isEmpty) {
      throw FormatException(_l10n.pluginRepoEmptyResponse);
    }
    return bytes;
  }

  /// 语义化版本比较：`a > b` 返回正数，相等返回 `0`，`a < b` 返回负数。
  static int compareSemver(String a, String b) =>
      SemanticVersion.compareText(a, b);

  /// 当远端版本严格高于已安装版本时返回 true。
  static bool hasNewerVersion(String installed, String remote) =>
      compareSemver(remote, installed) > 0;
}
