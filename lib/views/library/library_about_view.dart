import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:hatucampushub/data/library/library_assets.dart';
import 'package:hatucampushub/l10n/l10n.dart';
import 'package:hatucampushub/ui/feedback/app_message.dart';
import 'package:hatucampushub/ui/icons/icons.dart';
import 'package:hatucampushub/ui/page/page_scaffold.dart';
import 'package:hatucampushub/views/library/library_image_viewer.dart';
import 'package:prism_ui/prism_ui.dart';

class LibraryAboutView extends StatelessWidget {
  const LibraryAboutView({super.key});

  // 三张本地资料图原尺寸均为 1242 × 1660。
  static const _posterAspectRatio = 1242 / 1660;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final sections = <(String title, String asset)>[
      (l10n.libraryAboutIntroduction, libraryIntroductionAsset),
      (l10n.libraryAboutLayout, libraryLayoutAsset),
      (l10n.libraryAboutOpeningHours, libraryOpeningHoursAsset),
    ];

    return PageScaffold(
      title: l10n.featureEntryLibraryAbout,
      iconActions: [
        IconButtonData(
          glyph: AppGlyphs.info,
          tooltip: l10n.featureEntryLibraryAbout,
          onPressed: () => showAppToast(
            context,
            l10n.libraryAboutImageZoomHint,
            level: BannerLevel.info,
          ),
        ),
      ],
      body: Builder(
        builder: (context) => ListView.builder(
          padding: context.listInsets.page(
            top: context.contentTopPadding,
            bottom: 24 + context.bottomInset,
          ),
          itemCount: sections.length,
          itemBuilder: (context, index) {
            final (title, asset) = sections[index];
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                ListHeader(title: title, atTop: index == 0),
                _AboutImageCard(title: title, asset: asset),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _AboutImageCard extends StatelessWidget {
  const _AboutImageCard({required this.title, required this.asset});

  final String title;
  final String asset;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final colorScheme = context.colorScheme;
    final insets = context.listInsets;
    final logicalWidth = (MediaQuery.sizeOf(context).width - insets.margin * 2)
        .clamp(1.0, double.infinity);
    final displayWidthPx =
        (logicalWidth * MediaQuery.devicePixelRatioOf(context)).ceil();
    final fullResProvider = AssetImage(asset);
    final previewProvider = ResizeImage.resizeIfNeeded(
      displayWidthPx,
      null,
      fullResProvider,
    );

    return Semantics(
      button: true,
      image: true,
      label: title,
      child: Card(
        radius: AppCorner.lg,
        onPressed: () => unawaited(
          openLibraryImageViewer(context, title: title, image: fullResProvider),
        ),
        child: AspectRatio(
          aspectRatio: LibraryAboutView._posterAspectRatio,
          child: Image(
            image: previewProvider,
            fit: BoxFit.contain,
            excludeFromSemantics: true,
            frameBuilder: (_, child, frame, wasSynchronouslyLoaded) {
              if (wasSynchronouslyLoaded || frame != null) {
                return child;
              }
              return const Center(child: ActivityIndicator());
            },
            errorBuilder: (_, _, _) => Center(
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Text(
                  l10n.libraryAboutLoadingFallback,
                  textAlign: TextAlign.center,
                  style: AppTextStyle.footnote
                      .of(context)
                      .copyWith(color: colorScheme.onSurfaceVariant),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
