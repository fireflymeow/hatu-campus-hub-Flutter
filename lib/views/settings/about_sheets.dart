import 'dart:math' as math;

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hatucampushub/data/about/github_sponsors.dart';
import 'package:hatucampushub/l10n/l10n.dart';
import 'package:hatucampushub/ui/icons/icons.dart';
import 'package:hatucampushub/ui/page/page_scaffold.dart';
import 'package:prism_ui/prism_ui.dart';

/// 产品特性详情 Sheet：从 Bento 特性卡片点开，展示微内核、自绘界面与 AI 边界。
Future<void> showAboutFeaturesSheet(BuildContext context) => showSheet<void>(
  context: context,
  builder: (_) => const _AboutFeaturesSheet(),
);

/// 隐私与数据边界详情 Sheet：从 Bento 隐私卡片点开，展示本机存储与退登清理规则。
Future<void> showAboutPrivacySheet(BuildContext context) => showSheet<void>(
  context: context,
  builder: (_) => const _AboutPrivacySheet(),
);

/// 第三方声明：来源取自仓库 THIRD_PARTY_NOTICES.md，不新增未核实条目。
Future<void> showAboutThirdPartySheet(BuildContext context) => showSheet<void>(
  context: context,
  builder: (_) => const _AboutThirdPartySheet(),
);

/// 非官方声明：只陈述项目治理文档已有的措辞。
Future<void> showAboutUnofficialSheet(BuildContext context) => showSheet<void>(
  context: context,
  builder: (_) => const _AboutUnofficialSheet(),
);

/// 赞赏码放大 Sheet：只放大本机图片，不做任何支付跳转。
Future<void> showAboutSponsorSheet(BuildContext context) => showFormSheet<void>(
  context: context,
  builder: (_) => const _AboutSponsorSheet(),
);

/// 赞赏码图：容器恒为白底，保证暗色主题下仍可扫描。
class AboutSponsorQr extends StatelessWidget {
  const AboutSponsorQr({super.key, required this.size, this.onPressed});

  final double size;

  /// 为空时只展示，不响应按压。
  final VoidCallback? onPressed;

  static const _fill = Color(0xFFFFFFFF);

  Widget _image(BuildContext context) {
    final dpr = MediaQuery.devicePixelRatioOf(context);
    return SizedBox.square(
      dimension: size,
      child: Image(
        image: ResizeImage.resizeIfNeeded(
          (size * dpr).ceil(),
          null,
          const AssetImage('assets/about/sponsor_qr.png'),
        ),
        fit: BoxFit.cover,
        excludeFromSemantics: true,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final onPressed = this.onPressed;
    if (onPressed == null) {
      return Semantics(
        image: true,
        label: l10n.settingsAboutSponsorQrLabel,
        child: ClipRSuperellipse(
          borderRadius: AppRadius.all(AppCorner.md),
          child: ColoredBox(color: _fill, child: _image(context)),
        ),
      );
    }
    return Semantics(
      button: true,
      label: l10n.settingsAboutSponsorExpand,
      child: PressSurface(
        fill: _fill,
        shape: AppShape.all(AppCorner.md),
        clipsChild: true,
        onPressed: onPressed,
        child: _image(context),
      ),
    );
  }
}

class _AboutFeaturesSheet extends StatelessWidget {
  const _AboutFeaturesSheet();

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return PageScaffold(
      title: l10n.settingsAboutWhatTitle,
      body: _SheetBody(
        children: [
          generateSection(
            items: [
              DecorationListItem(
                leading: const GlyphIcon(AppGlyphs.puzzle),
                title: Text(l10n.settingsAboutFeaturePluginsTitle),
                subtitle: Text(l10n.settingsAboutFeaturePluginsBody),
              ),
              DecorationListItem(
                leading: const GlyphIcon(AppGlyphs.palette),
                title: Text(l10n.settingsAboutFeatureCanvasTitle),
                subtitle: Text(l10n.settingsAboutFeatureCanvasBody),
              ),
              DecorationListItem(
                leading: const GlyphIcon(HatuGlyphs.bot),
                title: Text(l10n.settingsAboutFeatureAiTitle),
                subtitle: Text(l10n.settingsAboutFeatureAiBody),
              ),
            ],
            last: true,
          ),
          _AboutSheetNote(text: l10n.settingsAboutFeatureFooter),
          _SheetCloseButton(label: l10n.uiClose),
        ],
      ),
    );
  }
}

class _AboutPrivacySheet extends StatelessWidget {
  const _AboutPrivacySheet();

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return PageScaffold(
      title: l10n.settingsAboutPrivacyTitle,
      body: _SheetBody(
        children: [
          generateSection(
            items: [
              DecorationListItem(
                leading: const GlyphIcon(AppGlyphs.devices),
                title: Text(l10n.settingsAboutPrivacyLocalTitle),
                subtitle: Text(l10n.settingsAboutPrivacyLocalBody),
              ),
              DecorationListItem(
                leading: const GlyphIcon(HatuGlyphs.cloud),
                title: Text(l10n.settingsAboutPrivacyNoServerTitle),
                subtitle: Text(l10n.settingsAboutPrivacyNoServerBody),
              ),
              DecorationListItem(
                leading: const GlyphIcon(AppGlyphs.search),
                title: Text(l10n.settingsAboutPrivacyRealtimeTitle),
                subtitle: Text(l10n.settingsAboutPrivacyRealtimeBody),
              ),
            ],
            last: true,
          ),
          _AboutSheetNote(text: l10n.settingsLogoutNotice),
          _SheetCloseButton(label: l10n.uiClose),
        ],
      ),
    );
  }
}

class _AboutThirdPartySheet extends StatelessWidget {
  const _AboutThirdPartySheet();

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return PageScaffold(
      // 紧凑 Sheet 的标题栏会丢弃 subtitle，故降级为正文首行可读说明，
      // 不修改 PageScaffold 的全局标题排版。
      title: l10n.settingsAboutThirdPartyTitle,
      body: _SheetBody(
        children: [
          Text(
            l10n.settingsAboutThirdPartyCaption,
            style: AppTextStyle.footnote
                .of(context)
                .copyWith(color: context.colorScheme.onSurfaceVariant),
          ),
          _AboutSheetNote(text: l10n.settingsAboutThirdPartyNote),
          generateSection(
            items: [
              DecorationListItem(
                leading: const GlyphIcon(AppGlyphs.dns),
                title: Text(l10n.settingsAboutThirdPartyDataTitle),
                subtitle: Text(l10n.settingsAboutThirdPartyDataBody),
              ),
              DecorationListItem(
                leading: const GlyphIcon(AppGlyphs.palette),
                title: Text(l10n.settingsAboutThirdPartyUiTitle),
                subtitle: Text(l10n.settingsAboutThirdPartyUiBody),
              ),
              DecorationListItem(
                leading: const GlyphIcon(HatuGlyphs.fileText),
                title: Text(l10n.settingsAboutThirdPartyRegistryTitle),
                subtitle: Text(l10n.settingsAboutThirdPartyRegistryBody),
              ),
            ],
            last: true,
          ),
          _SheetCloseButton(label: l10n.uiClose),
        ],
      ),
    );
  }
}

class _AboutUnofficialSheet extends StatelessWidget {
  const _AboutUnofficialSheet();

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return PageScaffold(
      title: l10n.settingsAboutUnofficialTitle,
      body: _SheetBody(
        children: [
          _AboutSheetNote(text: l10n.settingsAboutUnofficialSheetBody),
          _SheetCloseButton(label: l10n.uiClose),
        ],
      ),
    );
  }
}

class _AboutSponsorSheet extends ConsumerWidget {
  const _AboutSponsorSheet();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final sponsors = ref.watch(githubSponsorsProvider);
    return PageScaffold(
      title: l10n.settingsAboutSponsorSheetTitle,
      subtitle: l10n.settingsAboutSponsorSheetCaption,
      body: _SheetBody(
        children: [
          const Center(child: AboutSponsorQr(size: 240)),
          _AboutSponsorsCard(
            state: sponsors,
            onRefresh: () => ref.invalidate(githubSponsorsProvider),
          ),
          _AboutSheetNote(text: l10n.settingsAboutSponsorSheetNote),
          _SheetCloseButton(label: l10n.uiClose),
        ],
      ),
    );
  }
}

class _AboutSponsorsCard extends StatelessWidget {
  const _AboutSponsorsCard({required this.state, required this.onRefresh});

  final AsyncValue<AppSponsorsSnapshot> state;
  final VoidCallback onRefresh;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final colorScheme = context.colorScheme;
    final snapshot = state.value;
    return Card(
      key: const ValueKey('about-sponsors-card'),
      inert: true,
      radius: AppCorner.listGroup,
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 12,
        children: [
          Row(
            spacing: 12,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: 2,
                  children: [
                    Text(
                      l10n.settingsAboutSponsorsTitle,
                      style: AppTextStyle.body.of(context, emphasized: true),
                    ),
                    if (snapshot != null && snapshot.updatedAt.isNotEmpty)
                      Text(
                        l10n.settingsAboutSponsorsUpdatedAt(snapshot.updatedAt),
                        style: AppTextStyle.caption1
                            .of(context)
                            .copyWith(color: colorScheme.onSurfaceVariant),
                      ),
                  ],
                ),
              ),
              TonalButton(
                key: const ValueKey('about-sponsors-refresh'),
                size: TonalButtonSize.compact,
                glyph: AppGlyphs.refresh,
                label: l10n.settingsAboutSponsorsRefresh,
                onPressed: onRefresh,
              ),
            ],
          ),
          if (state.isLoading && snapshot == null)
            _AboutSponsorsStatus(
              key: const ValueKey('about-sponsors-loading'),
              glyph: null,
              title: l10n.settingsAboutSponsorsLoading,
            )
          else if (state.hasError && snapshot == null)
            _AboutSponsorsStatus(
              key: const ValueKey('about-sponsors-error'),
              glyph: AppGlyphs.warning,
              title: l10n.settingsAboutSponsorsError,
            )
          else if (snapshot != null && snapshot.sponsors.isEmpty)
            _AboutSponsorsEmpty(
              key: const ValueKey('about-sponsors-empty'),
              title: l10n.settingsAboutSponsorsEmptyTitle,
              body: l10n.settingsAboutSponsorsEmptyBody,
            )
          else if (snapshot != null)
            Column(
              spacing: 8,
              children: [
                for (final sponsor in snapshot.sponsors)
                  _AboutSponsorTile(
                    key: ValueKey('about-sponsor-entry-${sponsor.name}'),
                    sponsor: sponsor,
                  ),
              ],
            ),
        ],
      ),
    );
  }
}

class _AboutSponsorsStatus extends StatelessWidget {
  const _AboutSponsorsStatus({
    super.key,
    required this.glyph,
    required this.title,
  });

  final Glyph? glyph;
  final String title;

  @override
  Widget build(BuildContext context) {
    final colorScheme = context.colorScheme;
    final glyph = this.glyph;
    return Row(
      spacing: 10,
      children: [
        if (glyph == null)
          const ActivityIndicator()
        else
          GlyphIcon(glyph, size: 18, color: colorScheme.warning),
        Expanded(
          child: Text(
            title,
            style: AppTextStyle.footnote
                .of(context)
                .copyWith(color: colorScheme.onSurfaceVariant),
          ),
        ),
      ],
    );
  }
}

class _AboutSponsorsEmpty extends StatelessWidget {
  const _AboutSponsorsEmpty({
    super.key,
    required this.title,
    required this.body,
  });

  final String title;
  final String body;

  @override
  Widget build(BuildContext context) {
    final colorScheme = context.colorScheme;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 12,
      children: [
        DecoratedBox(
          decoration: ShapeDecoration(
            color: colorScheme.primary.withValues(alpha: 0.10),
            shape: AppShape.full,
          ),
          child: Padding(
            padding: const EdgeInsets.all(9),
            child: GlyphIcon(
              HatuGlyphs.heartPulse,
              size: 18,
              color: colorScheme.primary,
            ),
          ),
        ),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 3,
            children: [
              Text(
                title,
                style: AppTextStyle.subheadline.of(context, emphasized: true),
              ),
              Text(
                body,
                style: AppTextStyle.footnote
                    .of(context)
                    .copyWith(color: colorScheme.onSurfaceVariant),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _AboutSponsorTile extends StatelessWidget {
  const _AboutSponsorTile({super.key, required this.sponsor});

  final AppSponsor sponsor;

  @override
  Widget build(BuildContext context) {
    final colorScheme = context.colorScheme;
    final initial = String.fromCharCode(sponsor.name.runes.first);
    return DecoratedBox(
      decoration: ShapeDecoration(
        color: colorScheme.onSurface.withValues(alpha: 0.05),
        shape: AppShape.md,
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 10,
          children: [
            SizedBox.square(
              dimension: 34,
              child: DecoratedBox(
                decoration: ShapeDecoration(
                  color: colorScheme.primary.withValues(alpha: 0.10),
                  shape: AppShape.full,
                ),
                child: Center(
                  child: Text(
                    initial,
                    style: AppTextStyle.subheadline
                        .of(context, emphasized: true)
                        .copyWith(color: colorScheme.primary),
                  ),
                ),
              ),
            ),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 3,
                children: [
                  Row(
                    spacing: 8,
                    children: [
                      Flexible(
                        child: Text(
                          sponsor.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppTextStyle.subheadline.of(
                            context,
                            emphasized: true,
                          ),
                        ),
                      ),
                      if (sponsor.tier.isNotEmpty)
                        DecoratedBox(
                          decoration: ShapeDecoration(
                            color: colorScheme.primary.withValues(alpha: 0.10),
                            shape: AppShape.full,
                          ),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 7,
                              vertical: 2,
                            ),
                            child: Text(
                              sponsor.tier,
                              style: AppTextStyle.caption2
                                  .of(context, emphasized: true)
                                  .copyWith(color: colorScheme.primary),
                            ),
                          ),
                        ),
                    ],
                  ),
                  if (sponsor.note.isNotEmpty)
                    Text(
                      sponsor.note,
                      style: AppTextStyle.footnote.of(context),
                    ),
                  if (sponsor.date.isNotEmpty)
                    Text(
                      sponsor.date,
                      style: AppTextStyle.caption1
                          .of(context)
                          .copyWith(color: colorScheme.onSurfaceVariant),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SheetBody extends StatelessWidget {
  const _SheetBody({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) => ListView(
    padding: context.listInsets.page(
      top: context.contentTopPadding,
      bottom: 24 + _bottomSafeInset(context),
    ),
    children: [
      for (final child in children)
        Padding(padding: const EdgeInsets.only(bottom: 14), child: child),
    ],
  );
}

/// Sheet 内容底部要给系统导航栏留出安全区；弹层内部的 padding 可能已被
/// 路由消费，故与 viewPadding 取较大值。
double _bottomSafeInset(BuildContext context) =>
    math.max(context.bottomInset, MediaQuery.viewPaddingOf(context).bottom);

class _AboutSheetNote extends StatelessWidget {
  const _AboutSheetNote({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    final colorScheme = context.colorScheme;
    return Card(
      inert: true,
      radius: AppCorner.md,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      child: Text(
        text,
        style: AppTextStyle.footnote
            .of(context)
            .copyWith(color: colorScheme.onSurfaceVariant),
      ),
    );
  }
}

class _SheetCloseButton extends StatelessWidget {
  const _SheetCloseButton({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: double.infinity,
    child: FilledButton(
      onPressed: () => Navigator.of(context).pop(),
      child: Text(label),
    ),
  );
}
