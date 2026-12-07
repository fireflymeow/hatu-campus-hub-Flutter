import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hatucampushub/data/about/github_contributors.dart';
import 'package:hatucampushub/l10n/l10n.dart';
import 'package:hatucampushub/ui/feedback/app_message.dart';
import 'package:hatucampushub/ui/icons/icons.dart';
import 'package:hatucampushub/ui/page/page_scaffold.dart';
import 'package:hatucampushub/ui/page/web_view_open_in_browser.dart';
import 'package:hatucampushub/views/settings/about_licenses_view.dart';
import 'package:hatucampushub/views/settings/about_sheets.dart';
import 'package:hatucampushub/views/settings/about_update_tile.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:prism_ui/prism_ui.dart';

/// 「关于」页展示的安装包标识：语义版本、构建号与包名。
typedef AboutVersion = ({
  String version,
  String buildNumber,
  String packageName,
});

/// 开源仓库与反馈入口地址常量（均强制 HTTPS）。
const aboutGithubRepoUrl =
    'https://github.com/fireflymeow/hatu-campus-hub-Flutter';
const aboutGithubIssuesUrl =
    'https://github.com/fireflymeow/hatu-campus-hub-Flutter/issues';
const aboutGithubContributorsUrl =
    'https://github.com/fireflymeow/hatu-campus-hub-Flutter/graphs/contributors';

final _aboutVersionProvider = FutureProvider.autoDispose<AboutVersion>((
  ref,
) async {
  final info = await PackageInfo.fromPlatform();
  return (
    version: info.version,
    buildNumber: info.buildNumber,
    packageName: info.packageName,
  );
}, retry: (_, _) => null);

/// 应用图标取自启动图标母版缩放的 512 资源。
const _aboutAppIconAsset = 'assets/about/app_icon.png';

class AboutView extends ConsumerWidget {
  const AboutView({super.key, this.urlLauncher = launchWebViewInBrowser});

  final WebViewExternalLauncher urlLauncher;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final version = ref.watch(_aboutVersionProvider);
    final contributors = ref.watch(githubContributorsProvider);
    final info = version.value;
    return PageScaffold(
      title: l10n.settingsAboutTitle,
      body: ListView(
        padding: context.listInsets.page(
          top: context.contentTopPadding,
          bottom: 24 + context.bottomInset,
        ),
        children: [
          _AboutHeroCard(
            version: info,
            loading: version.isLoading,
            failed: version.hasError,
            onCopyVersion: info == null
                ? null
                : () => unawaited(_copyVersion(context, info)),
            onOpenRepo: () => unawaited(_openUrl(context, aboutGithubRepoUrl)),
            onOpenIssues: () =>
                unawaited(_openUrl(context, aboutGithubIssuesUrl)),
          ),
          const SizedBox(height: 16),
          _AboutBentoGrid(
            onOpenFeatures: () => unawaited(showAboutFeaturesSheet(context)),
            onOpenPrivacy: () => unawaited(showAboutPrivacySheet(context)),
          ),
          generateSection(
            title: l10n.settingsAboutSupportTitle,
            items: [
              AboutUpdateTile(
                currentVersion: info?.version,
                urlLauncher: urlLauncher,
              ),
            ],
          ),
          generateSection(
            title: l10n.settingsAboutRepoSectionTitle,
            items: [
              DecorationListItem(
                key: const ValueKey('about-repo-github'),
                leading: const GlyphIcon(AppGlyphs.code),
                title: Text(l10n.settingsAboutGithubRepoTitle),
                subtitle: Text(l10n.settingsAboutGithubRepoBody),
                trailing: const GlyphIcon(AppGlyphs.openExternal),
                onPressed: () =>
                    unawaited(_openUrl(context, aboutGithubRepoUrl)),
              ),
              DecorationListItem(
                key: const ValueKey('about-issues-github'),
                leading: const GlyphIcon(AppGlyphs.link),
                title: Text(l10n.settingsAboutGithubIssuesTitle),
                subtitle: Text(l10n.settingsAboutGithubIssuesBody),
                trailing: const GlyphIcon(AppGlyphs.openExternal),
                onPressed: () =>
                    unawaited(_openUrl(context, aboutGithubIssuesUrl)),
              ),
            ],
            footer: l10n.settingsAboutFeedback,
          ),
          generateSection(
            title: l10n.settingsAboutContributorsTitle,
            items: _buildContributorItems(context, ref, contributors),
          ),
          generateSection(
            title: l10n.settingsAboutSponsorTitle,
            items: [
              _AboutSponsorCard(
                onExpand: () => unawaited(showAboutSponsorSheet(context)),
              ),
              DecorationListItem(
                key: const ValueKey('about-sponsors-entry'),
                leading: const GlyphIcon(HatuGlyphs.heartPulse),
                title: Text(l10n.settingsAboutSponsorsTitle),
                subtitle: Text(l10n.settingsAboutSponsorsEntryBody),
                trailing: const GlyphIcon(AppGlyphs.chevronForward),
                onPressed: () => unawaited(showAboutSponsorSheet(context)),
              ),
            ],
            footer: l10n.settingsAboutSponsorFooter,
          ),
          generateSection(
            title: l10n.settingsAboutLegalTitle,
            items: [
              DecorationListItem(
                leading: const GlyphIcon(HatuGlyphs.fileText),
                title: Text(l10n.settingsAboutLicenseTitle),
                subtitle: Text(l10n.settingsAboutLicenseBody),
                trailing: const GlyphIcon(AppGlyphs.chevronForward),
                onPressed: () => unawaited(
                  BaseNavigator.push<void>(context, const AboutLicensesView()),
                ),
              ),
              DecorationListItem(
                leading: const GlyphIcon(HatuGlyphs.inbox),
                title: Text(l10n.settingsAboutThirdPartyTitle),
                subtitle: Text(l10n.settingsAboutThirdPartyBody),
                trailing: const GlyphIcon(AppGlyphs.chevronForward),
                onPressed: () => unawaited(showAboutThirdPartySheet(context)),
              ),
              DecorationListItem(
                leading: const GlyphIcon(AppGlyphs.info),
                title: Text(l10n.settingsAboutUnofficialTitle),
                subtitle: Text(l10n.settingsAboutUnofficialBody),
                trailing: const GlyphIcon(AppGlyphs.chevronForward),
                onPressed: () => unawaited(showAboutUnofficialSheet(context)),
              ),
            ],
            last: true,
          ),
          _AboutColophon(version: info),
        ],
      ),
    );
  }

  /// 开发者本人固定展示（真实 GitHub 账号信息），不因拉取失败而消失。
  Widget _buildDeveloperItem(
    BuildContext context,
    GithubContributor developer,
  ) {
    final l10n = context.l10n;
    final title = developer.title;
    final initial = title.isNotEmpty
        ? title.substring(0, 1).toUpperCase()
        : l10n.settingsAboutContributorInitial;
    final subtitle = developer.contributions <= 0
        ? l10n.settingsAboutContributorBody
        : developer.hasDistinctDisplayName
        ? l10n.settingsAboutContributorHandleCommits(
            developer.login,
            developer.contributions,
          )
        : l10n.settingsAboutContributorCommits(developer.contributions);
    return DecorationListItem(
      key: const ValueKey('about-developer-github'),
      leading: _ContributorAvatar(
        initial: initial,
        avatarUrl: developer.avatarUrl,
      ),
      title: Text(title),
      subtitle: Text(subtitle),
      trailing: const GlyphIcon(AppGlyphs.openExternal),
      onPressed: () => unawaited(_openUrl(context, developer.profileUrl)),
    );
  }

  /// 开发者本人优先取接口返回的同账号记录，否则用写死的真实账号信息。
  GithubContributor _resolveDeveloper(List<GithubContributor>? list) {
    for (final item in list ?? const <GithubContributor>[]) {
      if (item.login.toLowerCase() == githubDeveloperLogin) return item;
    }
    return githubDeveloperContributor;
  }

  List<Widget> _buildContributorItems(
    BuildContext context,
    WidgetRef ref,
    AsyncValue<List<GithubContributor>> contributors,
  ) {
    final l10n = context.l10n;
    final items = <Widget>[
      _buildDeveloperItem(context, _resolveDeveloper(contributors.value)),
    ];
    contributors.when(
      loading: () {
        items.add(
          DecorationListItem(
            key: const ValueKey('about-contributors-loading'),
            leading: const ActivityIndicator(),
            title: Text(l10n.settingsAboutContributorsLoading),
          ),
        );
      },
      error: (_, _) {
        items.add(
          DecorationListItem(
            key: const ValueKey('about-contributors-retry'),
            leading: const GlyphIcon(AppGlyphs.refresh),
            title: Text(l10n.settingsAboutContributorsError),
            subtitle: Text(l10n.settingsAboutContributorsRetry),
            onPressed: () => ref.invalidate(githubContributorsProvider),
          ),
        );
      },
      data: (list) {
        for (final contributor in list) {
          if (contributor.login.toLowerCase() == githubDeveloperLogin) continue;
          final title = contributor.title;
          final initial = title.isNotEmpty
              ? title.substring(0, 1).toUpperCase()
              : l10n.settingsAboutContributorInitial;
          final subtitle = contributor.hasDistinctDisplayName
              ? l10n.settingsAboutContributorHandleCommits(
                  contributor.login,
                  contributor.contributions,
                )
              : l10n.settingsAboutContributorCommits(contributor.contributions);
          items.add(
            DecorationListItem(
              key: ValueKey('about-contributor-${contributor.login}'),
              leading: _ContributorAvatar(
                initial: initial,
                avatarUrl: contributor.avatarUrl,
              ),
              title: Text(title),
              subtitle: Text(subtitle),
              trailing: const GlyphIcon(AppGlyphs.openExternal),
              onPressed: () =>
                  unawaited(_openUrl(context, contributor.profileUrl)),
            ),
          );
        }
      },
    );
    items.add(
      DecorationListItem(
        key: const ValueKey('about-contributors-all'),
        leading: const GlyphIcon(AppGlyphs.account),
        title: Text(l10n.settingsAboutContributorsAllTitle),
        subtitle: Text(l10n.settingsAboutContributorsAllBody),
        trailing: const GlyphIcon(AppGlyphs.openExternal),
        onPressed: () =>
            unawaited(_openUrl(context, aboutGithubContributorsUrl)),
      ),
    );
    return items;
  }

  Future<void> _openUrl(BuildContext context, String url) async {
    try {
      await urlLauncher(url);
    } on Object {
      if (!context.mounted) return;
      showAppToast(
        context,
        context.l10n.settingsAboutOpenLinkFailed,
        level: BannerLevel.warning,
      );
    }
  }

  Future<void> _copyVersion(BuildContext context, AboutVersion info) async {
    final l10n = context.l10n;
    final text = l10n.settingsAboutCopyVersionValue(
      l10n.appName,
      info.version,
      info.buildNumber,
      info.packageName,
    );
    try {
      await Clipboard.setData(ClipboardData(text: text));
      if (!context.mounted) return;
      showAppToast(
        context,
        l10n.settingsAboutCopyVersionDone,
        level: BannerLevel.success,
      );
    } on Object {
      if (!context.mounted) return;
      showAppToast(
        context,
        l10n.settingsAboutCopyVersionFailed,
        level: BannerLevel.warning,
      );
    }
  }
}

class _AboutHeroCard extends StatelessWidget {
  const _AboutHeroCard({
    required this.version,
    required this.loading,
    required this.failed,
    required this.onCopyVersion,
    required this.onOpenRepo,
    required this.onOpenIssues,
  });

  final AboutVersion? version;
  final bool loading;
  final bool failed;
  final VoidCallback? onCopyVersion;
  final VoidCallback onOpenRepo;
  final VoidCallback onOpenIssues;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final colorScheme = context.colorScheme;
    final version = this.version;
    return Card(
      inert: true,
      radius: AppCorner.listGroup,
      padding: EdgeInsets.zero,
      child: DecoratedBox(
        decoration: ShapeDecoration(
          shape: AppShape.all(AppCorner.listGroup),
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              colorScheme.primary.withValues(alpha: 0.09),
              colorScheme.primary.withValues(alpha: 0.0),
            ],
            stops: const [0.0, 0.58],
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 26, 20, 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Semantics(
                image: true,
                label: l10n.appName,
                child: DecoratedBox(
                  decoration: ShapeDecoration(
                    shape: AppShape.all(22),
                    shadows: [
                      BoxShadow(
                        color: colorScheme.primary.withValues(alpha: 0.24),
                        blurRadius: 24,
                        offset: const Offset(0, 10),
                      ),
                    ],
                  ),
                  child: ClipRSuperellipse(
                    borderRadius: AppRadius.all(22),
                    child: Image.asset(
                      _aboutAppIconAsset,
                      width: 84,
                      height: 84,
                      fit: BoxFit.cover,
                      excludeFromSemantics: true,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Text(
                l10n.appName,
                style: AppTextStyle.title1.of(context, emphasized: true),
              ),
              const SizedBox(height: 4),
              Text(
                l10n.settingsAboutSource,
                textAlign: TextAlign.center,
                style: AppTextStyle.footnote
                    .of(context)
                    .copyWith(color: colorScheme.onSurfaceVariant),
              ),
              const SizedBox(height: 14),
              Wrap(
                alignment: WrapAlignment.center,
                spacing: 8,
                runSpacing: 8,
                children: [
                  if (version != null)
                    _AboutPill(
                      key: const ValueKey('about-version-pill'),
                      label: l10n.settingsAboutVersionBuild(
                        version.version,
                        version.buildNumber,
                      ),
                      glyph: AppGlyphs.copy,
                      tabular: true,
                      onPressed: onCopyVersion,
                    )
                  else if (loading)
                    const ActivityIndicator(),
                  _AboutPill(
                    label: l10n.settingsAboutGplPill,
                    glyph: AppGlyphs.certificate,
                  ),
                ],
              ),
              if (failed) ...[
                const SizedBox(height: 8),
                Text(
                  l10n.settingsAboutVersionUnavailable,
                  textAlign: TextAlign.center,
                  style: AppTextStyle.caption1
                      .of(context)
                      .copyWith(color: colorScheme.onSurfaceVariant),
                ),
              ],
              const SizedBox(height: 18),
              _HeroActionBar(
                onOpenRepo: onOpenRepo,
                onOpenIssues: onOpenIssues,
                onCopyVersion: onCopyVersion,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _HeroActionBar extends StatelessWidget {
  const _HeroActionBar({
    required this.onOpenRepo,
    required this.onOpenIssues,
    required this.onCopyVersion,
  });

  final VoidCallback onOpenRepo;
  final VoidCallback onOpenIssues;
  final VoidCallback? onCopyVersion;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Row(
      spacing: 8,
      children: [
        Expanded(
          child: _HeroActionChip(
            key: const ValueKey('about-action-source'),
            glyph: AppGlyphs.code,
            label: l10n.settingsAboutActionSource,
            onPressed: onOpenRepo,
          ),
        ),
        Expanded(
          child: _HeroActionChip(
            key: const ValueKey('about-action-issues'),
            glyph: AppGlyphs.openExternal,
            label: l10n.settingsAboutActionIssues,
            onPressed: onOpenIssues,
          ),
        ),
        Expanded(
          child: _HeroActionChip(
            key: ValueKey(('about-action-copy', onCopyVersion != null)),
            glyph: AppGlyphs.copy,
            label: l10n.settingsAboutActionCopy,
            onPressed: onCopyVersion,
          ),
        ),
      ],
    );
  }
}

class _HeroActionChip extends StatelessWidget {
  const _HeroActionChip({
    super.key,
    required this.glyph,
    required this.label,
    required this.onPressed,
  });

  final Glyph glyph;
  final String label;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final colorScheme = context.colorScheme;
    final enabled = onPressed != null;
    final fg = enabled
        ? colorScheme.onSurface
        : colorScheme.onSurfaceVariant.withValues(alpha: 0.45);
    return PressSurface(
      shape: AppShape.md,
      fill: colorScheme.onSurface.withValues(alpha: 0.05),
      onPressed: onPressed,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          spacing: 5,
          children: [
            GlyphIcon(
              glyph,
              size: 18,
              color: enabled ? colorScheme.primary : fg,
            ),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppTextStyle.caption1
                  .of(context, emphasized: true)
                  .copyWith(color: fg),
            ),
          ],
        ),
      ),
    );
  }
}

class _AboutBentoGrid extends StatelessWidget {
  const _AboutBentoGrid({
    required this.onOpenFeatures,
    required this.onOpenPrivacy,
  });

  final VoidCallback onOpenFeatures;
  final VoidCallback onOpenPrivacy;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return LayoutBuilder(
      builder: (context, constraints) {
        final featuresCard = _AboutBentoTile(
          key: const ValueKey('about-bento-features'),
          glyph: AppGlyphs.puzzle,
          title: l10n.settingsAboutWhatTitle,
          summary: l10n.settingsAboutBentoFeaturesSummary,
          detailHint: l10n.settingsAboutBentoDetailHint,
          onPressed: onOpenFeatures,
        );
        final privacyCard = _AboutBentoTile(
          key: const ValueKey('about-bento-privacy'),
          glyph: AppGlyphs.lock,
          title: l10n.settingsAboutPrivacyTitle,
          summary: l10n.settingsAboutBentoPrivacySummary,
          detailHint: l10n.settingsAboutBentoDetailHint,
          onPressed: onOpenPrivacy,
        );
        if (constraints.maxWidth < 300) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 12,
            children: [featuresCard, privacyCard],
          );
        }
        return IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 12,
            children: [
              Expanded(child: featuresCard),
              Expanded(child: privacyCard),
            ],
          ),
        );
      },
    );
  }
}

class _AboutBentoTile extends StatelessWidget {
  const _AboutBentoTile({
    super.key,
    required this.glyph,
    required this.title,
    required this.summary,
    required this.detailHint,
    required this.onPressed,
  });

  final Glyph glyph;
  final String title;
  final String summary;
  final String detailHint;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final colorScheme = context.colorScheme;
    return Card(
      radius: AppCorner.listGroup,
      padding: const EdgeInsets.all(16),
      onPressed: onPressed,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        spacing: 12,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              DecoratedBox(
                decoration: ShapeDecoration(
                  color: colorScheme.primary.withValues(alpha: 0.12),
                  shape: AppShape.all(AppCorner.md),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(9),
                  child: GlyphIcon(glyph, size: 20, color: colorScheme.primary),
                ),
              ),
              GlyphIcon(
                AppGlyphs.chevronForward,
                size: 16,
                color: colorScheme.outline,
              ),
            ],
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 4,
            children: [
              Text(
                title,
                style: AppTextStyle.body.of(context, emphasized: true),
              ),
              Text(
                summary,
                style: AppTextStyle.footnote
                    .of(context)
                    .copyWith(color: colorScheme.onSurfaceVariant),
              ),
            ],
          ),
          Text(
            detailHint,
            style: AppTextStyle.caption1
                .of(context, emphasized: true)
                .copyWith(color: colorScheme.primary),
          ),
        ],
      ),
    );
  }
}

class _AboutSponsorCard extends StatelessWidget {
  const _AboutSponsorCard({required this.onExpand});

  final VoidCallback onExpand;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Card(
      inert: true,
      radius: AppCorner.listGroup,
      padding: const EdgeInsets.all(16),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final text = Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 4,
            children: [
              Text(
                l10n.settingsAboutSponsorCardTitle,
                style: AppTextStyle.body.of(context, emphasized: true),
              ),
              Text(
                l10n.settingsAboutSponsorBody,
                style: AppTextStyle.footnote
                    .of(context)
                    .copyWith(color: context.colorScheme.onSurfaceVariant),
              ),
            ],
          );
          final qr = AboutSponsorQr(
            key: const ValueKey('about-sponsor-qr'),
            size: 92,
            onPressed: onExpand,
          );
          // 320dp 档行内并排会把正文挤成四行，改为上下布局。
          if (constraints.maxWidth < 300) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 12,
              children: [
                text,
                Align(alignment: AlignmentDirectional.centerEnd, child: qr),
              ],
            );
          }
          return Row(
            spacing: 16,
            children: [
              Expanded(child: text),
              qr,
            ],
          );
        },
      ),
    );
  }
}

class _AboutPill extends StatelessWidget {
  const _AboutPill({
    super.key,
    required this.label,
    this.glyph,
    this.tabular = false,
    this.onPressed,
  });

  final String label;
  final Glyph? glyph;
  final bool tabular;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final colorScheme = context.colorScheme;
    final glyph = this.glyph;
    final style = AppTextStyle.caption1.of(context, emphasized: true);
    final fill = colorScheme.onSurface.withValues(alpha: 0.06);
    final content = Padding(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        spacing: 5,
        children: [
          if (glyph != null)
            GlyphIcon(glyph, size: 13, color: colorScheme.onSurfaceVariant),
          Text(
            label,
            style: (tabular ? style.toTabular : style).copyWith(
              color: colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
    if (onPressed == null) {
      return DecoratedBox(
        decoration: ShapeDecoration(color: fill, shape: AppShape.full),
        child: content,
      );
    }
    return PressSurface(
      fill: fill,
      shape: AppShape.full,
      onPressed: onPressed,
      child: content,
    );
  }
}

class _ContributorAvatar extends StatelessWidget {
  const _ContributorAvatar({required this.initial, this.avatarUrl = ''});

  final String initial;
  final String avatarUrl;

  @override
  Widget build(BuildContext context) {
    final colorScheme = context.colorScheme;
    final fallback = SizedBox.square(
      dimension: 44,
      child: DecoratedBox(
        decoration: ShapeDecoration(
          shape: AppShape.full,
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              colorScheme.primary.withValues(alpha: 0.22),
              colorScheme.primary.withValues(alpha: 0.08),
            ],
          ),
        ),
        child: Center(
          child: Text(
            initial,
            style: AppTextStyle.title3
                .of(context, emphasized: true)
                .copyWith(color: colorScheme.primary),
          ),
        ),
      ),
    );
    if (avatarUrl.isEmpty) return fallback;
    final dpr = MediaQuery.devicePixelRatioOf(context);
    final cachePx = (44 * dpr).ceil();
    return SizedBox.square(
      dimension: 44,
      child: ClipRSuperellipse(
        borderRadius: AppRadius.all(AppCorner.full),
        child: Image(
          image: ResizeImage.resizeIfNeeded(
            cachePx,
            null,
            NetworkImage(avatarUrl),
          ),
          width: 44,
          height: 44,
          fit: BoxFit.cover,
          excludeFromSemantics: true,
          errorBuilder: (_, _, _) => fallback,
          frameBuilder: (context, child, frame, wasSynchronouslyLoaded) {
            if (wasSynchronouslyLoaded || frame != null) return child;
            return fallback;
          },
        ),
      ),
    );
  }
}

class _AboutColophon extends StatelessWidget {
  const _AboutColophon({required this.version});

  final AboutVersion? version;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final colorScheme = context.colorScheme;
    final style = AppTextStyle.caption1
        .of(context)
        .copyWith(color: colorScheme.onSurfaceVariant);
    final version = this.version;
    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 28, 8, 8),
      child: Column(
        spacing: 2,
        children: [
          if (version != null)
            Text(
              version.packageName,
              textAlign: TextAlign.center,
              style: style.toTabular,
            ),
          Text(
            l10n.settingsAboutColophonRuntime,
            textAlign: TextAlign.center,
            style: style,
          ),
          Text(
            l10n.settingsAboutColophonLicense,
            textAlign: TextAlign.center,
            style: style,
          ),
        ],
      ),
    );
  }
}
