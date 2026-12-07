import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hatucampushub/app/ui_localizations.dart';
import 'package:hatucampushub/data/about/app_update.dart';
import 'package:hatucampushub/data/about/github_contributors.dart';
import 'package:hatucampushub/data/about/github_sponsors.dart';
import 'package:hatucampushub/data/core/semantic_version.dart';
import 'package:hatucampushub/l10n/l10n.dart';
import 'package:hatucampushub/ui/page/web_view_open_in_browser.dart';
import 'package:hatucampushub/views/settings/about_licenses_view.dart';
import 'package:hatucampushub/views/settings/about_view.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:prism_ui/prism_ui.dart';

final _l10n = lookupAppLocalizations(const Locale('zh'));

const _emptySponsors = AppSponsorsSnapshot(
  updatedAt: '2026-12-07',
  sponsors: <AppSponsor>[],
);

const _sampleContributors = <GithubContributor>[
  GithubContributor(
    login: 'fireflymeow',
    displayName: 'Firefly',
    avatarUrl: '',
    profileUrl: 'https://github.com/fireflymeow',
    contributions: 120,
  ),
  GithubContributor(
    login: 'lakeside-dev',
    displayName: 'Lake',
    avatarUrl: '',
    profileUrl: 'https://github.com/lakeside-dev',
    contributions: 12,
  ),
  GithubContributor(
    login: 'campus-helper',
    avatarUrl: '',
    profileUrl: 'https://github.com/campus-helper',
    contributions: 3,
  ),
];

AppUpdateCheckResult _updateResult(
  String currentVersion, {
  String latestVersion = '0.1.0',
  bool updateAvailable = false,
  AppUpdateDownloadKind kind = AppUpdateDownloadKind.releasePage,
  String abi = 'arm64-v8a',
}) {
  const releaseUrl =
      'https://github.com/fireflymeow/hatu-campus-hub-Flutter/releases/tag/v0.1.0';
  const apkUrl =
      'https://github.com/fireflymeow/hatu-campus-hub-Flutter/releases/download/v0.1.0/app-arm64-v8a-release.apk';
  final download = kind == AppUpdateDownloadKind.apk
      ? AppUpdateDownload.apk(url: apkUrl, abi: abi)
      : AppUpdateDownload.releasePage(releaseUrl);
  return AppUpdateCheckResult(
    currentVersion: SemanticVersion.parse(currentVersion),
    release: GithubRelease(
      tagName: 'v$latestVersion',
      version: SemanticVersion.parse(latestVersion),
      htmlUrl: releaseUrl,
      isDraft: false,
      assets: const [],
    ),
    download: download,
    updateAvailable: updateAvailable,
  );
}

Future<void> _pumpAbout(
  WidgetTester tester, {
  WebViewExternalLauncher? urlLauncher,
  GithubContributorsFetcher? contributorsFetcher,
  GithubSponsorsFetcher? sponsorsFetcher,
  AppUpdateChecker? updateChecker,
}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(390, 844);
  addTearDown(() {
    tester.view.resetDevicePixelRatio();
    tester.view.resetPhysicalSize();
  });
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        githubContributorsFetcherProvider.overrideWithValue(
          contributorsFetcher ?? () async => _sampleContributors,
        ),
        githubSponsorsFetcherProvider.overrideWithValue(
          sponsorsFetcher ?? () async => _emptySponsors,
        ),
        appUpdateCheckerProvider.overrideWithValue(
          updateChecker ??
              (currentVersion) async => _updateResult(currentVersion),
        ),
      ],
      child: PrismApp(
        locale: const Locale('zh'),
        supportedLocales: AppLocalizations.supportedLocales,
        localizationsDelegates: const [
          AppLocalizations.delegate,
          AppUiLocalizations.delegate,
        ],
        builder: (context, child) => ViewScope(
          size: MediaQuery.sizeOf(context),
          isMobile: true,
          child: BannerHost(stacked: false, topInset: 0, child: child!),
        ),
        onGenerateRoute: (route) => HomeRoute(
          settings: route,
          builder: (_) => AboutView(urlLauncher: urlLauncher ?? (_) async {}),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.scrollUntilVisible(
    finder,
    240,
    scrollable: find.byType(Scrollable).first,
  );
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

void main() {
  setUp(() {
    PackageInfo.setMockInitialValues(
      appName: '湖应通',
      packageName: 'com.fireflyneko.hatucampushub',
      version: '0.1.0',
      buildNumber: '1',
      buildSignature: '',
    );
  });

  testWidgets('首屏展示品牌 Hero、版本构建号、GPL 徽记与双列 Bento 卡片', (tester) async {
    await _pumpAbout(tester);

    expect(find.text(_l10n.appName), findsOneWidget);
    expect(find.text(_l10n.settingsAboutSource), findsOneWidget);
    expect(
      find.text(_l10n.settingsAboutVersionBuild('0.1.0', '1')),
      findsOneWidget,
    );
    expect(find.text(_l10n.settingsAboutGplPill), findsOneWidget);
    expect(find.text(_l10n.settingsAboutBentoFeaturesSummary), findsOneWidget);
    expect(find.text(_l10n.settingsAboutBentoPrivacySummary), findsOneWidget);
  });

  testWidgets('检查更新默认不触发请求，手动检查后展示已是最新版', (tester) async {
    var calls = 0;
    await _pumpAbout(
      tester,
      updateChecker: (currentVersion) async {
        calls += 1;
        return _updateResult(currentVersion);
      },
    );

    expect(calls, 0);
    await _tap(tester, find.byKey(const ValueKey('about-update-tile')));

    expect(calls, 1);
    expect(
      find.text(_l10n.settingsAboutUpdateLatestBody('0.1.0')),
      findsOneWidget,
    );
  });

  testWidgets('检查更新时展示加载态，完成后按 ABI 展示新版本并打开 APK', (tester) async {
    const apkUrl =
        'https://github.com/fireflymeow/hatu-campus-hub-Flutter/releases/download/v0.1.0/app-arm64-v8a-release.apk';
    final openedUrls = <String>[];
    final pending = Completer<AppUpdateCheckResult>();
    await _pumpAbout(
      tester,
      urlLauncher: (url) async => openedUrls.add(url),
      updateChecker: (currentVersion) => pending.future,
    );

    final tile = find.byKey(const ValueKey('about-update-tile'));
    await tester.scrollUntilVisible(
      tile,
      240,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    await tester.tap(tile);
    await tester.pump();

    expect(find.text(_l10n.settingsAboutUpdateCheckingBody), findsOneWidget);

    pending.complete(
      _updateResult(
        '0.1.0',
        latestVersion: '0.1.0-preview.2',
        updateAvailable: true,
        kind: AppUpdateDownloadKind.apk,
      ),
    );
    await tester.pumpAndSettle();

    expect(
      find.text(
        _l10n.settingsAboutUpdateAvailableBody('0.1.0-preview.2', 'arm64-v8a'),
      ),
      findsOneWidget,
    );

    await _tap(tester, tile);

    expect(
      find.text(_l10n.settingsAboutUpdateDownloadSheetTitle('0.1.0-preview.2')),
      findsOneWidget,
    );
    expect(
      find.text(_l10n.settingsAboutUpdateDownloadSheetBody('arm64-v8a')),
      findsOneWidget,
    );
    expect(
      find.text(_l10n.settingsAboutUpdateDownloadMirrorTitle),
      findsOneWidget,
    );
    expect(
      find.text(_l10n.settingsAboutUpdateDownloadOfficialTitle),
      findsOneWidget,
    );

    const mirrorUrl = 'https://ghfast.top/$apkUrl';
    await tester.tap(
      find.byKey(const ValueKey('about-update-download-mirror')),
    );
    await tester.pumpAndSettle();
    expect(openedUrls, [mirrorUrl]);

    await _tap(tester, tile);
    await tester.tap(
      find.byKey(const ValueKey('about-update-download-official')),
    );
    await tester.pumpAndSettle();
    expect(openedUrls, [mirrorUrl, apkUrl]);
  });

  testWidgets('未匹配 ABI 的发现新版本行展示发布页兜底并打开 Release 页面', (tester) async {
    const releaseUrl =
        'https://github.com/fireflymeow/hatu-campus-hub-Flutter/releases/tag/v0.1.0';
    final openedUrls = <String>[];
    await _pumpAbout(
      tester,
      urlLauncher: (url) async => openedUrls.add(url),
      updateChecker: (currentVersion) async => _updateResult(
        currentVersion,
        latestVersion: '0.2.0',
        updateAvailable: true,
      ),
    );

    final tile = find.byKey(const ValueKey('about-update-tile'));
    await _tap(tester, tile);

    expect(
      find.text(_l10n.settingsAboutUpdateAvailablePageBody('0.2.0')),
      findsOneWidget,
    );

    await _tap(tester, tile);
    expect(openedUrls, [releaseUrl]);
  });

  testWidgets('检查更新失败后展示可重试状态并能在重试后恢复', (tester) async {
    var attempts = 0;
    await _pumpAbout(
      tester,
      updateChecker: (currentVersion) async {
        attempts += 1;
        if (attempts == 1) throw StateError('offline');
        return _updateResult(currentVersion);
      },
    );

    final tile = find.byKey(const ValueKey('about-update-tile'));
    await _tap(tester, tile);
    expect(find.text(_l10n.settingsAboutUpdateErrorBody), findsOneWidget);

    await _tap(tester, tile);
    expect(attempts, 2);
    expect(
      find.text(_l10n.settingsAboutUpdateLatestBody('0.1.0')),
      findsOneWidget,
    );
  });

  testWidgets('点击版本胶囊与快捷按钮均走剪贴板并给出成功提示', (tester) async {
    final calls = <MethodCall>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        calls.add(call);
        return null;
      },
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        null,
      ),
    );

    await _pumpAbout(tester);
    await _tap(tester, find.byKey(const ValueKey('about-version-pill')));

    final copy = calls.where((call) => call.method == 'Clipboard.setData');
    expect(copy, hasLength(1));
    expect(
      (copy.single.arguments as Map<Object?, Object?>)['text'],
      '湖应通 0.1.0 (1)\ncom.fireflyneko.hatucampushub',
    );
    expect(find.text(_l10n.settingsAboutCopyVersionDone), findsOneWidget);

    await tester.pump(const Duration(seconds: 3));
    await tester.pumpAndSettle();
  });

  testWidgets('快捷操作、开源仓库与实时贡献者列表正确联通 GitHub 地址', (tester) async {
    final openedUrls = <String>[];
    await _pumpAbout(tester, urlLauncher: (url) async => openedUrls.add(url));

    await _tap(tester, find.byKey(const ValueKey('about-action-source')));
    await _tap(tester, find.byKey(const ValueKey('about-action-issues')));
    await _tap(tester, find.byKey(const ValueKey('about-repo-github')));
    expect(find.text(_l10n.settingsAboutRepoSectionTitle), findsOneWidget);
    await _tap(tester, find.byKey(const ValueKey('about-issues-github')));
    await _tap(tester, find.byKey(const ValueKey('about-developer-github')));
    expect(find.text(_l10n.settingsAboutContributorsTitle), findsOneWidget);
    expect(find.text('Firefly'), findsOneWidget);
    expect(
      find.text(
        _l10n.settingsAboutContributorHandleCommits('fireflymeow', 120),
      ),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey('about-contributor-fireflymeow')),
      findsNothing,
    );
    await _tap(
      tester,
      find.byKey(const ValueKey('about-contributor-lakeside-dev')),
    );
    expect(find.text('Lake'), findsOneWidget);
    expect(
      find.text(
        _l10n.settingsAboutContributorHandleCommits('lakeside-dev', 12),
      ),
      findsOneWidget,
    );
    await _tap(
      tester,
      find.byKey(const ValueKey('about-contributor-campus-helper')),
    );
    expect(find.text(_l10n.settingsAboutContributorCommits(3)), findsOneWidget);
    await _tap(tester, find.byKey(const ValueKey('about-contributors-all')));

    expect(openedUrls, [
      aboutGithubRepoUrl,
      aboutGithubIssuesUrl,
      aboutGithubRepoUrl,
      aboutGithubIssuesUrl,
      'https://github.com/fireflymeow',
      'https://github.com/lakeside-dev',
      'https://github.com/campus-helper',
      aboutGithubContributorsUrl,
    ]);
  });

  testWidgets('GitHub 贡献者请求失败时仍固定展示开发者本人并支持点按重试', (tester) async {
    var attempts = 0;
    await _pumpAbout(
      tester,
      contributorsFetcher: () async {
        attempts += 1;
        if (attempts == 1) throw StateError('offline');
        return _sampleContributors;
      },
    );

    await tester.scrollUntilVisible(
      find.byKey(const ValueKey('about-contributors-retry')),
      240,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();

    expect(
      find.byKey(const ValueKey('about-developer-github')),
      findsOneWidget,
    );
    expect(find.text('Firefly'), findsOneWidget);
    expect(find.text(_l10n.settingsAboutContributorBody), findsOneWidget);

    await _tap(tester, find.byKey(const ValueKey('about-contributors-retry')));

    expect(attempts, 2);
    expect(
      find.byKey(const ValueKey('about-developer-github')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey('about-contributor-lakeside-dev')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey('about-contributor-campus-helper')),
      findsOneWidget,
    );
  });

  test('parseGithubContributors 过滤 Bot 与非 HTTPS 链接并按提交数降序排列', () {
    final parsed = parseGithubContributors(const [
      {
        'login': 'dependabot[bot]',
        'type': 'Bot',
        'avatar_url': 'https://avatars.githubusercontent.com/u/1',
        'html_url': 'https://github.com/apps/dependabot',
        'contributions': 99,
      },
      {
        'login': 'alice',
        'type': 'User',
        'avatar_url': 'https://avatars.githubusercontent.com/u/2',
        'html_url': 'https://github.com/alice',
        'contributions': 5,
      },
      {
        'login': 'fireflymeow',
        'type': 'User',
        'avatar_url': 'https://avatars.githubusercontent.com/u/3',
        'html_url': 'https://github.com/fireflymeow',
        'contributions': 20,
      },
      {
        'login': 'unsafe',
        'type': 'User',
        'avatar_url': 'http://insecure.example/a.png',
        'html_url': 'http://github.com/unsafe',
        'contributions': 10,
      },
    ]);

    expect(parsed.map((c) => c.login).toList(), ['fireflymeow', 'alice']);
    expect(parsed.first.contributions, 20);
  });

  testWidgets('外部链接打开失败时给出轻量 Toast 提示', (tester) async {
    await _pumpAbout(
      tester,
      urlLauncher: (_) async => throw StateError('no browser'),
    );

    await _tap(tester, find.byKey(const ValueKey('about-action-source')));
    expect(find.text(_l10n.settingsAboutOpenLinkFailed), findsOneWidget);

    await tester.pump(const Duration(seconds: 3));
    await tester.pumpAndSettle();
  });

  testWidgets('双列 Bento 特性卡与隐私卡点击展开完整详情 Sheet', (tester) async {
    await _pumpAbout(tester);

    await _tap(tester, find.byKey(const ValueKey('about-bento-features')));
    expect(find.text(_l10n.settingsAboutFeaturePluginsTitle), findsOneWidget);
    expect(find.text(_l10n.settingsAboutFeatureCanvasTitle), findsOneWidget);
    expect(find.text(_l10n.settingsAboutFeatureAiTitle), findsOneWidget);
    await tester.tap(find.text(_l10n.uiClose));
    await tester.pumpAndSettle();

    await _tap(tester, find.byKey(const ValueKey('about-bento-privacy')));
    expect(find.text(_l10n.settingsAboutPrivacyLocalTitle), findsOneWidget);
    expect(find.text(_l10n.settingsAboutPrivacyNoServerTitle), findsOneWidget);
    expect(find.text(_l10n.settingsAboutPrivacyRealtimeTitle), findsOneWidget);
  });

  testWidgets('赞赏码卡片展示本机二维码并可点开放大 Sheet', (tester) async {
    await _pumpAbout(tester);

    final qr = find.byKey(const ValueKey('about-sponsor-qr'));
    await tester.scrollUntilVisible(
      qr,
      240,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    expect(find.text(_l10n.settingsAboutSponsorCardTitle), findsOneWidget);
    expect(find.text(_l10n.settingsAboutSponsorFooter), findsOneWidget);

    await tester.tap(qr);
    await tester.pumpAndSettle();

    expect(find.text(_l10n.settingsAboutSponsorSheetTitle), findsOneWidget);
    expect(find.byKey(const ValueKey('about-sponsors-card')), findsOneWidget);
    expect(find.byKey(const ValueKey('about-sponsors-empty')), findsOneWidget);
    expect(find.text(_l10n.settingsAboutSponsorsEmptyTitle), findsOneWidget);
    expect(
      find.byKey(const ValueKey('about-sponsors-refresh')),
      findsOneWidget,
    );
    expect(find.text(_l10n.settingsAboutSponsorSheetNote), findsOneWidget);
    final closeButton = find.text(_l10n.uiClose);
    await tester.scrollUntilVisible(
      closeButton,
      200,
      scrollable: find.byType(Scrollable).last,
    );
    await tester.pumpAndSettle();
    expect(closeButton, findsOneWidget);
  });

  testWidgets('捐赠者名单在赞助 Sheet 中展示昵称、寄语、日期并支持刷新', (tester) async {
    var calls = 0;
    const snapshot = AppSponsorsSnapshot(
      updatedAt: '2026-12-07',
      sponsors: [
        AppSponsor(
          name: 'remote-friend',
          tier: 'supporter',
          note: 'keep going',
          date: '2026-12-02',
        ),
      ],
    );
    await _pumpAbout(
      tester,
      sponsorsFetcher: () async {
        calls += 1;
        return snapshot;
      },
    );

    await _tap(tester, find.byKey(const ValueKey('about-sponsors-entry')));

    expect(find.byKey(const ValueKey('about-sponsors-card')), findsOneWidget);
    expect(
      find.text(_l10n.settingsAboutSponsorsUpdatedAt('2026-12-07')),
      findsOneWidget,
    );
    expect(find.text('remote-friend'), findsOneWidget);
    expect(find.text('supporter'), findsOneWidget);
    expect(find.text('keep going'), findsOneWidget);
    expect(find.text('2026-12-02'), findsOneWidget);
    expect(calls, 1);

    await tester.tap(find.byKey(const ValueKey('about-sponsors-refresh')));
    await tester.pumpAndSettle();
    expect(calls, 2);
    expect(find.text('remote-friend'), findsOneWidget);
  });

  test('许可条目按包名合并、同文去重并按包名排序', () {
    final grouped = groupLicenseEntries(const [
      LicenseEntryWithLineBreaks(['zeta'], 'Z 许可'),
      LicenseEntryWithLineBreaks(['alpha'], 'A 许可'),
      LicenseEntryWithLineBreaks(['alpha'], 'A 许可'),
      LicenseEntryWithLineBreaks(['alpha', 'zeta'], '共享许可'),
      LicenseEntryWithLineBreaks([], '无包名许可'),
    ], fallbackName: '其他许可');

    expect(grouped.map((package) => package.name).toList(), [
      'alpha',
      'zeta',
      '其他许可',
    ]);
    expect(
      grouped.first.paragraphs.map((paragraph) => paragraph.text).toList(),
      ['A 许可', '共享许可'],
    );
    expect(grouped[1].paragraphs.map((paragraph) => paragraph.text).toList(), [
      'Z 许可',
      '共享许可',
    ]);
    expect(grouped[2].paragraphs.map((paragraph) => paragraph.text).toList(), [
      '无包名许可',
    ]);
  });

  testWidgets('开源许可入口打开 LicenseRegistry 列表页', (tester) async {
    await _pumpAbout(tester);
    await _tap(tester, find.text(_l10n.settingsAboutLicenseTitle));

    expect(find.byType(AboutLicensesView), findsOneWidget);
    expect(find.text(_l10n.settingsAboutLicensesOwnBody), findsOneWidget);
    // 测试环境没有随包 NOTICES，列表要么读到条目，要么给出错态而不是一直转圈。
    expect(
      find
              .text(_l10n.settingsAboutLicensesDependenciesTitle)
              .evaluate()
              .isNotEmpty ||
          find.text(_l10n.settingsAboutLicenseError).evaluate().isNotEmpty ||
          find.text(_l10n.settingsAboutLicenseEmpty).evaluate().isNotEmpty,
      isTrue,
    );
  });

  testWidgets('第三方声明与非官方声明入口打开说明 Sheet', (tester) async {
    await _pumpAbout(tester);
    await _tap(tester, find.text(_l10n.settingsAboutThirdPartyTitle));

    expect(find.text(_l10n.settingsAboutThirdPartyCaption), findsOneWidget);
    expect(find.text(_l10n.settingsAboutThirdPartyDataTitle), findsOneWidget);
    final closeButton = find.text(_l10n.uiClose);
    await tester.scrollUntilVisible(
      closeButton,
      200,
      scrollable: find.byType(Scrollable).last,
    );
    await tester.pumpAndSettle();
    await tester.tap(closeButton);
    await tester.pumpAndSettle();

    await _tap(tester, find.text(_l10n.settingsAboutUnofficialTitle));
    expect(find.text(_l10n.settingsAboutUnofficialSheetBody), findsOneWidget);
  });
}
