// Motion parameters adapted from Lucide Animated (MIT).
// Copyright (c) 2024-2026 pqoqubbw. See third_party/licenses/LICENSE.lucide-animated and docs/ui-system/icon-motion.md.

import 'dart:math' as math;

import 'package:flutter/widgets.dart';
import 'package:prism_ui/icons/glyph.dart';
import 'package:prism_ui/icons/glyph_icon.dart';

import 'hatu_glyphs.dart';

/// One-shot Lucide Animated effects for the corresponding HatuGlyphs.
enum GlyphMotion {
  bell(500, HatuGlyphs.bell),
  calendarCheck(400, HatuGlyphs.calendarCheck),
  calendarDays(900, HatuGlyphs.calendarDays),
  clipboardCheck(300, HatuGlyphs.clipboardCheck),
  fileText(1700, HatuGlyphs.fileText),
  graduationCap(900, HatuGlyphs.graduationCap),
  heartPulse(2900, HatuGlyphs.heartPulse),
  mapPin(1100, HatuGlyphs.mapPin),
  mic(600, HatuGlyphs.mic),
  download(1500, HatuGlyphs.download),
  arrowRight(400, HatuGlyphs.arrowRight),
  history(1200, HatuGlyphs.history);

  const GlyphMotion(this._milliseconds, this.glyph);

  final int _milliseconds;
  final Glyph glyph;

  Duration get duration => Duration(milliseconds: _milliseconds);
}

const _fillDuration = Duration(milliseconds: 350);

/// Changes to [trigger] start a one-shot animation after the initial build.
/// Use an incrementing count for repeated taps or pass an app state value.
/// [filled] controls the independent prism_ui-style selection transition.
/// [progress] can supply a fixed 0–1 motion frame for previews and tests.
class MotionGlyph extends StatefulWidget {
  const MotionGlyph({
    super.key,
    required this.glyph,
    required this.motion,
    this.trigger,
    this.filled = false,
    this.progress,
    this.size,
    this.color,
  }) : assert(progress == null || (progress >= 0 && progress <= 1));

  final Glyph glyph;
  final GlyphMotion motion;
  final Object? trigger;
  final bool filled;
  final double? progress;
  final double? size;
  final Color? color;

  @override
  State<MotionGlyph> createState() => _MotionGlyphState();
}

class _MotionGlyphState extends State<MotionGlyph>
    with TickerProviderStateMixin {
  late final _motion = AnimationController(vsync: this, value: 1);
  late final _fill = AnimationController(
    vsync: this,
    duration: _fillDuration,
    value: widget.filled ? 1 : 0,
  );
  late final _pop = AnimationController(
    vsync: this,
    duration: _fillDuration,
    value: 1,
  );
  late final _animation = Listenable.merge([_motion, _fill, _pop]);
  bool _reduceMotion = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _reduceMotion = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    if (_reduceMotion) {
      _motion.value = 1;
      _pop.value = 1;
      _fill.value = widget.filled ? 1 : 0;
    }
  }

  @override
  void didUpdateWidget(covariant MotionGlyph oldWidget) {
    super.didUpdateWidget(oldWidget);
    _reduceMotion = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    if (widget.motion != oldWidget.motion ||
        !identical(widget.glyph, oldWidget.glyph) ||
        widget.progress != oldWidget.progress) {
      _motion.value = 1;
    }
    if (widget.filled != oldWidget.filled) {
      if (_reduceMotion) {
        _fill.value = widget.filled ? 1 : 0;
      } else if (widget.filled) {
        _fill.forward();
        if (!_pop.isAnimating) _pop.forward(from: 0);
      } else {
        _fill.reverse();
      }
    }
    if (!_reduceMotion &&
        widget.progress == null &&
        widget.trigger != oldWidget.trigger &&
        identical(widget.glyph, widget.motion.glyph)) {
      _motion
        ..duration = widget.motion.duration
        ..forward(from: 0);
    }
  }

  @override
  void dispose() {
    _motion.dispose();
    _fill.dispose();
    _pop.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = IconTheme.of(context);
    final side = widget.size ?? theme.size ?? Glyph.size;
    final color = widget.color ?? theme.color!;
    final flip =
        widget.glyph.matchTextDirection &&
        Directionality.of(context) == TextDirection.rtl;
    return AnimatedBuilder(
      animation: _animation,
      builder: (context, _) {
        final time = widget.progress ?? _motion.value;
        final fill = Curves.easeInOutCubic.transform(_fill.value);
        final Widget icon;
        if (_reduceMotion ||
            time == 1 ||
            !identical(widget.glyph, widget.motion.glyph)) {
          icon = GlyphIcon(widget.glyph, fill: fill, size: side, color: color);
        } else {
          final painter = _MotionPainter(
            glyph: widget.glyph,
            motion: widget.motion,
            milliseconds: time * widget.motion._milliseconds,
            fill: fill,
            color: color.withValues(alpha: color.a * (theme.opacity ?? 1)),
          );
          final paint = SizedBox.square(
            dimension: side,
            child: Center(
              child: CustomPaint(size: Size.square(side), painter: painter),
            ),
          );
          icon = flip ? Transform.flip(flipX: true, child: paint) : paint;
        }
        return Transform.scale(
          scale: 1 + math.sin(math.pi * _pop.value) * 0.1,
          child: icon,
        );
      },
    );
  }
}

const _center = Offset(12, 12);
const _grid = Rect.fromLTWH(0, 0, Glyph.size, Glyph.size);
final _motionLayerBounds = _grid.inflate(4);
const _easeInOut = Cubic(0.42, 0, 0.58, 1);
const _easeOut = Cubic(0, 0, 0.58, 1);

final (Path hour, Path minute) _historyHandPaths = () {
  final handMetric = HatuGlyphs.history.shapes[2].path.computeMetrics().single;
  return (
    handMetric.extractPath(0, 5),
    handMetric.extractPath(5, handMetric.length),
  );
}();

double _keyframes(
  double elapsed,
  double duration,
  List<double> values, {
  double delay = 0,
  Curve curve = _easeInOut,
  List<double>? times,
}) {
  final progress = ((elapsed - delay) / duration).clamp(0.0, 1.0);
  final count = values.length - 1;
  for (var i = 0; i < count; i++) {
    final end = times?[i + 1] ?? (i + 1) / count;
    if (progress <= end) {
      final start = times?[i] ?? i / count;
      final fraction = curve.transform((progress - start) / (end - start));
      return values[i] + (values[i + 1] - values[i]) * fraction;
    }
  }
  return values.last;
}

double _spring(
  double milliseconds, {
  required double stiffness,
  required double damping,
}) {
  final t = milliseconds / 1000;
  final decay = damping / 2;
  final angular = math.sqrt(stiffness - decay * decay);
  return 1 -
      math.exp(-decay * t) *
          (math.cos(angular * t) + decay / angular * math.sin(angular * t));
}

typedef _Pose = ({Offset shift, Offset origin, double rotate, double scale});

_Pose _pose({
  double x = 0,
  double y = 0,
  Offset origin = _center,
  double rotate = 0,
  double scale = 1,
}) => (shift: Offset(x, y), origin: origin, rotate: rotate, scale: scale);

class _Part {
  const _Part(
    this.shape, {
    this.path,
    this.pose,
    this.opacity = 1,
    this.length = 1,
    this.offset = 0,
  });

  final GlyphShape shape;
  final Path? path;
  final _Pose? pose;
  final double opacity;
  final double length;
  final double offset;

  Path get geometry => path ?? shape.path;
}

({List<_Part> parts, _Pose? pose}) _frame(
  Glyph glyph,
  GlyphMotion motion,
  double t,
) {
  final parts = glyph.shapes.map(_Part.new).toList(growable: true);
  _Pose? pose;
  switch (motion) {
    case GlyphMotion.bell:
      pose = _pose(rotate: _keyframes(t, 500, const [0, -10, 10, -10, 0]));
    case GlyphMotion.calendarCheck:
    case GlyphMotion.clipboardCheck:
      final p = _keyframes(t, motion._milliseconds.toDouble(), const [0, 1]);
      parts.last = _Part(parts.last.shape, length: p, opacity: p);
    case GlyphMotion.calendarDays:
      const firstDot = 4;
      for (var i = firstDot; i < parts.length; i++) {
        parts[i] = _Part(
          parts[i].shape,
          opacity: _keyframes(t, 400, const [
            1,
            0.3,
            1,
          ], delay: (i - firstDot) * 100.0),
        );
      }
    case GlyphMotion.fileText:
      final scale = t <= 1400
          ? _keyframes(t, 300, const [1, 1.05], curve: _easeOut)
          : _keyframes(t, 300, const [1.05, 1], delay: 1400, curve: _easeOut);
      pose = _pose(scale: scale);
      for (var i = 2; i < parts.length; i++) {
        parts[i] = _Part(
          parts[i].shape,
          length: _keyframes(t, 700, const [
            1,
            0,
            1,
          ], delay: 300 + (i - 2) * 200.0),
        );
      }
    case GlyphMotion.graduationCap:
      pose = _pose(
        y: _keyframes(t, 600, const [0, -2, 0]),
        rotate: _keyframes(t, 600, const [0, -2, 2, 0]),
      );
      parts[1] = _Part(
        parts[1].shape,
        pose: _pose(
          origin: const Offset(22, 10),
          rotate: _keyframes(t, 800, const [0, 15, -10, 5, 0], delay: 100),
        ),
      );
    case GlyphMotion.heartPulse:
      final trace = _keyframes(t, 600, const [0, 1], curve: Curves.linear);
      final heartbeat = t < 1100 ? 0.0 : (t - 1100) % 900;
      parts[0] = _Part(
        parts[0].shape,
        length: _keyframes(t, 500, const [0, 1], delay: 600, curve: _easeOut),
        opacity: _keyframes(t, 100, const [0, 1], delay: 600),
        pose: _pose(scale: _keyframes(heartbeat, 900, const [1, 1.08, 1])),
      );
      parts[1] = _Part(
        parts[1].shape,
        length: trace,
        offset: 1 - trace,
        opacity: _keyframes(t, 100, const [0, 1]),
      );
    case GlyphMotion.mapPin:
      final y = t <= 800
          ? _keyframes(t, 500, const [0, -5, -3], times: const [0, 0.6, 1])
          : _keyframes(t, 300, const [-3, 0], delay: 800, curve: _easeOut);
      pose = _pose(y: y);
      final p = _keyframes(t, 500, const [0, 1], delay: 300);
      parts[1] = _Part(
        parts[1].shape,
        length: p,
        offset: (1 - p) * 0.5,
        opacity: _keyframes(t, 100, const [0, 1], delay: 300),
      );
    case GlyphMotion.mic:
      parts[0] = _Part(
        parts[0].shape,
        pose: _pose(y: _keyframes(t, 600, const [0, -3, 0, -2, 0])),
      );
    case GlyphMotion.download:
      final y = t <= 900
          ? 2 * _spring(t, stiffness: 200, damping: 10)
          : 2 * (1 - _spring(t - 900, stiffness: 500, damping: 25));
      for (var i = 1; i <= 2; i++) {
        parts[i] = _Part(parts[i].shape, pose: _pose(y: y));
      }
    case GlyphMotion.arrowRight:
      parts[0] = _Part(
        parts[0].shape,
        length: _keyframes(t, 400, const [1, 9 / 14, 1]),
      );
      parts[1] = _Part(
        parts[1].shape,
        pose: _pose(x: _keyframes(t, 400, const [0, -3, 0])),
      );
    case GlyphMotion.history:
      final arrow = t <= 600
          ? -50 * _spring(t, stiffness: 250, damping: 25)
          : -50 * (1 - _spring(t - 600, stiffness: 250, damping: 25));
      for (var i = 0; i < 2; i++) {
        parts[i] = _Part(parts[i].shape, pose: _pose(rotate: arrow));
      }
      final hands = parts[2].shape;
      final (hourPath, minutePath) = _historyHandPaths;
      final hour = _keyframes(t, 600, const [
        0,
        -360,
      ], curve: const Cubic(0.4, 0, 0.2, 1));
      final minute = t <= 600
          ? _keyframes(t, 500, const [0, -45])
          : _keyframes(t, 500, const [-45, 0], delay: 600);
      parts[2] = _Part(
        hands,
        path: hourPath,
        pose: _pose(rotate: hour),
      );
      parts.add(
        _Part(
          hands,
          path: minutePath,
          pose: _pose(rotate: minute),
        ),
      );
  }
  return (parts: parts, pose: pose);
}

void _apply(Canvas canvas, _Pose? pose) {
  if (pose == null) return;
  canvas.translate(pose.shift.dx, pose.shift.dy);
  if (pose.rotate == 0 && pose.scale == 1) return;
  canvas.translate(pose.origin.dx, pose.origin.dy);
  canvas.rotate(pose.rotate * math.pi / 180);
  canvas.scale(pose.scale);
  canvas.translate(-pose.origin.dx, -pose.origin.dy);
}

Path _trace(_Part part) {
  final path = part.geometry;
  if (part.length == 1 && part.offset == 0) return path;
  final trimmed = Path();
  for (final contour in path.computeMetrics()) {
    final start = contour.length * part.offset;
    final end = math.min(start + contour.length * part.length, contour.length);
    if (end > start) {
      trimmed.addPath(contour.extractPath(start, end), Offset.zero);
    }
  }
  return trimmed;
}

// During motion the part paths need local transforms, opacity and dash
// progress. Inactive frames use GlyphIcon directly. The active painter keeps
// prism_ui's layer order, stroke widths and 0.5 detail crossover.
class _MotionPainter extends CustomPainter {
  const _MotionPainter({
    required this.glyph,
    required this.motion,
    required this.milliseconds,
    required this.fill,
    required this.color,
  });

  final Glyph glyph;
  final GlyphMotion motion;
  final double milliseconds;
  final double fill;
  final Color color;

  Color get _opaque => color.withValues(alpha: 1);

  Paint _stroke(double width, double opacity) => Paint()
    ..color = _opaque.withValues(alpha: opacity)
    ..style = PaintingStyle.stroke
    ..strokeWidth = width
    ..strokeCap = StrokeCap.round
    ..strokeJoin = StrokeJoin.round;

  @override
  void paint(Canvas canvas, Size size) {
    final frame = _frame(glyph, motion, milliseconds);
    final erase = fill > 0.5;
    final detailScale = (2 * fill - 1).abs();
    final lineWidth = Glyph.strokeWidth + (2.2 - Glyph.strokeWidth) * fill;
    final hasDetails = glyph.hasDetails;
    final needsLayer =
        color.a < 1.0 || (erase && detailScale > 0 && hasDetails);
    canvas.save();
    canvas.scale(size.shortestSide / Glyph.size);
    _apply(canvas, frame.pose);
    if (needsLayer) {
      canvas.saveLayer(_motionLayerBounds, Paint()..color = color);
    }
    if (fill > 0) {
      for (final part in frame.parts) {
        if (part.shape.role == GlyphRole.body) {
          _paintBody(canvas, part);
        }
      }
    }
    if (detailScale > 0 && hasDetails) {
      for (final part in frame.parts) {
        if (part.shape.role == GlyphRole.detail) {
          _paintPart(
            canvas,
            part,
            width: Glyph.strokeWidth * detailScale,
            solidScale: detailScale,
            erase: erase,
          );
        }
      }
    }
    for (final part in frame.parts) {
      if (part.shape.role != GlyphRole.detail) {
        final isLine = part.shape.role == GlyphRole.line;
        _paintPart(
          canvas,
          part,
          width: isLine ? lineWidth : Glyph.strokeWidth,
          solidScale: isLine ? lineWidth / Glyph.strokeWidth : 1,
        );
      }
    }
    if (needsLayer) {
      canvas.restore();
    }
    canvas.restore();
  }

  void _paintBody(Canvas canvas, _Part part) {
    final opacity = part.opacity * part.length;
    if (opacity == 0) return;
    final path = part.geometry;
    canvas.save();
    _apply(canvas, part.pose);
    // Fill the complete silhouette as its stroke is revealed, avoiding an
    // artificial edge across the partially drawn body.
    if (fill == 1) {
      canvas.drawPath(
        path,
        Paint()..color = _opaque.withValues(alpha: opacity),
      );
    } else {
      const start = Glyph.strokeWidth / 2;
      final bounds = part.path == null ? part.shape.bounds : path.getBounds();
      final depth = bounds.shortestSide / 2;
      canvas.clipPath(path);
      canvas.drawPath(
        path,
        _stroke(2 * (start + (depth - start) * fill), opacity),
      );
    }
    canvas.restore();
  }

  void _paintPart(
    Canvas canvas,
    _Part part, {
    required double width,
    required double solidScale,
    bool erase = false,
  }) {
    if (part.opacity == 0 || part.length == 0) return;
    final path = _trace(part);
    final paint = part.shape.solid
        ? (Paint()..color = _opaque.withValues(alpha: part.opacity))
        : _stroke(width, part.opacity);
    if (erase) paint.blendMode = BlendMode.dstOut;
    canvas.save();
    _apply(canvas, part.pose);
    if (part.shape.solid && solidScale != 1) {
      final bounds = identical(path, part.shape.path)
          ? part.shape.bounds
          : path.getBounds();
      _apply(canvas, _pose(origin: bounds.center, scale: solidScale));
    }
    canvas.drawPath(path, paint);
    canvas.restore();
  }

  @override
  bool shouldRepaint(_MotionPainter oldDelegate) =>
      glyph != oldDelegate.glyph ||
      motion != oldDelegate.motion ||
      milliseconds != oldDelegate.milliseconds ||
      fill != oldDelegate.fill ||
      color != oldDelegate.color;
}
