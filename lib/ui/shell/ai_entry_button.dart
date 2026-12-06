import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hatucampushub/l10n/l10n.dart';
import 'package:hatucampushub/ui/icons/icons.dart';
import 'package:prism_ui/prism_ui.dart';

/// 底部导航左侧独立圆形 AI 入口按钮，融合液态玻璃与微弱呼吸光环反馈。
class AiStandaloneOrbButton extends ConsumerStatefulWidget {
  const AiStandaloneOrbButton({
    super.key,
    required this.onPressed,
    this.isOpen = false,
    this.isGenerating = false,
    this.size,
    this.compactLabel = false,
    this.docked = false,
  });

  final VoidCallback onPressed;
  final bool isOpen;
  final bool isGenerating;
  final double? size;
  final bool compactLabel;
  final bool docked;

  @override
  ConsumerState<AiStandaloneOrbButton> createState() =>
      _AiStandaloneOrbButtonState();
}

class _AiStandaloneOrbButtonState extends ConsumerState<AiStandaloneOrbButton>
    with SingleTickerProviderStateMixin {
  late final AnimationController _breathController;
  var _pressed = false;
  var _playedEntranceBreath = false;
  var _isRepeating = false;

  @override
  void initState() {
    super.initState();
    _breathController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    )..addStatusListener(_onBreathStatus);
  }

  void _onBreathStatus(AnimationStatus status) {
    if (!mounted) return;
    if (status == AnimationStatus.completed &&
        !widget.isGenerating &&
        !widget.isOpen &&
        TickerMode.valuesOf(context).enabled &&
        !context.disableAnimations) {
      unawaited(_breathController.reverse());
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _syncTicker();
  }

  @override
  void didUpdateWidget(AiStandaloneOrbButton oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.isOpen != widget.isOpen ||
        oldWidget.isGenerating != widget.isGenerating) {
      _syncTicker();
    }
  }

  void _syncTicker() {
    final canAnimate =
        TickerMode.valuesOf(context).enabled && !context.disableAnimations;
    if (!canAnimate || widget.isOpen) {
      _isRepeating = false;
      if (_breathController.isAnimating) {
        _breathController.stop();
      }
      _breathController.value = 0;
      return;
    }
    if (widget.isGenerating) {
      if (!_isRepeating) {
        _isRepeating = true;
        unawaited(_breathController.repeat(reverse: true));
      }
      return;
    }
    _isRepeating = false;
    if (!_playedEntranceBreath) {
      _playedEntranceBreath = true;
      unawaited(_breathController.forward(from: 0));
      return;
    }
    if (_breathController.isAnimating && _breathController.value > 0) {
      unawaited(_breathController.reverse());
    }
  }

  @override
  void dispose() {
    _breathController
      ..removeStatusListener(_onBreathStatus)
      ..dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = context.colorScheme;
    final l10n = context.l10n;
    final orbSize = widget.size ?? NavigationDock.heightOf(context);
    final useGlass = LiquidGlassScope.of(context);
    final activeHighlight = widget.isOpen || widget.isGenerating;

    final content = Center(
      child: widget.compactLabel
          ? GlyphIcon(AppGlyphs.sparkle, size: 22, color: colorScheme.primary)
          : Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                GlyphIcon(
                  AppGlyphs.sparkle,
                  size: 20,
                  color: colorScheme.primary,
                ),
                Text(
                  l10n.aiHubOrbLabel,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTextStyle.caption2
                      .of(context, emphasized: true)
                      .copyWith(color: colorScheme.primary),
                ),
              ],
            ),
    );

    return Semantics(
      container: true,
      excludeSemantics: true,
      button: true,
      selected: widget.isOpen,
      label: l10n.aiHubEntrySemantic,
      child: SizedBox(
        width: orbSize,
        height: orbSize,
        child: ElasticPress(
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: widget.onPressed,
            onTapDown: (_) => setState(() => _pressed = true),
            onTapUp: (_) => setState(() => _pressed = false),
            onTapCancel: () => setState(() => _pressed = false),
            child: AnimatedBuilder(
              animation: _breathController,
              builder: (context, child) {
                final glowAlpha = activeHighlight
                    ? 0.56
                    : 0.16 + 0.16 * _breathController.value;
                final borderWidth = activeHighlight ? 1.8 : 1.0;
                final glowRing = DecoratedBox(
                  decoration: ShapeDecoration(
                    shape: AppShape.full.copyWith(
                      side: BorderSide(
                        color: colorScheme.primary.withValues(alpha: glowAlpha),
                        width: borderWidth,
                      ),
                    ),
                    shadows: activeHighlight
                        ? [
                            BoxShadow(
                              color: colorScheme.primary.withValues(
                                alpha: 0.24,
                              ),
                              blurRadius: 14,
                            ),
                          ]
                        : null,
                  ),
                  child: child,
                );

                if (widget.docked) {
                  return DecoratedBox(
                    decoration: ShapeDecoration(
                      color: SurfaceLevel.floatingOf(colorScheme).next
                          .colorOf(colorScheme),
                      shape: AppShape.full,
                    ),
                    child: glowRing,
                  );
                }

                if (useGlass) {
                  return LiquidGlass(
                    style: LiquidGlassStyle.pill(colorScheme),
                    shadows: dockShadows(colorScheme),
                    pressed: _pressed,
                    child: glowRing,
                  );
                }

                return DecoratedBox(
                  decoration: ShapeDecoration(
                    color: SurfaceLevel.floatingOf(colorScheme)
                        .colorOf(colorScheme),
                    shape: AppShape.full,
                    shadows: dockShadows(colorScheme),
                  ),
                  child: glowRing,
                );
              },
              child: content,
            ),
          ),
        ),
      ),
    );
  }
}

/// 桌面与平板侧栏底部的 AI 入口按钮，跟随侧栏展开/收起状态自适应。
class AiSidebarEntryButton extends StatelessWidget {
  const AiSidebarEntryButton({
    super.key,
    required this.expanded,
    required this.onPressed,
    this.isOpen = false,
    this.isGenerating = false,
  });

  final bool expanded;
  final VoidCallback onPressed;
  final bool isOpen;
  final bool isGenerating;

  @override
  Widget build(BuildContext context) {
    final colorScheme = context.colorScheme;
    final l10n = context.l10n;
    final highlighted = isOpen || isGenerating;
    final iconColor = highlighted
        ? colorScheme.primary
        : colorScheme.onSurfaceVariant;

    return Semantics(
      container: true,
      excludeSemantics: true,
      button: true,
      selected: isOpen,
      label: l10n.aiHubEntrySemantic,
      child: Align(
        alignment: expanded
            ? AlignmentDirectional.centerStart
            : Alignment.center,
        child: Card(
          shape: AppShape.full,
          isSelected: highlighted,
          onPressed: onPressed,
          padding: expanded
              ? const EdgeInsets.symmetric(horizontal: 12, vertical: 10)
              : EdgeInsets.zero,
          child: expanded
              ? Row(
                  spacing: 10,
                  children: [
                    GlyphIcon(AppGlyphs.sparkle, size: 18, color: iconColor),
                    Expanded(
                      child: Text(
                        l10n.aiHubEntryLabel,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTextStyle.subheadline
                            .of(context, emphasized: highlighted)
                            .copyWith(
                              color: highlighted
                                  ? colorScheme.primary
                                  : colorScheme.onSurface,
                            ),
                      ),
                    ),
                  ],
                )
              : SizedBox(
                  width: 40,
                  height: 40,
                  child: Center(
                    child: GlyphIcon(
                      AppGlyphs.sparkle,
                      size: 20,
                      color: iconColor,
                    ),
                  ),
                ),
        ),
      ),
    );
  }
}
