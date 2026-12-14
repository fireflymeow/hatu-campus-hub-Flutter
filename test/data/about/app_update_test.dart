import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hatucampushub/data/about/app_update.dart';
import 'package:hatucampushub/data/about/github_api.dart';

import 'github_test_utils.dart';

Map<String, Object?> _release({
  required String tag,
  bool draft = false,
  String? htmlUrl,
  List<Map<String, Object?>> assets = const [],
}) {
  return {
    'tag_name': tag,
    'draft': draft,
    'html_url':
        htmlUrl ??
        'https://github.com/fireflymeow/hatu-campus-hub-Flutter/releases/tag/$tag',
    'assets': assets,
  };
}

Map<String, Object?> _asset(
  String name, [
  String? downloadUrl,
  String tag = 'v0.1.0',
]) {
  return {
    'name': name,
    'browser_download_url':
        downloadUrl ??
        'https://github.com/fireflymeow/hatu-campus-hub-Flutter/releases/download/$tag/$name',
  };
}

void main() {
  setUp(resetGithubEndpointPreferencesForTest);
  tearDown(resetGithubEndpointPreferencesForTest);

  test('信任链接严格锁定本仓库 GitHub Releases 路径', () {
    for (final url in [
      'https://github.com/fireflymeow/hatu-campus-hub-Flutter/releases/tag/v0.1.0',
      'https://github.com/fireflymeow/hatu-campus-hub-Flutter/releases/download/v0.1.0/app-arm64-v8a-release.apk',
    ]) {
      expect(
        isTrustedRepoReleaseUrl(url, tagName: 'v0.1.0'),
        isTrue,
        reason: url,
      );
    }
    for (final url in [
      'http://github.com/fireflymeow/hatu-campus-hub-Flutter/releases/tag/v0.1.0',
      'https://github.com/attacker/fake-repo/releases/download/v0.1.0/app-arm64-v8a-release.apk',
      'https://github.com/fireflymeow/hatu-campus-hub-Flutter/releases/download/v0.9.9/app-arm64-v8a-release.apk',
      'https://objects.githubusercontent.com/release-asset',
      'https://release-assets.githubusercontent.com/release-asset',
      'https://evilgithub.com/fireflymeow/hatu-campus-hub-Flutter',
      'https://github.com.evil.example/release.apk',
      'https://example.com/release.apk',
      'not-a-url',
    ]) {
      expect(
        isTrustedRepoReleaseUrl(url, tagName: 'v0.1.0'),
        isFalse,
        reason: url,
      );
    }
  });

  test('选择最高语义版本 Release，跳过草稿并按设备 ABI 顺序匹配 APK', () async {
    final payload = [
      _release(
        tag: 'v0.2.0',
        draft: true,
        assets: [_asset('app-arm64-v8a-release.apk', null, 'v0.2.0')],
      ),
      _release(tag: 'v0.1.0-preview'),
      _release(
        tag: 'v0.1.1-preview.2',
        assets: [
          _asset('app-x86_64-release.apk', null, 'v0.1.1-preview.2'),
          _asset('app-arm64-v8a-release.apk', null, 'v0.1.1-preview.2'),
          _asset('app-armeabi-v7a-release.apk', null, 'v0.1.1-preview.2'),
        ],
      ),
      _release(tag: 'not-a-version'),
    ];
    final adapter = GithubFakeAdapter((_) => githubJsonResponse(payload));

    final result = await checkAppUpdate(
      currentVersion: '0.1.0',
      dio: githubTestClient(adapter),
      supportedAbisReader: () async => ['arm64-v8a', 'x86_64'],
    );

    expect(adapter.requests, hasLength(githubApiBaseUrls.length));
    expect(adapter.requests.first.uri.host, 'api.github.com');
    expect(
      adapter.requests.map((request) => request.uri.path),
      everyElement(
        contains('/repos/fireflymeow/hatu-campus-hub-Flutter/releases'),
      ),
    );
    expect(
      adapter.requests.map((request) => request.uri.query),
      everyElement(contains('per_page=10')),
    );
    expect(result.release.tagName, 'v0.1.1-preview.2');
    expect(result.updateAvailable, isTrue);
    expect(result.download.kind, AppUpdateDownloadKind.apk);
    expect(result.download.abi, 'arm64-v8a');
    expect(result.download.url, contains('app-arm64-v8a-release.apk'));
  });

  test('未匹配到设备 ABI 时回退到 Release 页面', () async {
    final adapter = GithubFakeAdapter(
      (_) => githubJsonResponse([
        _release(
          tag: 'v0.2.0',
          assets: [_asset('app-armeabi-v7a-release.apk')],
        ),
      ]),
    );

    final result = await checkAppUpdate(
      currentVersion: '0.1.0',
      dio: githubTestClient(adapter),
      supportedAbisReader: () async => ['x86_64'],
    );

    expect(result.download.kind, AppUpdateDownloadKind.releasePage);
    expect(result.download.abi, isNull);
    expect(
      result.download.url,
      'https://github.com/fireflymeow/hatu-campus-hub-Flutter/releases/tag/v0.2.0',
    );
  });

  test('设备 ABI 列表为空或不含受支持项时同样回退 Release 页面', () async {
    final adapter = GithubFakeAdapter(
      (_) => githubJsonResponse([
        _release(tag: 'v0.2.0', assets: [_asset('app-arm64-v8a-release.apk')]),
      ]),
    );

    final result = await checkAppUpdate(
      currentVersion: '0.1.0',
      dio: githubTestClient(adapter),
      supportedAbisReader: () async => const [],
    );

    expect(result.download.kind, AppUpdateDownloadKind.releasePage);
  });

  test('最新版本不高于当前版本时判定已是最新版', () async {
    final adapter = GithubFakeAdapter(
      (_) => githubJsonResponse([_release(tag: 'v0.1.0')]),
    );

    final result = await checkAppUpdate(
      currentVersion: '0.1.0',
      dio: githubTestClient(adapter),
      supportedAbisReader: () async => ['arm64-v8a'],
    );

    expect(result.updateAvailable, isFalse);
    expect(result.currentVersion.toString(), '0.1.0');
  });

  test('正式版高于同号预发布版，preview 阶段仍可识别预发布更新', () async {
    final adapter = GithubFakeAdapter(
      (_) => githubJsonResponse([_release(tag: 'v0.1.0-preview.2')]),
    );

    final result = await checkAppUpdate(
      currentVersion: 'v0.1.0-preview',
      dio: githubTestClient(adapter),
      supportedAbisReader: () async => ['arm64-v8a'],
    );

    expect(result.updateAvailable, isTrue);
    expect(
      result.release.version.compareTo(result.currentVersion),
      greaterThan(0),
    );
  });

  test('非信任资产链接被过滤，非信任 Release 页导致检查失败', () async {
    final release = _release(
      tag: 'v0.2.0',
      htmlUrl: 'https://evil.example/release',
      assets: [
        _asset('app-arm64-v8a-release.apk', 'https://evil.example/app.apk'),
      ],
    );
    final parsed = selectLatestGithubRelease([release]);

    expect(parsed, isNotNull);
    expect(parsed!.assets, isEmpty);
    expect(parsed.htmlUrl, isEmpty);
    expect(resolveAppUpdateDownload(parsed, ['arm64-v8a']), isNull);
  });

  test('全部草稿或没有合法语义版本时抛出异常', () async {
    final adapter = GithubFakeAdapter(
      (_) => githubJsonResponse([
        _release(tag: 'v0.2.0', draft: true),
        _release(tag: 'nightly-build'),
      ]),
    );

    await expectLater(
      checkAppUpdate(
        currentVersion: '0.1.0',
        dio: githubTestClient(adapter),
        supportedAbisReader: () async => ['arm64-v8a'],
      ),
      throwsA(isA<StateError>()),
    );
  });

  test('APK 下载保留官方直链并生成国内加速镜像列表', () {
    const officialUrl =
        'https://github.com/fireflymeow/hatu-campus-hub-Flutter/releases/download/v0.2.0/app-arm64-v8a-release.apk';
    final download = AppUpdateDownload.apk(url: officialUrl, abi: 'arm64-v8a');

    expect(download.url, officialUrl);
    expect(download.acceleratedUrls, [
      'https://ghfast.top/$officialUrl',
      'https://gh-proxy.com/$officialUrl',
    ]);
    expect(download.preferredAcceleratedUrl, download.acceleratedUrls.first);
    expect(
      appUpdateAcceleratedUrlsFor('https://evil.example/app.apk'),
      isEmpty,
    );
    expect(
      AppUpdateDownload.releasePage(
        'https://github.com/fireflymeow/hatu-campus-hub-Flutter/releases/tag/v0.2.0',
      ).acceleratedUrls,
      isEmpty,
    );
  });

  test('官方 API 失败后与其他国内端点并发竞速', () async {
    final adapter = GithubFakeAdapter((options) {
      if (options.uri.host == 'api.github.com') {
        throw DioException(
          requestOptions: options,
          type: DioExceptionType.connectionError,
          error: 'blocked',
        );
      }
      return githubJsonResponse([_release(tag: 'v0.1.0')]);
    });

    final result = await checkAppUpdate(
      currentVersion: '0.1.0',
      dio: githubTestClient(adapter),
      supportedAbisReader: () async => ['arm64-v8a'],
    );

    expect(result.release.tagName, 'v0.1.0');
    expect(adapter.requests, hasLength(githubApiBaseUrls.length));
    expect(adapter.requests.first.uri.host, 'api.github.com');
    expect(adapter.requests[1].uri.host, isNot('api.github.com'));
  });

  test('校验 APK 资产命名与控制字符/userInfo 链接拦截', () {
    for (final badUrl in [
      'https://user:pass@github.com/fireflymeow/hatu-campus-hub-Flutter/releases/tag/v0.1.0',
      'https://@github.com/fireflymeow/hatu-campus-hub-Flutter/releases/tag/v0.1.0',
      'https://github.com/fireflymeow/hatu-campus-hub-Flutter/releases/tag/v0.1.0\r\n',
      'https://github.com/fireflymeow/hatu-campus-hub-Flutter/releases/download/v0.1.0/app\x00.apk',
    ]) {
      expect(
        isTrustedRepoReleaseUrl(badUrl, tagName: 'v0.1.0'),
        isFalse,
        reason: badUrl,
      );
    }

    for (final badName in [
      '../evil.apk',
      'dir/app-arm64-v8a.apk',
      'app..arm64-v8a.apk',
      'app-arm64-v8a.apk\r\n',
      'app-arm64-v8a.apk.exe',
      'readme.txt',
      'app arm64-v8a.apk',
    ]) {
      expect(
        GithubReleaseAsset.tryParse(
          _asset(
            badName,
            'https://github.com/fireflymeow/hatu-campus-hub-Flutter/releases/download/v0.1.0/app-arm64-v8a-release.apk',
          ),
          tagName: 'v0.1.0',
        ),
        isNull,
        reason: badName,
      );
    }

    expect(
      GithubReleaseAsset.tryParse(
        _asset('hatu_0.1.0-arm64-v8a.apk'),
        tagName: 'v0.1.0',
      ),
      isNotNull,
    );
  });
}
