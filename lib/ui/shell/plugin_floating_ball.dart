import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hatucampushub/data/plugins/extension_executor.dart';
import 'package:hatucampushub/data/plugins/plugin_manager.dart';
import 'package:hatucampushub/l10n/l10n.dart';
import 'package:hatucampushub/ui/icons/icons.dart';
import 'package:hatucampushub/ui/shell/destination.dart';
import 'package:hatucampushub/ui/shell/navigation_state.dart';
import 'package:prism_ui/prism_ui.dart';

class PluginFloatingBallOverlay extends ConsumerStatefulWidget {
  const PluginFloatingBallOverlay({super.key});

  @override
  ConsumerState<PluginFloatingBallOverlay> createState() =>
      _PluginFloatingBallOverlayState();
}

class _PluginFloatingBallOverlayState
    extends ConsumerState<PluginFloatingBallOverlay> {
  static const double _size = 52.0;
  static const double _margin = 16.0;

  double? _left;
  double? _top;
  bool _dragging = false;
  FloatingBallPosition? _lastPersisted;

  Future<void> _activate(ActiveExtensionItem item) {
    final destination = ref.read(currentDestinationProvider);
    final navContext = GlobalObjectKey(destination).currentContext ?? context;
    return PluginExtensionExecutor.execute(navContext, ref, item);
  }

  Widget _buildBallVisual(
    BuildContext context, {
    required Glyph glyph,
    required int itemCount,
    required String semanticLabel,
  }) {
    final colorScheme = context.colorScheme;
    return Semantics(
      button: true,
      label: semanticLabel,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          DecoratedBox(
            key: const ValueKey('plugin_floating_ball'),
            decoration: ShapeDecoration(
              color: colorScheme.primary.withValues(alpha: 0.92),
              shape: const CircleBorder(),
              shadows: [
                BoxShadow(
                  color: colorScheme.primary.withValues(alpha: 0.28),
                  blurRadius: 16,
                  offset: const Offset(0, 6),
                ),
              ],
            ),
            child: SizedBox(
              width: _size,
              height: _size,
              child: Center(
                child: GlyphIcon(glyph, size: 22, color: colorScheme.onPrimary),
              ),
            ),
          ),
          if (itemCount >= 2)
            Positioned(
              top: -4,
              right: -4,
              child: ExcludeSemantics(
                child: DecoratedBox(
                  decoration: ShapeDecoration(
                    color: colorScheme.error,
                    shape: AppShape.full,
                  ),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 5,
                      vertical: 1,
                    ),
                    child: Text(
                      '$itemCount',
                      style: AppTextStyle.caption1
                          .of(context, emphasized: true)
                          .toTabular
                          .copyWith(color: colorScheme.onError),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final onSchedule = ref.watch(
      currentDestinationProvider.select(
        (destination) => destination == AppDestination.schedule,
      ),
    );
    if (onSchedule) return const SizedBox.shrink();

    final items = ref.watch(floatingBallExtensionsProvider);
    if (items.isEmpty) return const SizedBox.shrink();

    final persisted = ref.watch(floatingBallPositionProvider);
    if (!_dragging && persisted != null && persisted != _lastPersisted) {
      _left = null;
      _top = null;
      _lastPersisted = persisted;
    }

    final mediaPadding = MediaQuery.paddingOf(context);
    final l10n = context.l10n;
    final singleItem = items.length == 1 ? items.single : null;
    final glyph = singleItem != null
        ? PluginExtensionExecutor.glyphFor(singleItem.spec.iconName)
        : AppGlyphs.appsList;
    final semanticLabel = singleItem != null
        ? singleItem.spec.label
        : l10n.pluginFloatingBallMultiSemantics(items.length);

    return LayoutBuilder(
      builder: (context, constraints) {
        final minX = _margin + mediaPadding.left;
        final maxX = math.max(
          minX,
          constraints.maxWidth - _size - _margin - mediaPadding.right,
        );
        final minY = mediaPadding.top + 88.0;
        final maxY = math.max(
          minY,
          constraints.maxHeight - mediaPadding.bottom - _size - 96.0,
        );
        final spanX = math.max(0.0, maxX - minX);
        final spanY = math.max(0.0, maxY - minY);

        final defaultX = persisted != null
            ? minX + spanX * persisted.xRatio.clamp(0.0, 1.0)
            : maxX;
        final defaultY = persisted != null
            ? minY + spanY * persisted.yRatio.clamp(0.0, 1.0)
            : (minY + spanY * 0.72);

        final currentX = (_left ?? defaultX).clamp(minX, maxX);
        final currentY = (_top ?? defaultY).clamp(minY, maxY);

        Widget buildInteractiveBall(VoidCallback onTap) => GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onTap,
          onPanStart: (_) => setState(() {
            _dragging = true;
            _left = currentX;
            _top = currentY;
          }),
          onPanUpdate: (details) => setState(() {
            _left = ((_left ?? currentX) + details.delta.dx).clamp(minX, maxX);
            _top = ((_top ?? currentY) + details.delta.dy).clamp(minY, maxY);
          }),
          onPanEnd: (_) {
            final draggedX = _left ?? currentX;
            final draggedY = (_top ?? currentY).clamp(minY, maxY);
            final centerX = draggedX + _size / 2;
            final snappedX = centerX < constraints.maxWidth / 2 ? minX : maxX;
            final xRatio = spanX <= 0
                ? 1.0
                : ((snappedX - minX) / spanX).clamp(0.0, 1.0);
            final yRatio = spanY <= 0
                ? 0.0
                : ((draggedY - minY) / spanY).clamp(0.0, 1.0);
            setState(() {
              _dragging = false;
              _left = snappedX;
              _top = draggedY;
              _lastPersisted = persisted;
            });
            unawaited(
              ref
                  .read(installedPluginsProvider.notifier)
                  .saveFloatingBallPosition(xRatio, yRatio),
            );
          },
          child: _buildBallVisual(
            context,
            glyph: glyph,
            itemCount: items.length,
            semanticLabel: semanticLabel,
          ),
        );

        final Widget ballWidget = singleItem != null
            ? buildInteractiveBall(() => unawaited(_activate(singleItem)))
            : PopupAnchor(
                targetBuilder: (open) => buildInteractiveBall(open),
                popupBuilder: (_) => PopupMenu(
                  items: [
                    for (final item in items)
                      PopupMenuItem(
                        label: item.spec.label,
                        glyph: PluginExtensionExecutor.glyphFor(
                          item.spec.iconName,
                        ),
                        onPressed: () => unawaited(_activate(item)),
                      ),
                  ],
                ),
              );

        return Stack(
          children: [
            AnimatedPositioned(
              duration: context.motionDuration(
                _dragging ? Duration.zero : const Duration(milliseconds: 220),
              ),
              curve: Curves.easeOutCubic,
              left: currentX,
              top: currentY,
              child: ballWidget,
            ),
          ],
        );
      },
    );
  }
}
