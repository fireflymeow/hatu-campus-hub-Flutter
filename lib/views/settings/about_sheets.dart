import 'dart:math' as math;

import 'package:flutter/widgets.dart';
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

class _AboutSponsorSheet extends StatelessWidget {
  const _AboutSponsorSheet();

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return PageScaffold(
      title: l10n.settingsAboutSponsorSheetTitle,
      subtitle: l10n.settingsAboutSponsorSheetCaption,
      body: _SheetBody(
        children: [
          const Center(child: AboutSponsorQr(size: 240)),
          _AboutSheetNote(text: l10n.settingsAboutSponsorSheetNote),
          _SheetCloseButton(label: l10n.uiClose),
        ],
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
