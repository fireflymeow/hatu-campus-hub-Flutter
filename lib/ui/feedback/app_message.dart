import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:prism_ui/prism_ui.dart';

/// 轻量底部浮层 Toast 展示入口。
void showAppToast(
  BuildContext context,
  String text, {
  BannerLevel level = BannerLevel.info,
  Duration? duration,
}) {
  final trimmed = text.trim();
  if (trimmed.isEmpty) return;
  final overlay = Overlay.maybeOf(context, rootOverlay: true);
  if (overlay == null) return;
  _AppToastController.show(
    overlay,
    trimmed,
    level: level,
    duration:
        duration ??
        switch (level) {
          BannerLevel.error => const Duration(milliseconds: 3200),
          BannerLevel.warning => const Duration(milliseconds: 2800),
          BannerLevel.success ||
          BannerLevel.info => const Duration(milliseconds: 2200),
        },
  );
}

abstract final class _AppToastController {
  static OverlayEntry? _activeEntry;
  static VoidCallback? _activeRemover;
  static Timer? _timer;

  static void show(
    OverlayState overlay,
    String text, {
    required BannerLevel level,
    required Duration duration,
  }) {
    _timer?.cancel();
    _timer = null;
    _activeRemover?.call();
    _activeRemover = null;
    _activeEntry = null;

    final dismissKey = GlobalKey<_ToastOverlayWidgetState>();
    var removed = false;
    late final OverlayEntry entry;
    void removeSafely() {
      if (removed) return;
      removed = true;
      if (identical(_activeEntry, entry)) {
        _activeEntry = null;
        _activeRemover = null;
      }
      if (entry.mounted) {
        entry.remove();
      }
    }

    entry = OverlayEntry(
      builder: (_) => _ToastOverlayWidget(
        key: dismissKey,
        text: text,
        level: level,
        onDismissed: removeSafely,
      ),
    );
    _activeEntry = entry;
    _activeRemover = removeSafely;
    overlay.insert(entry);

    _timer = Timer(duration, () {
      if (!identical(_activeEntry, entry)) return;
      final state = dismissKey.currentState;
      if (state != null && state.mounted) {
        state.dismiss();
      } else {
        removeSafely();
      }
    });
  }
}

class _ToastOverlayWidget extends StatefulWidget {
  const _ToastOverlayWidget({
    super.key,
    required this.text,
    required this.level,
    required this.onDismissed,
  });

  final String text;
  final BannerLevel level;
  final VoidCallback onDismissed;

  @override
  State<_ToastOverlayWidget> createState() => _ToastOverlayWidgetState();
}

class _ToastOverlayWidgetState extends State<_ToastOverlayWidget>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 200),
    reverseDuration: const Duration(milliseconds: 160),
  );
  late final Animation<double> _opacity = CurvedAnimation(
    parent: _controller,
    curve: Curves.easeOutCubic,
    reverseCurve: Curves.easeInCubic,
  );
  late final Animation<double> _scale = Tween<double>(begin: 0.94, end: 1.0)
      .animate(
        CurvedAnimation(
          parent: _controller,
          curve: Curves.easeOutBack,
          reverseCurve: Curves.easeIn,
        ),
      );
  var _dismissing = false;

  @override
  void initState() {
    super.initState();
    unawaited(_controller.forward());
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // 减少动画时入场与退场都直接呈现终态，自动驻留时长不受影响。
    final instant = context.disableAnimations;
    _controller
      ..duration = instant ? Duration.zero : const Duration(milliseconds: 200)
      ..reverseDuration = instant
          ? Duration.zero
          : const Duration(milliseconds: 160);
    if (instant && !_dismissing) {
      _controller.value = 1;
    }
  }

  void dismiss() {
    if (_dismissing) return;
    _dismissing = true;
    unawaited(
      _controller.reverse().whenComplete(() {
        if (mounted) widget.onDismissed();
      }),
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Color _accentFor(ColorScheme scheme) => switch (widget.level) {
    BannerLevel.success => scheme.success,
    BannerLevel.warning => scheme.warning,
    BannerLevel.error => scheme.error,
    BannerLevel.info => scheme.primary,
  };

  @override
  Widget build(BuildContext context) {
    final colorScheme = context.colorScheme;
    final dark = colorScheme.brightness == Brightness.dark;
    final bg = dark
        ? colorScheme.surfaceContainerHighest.withValues(alpha: 0.94)
        : colorScheme.inverseSurface.withValues(alpha: 0.92);
    final fg = dark ? colorScheme.onSurface : colorScheme.onInverseSurface;
    final viewPadding = MediaQuery.viewPaddingOf(context);
    final viewInsets = MediaQuery.viewInsetsOf(context);
    final bottomOffset =
        (viewInsets.bottom > 0
                ? viewInsets.bottom + 20
                : viewPadding.bottom + 84)
            .toDouble();

    return Positioned.fill(
      child: IgnorePointer(
        child: Align(
          alignment: Alignment.bottomCenter,
          child: Padding(
            padding: EdgeInsets.fromLTRB(24, 0, 24, bottomOffset),
            child: FadeTransition(
              opacity: _opacity,
              child: ScaleTransition(
                scale: _scale,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 420),
                  child: DecoratedBox(
                    decoration: ShapeDecoration(
                      color: bg,
                      shape: AppShape.full,
                      shadows: [
                        BoxShadow(
                          color: colorScheme.shadow.withValues(alpha: 0.16),
                          blurRadius: 18,
                          offset: const Offset(0, 6),
                        ),
                      ],
                    ),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 11,
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        spacing: 8,
                        children: [
                          Container(
                            width: 7,
                            height: 7,
                            decoration: BoxDecoration(
                              color: _accentFor(colorScheme),
                              shape: BoxShape.circle,
                            ),
                          ),
                          Flexible(
                            child: Text(
                              widget.text,
                              textAlign: TextAlign.center,
                              style: AppTextStyle.footnote
                                  .of(context, emphasized: true)
                                  .copyWith(color: fg),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
