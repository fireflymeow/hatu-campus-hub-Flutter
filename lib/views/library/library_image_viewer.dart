import 'package:flutter/widgets.dart';
import 'package:hatucampushub/l10n/l10n.dart';
import 'package:hatucampushub/ui/icons/icons.dart';
import 'package:prism_ui/prism_ui.dart';

Future<void> openLibraryImageViewer(
  BuildContext context, {
  required String title,
  required ImageProvider image,
}) {
  return Navigator.of(context).push<void>(
    PageRouteBuilder<void>(
      opaque: true,
      fullscreenDialog: true,
      transitionDuration: context.motionDuration(
        const Duration(milliseconds: 200),
      ),
      reverseTransitionDuration: context.motionDuration(
        const Duration(milliseconds: 180),
      ),
      pageBuilder: (_, _, _) => LibraryImageViewer(title: title, image: image),
      transitionsBuilder: (_, animation, _, child) =>
          FadeTransition(opacity: animation, child: child),
    ),
  );
}

class LibraryImageViewer extends StatefulWidget {
  const LibraryImageViewer({
    super.key,
    required this.title,
    required this.image,
  });

  final String title;
  final ImageProvider image;

  @override
  State<LibraryImageViewer> createState() => _LibraryImageViewerState();
}

class _LibraryImageViewerState extends State<LibraryImageViewer> {
  static const _minScale = 1.0;
  static const _maxScale = 6.0;

  final _transform = TransformationController();
  final _scale = ValueNotifier<double>(1.0);
  var _closing = false;

  @override
  void initState() {
    super.initState();
    _transform.addListener(_syncScale);
  }

  @override
  void dispose() {
    _transform
      ..removeListener(_syncScale)
      ..dispose();
    _scale.dispose();
    super.dispose();
  }

  void _syncScale() {
    final next = _transform.value
        .getMaxScaleOnAxis()
        .clamp(_minScale, _maxScale)
        .toDouble();
    if ((next - _scale.value).abs() >= 0.005) {
      _scale.value = next;
    }
  }

  void _resetZoom() {
    _transform.value = Matrix4.identity();
  }

  void _close() {
    if (_closing || !mounted) return;
    _closing = true;
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final colorScheme = context.colorScheme;
    final viewer = GestureDetector(
      behavior: HitTestBehavior.translucent,
      onTap: _close,
      child: InteractiveViewer(
        transformationController: _transform,
        minScale: _minScale,
        maxScale: _maxScale,
        clipBehavior: Clip.none,
        child: Center(
          child: Image(
            image: widget.image,
            fit: BoxFit.contain,
            frameBuilder: (_, child, frame, wasSynchronouslyLoaded) {
              if (wasSynchronouslyLoaded || frame != null) {
                return child;
              }
              return const Center(child: ActivityIndicator());
            },
            errorBuilder: (_, _, _) => Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Text(
                  l10n.libraryAboutLoadingFallback,
                  textAlign: TextAlign.center,
                  style: AppTextStyle.subheadline
                      .of(context)
                      .copyWith(color: colorScheme.onSurfaceVariant),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    final closeButton = ElasticPress(
      child: AppBarActionButton(
        data: IconButtonData(
          glyph: Glyphs.close,
          tooltip: l10n.libraryImageClose,
          onPressed: _close,
        ),
      ),
    );

    return Surface(
      color: SurfaceLevel.page.colorOf(colorScheme),
      child: Stack(
        fit: StackFit.expand,
        children: [
          ValueListenableBuilder<double>(
            valueListenable: _scale,
            child: viewer,
            builder: (context, scale, child) {
              final percent = (scale * 100).round();
              return Semantics(
                label: l10n.libraryImageFullscreenSemantics(widget.title),
                value: l10n.libraryImageScalePercent(percent),
                onTapHint: l10n.libraryImageClose,
                child: child,
              );
            },
          ),
          PositionedDirectional(
            top: 0,
            start: 0,
            end: 0,
            child: SafeArea(
              bottom: false,
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 12,
                ),
                child: Row(
                  spacing: 12,
                  children: [
                    Expanded(
                      child: Card(
                        radius: AppCorner.full,
                        inert: true,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 8,
                        ),
                        child: Row(
                          spacing: 10,
                          children: [
                            Expanded(
                              child: Text(
                                widget.title,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: AppTextStyle.subheadline
                                    .of(context, emphasized: true)
                                    .copyWith(color: colorScheme.onSurface),
                              ),
                            ),
                            ValueListenableBuilder<double>(
                              valueListenable: _scale,
                              builder: (context, scale, _) {
                                final percent = (scale * 100).round();
                                return Text(
                                  l10n.libraryImageScalePercent(percent),
                                  style: AppTextStyle.footnote
                                      .of(context)
                                      .toTabular
                                      .copyWith(
                                        color: colorScheme.onSurfaceVariant,
                                      ),
                                );
                              },
                            ),
                          ],
                        ),
                      ),
                    ),
                    TonalButtonTheme(
                      glass: LiquidGlassScope.of(context),
                      child: ValueListenableBuilder<double>(
                        valueListenable: _scale,
                        child: closeButton,
                        builder: (context, scale, child) => Row(
                          mainAxisSize: MainAxisSize.min,
                          spacing: 8,
                          children: [
                            if (scale > 1.01)
                              ElasticPress(
                                child: AppBarActionButton(
                                  data: IconButtonData(
                                    glyph: AppGlyphs.reset,
                                    tooltip: l10n.uiReset,
                                    onPressed: _resetZoom,
                                  ),
                                ),
                              ),
                            child!,
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          PositionedDirectional(
            start: 16,
            end: 16,
            bottom: 0,
            child: IgnorePointer(
              child: SafeArea(
                top: false,
                child: Padding(
                  padding: const EdgeInsets.only(bottom: 16),
                  child: Center(
                    child: Card(
                      radius: AppCorner.full,
                      inert: true,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 6,
                      ),
                      child: Text(
                        l10n.libraryImageHint,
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
          ),
        ],
      ),
    );
  }
}
