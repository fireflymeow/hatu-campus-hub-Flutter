import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:prism_ui/context.dart';
import 'package:prism_ui/metrics.dart';
import 'package:prism_ui/scroll_behavior.dart';
import 'package:prism_ui/shape.dart';

import 'inherited.dart';
import 'sheet_navigator.dart';
import 'package:prism_ui/surface.dart';

class SheetDragHandle extends StatelessWidget {
  const SheetDragHandle({super.key});

  static const height = _topPadding + _thickness;

  static const _topPadding = 6.0;
  static const _thickness = 4.0;
  static const _width = 28.0;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: _topPadding),
      child: Container(
        alignment: Alignment.center,
        height: _thickness,
        width: _width,
        decoration: ShapeDecoration(
          color: context.colorScheme.onSurfaceVariant,
          shape: AppShape.all(_thickness / 2),
        ),
      ),
    );
  }
}

/// A drag handle, or its space, over [appBar], together exactly
/// [sheetAppBarHeight] tall.
class SheetToolBar extends StatelessWidget {
  const SheetToolBar({super.key, required this.appBar, this.dragHandle = true});

  static const _trailing =
      sheetAppBarHeight - SheetDragHandle.height - sheetToolbarHeight;

  final Widget appBar;
  final bool dragHandle;

  @override
  Widget build(BuildContext context) {
    final bar = Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        // A paged sheet holds its handle still over the pages it moves.
        dragHandle && !isSheetPage(context)
            ? const SheetDragHandle()
            : const SizedBox(height: SheetDragHandle.height),
        appBar,
        const SizedBox(height: _trailing),
      ],
    );
    return dragHandle
        ? GestureDetector(behavior: HitTestBehavior.opaque, child: bar)
        : bar;
  }
}

/// Fades the surface behind [child] toward its foot so content reads through,
/// easing out over [overhang] past the foot so neither the scrim nor its blur
/// shows an edge.
class FloatingHeader extends StatefulWidget {
  const FloatingHeader({
    super.key,
    required this.backgroundColor,
    this.fadeStart = 0.5,
    this.overhang = 0,
    required this.child,
  });

  static const _alpha = 0.88;
  static const _minFadeStart = 0.72;
  static final _blur = ui.ImageFilter.blur(sigmaX: 14, sigmaY: 14);
  static const _fadeSteps = 8;

  static final List<double> _fadeWeights = List<double>.unmodifiable([
    for (var i = 0; i <= _fadeSteps; i++)
      1 - Curves.easeInOut.transform(i / _fadeSteps),
  ]);

  static final _scrimShaderCache = <(Size, Color, double, double), ui.Shader>{};

  static List<double> _stopsFor(
    double height,
    double fadeStart,
    double overhang,
  ) {
    final start = height <= 0 ? 0.0 : (height - overhang) * fadeStart / height;
    return [
      0.0,
      for (var i = 0; i <= _fadeSteps; i++)
        start + (1 - start) * (i / _fadeSteps),
    ];
  }

  static ui.Shader _cachedScrimShader(
    Size size,
    Color backgroundColor,
    double fadeStart,
    double overhang,
  ) {
    final key = (size, backgroundColor, fadeStart, overhang);
    final cached = _scrimShaderCache[key];
    if (cached != null) {
      return cached;
    }
    if (_scrimShaderCache.length >= 16) {
      _scrimShaderCache.remove(_scrimShaderCache.keys.first);
    }
    final colors = <Color>[
      backgroundColor.withValues(alpha: _alpha),
      for (final weight in _fadeWeights)
        backgroundColor.withValues(alpha: _alpha * weight),
    ];
    final shader = ui.Gradient.linear(
      Offset(size.width / 2, 0),
      Offset(size.width / 2, size.height),
      colors,
      _stopsFor(size.height, fadeStart, overhang),
    );
    _scrimShaderCache[key] = shader;
    return shader;
  }

  final Color backgroundColor;
  final double fadeStart;
  final double overhang;
  final Widget child;

  @override
  State<FloatingHeader> createState() => _FloatingHeaderState();
}

class _FloatingHeaderState extends State<FloatingHeader> {
  @override
  Widget build(BuildContext context) {
    final effectiveFadeStart = math.max(
      widget.fadeStart,
      FloatingHeader._minFadeStart,
    );
    return Stack(
      clipBehavior: Clip.none,
      children: [
        Positioned(
          top: 0,
          left: 0,
          right: 0,
          bottom: -widget.overhang,
          child: IgnorePointer(
            child: Stack(
              fit: StackFit.expand,
              children: [
                Align(
                  alignment: Alignment.topCenter,
                  child: FractionallySizedBox(
                    heightFactor: effectiveFadeStart,
                    widthFactor: 1,
                    child: ClipRect(
                      child: BackdropFilter(
                        filter: FloatingHeader._blur,
                        child: const SizedBox.expand(),
                      ),
                    ),
                  ),
                ),
                CustomPaint(
                  painter: _FloatingHeaderScrimPainter(
                    backgroundColor: widget.backgroundColor,
                    fadeStart: effectiveFadeStart,
                    overhang: widget.overhang,
                  ),
                ),
              ],
            ),
          ),
        ),
        RepaintBoundary(child: widget.child),
      ],
    );
  }
}

class _FloatingHeaderScrimPainter extends CustomPainter {
  const _FloatingHeaderScrimPainter({
    required this.backgroundColor,
    required this.fadeStart,
    required this.overhang,
  });

  final Color backgroundColor;
  final double fadeStart;
  final double overhang;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) {
      return;
    }
    canvas.drawRect(
      Offset.zero & size,
      Paint()
        ..shader = FloatingHeader._cachedScrimShader(
          size,
          backgroundColor,
          fadeStart,
          overhang,
        ),
    );
  }

  @override
  bool shouldRepaint(_FloatingHeaderScrimPainter oldDelegate) =>
      oldDelegate.backgroundColor != backgroundColor ||
      oldDelegate.fadeStart != fadeStart ||
      oldDelegate.overhang != overhang;
}

/// Floats [header] over [body], fading it out so content reads through it
/// as it scrolls past; [footer] sits on its own surface.
class FloatingHeaderBody extends StatelessWidget {
  const FloatingHeaderBody({
    super.key,
    required this.backgroundColor,
    required this.header,
    required this.body,
    this.footer,
  });

  final Color backgroundColor;
  final Widget header;
  final Widget body;
  final Widget? footer;

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        ScrollConfiguration(
          behavior: const ShowBarScrollBehavior(),
          child: body,
        ),
        Positioned(
          top: 0,
          left: 0,
          right: 0,
          child: FloatingHeader(
            backgroundColor: backgroundColor,
            child: header,
          ),
        ),
        if (footer != null)
          Positioned(
            bottom: 0,
            left: 0,
            right: 0,
            child: SheetOverhangLift(
              child: Surface.transparent(child: footer!),
            ),
          ),
      ],
    );
  }
}

/// Holds its child clear of the part of the sheet that hangs below the screen
/// while the sheet is dragged below its shortest detent.
class SheetOverhangLift extends SingleChildRenderObjectWidget {
  const SheetOverhangLift({super.key, super.child});

  @override
  RenderObject createRenderObject(BuildContext context) {
    return _RenderSheetOverhangLift(overhang: SheetOverhangScope.of(context));
  }

  @override
  void updateRenderObject(BuildContext context, RenderObject renderObject) {
    (renderObject as _RenderSheetOverhangLift).overhang = SheetOverhangScope.of(
      context,
    );
  }
}

class _RenderSheetOverhangLift extends RenderTransform {
  _RenderSheetOverhangLift({required ValueListenable<double>? overhang})
    : _overhang = overhang,
      super(transform: Matrix4.identity(), transformHitTests: true) {
    _overhang?.addListener(_syncTransform);
  }

  ValueListenable<double>? _overhang;

  set overhang(ValueListenable<double>? value) {
    if (_overhang == value) {
      return;
    }
    _overhang?.removeListener(_syncTransform);
    _overhang = value;
    _overhang?.addListener(_syncTransform);
    _syncTransform();
  }

  @override
  void performLayout() {
    super.performLayout();
    _syncTransform();
  }

  @override
  void dispose() {
    _overhang?.removeListener(_syncTransform);
    super.dispose();
  }

  void _syncTransform() {
    transform = Matrix4.translationValues(0, -(_overhang?.value ?? 0), 0);
  }
}
