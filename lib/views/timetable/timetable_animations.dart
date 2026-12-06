import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/physics.dart';
import 'package:flutter/widgets.dart';
import 'package:hatucampushub/app/appearance_preferences.dart';
import 'package:hatucampushub/data/core/week_date.dart';
import 'package:hatucampushub/data/timetable/timetable_grid.dart';
import 'package:hatucampushub/data/timetable/timetable_week.dart';
import 'package:hatucampushub/l10n/l10n.dart';
import 'package:hatucampushub/views/timetable/timetable_format.dart';
import 'package:prism_ui/prism_ui.dart';

/// 课表切换动效物理曲线与区间采样工具。
abstract final class TimetableMotion {
  static const Curve emphasized = Cubic(0.2, 0.0, 0.0, 1.0);
  static const Curve outQuint = Cubic(0.22, 1.0, 0.36, 1.0);
  static const Curve outExpoSoft = Cubic(0.16, 1.0, 0.3, 1.0);
  static const Curve outBackSoft = Cubic(0.34, 1.32, 0.64, 1.0);
  static const Curve outBack = Cubic(0.34, 1.4, 0.64, 1.0);
  static const Curve parallaxOut = Cubic(0.55, 0.0, 0.75, 0.2);
  static const Curve tearOut = Cubic(0.55, 0.0, 0.75, 0.35);
  static const Curve binderOut = Cubic(0.5, 0.0, 0.6, 0.6);
  static const Curve binderIn = Cubic(0.2, 0.9, 0.3, 1.12);

  static final SpringCurve springDepthIn = SpringCurve(
    stiffness: 300,
    damping: 22,
  );
  static final SpringCurve springDotPop = SpringCurve(
    stiffness: 520,
    damping: 20,
  );
  static final SpringCurve springRelayCard = SpringCurve(
    stiffness: 260,
    damping: 20,
  );
  static final SpringCurve springRelayDot = SpringCurve(
    stiffness: 520,
    damping: 18,
  );
  static final SpringCurve springPillDirectional = SpringCurve(
    stiffness: 420,
    damping: 34,
  );
  static final SpringCurve springPillContainer = SpringCurve(
    stiffness: 360,
    damping: 22,
  );
  static final SpringCurve springOdometer = SpringCurve(
    stiffness: 320,
    damping: 24,
  );
  static final SpringCurve springParallaxHeader = SpringCurve(
    stiffness: 210,
    damping: 24,
  );
  static final SpringCurve springSlideWeek = SpringCurve(
    stiffness: 230,
    damping: 22,
  );

  static final List<SpringCurve> _parallaxRows = List.generate(12, (row) {
    final stiffness = math.max(95.0, 200.0 - row * 9.0);
    final damping = math.max(11.0, 19.0 - row * 0.7);
    return SpringCurve(stiffness: stiffness, damping: damping);
  });

  static final List<SpringCurve> _waveStripChips = List.generate(7, (ord) {
    final stiffness = math.max(140.0, 340.0 - ord * 24.0);
    final damping = math.max(12.0, 20.0 - ord * 0.8);
    return SpringCurve(stiffness: stiffness, damping: damping);
  });

  static SpringCurve parallaxRowSpring(int row) =>
      _parallaxRows[row.clamp(0, _parallaxRows.length - 1)];

  static SpringCurve waveStripSpring(int order) =>
      _waveStripChips[order.clamp(0, _waveStripChips.length - 1)];

  static double unit(double elapsedMs, double startMs, double durationMs) {
    if (durationMs <= 0) {
      return elapsedMs >= startMs ? 1.0 : 0.0;
    }
    return ((elapsedMs - startMs) / durationMs).clamp(0.0, 1.0);
  }

  static double curved(
    double elapsedMs,
    double startMs,
    double durationMs,
    Curve curve,
  ) => curve.transform(unit(elapsedMs, startMs, durationMs));

  static double fade(
    double elapsedMs,
    double startMs,
    double durationMs,
    Curve curve,
  ) => curved(elapsedMs, startMs, durationMs, curve).clamp(0.0, 1.0);

  static Matrix4 perspective(double entry) =>
      Matrix4.identity()..setEntry(3, 2, entry);

  static int gridDurationMs(TimetableGridAnimation style) => switch (style) {
    TimetableGridAnimation.sharedAxis => 360,
    TimetableGridAnimation.columnDomino => 820,
    TimetableGridAnimation.springDepth => 660,
    TimetableGridAnimation.magneticFlip => 760,
    TimetableGridAnimation.elasticParallax => 780,
  };

  static int timelineDurationMs(
    TimetableTimelineAnimation style,
    int itemCount,
  ) {
    final capped = itemCount.clamp(1, 10);
    return switch (style) {
      TimetableTimelineAnimation.axisGrowth => math.min(820, 420 + capped * 42),
      TimetableTimelineAnimation.staggerSlide => math.min(
        800,
        460 + capped * 30,
      ),
      TimetableTimelineAnimation.blindFold => math.min(
        820,
        540 + math.min(itemCount, 6) * 44,
      ),
      TimetableTimelineAnimation.liquidReveal => 580,
    };
  }

  static int dayDurationMs(
    TimetableDayAnimation style, {
    required bool isWeekSwitch,
    required int dayDistance,
  }) => switch (style) {
    TimetableDayAnimation.directionalPage =>
      isWeekSwitch
          ? 440
          : math.min(620, 340 + 50 * math.max(0, dayDistance - 1)),
    TimetableDayAnimation.liquidPill => 520,
    TimetableDayAnimation.timelineRelay => isWeekSwitch ? 680 : 620,
    TimetableDayAnimation.tearCalendar => isWeekSwitch ? 580 : 600,
    TimetableDayAnimation.containerTransform => 620,
  };
}

/// 基于 [SpringSimulation] 的确定性弹簧曲线，在 `t == 1.0` 时严格收束到 `1.0`。
class SpringCurve extends Curve {
  SpringCurve({
    required double stiffness,
    required double damping,
    double mass = 1.0,
    double? settleSeconds,
  }) : _sim = SpringSimulation(
         SpringDescription(mass: mass, stiffness: stiffness, damping: damping),
         0.0,
         1.0,
         0.0,
       ),
       _settleSeconds =
           settleSeconds ?? _estimateSettleSeconds(stiffness, damping, mass);

  final SpringSimulation _sim;
  final double _settleSeconds;

  double get settleMs => _settleSeconds * 1000.0;

  static double _estimateSettleSeconds(
    double stiffness,
    double damping,
    double mass,
  ) {
    final w0 = math.sqrt(stiffness / mass);
    final zeta = damping / (2 * math.sqrt(stiffness * mass));
    final decay = zeta < 1.0 ? zeta * w0 : w0;
    if (decay <= 0.1) {
      return 0.65;
    }
    return (6.2 / decay).clamp(0.28, 0.78);
  }

  @override
  double transformInternal(double t) {
    if (t <= 0.0) return 0.0;
    if (t >= 1.0) return 1.0;
    return _sim.x(t * _settleSeconds);
  }
}

/// 周网格「磁吸翻牌」按 `(dayOfWeek, cluster.start)` 槽位生成内容签名。
String gridClusterSignature(SpanCluster cluster) {
  final buffer = StringBuffer('${cluster.start}:${cluster.end}');
  for (final span in cluster.spans) {
    buffer
      ..write('|')
      ..write(span.course.id)
      ..write('#')
      ..write(span.course.name)
      ..write('#')
      ..write(span.course.location);
  }
  return buffer.toString();
}

/// 生成整周网格的槽位签名映射，供磁吸翻牌 diff 使用。
Map<(int, int), String> buildGridSlotSignatures(TimetableWeek week) {
  final map = <(int, int), String>{};
  for (final day in week.days) {
    for (final cluster in day.grid) {
      map[(day.dayOfWeek, cluster.start)] = gridClusterSignature(cluster);
    }
  }
  return map;
}

/// 周网格左侧表头月份垂直滚动切换组件。
class RollingMonthLabel extends StatelessWidget {
  const RollingMonthLabel({
    super.key,
    required this.label,
    required this.direction,
    required this.style,
  });

  final String label;
  final int direction;
  final TextStyle style;

  @override
  Widget build(BuildContext context) {
    final duration = context.motionDuration(const Duration(milliseconds: 300));
    return ClipRect(
      child: AnimatedSwitcher(
        duration: duration,
        switchInCurve: TimetableMotion.emphasized,
        switchOutCurve: TimetableMotion.emphasized,
        transitionBuilder: (child, animation) {
          final isIncoming = child.key == ValueKey<String>(label);
          final dir = direction >= 0 ? 1.0 : -1.0;
          final beginY = isIncoming ? dir : -dir;
          final slide = Tween<Offset>(
            begin: Offset(0, beginY),
            end: Offset.zero,
          ).animate(animation);
          return FadeTransition(
            opacity: animation,
            child: SlideTransition(position: slide, child: child),
          );
        },
        child: Text(
          label,
          key: ValueKey<String>(label),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: style,
        ),
      ),
    );
  }
}

/// 液态圆形揭幕剪裁器：从切换方向对应的顶部角落展开圆形揭幕。
class LiquidCircleClipper extends CustomClipper<Path> {
  const LiquidCircleClipper({
    required this.progress,
    required this.originRight,
  });

  final double progress;
  final bool originRight;

  @override
  Path getClip(Size size) {
    if (progress >= 0.999) {
      return Path()..addRect(Offset.zero & size);
    }
    final cx = originRight ? math.max(24.0, size.width - 28.0) : 28.0;
    const cy = 18.0;
    final visibleH = math.min(size.height, 980.0);
    final maxR =
        math.sqrt(
          math.pow(math.max(cx, size.width - cx), 2) +
              math.pow(math.max(cy, visibleH - cy), 2),
        ) +
        28.0;
    final r = (maxR * progress).clamp(0.0, maxR);
    return Path()..addOval(Rect.fromCircle(center: Offset(cx, cy), radius: r));
  }

  @override
  bool shouldReclip(LiquidCircleClipper oldClipper) =>
      oldClipper.progress != progress || oldClipper.originRight != originRight;
}

/// 液态圆形揭幕边缘微扰光环绘制器。
class LiquidRingPainter extends CustomPainter {
  const LiquidRingPainter({
    required this.progress,
    required this.originRight,
    required this.color,
  });

  final double progress;
  final bool originRight;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    if (progress <= 0.001 || progress >= 0.995) {
      return;
    }
    final cx = originRight ? math.max(24.0, size.width - 28.0) : 28.0;
    const cy = 18.0;
    final visibleH = math.min(size.height, 980.0);
    final maxR =
        math.sqrt(
          math.pow(math.max(cx, size.width - cx), 2) +
              math.pow(math.max(cy, visibleH - cy), 2),
        ) +
        28.0;
    final radius = maxR * progress;
    final alpha = progress < 0.7
        ? (0.75 * (0.5 + 0.5 * (progress / 0.7))).clamp(0.0, 0.75)
        : (0.75 * (1.0 - (progress - 0.7) / 0.3)).clamp(0.0, 0.75);
    if (alpha <= 0.005 || radius <= 2.0) {
      return;
    }

    final path = Path();
    const steps = 48;
    final wobbleAmp = radius * 0.025 * math.sin(progress * math.pi);
    for (var i = 0; i <= steps; i++) {
      final theta = (i / steps) * math.pi * 2;
      final r =
          radius +
          wobbleAmp * math.sin(theta * 3 + progress * math.pi * 2) +
          wobbleAmp * 0.5 * math.cos(theta * 5 - progress * math.pi * 3);
      final x = cx + r * math.cos(theta);
      final y = cy + r * math.sin(theta);
      if (i == 0) {
        path.moveTo(x, y);
      } else {
        path.lineTo(x, y);
      }
    }
    path.close();

    final glowPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 6.0
      ..color = color.withValues(alpha: alpha * 0.28);
    canvas.drawPath(path, glowPaint);

    final ringPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.0
      ..color = color.withValues(alpha: alpha);
    canvas.drawPath(path, ringPaint);
  }

  @override
  bool shouldRepaint(LiquidRingPainter oldDelegate) =>
      oldDelegate.progress != progress ||
      oldDelegate.originRight != originRight ||
      oldDelegate.color != color;
}

/// 日视图「时间轴接力」常驻竖线绘制器：切日/切周时不闪烁，仅平滑插值纵轴起止范围。
class PersistentRelayRailPainter extends CustomPainter {
  const PersistentRelayRailPainter({
    required this.lineColor,
    required this.railCenterX,
    required this.topY,
    required this.bottomY,
    required this.opacity,
  });

  final Color lineColor;
  final double railCenterX;
  final double topY;
  final double bottomY;
  final double opacity;

  @override
  void paint(Canvas canvas, Size size) {
    final clampedBottom = bottomY.clamp(topY, size.height);
    if (opacity <= 0.01 || clampedBottom - topY <= 2.0) {
      return;
    }
    final paint = Paint()
      ..color = lineColor.withValues(alpha: lineColor.a * opacity)
      ..strokeWidth = 2.0
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(
      Offset(railCenterX, topY),
      Offset(railCenterX, clampedBottom),
      paint,
    );
  }

  @override
  bool shouldRepaint(PersistentRelayRailPainter oldDelegate) =>
      oldDelegate.lineColor != lineColor ||
      oldDelegate.railCenterX != railCenterX ||
      oldDelegate.topY != topY ||
      oldDelegate.bottomY != bottomY ||
      oldDelegate.opacity != opacity;
}

/// 日视图「容器变形」叠加层：从被点击日期胶囊位置平滑展开到内容卡片区并渐隐。
class ContainerTransformOverlay extends StatelessWidget {
  const ContainerTransformOverlay({
    super.key,
    required this.progress,
    required this.dayIndex,
    required this.accentColor,
    required this.cardColor,
  });

  final double progress;
  final int dayIndex;
  final Color accentColor;
  final Color cardColor;

  @override
  Widget build(BuildContext context) {
    if (progress <= 0.001 || progress >= 0.999) {
      return const SizedBox.shrink();
    }
    final t = TimetableMotion.emphasized.transform(progress);
    final morphT = (t / 0.62).clamp(0.0, 1.0);
    final fadeOut = t <= 0.55 ? 1.0 : (1.0 - (t - 0.55) / 0.45).clamp(0.0, 1.0);
    final color = Color.lerp(accentColor, cardColor, morphT) ?? cardColor;
    final radius = ui.lerpDouble(10.0, 14.0, morphT)!;

    return IgnorePointer(
      child: LayoutBuilder(
        builder: (context, constraints) {
          final w = constraints.maxWidth;
          final h = math.min(
            constraints.maxHeight.isFinite ? constraints.maxHeight : 280.0,
            320.0,
          );
          final slotW = w / 7.0;
          final startRect = Rect.fromLTWH(
            dayIndex.clamp(0, 6) * slotW + 2,
            0,
            math.max(24.0, slotW - 4),
            12,
          );
          final endRect = Rect.fromLTWH(0, 0, w, math.max(120.0, h));
          final rect = Rect.lerp(startRect, endRect, morphT)!;

          return SizedBox(
            width: w,
            height: h,
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                Positioned.fromRect(
                  rect: rect,
                  child: Opacity(
                    opacity: fadeOut,
                    child: DecoratedBox(
                      decoration: ShapeDecoration(
                        color: color,
                        shape: AppShape.all(radius),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

/// 日视图顶部日期条：支持 5 套平滑胶囊切日动效与 5 套切周日期数字刷新动效，整条永不闪烁。
class AnimatedDayDateStrip extends StatefulWidget {
  const AnimatedDayDateStrip({
    super.key,
    required this.days,
    required this.today,
    required this.selectedDay,
    required this.weekNumber,
    required this.weekDirection,
    required this.animationStyle,
    required this.controller,
    required this.chipKeys,
    required this.onSelectDay,
  });

  final List<TimetableDay> days;
  final WeekDate today;
  final int selectedDay;
  final int weekNumber;
  final int weekDirection;
  final TimetableDayAnimation animationStyle;
  final ScrollController controller;
  final Map<int, GlobalKey> chipKeys;
  final ValueChanged<int> onSelectDay;

  @override
  State<AnimatedDayDateStrip> createState() => _AnimatedDayDateStripState();
}

class _AnimatedDayDateStripState extends State<AnimatedDayDateStrip>
    with TickerProviderStateMixin {
  late final AnimationController _pillController = AnimationController(
    vsync: this,
    value: 1.0,
  );
  late final AnimationController _weekController = AnimationController(
    vsync: this,
    value: 1.0,
  );

  late int _fromDay = widget.selectedDay;
  late int _toDay = widget.selectedDay;
  late int _pillDir = 1;

  List<TimetableDay>? _previousDays;
  int _stripWeekDir = 1;

  @override
  void initState() {
    super.initState();
    _weekController.addStatusListener(_onWeekStatus);
  }

  @override
  void didUpdateWidget(AnimatedDayDateStrip oldWidget) {
    super.didUpdateWidget(oldWidget);
    final disableMotion = context.disableAnimations;

    if (oldWidget.selectedDay != widget.selectedDay) {
      _fromDay = oldWidget.selectedDay;
      _toDay = widget.selectedDay;
      _pillDir = _toDay >= _fromDay ? 1 : -1;
      if (disableMotion) {
        _pillController.value = 1.0;
      } else {
        _pillController
          ..duration = Duration(milliseconds: _pillDurationMs())
          ..forward(from: 0.0);
      }
    }

    if (oldWidget.weekNumber != widget.weekNumber) {
      _stripWeekDir = widget.weekDirection >= 0 ? 1 : -1;
      if (disableMotion) {
        _previousDays = null;
        _weekController.value = 1.0;
      } else {
        _previousDays = oldWidget.days;
        _weekController
          ..duration = Duration(milliseconds: _stripWeekDurationMs())
          ..forward(from: 0.0);
      }
    }
  }

  void _onWeekStatus(AnimationStatus status) {
    if (status == AnimationStatus.completed &&
        _previousDays != null &&
        mounted) {
      setState(() => _previousDays = null);
    }
  }

  int _pillDurationMs() => switch (widget.animationStyle) {
    TimetableDayAnimation.directionalPage => 420,
    TimetableDayAnimation.liquidPill => 500,
    TimetableDayAnimation.timelineRelay => 380,
    TimetableDayAnimation.tearCalendar => 440,
    TimetableDayAnimation.containerTransform => 460,
  };

  int _stripWeekDurationMs() => switch (widget.animationStyle) {
    TimetableDayAnimation.directionalPage => 520,
    TimetableDayAnimation.liquidPill => 520,
    TimetableDayAnimation.timelineRelay => 560,
    TimetableDayAnimation.tearCalendar => 620,
    TimetableDayAnimation.containerTransform => 580,
  };

  @override
  void dispose() {
    _weekController.removeStatusListener(_onWeekStatus);
    _pillController.dispose();
    _weekController.dispose();
    super.dispose();
  }

  ({double left, double width, double vInset, double radius}) _resolvePillRect(
    double itemWidth,
    double gap,
    double stripHeight,
  ) {
    final fromIdx = (_fromDay - 1).clamp(0, 6);
    final toIdx = (_toDay - 1).clamp(0, 6);
    final aL = fromIdx * (itemWidth + gap);
    final aR = aL + itemWidth;
    final bL = toIdx * (itemWidth + gap);
    final bR = bL + itemWidth;
    const baseRadius = 12.0;

    // 切周涟漪时给选中胶囊一个轻柔的呼吸脉冲
    if (widget.animationStyle == TimetableDayAnimation.liquidPill &&
        _previousDays != null &&
        _pillController.value >= 1.0) {
      final wt = _weekController.value;
      final pulse = math.sin(wt * math.pi);
      final inset = 2.5 * pulse;
      return (
        left: bL + inset,
        width: math.max(8.0, itemWidth - inset * 2),
        vInset: inset,
        radius: ui.lerpDouble(baseRadius, 9.0, pulse)!,
      );
    }

    final t = _pillController.value;
    if (t >= 1.0 || fromIdx == toIdx) {
      return (left: bL, width: itemWidth, vInset: 0.0, radius: baseRadius);
    }

    switch (widget.animationStyle) {
      case TimetableDayAnimation.directionalPage:
        final p = TimetableMotion.springPillDirectional.transform(t);
        final left = ui.lerpDouble(aL, bL, p)!;
        return (left: left, width: itemWidth, vInset: 0.0, radius: baseRadius);

      case TimetableDayAnimation.liquidPill:
        final vInsetMax = math.min(4.0, stripHeight * 0.07);
        final midL = _pillDir > 0
            ? aL + (bL - aL) * 0.12
            : math.max(0.0, bL - 4.0);
        final midR = _pillDir > 0 ? bR + 4.0 : aR + (bR - aR) * 0.12;
        double left;
        double right;
        double vInset;
        double radius;
        if (t <= 0.45) {
          final u = const Cubic(0.45, 0.0, 0.25, 1.0).transform(t / 0.45);
          left = ui.lerpDouble(aL, midL, u)!;
          right = ui.lerpDouble(aR, midR, u)!;
          vInset = ui.lerpDouble(0.0, vInsetMax, u)!;
          radius = ui.lerpDouble(baseRadius, 9.0, u)!;
        } else {
          final u = const Cubic(
            0.3,
            1.32,
            0.55,
            1.0,
          ).transform((t - 0.45) / 0.55);
          left = ui.lerpDouble(midL, bL, u)!;
          right = ui.lerpDouble(midR, bR, u)!;
          vInset = ui.lerpDouble(vInsetMax, 0.0, u.clamp(0.0, 1.0))!;
          radius = ui.lerpDouble(9.0, baseRadius, u.clamp(0.0, 1.0))!;
        }
        final clampedLeft = math.min(left, right - 8.0);
        return (
          left: clampedLeft,
          width: math.max(8.0, right - clampedLeft),
          vInset: vInset,
          radius: radius,
        );

      case TimetableDayAnimation.timelineRelay:
        final p = Curves.easeOutCubic.transform((t / 0.84).clamp(0.0, 1.0));
        final left = ui.lerpDouble(aL, bL, p)!;
        return (left: left, width: itemWidth, vInset: 0.0, radius: baseRadius);

      case TimetableDayAnimation.tearCalendar:
        final halfH = math.max(1.0, stripHeight / 2 - 2);
        if (t < 0.42) {
          final u = Curves.easeInCubic.transform(t / 0.42);
          final cx = (aL + aR) / 2;
          final w = ui.lerpDouble(itemWidth, 12.0, u)!;
          return (
            left: cx - w / 2,
            width: w,
            vInset: halfH * u,
            radius: ui.lerpDouble(baseRadius, 4.0, u)!,
          );
        } else if (t < 0.48) {
          final cx = (bL + bR) / 2;
          return (left: cx - 6.0, width: 12.0, vInset: halfH, radius: 4.0);
        } else {
          final u = TimetableMotion.outBack.transform(
            ((t - 0.48) / 0.52).clamp(0.0, 1.0),
          );
          final cx = (bL + bR) / 2;
          final w = ui
              .lerpDouble(12.0, itemWidth, u)!
              .clamp(8.0, itemWidth * 1.15);
          return (
            left: cx - w / 2,
            width: w,
            vInset: (halfH * (1.0 - u)).clamp(0.0, halfH),
            radius: ui.lerpDouble(4.0, baseRadius, u.clamp(0.0, 1.0))!,
          );
        }

      case TimetableDayAnimation.containerTransform:
        final p = TimetableMotion.springPillContainer.transform(t);
        final left = ui.lerpDouble(aL, bL, p)!;
        return (left: left, width: itemWidth, vInset: 0.0, radius: baseRadius);
    }
  }

  Widget _buildAnimatedDateText({
    required BuildContext context,
    required int dayIndex,
    required TimetableDay day,
    required TextStyle dateStyle,
  }) {
    final currentText = formatShortMonthDay(day.date);
    final prevDays = _previousDays;
    if (prevDays == null ||
        dayIndex >= prevDays.length ||
        _weekController.value >= 1.0) {
      return Text(
        currentText,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: dateStyle,
      );
    }
    final oldText = formatShortMonthDay(prevDays[dayIndex].date);
    final totalMs = _stripWeekDurationMs().toDouble();
    final elapsedMs = _weekController.value * totalMs;
    final ord = _stripWeekDir > 0 ? dayIndex : (6 - dayIndex);
    final dir = _stripWeekDir.toDouble();

    Widget oldWidget = Text(
      oldText,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: dateStyle,
    );
    Widget newWidget = Text(
      currentText,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: dateStyle,
    );

    switch (widget.animationStyle) {
      case TimetableDayAnimation.directionalPage:
        final dl = ord * 24.0;
        final outP = TimetableMotion.curved(
          elapsedMs,
          dl,
          200,
          Curves.easeInCubic,
        );
        final inP = TimetableMotion.curved(
          elapsedMs,
          dl + 80,
          300,
          TimetableMotion.outQuint,
        );
        oldWidget = Opacity(
          opacity: (1.0 - outP).clamp(0.0, 1.0),
          child: Transform.translate(
            offset: Offset(-dir * 14.0 * outP, 0),
            child: oldWidget,
          ),
        );
        newWidget = Opacity(
          opacity: inP.clamp(0.0, 1.0),
          child: Transform.translate(
            offset: Offset(dir * 14.0 * (1.0 - inP), 0),
            child: newWidget,
          ),
        );

      case TimetableDayAnimation.liquidPill:
        final dl = ((dayIndex + 1) - widget.selectedDay).abs() * 36.0;
        final outP = TimetableMotion.curved(
          elapsedMs,
          dl,
          140,
          Curves.easeInCubic,
        );
        final inP = TimetableMotion.curved(
          elapsedMs,
          dl + 110,
          300,
          TimetableMotion.outBack,
        );
        final inFade = TimetableMotion.fade(
          elapsedMs,
          dl + 110,
          200,
          Curves.easeOutCubic,
        );
        oldWidget = Opacity(
          opacity: (1.0 - outP).clamp(0.0, 1.0),
          child: Transform.scale(
            scale: ui.lerpDouble(1.0, 0.8, outP)!,
            child: oldWidget,
          ),
        );
        newWidget = Opacity(
          opacity: inFade,
          child: Transform.scale(
            scale: ui.lerpDouble(0.6, 1.0, inP)!,
            child: newWidget,
          ),
        );

      case TimetableDayAnimation.timelineRelay:
        final dl = ord * 26.0;
        final p = TimetableMotion.curved(
          elapsedMs,
          dl,
          380,
          TimetableMotion.springOdometer,
        );
        final outFade = (1.0 - TimetableMotion.unit(elapsedMs, dl, 200)).clamp(
          0.0,
          1.0,
        );
        final inFade = TimetableMotion.unit(
          elapsedMs,
          dl + 40,
          200,
        ).clamp(0.0, 1.0);
        oldWidget = Opacity(
          opacity: outFade,
          child: Transform.translate(
            offset: Offset(0, -dir * 14.0 * p),
            child: oldWidget,
          ),
        );
        newWidget = Opacity(
          opacity: inFade,
          child: Transform.translate(
            offset: Offset(0, dir * 14.0 * (1.0 - p)),
            child: newWidget,
          ),
        );

      case TimetableDayAnimation.tearCalendar:
        final dl = ord * 40.0;
        final outP = TimetableMotion.curved(
          elapsedMs,
          dl,
          150,
          Curves.easeInCubic,
        );
        final inP = TimetableMotion.curved(
          elapsedMs,
          dl + 150,
          260,
          TimetableMotion.outBack,
        );
        final outAngle = -math.pi / 2 * outP;
        final inAngle = math.pi / 2 * (1.0 - inP);
        oldWidget = outP >= 1.0
            ? const SizedBox.shrink()
            : Opacity(
                opacity: (1.0 - 0.7 * outP).clamp(0.0, 1.0),
                child: Transform(
                  alignment: Alignment.center,
                  transform: TimetableMotion.perspective(0.008)
                    ..rotateX(outAngle),
                  child: oldWidget,
                ),
              );
        newWidget = elapsedMs < dl + 150
            ? const SizedBox.shrink()
            : Opacity(
                opacity: (0.3 + 0.7 * inP).clamp(0.0, 1.0),
                child: Transform(
                  alignment: Alignment.center,
                  transform: TimetableMotion.perspective(0.008)
                    ..rotateX(inAngle),
                  child: newWidget,
                ),
              );

      case TimetableDayAnimation.containerTransform:
        final dl = ord * 22.0;
        final outP = TimetableMotion.curved(
          elapsedMs,
          dl,
          170,
          Curves.easeInCubic,
        );
        final sp = TimetableMotion.waveStripSpring(ord);
        final inP = TimetableMotion.curved(elapsedMs, dl + 55, 360, sp);
        final inFade = TimetableMotion.fade(
          elapsedMs,
          dl + 55,
          190,
          Curves.easeOutCubic,
        );
        oldWidget = Opacity(
          opacity: (1.0 - outP).clamp(0.0, 1.0),
          child: Transform.translate(
            offset: Offset(-dir * 18.0 * outP, 0),
            child: oldWidget,
          ),
        );
        newWidget = Opacity(
          opacity: inFade,
          child: Transform.translate(
            offset: Offset(dir * 20.0 * (1.0 - inP), 0),
            child: newWidget,
          ),
        );
    }

    return ClipRect(
      child: Stack(
        alignment: Alignment.center,
        children: [oldWidget, newWidget],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final colorScheme = context.colorScheme;
    final cardSurface = SurfaceLevel.card.colorOf(colorScheme);
    final textScale = MediaQuery.textScalerOf(context).scale(1).clamp(1.0, 1.6);
    final minItemWidth = 56.0 * textScale.clamp(1.0, 1.4);
    final stripHeight = 56.0 * textScale.clamp(1.0, 1.35);

    return LayoutBuilder(
      builder: (context, constraints) {
        const gap = 6.0;
        final days = widget.days;
        final totalMin = minItemWidth * days.length + gap * (days.length - 1);
        final itemWidth = constraints.maxWidth >= totalMin
            ? (constraints.maxWidth - gap * (days.length - 1)) / days.length
            : minItemWidth;
        final totalWidth = itemWidth * days.length + gap * (days.length - 1);

        return SingleChildScrollView(
          controller: widget.controller,
          scrollDirection: Axis.horizontal,
          child: SizedBox(
            width: totalWidth,
            height: stripHeight,
            child: AnimatedBuilder(
              animation: Listenable.merge([_pillController, _weekController]),
              builder: (context, _) {
                final pill = _resolvePillRect(itemWidth, gap, stripHeight);
                final chipBounce =
                    widget.animationStyle ==
                            TimetableDayAnimation.timelineRelay &&
                        _pillController.value < 1.0
                    ? ui.lerpDouble(
                        0.92,
                        1.0,
                        TimetableMotion.curved(
                          _pillController.value * _pillDurationMs(),
                          110,
                          270,
                          TimetableMotion.outBack,
                        ),
                      )!
                    : 1.0;

                return Stack(
                  clipBehavior: Clip.none,
                  children: [
                    // 底层静态未选中卡片背景
                    Row(
                      spacing: gap,
                      children: [
                        for (var i = 0; i < days.length; i++)
                          SizedBox(
                            width: itemWidth,
                            height: stripHeight,
                            child: DecoratedBox(
                              decoration: ShapeDecoration(
                                color: cardSurface,
                                shape: AppShape.md,
                              ),
                            ),
                          ),
                      ],
                    ),
                    // 共享滑动/变形高亮胶囊
                    PositionedDirectional(
                      start: pill.left,
                      top: pill.vInset,
                      bottom: pill.vInset,
                      width: pill.width,
                      child: IgnorePointer(
                        child: DecoratedBox(
                          decoration: ShapeDecoration(
                            color: colorScheme.primary,
                            shape: AppShape.all(pill.radius),
                          ),
                        ),
                      ),
                    ),
                    // 交互芯片与日期文本层
                    Row(
                      spacing: gap,
                      children: [
                        for (final (dayIndex, day) in days.indexed)
                          _buildChip(
                            context,
                            dayIndex: dayIndex,
                            day: day,
                            itemWidth: itemWidth,
                            stripHeight: stripHeight,
                            chipBounce: chipBounce,
                            l10n: l10n,
                            colorScheme: colorScheme,
                          ),
                      ],
                    ),
                  ],
                );
              },
            ),
          ),
        );
      },
    );
  }

  Widget _buildChip(
    BuildContext context, {
    required int dayIndex,
    required TimetableDay day,
    required double itemWidth,
    required double stripHeight,
    required double chipBounce,
    required AppLocalizations l10n,
    required ColorScheme colorScheme,
  }) {
    final isSelected = day.dayOfWeek == widget.selectedDay;
    final isToday = day.date == widget.today;
    final weekday = timetableWeekdayShort(l10n, day.dayOfWeek);
    final labelColor = isSelected
        ? colorScheme.onPrimary
        : isToday
        ? colorScheme.primary
        : colorScheme.onSurface;
    final dateColor = isSelected
        ? colorScheme.onPrimary.withValues(alpha: 0.85)
        : colorScheme.onSurfaceVariant;
    final dateStyle = AppTextStyle.caption1
        .of(context)
        .toTabular
        .copyWith(color: dateColor);

    Widget content = Column(
      mainAxisAlignment: MainAxisAlignment.center,
      mainAxisSize: MainAxisSize.min,
      spacing: 2,
      children: [
        Text(
          l10n.timetableWeekdayTemplate(weekday),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: AppTextStyle.footnote
              .of(context, emphasized: isSelected || isToday)
              .copyWith(color: labelColor),
        ),
        _buildAnimatedDateText(
          context: context,
          dayIndex: dayIndex,
          day: day,
          dateStyle: dateStyle,
        ),
        SizedBox(
          height: 4,
          child: isToday
              ? Center(
                  child: SubjectDot(
                    size: 4,
                    color: isSelected
                        ? colorScheme.onPrimary
                        : colorScheme.primary,
                  ),
                )
              : null,
        ),
      ],
    );

    if (isSelected && chipBounce != 1.0) {
      content = Transform.scale(scale: chipBounce, child: content);
    }

    return SizedBox(
      key: widget.chipKeys[day.dayOfWeek],
      width: itemWidth,
      height: stripHeight,
      child: Semantics(
        button: true,
        selected: isSelected,
        label: l10n.timetableDayStripSelectSemantics(
          weekday,
          day.date?.date ?? l10n.timetableDateMissing,
        ),
        excludeSemantics: true,
        child: PressSurface(
          fill: Colors.transparent,
          shape: AppShape.md,
          look: isSelected ? PressLook.none : PressLook.ink,
          selected: isSelected,
          childFills: true,
          onPressed: () => widget.onSelectDay(day.dayOfWeek),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
            child: content,
          ),
        ),
      ),
    );
  }
}
