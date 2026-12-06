import 'dart:math' as math;

import 'package:flutter/widgets.dart';
import 'package:hatucampushub/ui/icons/icons.dart';
import 'package:prism_ui/prism_ui.dart';

double _unit(double value) => value.clamp(0.0, 1.0).toDouble();

double _segment(double t, double start, double end) =>
    _unit((t - start) / (end - start));

double _ease(double t) => Curves.easeOutCubic.transform(_unit(t));

double _back(double t) => Curves.easeOutBack.transform(_unit(t));

({Glyph glyph, GlyphMotion motion}) timetableAnimationPreviewGlyph(
  String key,
) => switch (key) {
  'sharedAxis' || 'directionalPage' => (
    glyph: HatuGlyphs.arrowRight,
    motion: GlyphMotion.arrowRight,
  ),
  'columnDomino' || 'axisGrowth' || 'timelineRelay' => (
    glyph: HatuGlyphs.calendarDays,
    motion: GlyphMotion.calendarDays,
  ),
  'springDepth' || 'elasticParallax' || 'containerTransform' => (
    glyph: HatuGlyphs.fileText,
    motion: GlyphMotion.fileText,
  ),
  'magneticFlip' ||
  'tearCalendar' => (glyph: HatuGlyphs.history, motion: GlyphMotion.history),
  'staggerSlide' || 'blindFold' => (
    glyph: HatuGlyphs.clipboardCheck,
    motion: GlyphMotion.clipboardCheck,
  ),
  'liquidReveal' || 'liquidPill' => (
    glyph: HatuGlyphs.heartPulse,
    motion: GlyphMotion.heartPulse,
  ),
  _ => (glyph: HatuGlyphs.calendarDays, motion: GlyphMotion.calendarDays),
};

/// 课表动画选项的微型预览。打开对话框时播放一次，轻触缩略图可重播。
class TimetableAnimationPreview extends StatefulWidget {
  const TimetableAnimationPreview({
    super.key,
    required this.animationKey,
    this.size = 58,
  });

  final String animationKey;
  final double size;

  @override
  State<TimetableAnimationPreview> createState() =>
      _TimetableAnimationPreviewState();
}

class _TimetableAnimationPreviewState extends State<TimetableAnimationPreview>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1500),
  );

  bool _started = false;

  /// 预览连续播放必须同时受离屏 TickerMode 与系统减少动画门控。
  bool get _playbackEnabled =>
      TickerMode.valuesOf(context).enabled &&
      !MediaQuery.disableAnimationsOf(context);

  AnimationController get debugController => _controller;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final enabled =
        TickerMode.valuesOf(context).enabled &&
        !MediaQuery.disableAnimationsOf(context);
    if (!enabled) {
      _controller
        ..stop()
        ..value = 0.68;
      return;
    }
    if (_started && _controller.isAnimating) return;
    _started = true;
    _controller.repeat(reverse: true);
  }

  void _replay() {
    final enabled =
        TickerMode.valuesOf(context).enabled &&
        !MediaQuery.disableAnimationsOf(context);
    if (!enabled) return;
    _controller
      ..stop()
      ..value = 0
      ..repeat(reverse: true);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final disabled = !_playbackEnabled;
    final previewGlyph = timetableAnimationPreviewGlyph(widget.animationKey);
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: disabled ? null : _replay,
      child: SizedBox.square(
        dimension: widget.size,
        child: AnimatedBuilder(
          animation: _controller,
          builder: (context, _) {
            final t = disabled ? 0.68 : _controller.value;
            return CustomPaint(
              painter: _TimetableAnimationPreviewPainter(
                animationKey: widget.animationKey,
                t: t,
                surface: context.colorScheme.surfaceContainerHigh,
                line: context.colorScheme.outlineVariant,
                primary: context.colorScheme.primary,
                secondary: context.colorScheme.secondary,
                onSurface: context.colorScheme.onSurfaceVariant,
              ),
              child: Align(
                alignment: AlignmentDirectional.bottomEnd,
                child: Padding(
                  padding: const EdgeInsets.all(3),
                  child: MotionGlyph(
                    glyph: previewGlyph.glyph,
                    motion: previewGlyph.motion,
                    progress: t,
                    size: 12,
                    color: context.colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

class _TimetableAnimationPreviewPainter extends CustomPainter {
  const _TimetableAnimationPreviewPainter({
    required this.animationKey,
    required this.t,
    required this.surface,
    required this.line,
    required this.primary,
    required this.secondary,
    required this.onSurface,
  });

  final String animationKey;
  final double t;
  final Color surface;
  final Color line;
  final Color primary;
  final Color secondary;
  final Color onSurface;

  @override
  void paint(Canvas canvas, Size size) {
    final frame = Offset.zero & size;
    final radius = AppRadius.all(AppCorner.sm);
    canvas.drawRRect(
      radius.toRRect(frame.deflate(1)),
      Paint()..color = surface,
    );
    canvas.save();
    canvas.clipRRect(radius.toRRect(frame.deflate(1)));
    final content = frame.deflate(6);
    switch (animationKey) {
      case 'sharedAxis':
        _sharedAxis(canvas, content);
      case 'columnDomino':
        _columns(canvas, content, wave: true);
      case 'springDepth':
        _springDepth(canvas, content);
      case 'magneticFlip':
        _magneticFlip(canvas, content);
      case 'elasticParallax':
        _elasticParallax(canvas, content);
      case 'axisGrowth':
        _axisGrowth(canvas, content);
      case 'staggerSlide':
        _staggerSlide(canvas, content);
      case 'blindFold':
        _blindFold(canvas, content);
      case 'liquidReveal':
        _liquidReveal(canvas, content);
      case 'directionalPage':
        _directionalPage(canvas, content);
      case 'liquidPill':
        _liquidPill(canvas, content);
      case 'timelineRelay':
        _timelineRelay(canvas, content);
      case 'tearCalendar':
        _tearCalendar(canvas, content);
      case 'containerTransform':
        _containerTransform(canvas, content);
    }
    canvas.restore();
    canvas.drawRRect(
      radius.toRRect(frame.deflate(1)),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1
        ..color = line.withValues(alpha: 0.75),
    );
  }

  void _card(Canvas canvas, Rect rect, Color color, [double alpha = 1]) {
    canvas.drawRRect(
      AppRadius.all(AppCorner.xs).toRRect(rect),
      Paint()..color = color.withValues(alpha: color.a * alpha),
    );
  }

  void _grid(
    Canvas canvas,
    Rect rect, {
    required double Function(int row, int column) alpha,
    required Offset Function(int row, int column) offset,
    double scale = 1,
  }) {
    const columns = 4;
    const rows = 3;
    const gap = 2.0;
    final w = (rect.width - gap * (columns - 1)) / columns;
    final h = (rect.height - gap * (rows - 1)) / rows;
    for (var row = 0; row < rows; row++) {
      for (var column = 0; column < columns; column++) {
        final a = alpha(row, column);
        if (a <= 0) continue;
        final base = Rect.fromLTWH(
          rect.left + column * (w + gap),
          rect.top + row * (h + gap),
          w,
          h,
        );
        final shift = offset(row, column);
        final center = base.center + shift;
        final scaled = Rect.fromCenter(
          center: center,
          width: w * scale,
          height: h * scale,
        );
        final accent = (row + column) % 5 == 0;
        _card(
          canvas,
          scaled,
          accent ? primary : onSurface,
          a * (accent ? 0.92 : 0.22),
        );
      }
    }
  }

  void _sharedAxis(Canvas canvas, Rect rect) {
    final e = _ease(t);
    final outgoing = rect.shift(Offset(-rect.width * 0.72 * e, 0));
    final incoming = rect.shift(Offset(rect.width * 0.72 * (1 - e), 0));
    canvas.save();
    canvas.clipRect(rect.inflate(2));
    _grid(
      canvas,
      outgoing,
      alpha: (_, _) => 1 - e * 0.75,
      offset: (_, _) => Offset.zero,
    );
    _grid(
      canvas,
      incoming,
      alpha: (_, _) => 0.25 + e * 0.75,
      offset: (_, _) => Offset.zero,
    );
    canvas.restore();
    final arrowY = rect.center.dy;
    final arrowPaint = Paint()
      ..color = primary
      ..strokeWidth = 1.8
      ..strokeCap = StrokeCap.round;
    final x = rect.left + rect.width * (0.2 + 0.6 * e);
    canvas.drawLine(Offset(x - 5, arrowY), Offset(x + 5, arrowY), arrowPaint);
    canvas.drawLine(
      Offset(x + 1, arrowY - 4),
      Offset(x + 5, arrowY),
      arrowPaint,
    );
    canvas.drawLine(
      Offset(x + 1, arrowY + 4),
      Offset(x + 5, arrowY),
      arrowPaint,
    );
  }

  void _columns(Canvas canvas, Rect rect, {required bool wave}) {
    _grid(
      canvas,
      rect,
      alpha: (row, column) => _segment(t, column * 0.09 + row * 0.035, 0.78),
      offset: (row, column) {
        final p = _back(_segment(t, column * 0.09 + row * 0.035, 0.78));
        return Offset(0, (1 - p) * (wave ? 13 : 8));
      },
    );
  }

  void _springDepth(Canvas canvas, Rect rect) {
    final p = _back(t);
    final backScale = 1 - 0.16 * p;
    _grid(
      canvas,
      rect,
      scale: backScale,
      alpha: (_, _) => 0.16 + 0.28 * (1 - p),
      offset: (_, _) => Offset(0, -5 * p),
    );
    final foreground = Rect.fromCenter(
      center: rect.center + Offset(0, (1 - p) * 11),
      width: rect.width * (0.52 + 0.4 * p),
      height: rect.height * (0.46 + 0.42 * p),
    );
    _card(canvas, foreground, primary, 0.88);
    _card(canvas, foreground.deflate(5).alignTop(3), surface, 0.35);
  }

  void _magneticFlip(Canvas canvas, Rect rect) {
    _grid(
      canvas,
      rect,
      alpha: (row, column) =>
          _segment(t, column * 0.08, 0.82) < 0.5 ? 0.25 : 0.9,
      offset: (_, _) => Offset.zero,
      scale: 1,
    );
    for (var column = 0; column < 4; column++) {
      final local = _segment(t, column * 0.09, 0.84);
      final angle = local * math.pi;
      final widthFactor = math.cos(angle).abs().clamp(0.08, 1.0);
      final x = rect.left + rect.width * (column + 0.5) / 4;
      final card = Rect.fromCenter(
        center: Offset(x, rect.center.dy),
        width: rect.width / 4.7 * widthFactor,
        height: rect.height * 0.72,
      );
      _card(canvas, card, column.isEven ? primary : secondary, 0.64);
    }
  }

  void _elasticParallax(Canvas canvas, Rect rect) {
    final p = _back(t);
    for (var layer = 0; layer < 3; layer++) {
      final dx = (1 - p) * (8 + layer * 8);
      final alpha = 0.14 + layer * 0.18;
      _grid(
        canvas,
        rect.shift(Offset(dx, layer * 1.6)),
        alpha: (_, _) => alpha,
        offset: (_, _) => Offset(0, (1 - p) * layer * 2),
      );
    }
  }

  void _axisGrowth(Canvas canvas, Rect rect) {
    final axisX = rect.left + 8;
    final axisPaint = Paint()
      ..color = primary
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(
      Offset(axisX, rect.top),
      Offset(axisX, rect.top + rect.height * _ease(t)),
      axisPaint,
    );
    for (var row = 0; row < 4; row++) {
      final local = _segment(t, row * 0.13, 0.9);
      final y = rect.top + rect.height * (row + 0.5) / 4;
      canvas.drawCircle(Offset(axisX, y), 2.5, Paint()..color = primary);
      if (local <= 0) continue;
      final card = Rect.fromLTWH(
        axisX + 6,
        y - 4,
        (rect.right - axisX - 8) * _ease(local),
        8,
      );
      _card(canvas, card, row == 1 ? primary : onSurface, row == 1 ? 0.9 : 0.3);
    }
  }

  void _staggerSlide(Canvas canvas, Rect rect) {
    const rows = 4;
    for (var row = 0; row < rows; row++) {
      final local = _back(_segment(t, row * 0.12, 0.9));
      final h = rect.height / rows - 2;
      final y = rect.top + row * (h + 2);
      final item = Rect.fromLTWH(
        rect.left + (1 - local) * rect.width * 0.5,
        y,
        rect.width * 0.78,
        h,
      );
      _card(
        canvas,
        item,
        row == 2 ? primary : onSurface,
        row == 2 ? 0.9 : 0.28,
      );
    }
  }

  void _blindFold(Canvas canvas, Rect rect) {
    const rows = 6;
    final h = rect.height / rows;
    for (var row = 0; row < rows; row++) {
      final local = _back(_segment(t, row * 0.07, 0.88));
      final item = Rect.fromLTWH(
        rect.left,
        rect.top + row * h + h * (1 - local) / 2,
        rect.width,
        math.max(1, (h - 1) * local),
      );
      _card(
        canvas,
        item,
        row == 2 ? primary : onSurface,
        row == 2 ? 0.9 : 0.27,
      );
    }
  }

  void _liquidReveal(Canvas canvas, Rect rect) {
    final progress = _ease(t);
    final edge = rect.left + rect.width * progress;
    final path = Path()..moveTo(rect.left, rect.top);
    for (var i = 0; i <= 16; i++) {
      final y = rect.top + rect.height * i / 16;
      final wave = math.sin(i / 16 * math.pi * 3 + t * math.pi) * 2.4;
      path.lineTo(edge + wave, y);
    }
    path
      ..lineTo(rect.left, rect.bottom)
      ..close();
    canvas.save();
    canvas.clipPath(path);
    _grid(canvas, rect, alpha: (_, _) => 1, offset: (_, _) => Offset.zero);
    canvas.restore();
    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.4
        ..color = primary,
    );
  }

  void _directionalPage(Canvas canvas, Rect rect) {
    final p = _ease(t);
    _grid(
      canvas,
      rect.shift(Offset(-rect.width * p, 0)),
      alpha: (_, _) => 0.35 * (1 - p),
      offset: (_, _) => Offset.zero,
    );
    _grid(
      canvas,
      rect.shift(Offset(rect.width * (1 - p), 0)),
      alpha: (_, _) => 1,
      offset: (_, _) => Offset.zero,
    );
  }

  void _liquidPill(Canvas canvas, Rect rect) {
    _grid(canvas, rect, alpha: (_, _) => 0.22, offset: (_, _) => Offset.zero);
    final p = _back(t);
    final pill = Rect.fromCenter(
      center: rect.center,
      width: rect.width * (0.28 + 0.72 * p),
      height: rect.height * (0.24 + 0.58 * p),
    );
    canvas.save();
    canvas.clipRRect(AppRadius.all(AppCorner.full).toRRect(pill));
    _grid(canvas, rect, alpha: (_, _) => 1, offset: (_, _) => Offset.zero);
    canvas.restore();
    canvas.drawRRect(
      AppRadius.all(AppCorner.full).toRRect(pill),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.4
        ..color = primary,
    );
  }

  void _timelineRelay(Canvas canvas, Rect rect) {
    final x = rect.left + 7;
    final paint = Paint()
      ..color = line
      ..strokeWidth = 1.5;
    canvas.drawLine(Offset(x, rect.top), Offset(x, rect.bottom), paint);
    const count = 4;
    for (var i = 0; i < count; i++) {
      final local = _segment(t, i * 0.18, 0.95);
      final active = _segment(t, i * 0.18, (i + 1) * 0.18);
      final y = rect.top + rect.height * (i + 0.5) / count;
      final radius = 2 + active * 2.2;
      canvas.drawCircle(Offset(x, y), radius, Paint()..color = primary);
      final cardWidth = (rect.width - 13) * _ease(local);
      if (cardWidth > 1) {
        _card(
          canvas,
          Rect.fromLTWH(x + 6, y - 4, cardWidth, 8),
          i == 1 ? primary : onSurface,
          i == 1 ? 0.85 : 0.28,
        );
      }
    }
  }

  void _tearCalendar(Canvas canvas, Rect rect) {
    final p = _ease(t);
    _grid(
      canvas,
      rect,
      alpha: (_, _) => 0.25 + 0.6 * p,
      offset: (_, _) => Offset.zero,
    );
    final sheet = rect.deflate(2);
    final pivot = sheet.topCenter;
    canvas.save();
    canvas.translate(pivot.dx, pivot.dy);
    canvas.rotate(-0.42 * p);
    canvas.translate(-pivot.dx + rect.width * 0.18 * p, -pivot.dy - 4 * p);
    _card(canvas, sheet, primary, 0.78 * (1 - p * 0.6));
    final tearY = sheet.top + sheet.height * 0.35;
    final tearPaint = Paint()
      ..color = surface
      ..strokeWidth = 1.5;
    canvas.drawLine(
      Offset(sheet.left, tearY),
      Offset(sheet.right, tearY + 5),
      tearPaint,
    );
    canvas.restore();
  }

  void _containerTransform(Canvas canvas, Rect rect) {
    final p = _back(t);
    final expanded = Rect.fromCenter(
      center: rect.center,
      width: rect.width * (0.28 + 0.72 * p),
      height: rect.height * (0.18 + 0.74 * p),
    );
    _grid(canvas, rect, alpha: (_, _) => 0.18, offset: (_, _) => Offset.zero);
    _card(canvas, expanded, primary, 0.86);
    final inner = expanded.deflate(math.min(5, expanded.width / 4));
    if (inner.width > 3 && inner.height > 3) {
      _card(canvas, inner.alignTop(4), surface, 0.32 * p);
    }
  }

  @override
  bool shouldRepaint(_TimetableAnimationPreviewPainter oldDelegate) =>
      animationKey != oldDelegate.animationKey ||
      t != oldDelegate.t ||
      surface != oldDelegate.surface ||
      line != oldDelegate.line ||
      primary != oldDelegate.primary ||
      secondary != oldDelegate.secondary ||
      onSurface != oldDelegate.onSurface;
}

extension on Rect {
  Rect alignTop(double inset) =>
      Rect.fromLTWH(left, top + inset, width, math.max(0, height - inset));
}
