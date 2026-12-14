import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hatucampushub/data/about/github_api.dart';
import 'package:hatucampushub/data/core/native_bridge.dart';
import 'package:hatucampushub/data/core/semantic_version.dart';

const githubReleasesPath =
    '/repos/$githubRepoOwner/$githubRepoName/releases?per_page=10';

const appUpdateAbiLabels = <String>['arm64-v8a', 'armeabi-v7a', 'x86_64'];

/// 官方 GitHub Release APK 直链可用的国内加速镜像前缀。首选第一个，
/// 原始直链始终保留在 `AppUpdateDownload.url`。
const appUpdateAcceleratedMirrors = <String>[
  'https://ghfast.top/',
  'https://gh-proxy.com/',
];

List<String> appUpdateAcceleratedUrlsFor(String officialUrl) {
  if (!isTrustedRepoReleaseUrl(officialUrl)) return const <String>[];
  return List<String>.unmodifiable([
    for (final mirror in appUpdateAcceleratedMirrors) '$mirror$officialUrl',
  ]);
}

final _urlControlChars = RegExp(r'[\x00-\x1f\x7f]');
final _urlDisallowedChars = RegExp(r'[\x00-\x20\x7f]');
final _validApkAssetName = RegExp(r'^[A-Za-z0-9._-]+\.apk$');

bool isValidReleaseApkAssetName(String name) =>
    !_urlControlChars.hasMatch(name) &&
    _validApkAssetName.hasMatch(name) &&
    !name.contains('..');

bool isTrustedGithubUrl(String raw) {
  if (_urlControlChars.hasMatch(raw)) return false;
  final text = raw.trim();
  if (text.isEmpty || _urlDisallowedChars.hasMatch(text)) return false;
  final afterScheme = text.indexOf('://');
  if (afterScheme < 0) return false;
  final authorityEnd = text.indexOf(RegExp(r'[/?#]'), afterScheme + 3);
  final authority = authorityEnd < 0
      ? text.substring(afterScheme + 3)
      : text.substring(afterScheme + 3, authorityEnd);
  if (authority.contains('@')) return false;
  final uri = Uri.tryParse(text);
  if (uri == null ||
      uri.scheme != 'https' ||
      !uri.hasAuthority ||
      uri.host.isEmpty ||
      uri.userInfo.isNotEmpty ||
      uri.port > 65535) {
    return false;
  }
  return uri.host.toLowerCase() == 'github.com';
}

bool isTrustedRepoReleaseUrl(String raw, {String? tagName}) {
  if (!isTrustedGithubUrl(raw)) return false;
  final uri = Uri.parse(raw.trim());
  final segments = uri.pathSegments;
  if (segments.length < 5) return false;
  if (segments[0].toLowerCase() != githubRepoOwner.toLowerCase() ||
      segments[1].toLowerCase() != githubRepoName.toLowerCase() ||
      segments[2] != 'releases') {
    return false;
  }
  final kind = segments[3];
  if (kind == 'tag') {
    if (segments.length != 5) return false;
    final tag = segments[4];
    if (tag.isEmpty || tag == '.' || tag == '..') return false;
    return tagName == null || tag == tagName;
  }
  if (kind == 'download') {
    if (segments.length != 6) return false;
    final tag = segments[4];
    final fileName = segments[5];
    if (tag.isEmpty ||
        fileName.isEmpty ||
        tag == '.' ||
        tag == '..' ||
        fileName == '.' ||
        fileName == '..') {
      return false;
    }
    return tagName == null || tag == tagName;
  }
  return false;
}

@immutable
class GithubReleaseAsset {
  const GithubReleaseAsset({required this.name, required this.downloadUrl});

  final String name;
  final String downloadUrl;

  static GithubReleaseAsset? tryParse(Object? raw, {String? tagName}) {
    if (raw is! Map) return null;
    final rawName = raw['name']?.toString() ?? '';
    if (_urlControlChars.hasMatch(rawName)) return null;
    final name = rawName.trim();
    final rawDownloadUrl = raw['browser_download_url']?.toString() ?? '';
    if (!isValidReleaseApkAssetName(name) ||
        !isTrustedRepoReleaseUrl(rawDownloadUrl, tagName: tagName)) {
      return null;
    }
    final downloadUrl = rawDownloadUrl.trim();
    final segments = Uri.parse(downloadUrl).pathSegments;
    if (segments.length != 6 || segments[3] != 'download') return null;
    if (!isValidReleaseApkAssetName(segments[5])) return null;
    return GithubReleaseAsset(name: name, downloadUrl: downloadUrl);
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is GithubReleaseAsset &&
          name == other.name &&
          downloadUrl == other.downloadUrl;

  @override
  int get hashCode => Object.hash(name, downloadUrl);
}

@immutable
class GithubRelease {
  const GithubRelease({
    required this.tagName,
    required this.version,
    required this.htmlUrl,
    required this.isDraft,
    required this.assets,
  });

  final String tagName;
  final SemanticVersion version;
  final String htmlUrl;
  final bool isDraft;
  final List<GithubReleaseAsset> assets;

  static GithubRelease? tryParse(Object? raw) {
    if (raw is! Map) return null;
    final tagName = raw['tag_name']?.toString().trim() ?? '';
    final version = tagName.isEmpty ? null : SemanticVersion.tryParse(tagName);
    if (version == null) return null;
    final rawHtmlUrl = raw['html_url']?.toString() ?? '';
    return GithubRelease(
      tagName: tagName,
      version: version,
      htmlUrl: isTrustedRepoReleaseUrl(rawHtmlUrl, tagName: tagName)
          ? rawHtmlUrl.trim()
          : '',
      isDraft: raw['draft'] == true,
      assets: List<GithubReleaseAsset>.unmodifiable([
        for (final item in raw['assets'] as List? ?? const <Object?>[])
          ?GithubReleaseAsset.tryParse(item, tagName: tagName),
      ]),
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is GithubRelease &&
          tagName == other.tagName &&
          version == other.version &&
          htmlUrl == other.htmlUrl &&
          isDraft == other.isDraft &&
          listEquals(assets, other.assets);

  @override
  int get hashCode =>
      Object.hash(tagName, version, htmlUrl, isDraft, Object.hashAll(assets));
}

GithubRelease? selectLatestGithubRelease(Object? raw) {
  if (raw is! List) return null;
  GithubRelease? latest;
  for (final item in raw) {
    final release = GithubRelease.tryParse(item);
    if (release == null || release.isDraft) continue;
    if (latest == null || release.version.compareTo(latest.version) > 0) {
      latest = release;
    }
  }
  return latest;
}

enum AppUpdateDownloadKind { apk, releasePage }

@immutable
class AppUpdateDownload {
  const AppUpdateDownload._({
    required this.url,
    required this.kind,
    required this.acceleratedUrls,
    this.abi,
  });

  factory AppUpdateDownload.apk({required String url, required String abi}) =>
      AppUpdateDownload._(
        url: url,
        abi: abi,
        kind: AppUpdateDownloadKind.apk,
        acceleratedUrls: appUpdateAcceleratedUrlsFor(url),
      );

  factory AppUpdateDownload.releasePage(String url) => AppUpdateDownload._(
    url: url,
    kind: AppUpdateDownloadKind.releasePage,
    acceleratedUrls: const <String>[],
  );

  final String url;
  final AppUpdateDownloadKind kind;
  final String? abi;
  final List<String> acceleratedUrls;

  String? get preferredAcceleratedUrl =>
      acceleratedUrls.isEmpty ? null : acceleratedUrls.first;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is AppUpdateDownload &&
          url == other.url &&
          kind == other.kind &&
          abi == other.abi &&
          listEquals(acceleratedUrls, other.acceleratedUrls);

  @override
  int get hashCode =>
      Object.hash(url, kind, abi, Object.hashAll(acceleratedUrls));
}

AppUpdateDownload? resolveAppUpdateDownload(
  GithubRelease release,
  List<String> supportedAbis,
) {
  final seenAbis = <String>{};
  for (final rawAbi in supportedAbis) {
    final abi = rawAbi.trim().toLowerCase();
    if (!appUpdateAbiLabels.contains(abi) || !seenAbis.add(abi)) continue;
    for (final asset in release.assets) {
      final assetName = asset.name.toLowerCase();
      if (assetName.contains(abi) && assetName.endsWith('.apk')) {
        return AppUpdateDownload.apk(url: asset.downloadUrl, abi: abi);
      }
    }
  }
  if (release.htmlUrl.isNotEmpty) {
    return AppUpdateDownload.releasePage(release.htmlUrl);
  }
  return null;
}

@immutable
class AppUpdateCheckResult {
  const AppUpdateCheckResult({
    required this.currentVersion,
    required this.release,
    required this.download,
    required this.updateAvailable,
  });

  final SemanticVersion currentVersion;
  final GithubRelease release;
  final AppUpdateDownload download;
  final bool updateAvailable;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is AppUpdateCheckResult &&
          currentVersion == other.currentVersion &&
          release == other.release &&
          download == other.download &&
          updateAvailable == other.updateAvailable;

  @override
  int get hashCode =>
      Object.hash(currentVersion, release, download, updateAvailable);
}

Future<AppUpdateCheckResult> checkAppUpdate({
  required String currentVersion,
  Dio? dio,
  Future<List<String>> Function()? supportedAbisReader,
}) async {
  final parsedCurrent = SemanticVersion.tryParse(currentVersion);
  if (parsedCurrent == null) {
    throw FormatException('Invalid current app version', currentVersion);
  }
  final supportedAbis =
      await (supportedAbisReader ?? NativeBridge.listSupportedAbis)();
  final response = await withGithubApiClient(
    (client) => fetchGithubApiJson(client, githubReleasesPath),
    dio: dio,
  );
  final release = selectLatestGithubRelease(response.payload);
  if (release == null) {
    throw StateError('No valid GitHub release');
  }
  final download = resolveAppUpdateDownload(release, supportedAbis);
  if (download == null) {
    throw StateError('No trusted GitHub release download');
  }
  return AppUpdateCheckResult(
    currentVersion: parsedCurrent,
    release: release,
    download: download,
    updateAvailable: release.version.compareTo(parsedCurrent) > 0,
  );
}

typedef AppUpdateChecker = Future<AppUpdateCheckResult> Function(
  String currentVersion,
);

final appUpdateCheckerProvider = Provider<AppUpdateChecker>((ref) {
  return (currentVersion) => checkAppUpdate(currentVersion: currentVersion);
});
