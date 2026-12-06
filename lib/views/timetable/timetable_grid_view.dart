import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/widgets.dart';
import 'package:hatucampushub/app/appearance_preferences.dart';
import 'package:hatucampushub/data/core/course.dart';
import 'package:hatucampushub/data/core/week_date.dart';
import 'package:hatucampushub/data/reminder/reminder_timetable_target.dart';
import 'package:hatucampushub/data/timetable/timetable_grid.dart';
import 'package:hatucampushub/data/timetable/timetable_week.dart';
import 'package:hatucampushub/l10n/l10n.dart';
import 'package:hatucampushub/ui/icons/icons.dart';
import 'package:hatucampushub/views/timetable/timetable_animations.dart';
import 'package:hatucampushub/views/timetable/timetable_format.dart';
import 'package:prism_ui/prism_ui.dart';

class TimetableGridView extends StatefulWidget {
  const TimetableGridView({
    super.key,
    required this.week,
    required this.today,
    required this.reminder,
    required this.todayNavigationVersion,
    required this.verticalController,
    required this.horizontalController,
    required this.onTapCluster,
    required this.onTapUnscheduledCourse,
    required this.onTapUnscheduledNote,
    this.topBanner,
    this.topExtraPadding = 0,
    this.weekDirection = 1,
    this.animationStyle = TimetableGridAnimation.sharedAxis,
  });

  final TimetableWeek week;
  final WeekDate today;
  final ReminderTimetableTarget? reminder;
  final int todayNavigationVersion;
  final ScrollController verticalController;
  final ScrollController horizontalController;
  final void Function(List<Course> courses, WeekDate? date) onTapCluster;
  final ValueChanged<Course> onTapUnscheduledCourse;
  final ValueChanged<String> onTapUnscheduledNote;
  final Widget? topBanner;
  final double topExtraPadding;
  final int weekDirection;
  final TimetableGridAnimation animationStyle;

  @override
  State<TimetableGridView> createState() => _TimetableGridViewState();
}

class _TimetableGridViewState extends State<TimetableGridView>
    with SingleTickerProviderStateMixin {
  late final AnimationController _transition = AnimationController(
    vsync: this,
    value: 1.0,
  );
  double _lastColumnWidth = 48;
  final _rowKeys = <int, GlobalKey>{};
  int _handledTodayVersion = 0;
  String? _handledReminderToken;
  late List<Course> _unscheduledCourses = unscheduledCoursesOf(
    widget.week.snapshot,
  );
  late List<String> _noteEntries = unscheduledNoteEntries(widget.week);

  TimetableWeek? _previousWeek;
  int _transitionDir = 1;
  int _transitionDurationMs = 360;
  Map<(int, int), String>? _oldSignatures;
  Map<(int, int), String>? _newSignatures;

  @override
  void initState() {
    super.initState();
    _transition.addStatusListener(_onTransitionStatus);
  }

  void _onTransitionStatus(AnimationStatus status) {
    if (status == AnimationStatus.completed &&
        _previousWeek != null &&
        mounted) {
      setState(() {
        _previousWeek = null;
        _oldSignatures = null;
        _newSignatures = null;
      });
    }
  }

  @override
  void didUpdateWidget(TimetableGridView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.week != widget.week) {
      _unscheduledCourses = unscheduledCoursesOf(widget.week.snapshot);
      _noteEntries = unscheduledNoteEntries(widget.week);
    }
    if (oldWidget.week.snapshot.week != widget.week.snapshot.week) {
      _handledTodayVersion = 0;
      _startWeekTransition(oldWidget.week);
    }
    if (oldWidget.reminder?.token != widget.reminder?.token) {
      _handledReminderToken = null;
    }
  }

  void _startWeekTransition(TimetableWeek outgoing) {
    _transitionDir = widget.weekDirection >= 0 ? 1 : -1;
    if (context.disableAnimations) {
      _previousWeek = null;
      _oldSignatures = null;
      _newSignatures = null;
      _transition.value = 1.0;
      return;
    }
    _previousWeek = outgoing;
    _transitionDurationMs = TimetableMotion.gridDurationMs(
      widget.animationStyle,
    );
    if (widget.animationStyle == TimetableGridAnimation.magneticFlip) {
      _oldSignatures = buildGridSlotSignatures(outgoing);
      _newSignatures = buildGridSlotSignatures(widget.week);
    } else {
      _oldSignatures = null;
      _newSignatures = null;
    }
    _transition
      ..duration = Duration(milliseconds: _transitionDurationMs)
      ..forward(from: 0.0);
  }

  @override
  void dispose() {
    _transition.removeStatusListener(_onTransitionStatus);
    _transition.dispose();
    super.dispose();
  }

  void _revealNavigationTarget() {
    if (!mounted) return;
    final reminder = widget.reminder;
    if (reminder != null && reminder.token == _handledReminderToken) return;
    if (reminder == null &&
        widget.todayNavigationVersion == _handledTodayVersion) {
      return;
    }
    final date = reminder?.date ?? widget.today;
    final day = widget.week.days.where((day) => day.date == date).firstOrNull;
    if (day == null) return;
    final cluster = reminder != null
        ? day.grid
              .where(
                (cluster) => cluster.spans.any(
                  (span) => reminder.courseIds.contains(span.course.id),
                ),
              )
              .firstOrNull
        : day.grid.firstOrNull;
    if (reminder != null && cluster == null) return;
    final row = _rowKeys[cluster?.start ?? 0]?.currentContext;
    if (row == null ||
        !widget.horizontalController.hasClients ||
        !widget.verticalController.hasClients) {
      return;
    }
    _handledTodayVersion = widget.todayNavigationVersion;
    _handledReminderToken = reminder?.token;
    final column = day.dayOfWeek - 1;
    final reduceMotion = context.disableAnimations;
    final position = widget.horizontalController.position;
    final targetX = (column * _lastColumnWidth).clamp(
      0.0,
      position.maxScrollExtent,
    );
    if (reduceMotion) {
      widget.horizontalController.jumpTo(targetX);
    } else {
      unawaited(
        widget.horizontalController.animateTo(
          targetX,
          duration: context.motionDuration(commonDuration),
          curve: Curves.easeOutCubic,
        ),
      );
    }
    unawaited(
      Scrollable.ensureVisible(
        row,
        alignment: 0.3,
        duration: context.motionDuration(commonDuration),
        curve: Curves.easeOutCubic,
      ),
    );
  }

  Widget _buildStaticPane({
    required TimetableWeek week,
    required double columnWidth,
    required double headerHeight,
    required double rowHeight,
    required double gridHeight,
    required bool interactive,
  }) {
    final content = SizedBox(
      width: columnWidth * 7,
      height: headerHeight + gridHeight,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            height: headerHeight,
            child: Row(
              children: [
                for (final day in week.days)
                  _GridDayHeader(
                    day: day,
                    isToday: day.date == widget.today,
                    width: columnWidth,
                  ),
              ],
            ),
          ),
          SizedBox(
            width: columnWidth * 7,
            height: gridHeight,
            child: Stack(
              children: [
                for (final day in week.days)
                  for (final cluster in day.grid)
                    if (cluster.start < week.periods.length)
                      _GridCourseClusterTile(
                        day: day,
                        cluster: cluster,
                        columnWidth: columnWidth,
                        rowHeight: rowHeight,
                        reminder: interactive ? widget.reminder : null,
                        onTap: widget.onTapCluster,
                      ),
              ],
            ),
          ),
        ],
      ),
    );
    return interactive ? content : IgnorePointer(child: content);
  }

  Widget _buildAnimatedPane({
    required TimetableWeek oldWeek,
    required TimetableWeek newWeek,
    required double columnWidth,
    required double headerHeight,
    required double rowHeight,
    required double gridHeight,
    required double visiblePaneWidth,
  }) {
    final totalW = columnWidth * 7;
    final totalH = headerHeight + gridHeight;
    final totalMs = _transitionDurationMs.toDouble();
    final dir = _transitionDir.toDouble();

    switch (widget.animationStyle) {
      case TimetableGridAnimation.sharedAxis:
        final oldStatic = _buildStaticPane(
          week: oldWeek,
          columnWidth: columnWidth,
          headerHeight: headerHeight,
          rowHeight: rowHeight,
          gridHeight: gridHeight,
          interactive: false,
        );
        final newStatic = _buildStaticPane(
          week: newWeek,
          columnWidth: columnWidth,
          headerHeight: headerHeight,
          rowHeight: rowHeight,
          gridHeight: gridHeight,
          interactive: true,
        );
        return AnimatedBuilder(
          animation: _transition,
          builder: (context, _) {
            final t = _transition.value;
            final eased = TimetableMotion.emphasized.transform(t);
            final outFade = (1.0 - (t / 0.35).clamp(0.0, 1.0)).clamp(0.0, 1.0);
            final inFade = ((t - 0.25) / 0.75).clamp(0.0, 1.0);
            return Stack(
              clipBehavior: Clip.hardEdge,
              children: [
                Positioned.fill(
                  child: Opacity(
                    opacity: outFade,
                    child: Transform.translate(
                      offset: Offset(-dir * 30.0 * eased, 0),
                      child: oldStatic,
                    ),
                  ),
                ),
                Positioned.fill(
                  child: Opacity(
                    opacity: TimetableMotion.emphasized
                        .transform(inFade)
                        .clamp(0.0, 1.0),
                    child: Transform.translate(
                      offset: Offset(dir * 30.0 * (1.0 - eased), 0),
                      child: newStatic,
                    ),
                  ),
                ),
              ],
            );
          },
        );

      case TimetableGridAnimation.columnDomino:
        final oldCols = [
          for (final day in oldWeek.days)
            IgnorePointer(
              child: _GridDayColumn(
                day: day,
                isToday: day.date == widget.today,
                periodCount: newWeek.periods.length,
                columnWidth: columnWidth,
                headerHeight: headerHeight,
                rowHeight: rowHeight,
                gridHeight: gridHeight,
                reminder: null,
                onTapCluster: widget.onTapCluster,
              ),
            ),
        ];
        final newCols = [
          for (final day in newWeek.days)
            _GridDayColumn(
              day: day,
              isToday: day.date == widget.today,
              periodCount: newWeek.periods.length,
              columnWidth: columnWidth,
              headerHeight: headerHeight,
              rowHeight: rowHeight,
              gridHeight: gridHeight,
              reminder: widget.reminder,
              onTapCluster: widget.onTapCluster,
            ),
        ];
        return AnimatedBuilder(
          animation: _transition,
          builder: (context, _) {
            final elapsed = _transition.value * totalMs;
            final outAlign = _transitionDir > 0
                ? Alignment.centerLeft
                : Alignment.centerRight;
            final inAlign = _transitionDir > 0
                ? Alignment.centerRight
                : Alignment.centerLeft;
            final outMaxAngle = (_transitionDir > 0 ? 1.0 : -1.0) * 1.5359;
            final inStartAngle = -outMaxAngle;
            return Stack(
              clipBehavior: Clip.hardEdge,
              children: [
                for (var i = 0; i < oldCols.length; i++)
                  () {
                    final ord = _transitionDir > 0 ? i : (6 - i);
                    final st = ord * 45.0;
                    final p = TimetableMotion.curved(
                      elapsed,
                      st,
                      260,
                      Curves.easeInCubic,
                    );
                    if (p >= 1.0) return const SizedBox.shrink();
                    return Positioned(
                      left: i * columnWidth,
                      top: 0,
                      width: columnWidth,
                      height: totalH,
                      child: Opacity(
                        opacity: (1.0 - p).clamp(0.0, 1.0),
                        child: Transform(
                          alignment: outAlign,
                          transform: TimetableMotion.perspective(0.002)
                            ..rotateY(outMaxAngle * p),
                          child: oldCols[i],
                        ),
                      ),
                    );
                  }(),
                for (var i = 0; i < newCols.length; i++)
                  () {
                    final ord = _transitionDir > 0 ? i : (6 - i);
                    final st = ord * 45.0 + 170.0;
                    final p = TimetableMotion.curved(
                      elapsed,
                      st,
                      380,
                      TimetableMotion.outBackSoft,
                    );
                    final fade = TimetableMotion.fade(
                      elapsed,
                      st,
                      220,
                      Curves.easeOutCubic,
                    );
                    return Positioned(
                      left: i * columnWidth,
                      top: 0,
                      width: columnWidth,
                      height: totalH,
                      child: Opacity(
                        opacity: fade,
                        child: Transform(
                          alignment: inAlign,
                          transform: TimetableMotion.perspective(0.002)
                            ..rotateY(inStartAngle * (1.0 - p)),
                          child: newCols[i],
                        ),
                      ),
                    );
                  }(),
              ],
            );
          },
        );

      case TimetableGridAnimation.springDepth:
        final oldStatic = _buildStaticPane(
          week: oldWeek,
          columnWidth: columnWidth,
          headerHeight: headerHeight,
          rowHeight: rowHeight,
          gridHeight: gridHeight,
          interactive: false,
        );
        final midPeriod = math.max(1.0, newWeek.periods.length / 2.0);
        return AnimatedBuilder(
          animation: _transition,
          builder: (context, _) {
            final elapsed = _transition.value * totalMs;
            final outP = TimetableMotion.curved(
              elapsed,
              0,
              260,
              Curves.easeInCubic,
            );
            final outScale = ui.lerpDouble(
              1.0,
              _transitionDir > 0 ? 0.90 : 1.08,
              outP,
            )!;
            final inScaleP = TimetableMotion.curved(
              elapsed,
              70,
              580,
              TimetableMotion.springDepthIn,
            );
            final inScale = ui.lerpDouble(
              _transitionDir > 0 ? 1.10 : 0.88,
              1.0,
              inScaleP,
            )!;
            final inFade = TimetableMotion.fade(
              elapsed,
              70,
              240,
              Curves.easeOutCubic,
            );
            return Stack(
              clipBehavior: Clip.hardEdge,
              children: [
                if (outP < 1.0)
                  Positioned.fill(
                    child: Opacity(
                      opacity: (1.0 - outP).clamp(0.0, 1.0),
                      child: Transform.scale(
                        scale: outScale,
                        alignment: const Alignment(0, -0.1),
                        child: oldStatic,
                      ),
                    ),
                  ),
                Positioned.fill(
                  child: Opacity(
                    opacity: inFade,
                    child: Transform.scale(
                      scale: inScale,
                      alignment: const Alignment(0, -0.1),
                      child: SizedBox(
                        width: totalW,
                        height: totalH,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            SizedBox(
                              height: headerHeight,
                              child: Row(
                                children: [
                                  for (final day in newWeek.days)
                                    _GridDayHeader(
                                      day: day,
                                      isToday: day.date == widget.today,
                                      width: columnWidth,
                                    ),
                                ],
                              ),
                            ),
                            SizedBox(
                              width: totalW,
                              height: gridHeight,
                              child: Stack(
                                children: [
                                  for (final day in newWeek.days)
                                    for (final cluster in day.grid)
                                      if (cluster.start <
                                          newWeek.periods.length)
                                        () {
                                          final dx = (day.dayOfWeek - 4) / 3.0;
                                          final dy =
                                              (cluster.start - midPeriod) /
                                              midPeriod;
                                          final r = math.sqrt(
                                            dx * dx + dy * dy,
                                          );
                                          final dl = 110.0 + r * 110.0;
                                          final tp = TimetableMotion.curved(
                                            elapsed,
                                            dl,
                                            340,
                                            TimetableMotion.outBack,
                                          );
                                          final tf = TimetableMotion.fade(
                                            elapsed,
                                            dl,
                                            220,
                                            Curves.easeOutCubic,
                                          );
                                          return _GridCourseClusterTile(
                                            day: day,
                                            cluster: cluster,
                                            columnWidth: columnWidth,
                                            rowHeight: rowHeight,
                                            reminder: widget.reminder,
                                            onTap: widget.onTapCluster,
                                            tileBuilder: (child) => Opacity(
                                              opacity: tf,
                                              child: Transform.scale(
                                                scale: ui.lerpDouble(
                                                  0.86,
                                                  1.0,
                                                  tp,
                                                )!,
                                                child: child,
                                              ),
                                            ),
                                          );
                                        }(),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            );
          },
        );

      case TimetableGridAnimation.magneticFlip:
        final oldSigs = _oldSignatures ?? const {};
        final newSigs = _newSignatures ?? const {};
        return AnimatedBuilder(
          animation: _transition,
          builder: (context, _) {
            final elapsed = _transition.value * totalMs;
            int ord(int dayOfWeek) =>
                _transitionDir > 0 ? (dayOfWeek - 1) : (7 - dayOfWeek);

            return Stack(
              clipBehavior: Clip.hardEdge,
              children: [
                // 顶部日期行：星期标签保持静止，日期数字逐列绕 X 轴翻牌
                Positioned(
                  left: 0,
                  right: 0,
                  top: 0,
                  height: headerHeight,
                  child: Row(
                    children: [
                      for (var i = 0; i < newWeek.days.length; i++)
                        () {
                          final newDay = newWeek.days[i];
                          final oldDay = i < oldWeek.days.length
                              ? oldWeek.days[i]
                              : null;
                          final st = ord(newDay.dayOfWeek) * 30.0;
                          final outP = TimetableMotion.curved(
                            elapsed,
                            st,
                            180,
                            Curves.easeInCubic,
                          );
                          final inP = TimetableMotion.curved(
                            elapsed,
                            st + 180,
                            340,
                            TimetableMotion.outBack,
                          );
                          final showIncoming = elapsed >= st + 180;
                          final activeDay = showIncoming
                              ? newDay
                              : (oldDay ?? newDay);
                          final angle = showIncoming
                              ? -math.pi / 2 * (1.0 - inP)
                              : math.pi / 2 * outP;
                          final numOpacity = showIncoming
                              ? inP.clamp(0.0, 1.0)
                              : (1.0 - outP).clamp(0.0, 1.0);
                          return _GridDayHeader(
                            day: activeDay,
                            isToday: activeDay.date == widget.today,
                            width: columnWidth,
                            weekdayOverride: newDay.dayOfWeek,
                            weekdayIsToday: newDay.date == widget.today,
                            datePillWrapper: (pill) => Opacity(
                              opacity: numOpacity,
                              child: Transform(
                                alignment: Alignment.center,
                                transform: TimetableMotion.perspective(0.0024)
                                  ..rotateX(angle),
                                child: pill,
                              ),
                            ),
                          );
                        }(),
                    ],
                  ),
                ),
                // 课程格区域：按槽位 diff 决定静止 / 翻牌 / 收起 / 展开
                Positioned(
                  left: 0,
                  right: 0,
                  top: headerHeight,
                  height: gridHeight,
                  child: Stack(
                    children: [
                      // 出场层：仅渲染已变化或已删除的课程格
                      for (final day in oldWeek.days)
                        for (final cluster in day.grid)
                          if (cluster.start < newWeek.periods.length)
                            () {
                              final key = (day.dayOfWeek, cluster.start);
                              final oldSig = oldSigs[key];
                              final newSig = newSigs[key];
                              if (newSig != null && newSig == oldSig) {
                                return const SizedBox.shrink();
                              }
                              final st =
                                  ord(day.dayOfWeek) * 30.0 +
                                  cluster.start * 10.0;
                              if (newSig != null) {
                                final p = TimetableMotion.curved(
                                  elapsed,
                                  st,
                                  200,
                                  Curves.easeInCubic,
                                );
                                if (p >= 1.0) return const SizedBox.shrink();
                                return _GridCourseClusterTile(
                                  day: day,
                                  cluster: cluster,
                                  columnWidth: columnWidth,
                                  rowHeight: rowHeight,
                                  reminder: null,
                                  onTap: widget.onTapCluster,
                                  tileBuilder: (child) => IgnorePointer(
                                    child: Opacity(
                                      opacity: (1.0 - 0.6 * p).clamp(0.0, 1.0),
                                      child: Transform(
                                        alignment: Alignment.center,
                                        transform: TimetableMotion.perspective(
                                          0.0024,
                                        )..rotateX(math.pi / 2 * p),
                                        child: child,
                                      ),
                                    ),
                                  ),
                                );
                              }
                              final p = TimetableMotion.curved(
                                elapsed,
                                st,
                                250,
                                Curves.easeInCubic,
                              );
                              if (p >= 1.0) return const SizedBox.shrink();
                              return _GridCourseClusterTile(
                                day: day,
                                cluster: cluster,
                                columnWidth: columnWidth,
                                rowHeight: rowHeight,
                                reminder: null,
                                onTap: widget.onTapCluster,
                                tileBuilder: (child) => IgnorePointer(
                                  child: Opacity(
                                    opacity: (1.0 - p).clamp(0.0, 1.0),
                                    child: Transform.scale(
                                      scale: ui.lerpDouble(1.0, 0.4, p)!,
                                      alignment: Alignment.topCenter,
                                      child: child,
                                    ),
                                  ),
                                ),
                              );
                            }(),
                      // 进场层：未变静止、变更翻入、新增展开
                      for (final day in newWeek.days)
                        for (final cluster in day.grid)
                          if (cluster.start < newWeek.periods.length)
                            () {
                              final key = (day.dayOfWeek, cluster.start);
                              final oldSig = oldSigs[key];
                              final newSig = newSigs[key];
                              if (oldSig != null && oldSig == newSig) {
                                return _GridCourseClusterTile(
                                  day: day,
                                  cluster: cluster,
                                  columnWidth: columnWidth,
                                  rowHeight: rowHeight,
                                  reminder: widget.reminder,
                                  onTap: widget.onTapCluster,
                                );
                              }
                              final st =
                                  ord(day.dayOfWeek) * 30.0 +
                                  cluster.start * 10.0;
                              if (oldSig != null) {
                                if (elapsed < st + 200) {
                                  return const SizedBox.shrink();
                                }
                                final p = TimetableMotion.curved(
                                  elapsed,
                                  st + 200,
                                  360,
                                  TimetableMotion.outBack,
                                );
                                return _GridCourseClusterTile(
                                  day: day,
                                  cluster: cluster,
                                  columnWidth: columnWidth,
                                  rowHeight: rowHeight,
                                  reminder: widget.reminder,
                                  onTap: widget.onTapCluster,
                                  tileBuilder: (child) => Opacity(
                                    opacity: (0.4 + 0.6 * p).clamp(0.0, 1.0),
                                    child: Transform(
                                      alignment: Alignment.center,
                                      transform: TimetableMotion.perspective(
                                        0.0024,
                                      )..rotateX(-math.pi / 2 * (1.0 - p)),
                                      child: child,
                                    ),
                                  ),
                                );
                              }
                              final p = TimetableMotion.curved(
                                elapsed,
                                st + 170,
                                390,
                                TimetableMotion.outBack,
                              );
                              final fade = TimetableMotion.fade(
                                elapsed,
                                st + 170,
                                220,
                                Curves.easeOutCubic,
                              );
                              return _GridCourseClusterTile(
                                day: day,
                                cluster: cluster,
                                columnWidth: columnWidth,
                                rowHeight: rowHeight,
                                reminder: widget.reminder,
                                onTap: widget.onTapCluster,
                                tileBuilder: (child) => Opacity(
                                  opacity: fade,
                                  child: Transform(
                                    alignment: Alignment.topCenter,
                                    transform: Matrix4.diagonal3Values(
                                      1.0,
                                      p.clamp(0.01, 1.15),
                                      1.0,
                                    ),
                                    child: child,
                                  ),
                                ),
                              );
                            }(),
                    ],
                  ),
                ),
              ],
            );
          },
        );

      case TimetableGridAnimation.elasticParallax:
        final sweepW = math.min(totalW, visiblePaneWidth) + 12.0;
        final oldHeader = IgnorePointer(
          child: SizedBox(
            height: headerHeight,
            child: Row(
              children: [
                for (final day in oldWeek.days)
                  _GridDayHeader(
                    day: day,
                    isToday: day.date == widget.today,
                    width: columnWidth,
                  ),
              ],
            ),
          ),
        );
        final newHeader = SizedBox(
          height: headerHeight,
          child: Row(
            children: [
              for (final day in newWeek.days)
                _GridDayHeader(
                  day: day,
                  isToday: day.date == widget.today,
                  width: columnWidth,
                ),
            ],
          ),
        );
        return AnimatedBuilder(
          animation: _transition,
          builder: (context, _) {
            final elapsed = _transition.value * totalMs;
            final oldHeadP = TimetableMotion.curved(
              elapsed,
              0,
              290,
              TimetableMotion.parallaxOut,
            );
            final newHeadP = TimetableMotion.curved(
              elapsed,
              60,
              540,
              TimetableMotion.springParallaxHeader,
            );
            return Stack(
              clipBehavior: Clip.hardEdge,
              children: [
                if (oldHeadP < 1.0)
                  Positioned(
                    left: 0,
                    right: 0,
                    top: 0,
                    height: headerHeight,
                    child: Transform.translate(
                      offset: Offset(-dir * sweepW * oldHeadP, 0),
                      child: oldHeader,
                    ),
                  ),
                Positioned(
                  left: 0,
                  right: 0,
                  top: 0,
                  height: headerHeight,
                  child: Transform.translate(
                    offset: Offset(dir * sweepW * (1.0 - newHeadP), 0),
                    child: newHeader,
                  ),
                ),
                Positioned(
                  left: 0,
                  right: 0,
                  top: headerHeight,
                  height: gridHeight,
                  child: Stack(
                    children: [
                      for (final day in oldWeek.days)
                        for (final cluster in day.grid)
                          if (cluster.start < newWeek.periods.length)
                            () {
                              final r = cluster.start;
                              final p = TimetableMotion.curved(
                                elapsed,
                                r * 14.0,
                                290.0 + r * 6.0,
                                TimetableMotion.parallaxOut,
                              );
                              if (p >= 1.0) return const SizedBox.shrink();
                              return _GridCourseClusterTile(
                                day: day,
                                cluster: cluster,
                                columnWidth: columnWidth,
                                rowHeight: rowHeight,
                                reminder: null,
                                onTap: widget.onTapCluster,
                                tileBuilder: (child) => IgnorePointer(
                                  child: Transform.translate(
                                    offset: Offset(-dir * sweepW * 1.05 * p, 0),
                                    child: child,
                                  ),
                                ),
                              );
                            }(),
                      for (final day in newWeek.days)
                        for (final cluster in day.grid)
                          if (cluster.start < newWeek.periods.length)
                            () {
                              final r = cluster.start;
                              final dl = 80.0 + r * 16.0;
                              final sp = TimetableMotion.parallaxRowSpring(r);
                              final p = TimetableMotion.curved(
                                elapsed,
                                dl,
                                560,
                                sp,
                              );
                              final st = TimetableMotion.unit(elapsed, dl, 520);
                              final stretch = st <= 0.35
                                  ? Curves.easeOut.transform(st / 0.35)
                                  : Curves.easeOut.transform(
                                      1.0 - ((st - 0.35) / 0.65),
                                    );
                              final sx = 1.0 + 0.12 * stretch;
                              final sy = 1.0 - 0.05 * stretch;
                              return _GridCourseClusterTile(
                                day: day,
                                cluster: cluster,
                                columnWidth: columnWidth,
                                rowHeight: rowHeight,
                                reminder: widget.reminder,
                                onTap: widget.onTapCluster,
                                tileBuilder: (child) => Transform.translate(
                                  offset: Offset(dir * sweepW * (1.0 - p), 0),
                                  child: Transform(
                                    alignment: Alignment.center,
                                    transform: Matrix4.diagonal3Values(
                                      sx,
                                      sy,
                                      1.0,
                                    ),
                                    child: child,
                                  ),
                                ),
                              );
                            }(),
                    ],
                  ),
                ),
              ],
            );
          },
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    if (widget.reminder != null
        ? widget.reminder!.token != _handledReminderToken
        : widget.todayNavigationVersion != _handledTodayVersion) {
      WidgetsBinding.instance.addPostFrameCallback(
        (_) => _revealNavigationTarget(),
      );
    }
    final l10n = context.l10n;
    final week = widget.week;
    final hasScheduled = week.days.any((day) => day.grid.isNotEmpty);
    final insets = context.listInsets;
    final padding = insets.page(
      top: context.contentTopPadding + widget.topExtraPadding,
      bottom: 20 + context.bottomInset,
    );

    if (!hasScheduled && week.snapshot.courses.isEmpty) {
      return SingleChildScrollView(
        controller: widget.verticalController,
        padding: padding,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (widget.topBanner case final banner?) ...[
              banner,
              const SizedBox(height: infoSectionContentGap),
            ],
            SizedBox(
              height: 320,
              child: NullStatus(
                label: l10n.timetableEmptyNoCourses,
                illustration: const TimetableIllustration(),
              ),
            ),
            UnscheduledCoursesSection(
              courses: _unscheduledCourses,
              noteEntries: _noteEntries,
              onTapCourse: widget.onTapUnscheduledCourse,
              onTapNote: widget.onTapUnscheduledNote,
            ),
          ],
        ),
      );
    }

    final textScale = MediaQuery.textScalerOf(context).scale(1).clamp(1.0, 1.8);
    final periodAxisWidth = 38.0 * textScale.clamp(1.0, 1.4);
    final headerHeight = 56.0 * textScale.clamp(1.0, 1.5);
    final rowHeight = 72.0 * textScale.clamp(1.0, 1.6);
    final periods = week.periods;
    final colorScheme = context.colorScheme;
    final cardSurface = SurfaceLevel.card.colorOf(colorScheme);
    final alternateRow = SurfaceLevel.block
        .colorOf(colorScheme)
        .withValues(alpha: 0.35);
    final firstMonth = weekDateMonth(week.days.first.date);
    final monthText = firstMonth != null
        ? l10n.timetableMonthTemplate(firstMonth)
        : l10n.timetablePeriodHeader;
    final isAnimating = _previousWeek != null && _transition.value < 1.0;

    return SingleChildScrollView(
      controller: widget.verticalController,
      padding: padding,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (widget.topBanner case final banner?) ...[
            banner,
            const SizedBox(height: infoSectionContentGap),
          ],
          if (periods.isEmpty)
            SizedBox(
              height: 280,
              child: NullStatus(
                label: l10n.timetableEmptyNoCourses,
                illustration: const TimetableIllustration(),
              ),
            )
          else
            LayoutBuilder(
              builder: (context, constraints) {
                final available = math.max(
                  0.0,
                  constraints.maxWidth - periodAxisWidth,
                );
                final minColumn = textScale > 1.15 ? 72.0 * textScale : 48.0;
                final columnWidth = math.max(available / 7, minColumn);
                _lastColumnWidth = columnWidth;
                final gridHeight = rowHeight * periods.length;
                final totalW = columnWidth * 7;
                final totalH = headerHeight + gridHeight;

                return Surface(
                  color: cardSurface,
                  shape: AppShape.lg,
                  clipBehavior: Clip.antiAlias,
                  child: SurfaceScope(
                    level: SurfaceLevel.card,
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        RepaintBoundary(
                          child: SizedBox(
                            width: periodAxisWidth,
                            child: Column(
                              children: [
                                SizedBox(
                                  height: headerHeight,
                                  child: Center(
                                    child: RollingMonthLabel(
                                      label: monthText,
                                      direction: _transitionDir,
                                      style: AppTextStyle.caption2
                                          .of(context)
                                          .copyWith(
                                            color: colorScheme.onSurfaceVariant,
                                          ),
                                    ),
                                  ),
                                ),
                                for (final (index, period) in periods.indexed)
                                  ColoredBox(
                                    key: _rowKeys.putIfAbsent(
                                      index,
                                      GlobalKey.new,
                                    ),
                                    color: index.isEven
                                        ? cardSurface
                                        : alternateRow,
                                    child: SizedBox(
                                      height: rowHeight,
                                      width: periodAxisWidth,
                                      child: Align(
                                        alignment: Alignment.topCenter,
                                        child: Padding(
                                          padding: const EdgeInsets.only(
                                            top: 12,
                                          ),
                                          child: Text(
                                            period.toString().padLeft(2, '0'),
                                            maxLines: 1,
                                            style: AppTextStyle.caption2
                                                .of(context)
                                                .toTabular
                                                .copyWith(
                                                  color: colorScheme
                                                      .onSurfaceVariant,
                                                ),
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        ),
                        Expanded(
                          child: SingleChildScrollView(
                            controller: widget.horizontalController,
                            scrollDirection: Axis.horizontal,
                            child: RepaintBoundary(
                              child: SizedBox(
                                width: totalW,
                                height: totalH,
                                child: Stack(
                                  clipBehavior: Clip.hardEdge,
                                  children: [
                                    // 固定斑马底纹，切周时不跟随晃动
                                    Positioned(
                                      left: 0,
                                      right: 0,
                                      top: headerHeight,
                                      height: gridHeight,
                                      child: Column(
                                        children: [
                                          for (
                                            var index = 0;
                                            index < periods.length;
                                            index++
                                          )
                                            Expanded(
                                              child: ColoredBox(
                                                color: index.isEven
                                                    ? cardSurface
                                                    : alternateRow,
                                                child: const SizedBox.expand(),
                                              ),
                                            ),
                                        ],
                                      ),
                                    ),
                                    if (isAnimating)
                                      Positioned.fill(
                                        child: _buildAnimatedPane(
                                          oldWeek: _previousWeek!,
                                          newWeek: week,
                                          columnWidth: columnWidth,
                                          headerHeight: headerHeight,
                                          rowHeight: rowHeight,
                                          gridHeight: gridHeight,
                                          visiblePaneWidth: available,
                                        ),
                                      )
                                    else
                                      Positioned.fill(
                                        child: _buildStaticPane(
                                          week: week,
                                          columnWidth: columnWidth,
                                          headerHeight: headerHeight,
                                          rowHeight: rowHeight,
                                          gridHeight: gridHeight,
                                          interactive: true,
                                        ),
                                      ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          AnimatedSwitcher(
            duration: context.motionDuration(const Duration(milliseconds: 260)),
            switchInCurve: Curves.easeOutCubic,
            switchOutCurve: Curves.easeInCubic,
            child: KeyedSubtree(
              key: ValueKey<int>(week.snapshot.week),
              child: UnscheduledCoursesSection(
                courses: _unscheduledCourses,
                noteEntries: _noteEntries,
                onTapCourse: widget.onTapUnscheduledCourse,
                onTapNote: widget.onTapUnscheduledNote,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _GridDayColumn extends StatelessWidget {
  const _GridDayColumn({
    required this.day,
    required this.isToday,
    required this.periodCount,
    required this.columnWidth,
    required this.headerHeight,
    required this.rowHeight,
    required this.gridHeight,
    required this.reminder,
    required this.onTapCluster,
  });

  final TimetableDay day;
  final bool isToday;
  final int periodCount;
  final double columnWidth;
  final double headerHeight;
  final double rowHeight;
  final double gridHeight;
  final ReminderTimetableTarget? reminder;
  final void Function(List<Course> courses, WeekDate? date) onTapCluster;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: columnWidth,
      height: headerHeight + gridHeight,
      child: Column(
        children: [
          SizedBox(
            height: headerHeight,
            child: _GridDayHeader(
              day: day,
              isToday: isToday,
              width: columnWidth,
            ),
          ),
          SizedBox(
            width: columnWidth,
            height: gridHeight,
            child: Stack(
              children: [
                for (final cluster in day.grid)
                  if (cluster.start < periodCount)
                    _GridCourseClusterTile(
                      day: day,
                      cluster: cluster,
                      columnWidth: columnWidth,
                      rowHeight: rowHeight,
                      reminder: reminder,
                      onTap: onTapCluster,
                      leftOverride: 0,
                    ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _GridDayHeader extends StatelessWidget {
  const _GridDayHeader({
    required this.day,
    required this.isToday,
    required this.width,
    this.weekdayOverride,
    this.weekdayIsToday,
    this.datePillWrapper,
  });

  final TimetableDay day;
  final bool isToday;
  final double width;
  final int? weekdayOverride;
  final bool? weekdayIsToday;
  final Widget Function(Widget pill)? datePillWrapper;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final colorScheme = context.colorScheme;
    final weekday = timetableWeekdayShort(
      l10n,
      weekdayOverride ?? day.dayOfWeek,
    );
    final effectiveWeekdayToday = weekdayIsToday ?? isToday;
    final dayNumber = weekDateDay(day.date);
    Widget datePill = DecoratedBox(
      decoration: ShapeDecoration(
        color: isToday ? colorScheme.primary : Colors.transparent,
        shape: AppShape.full,
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
        child: Text(
          dayNumber?.toString() ?? '—',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: AppTextStyle.footnote
              .of(context, emphasized: true)
              .toTabular
              .copyWith(
                color: isToday ? colorScheme.onPrimary : colorScheme.onSurface,
              ),
        ),
      ),
    );
    if (datePillWrapper != null) {
      datePill = datePillWrapper!(datePill);
    }
    return Semantics(
      label: l10n.timetableGridHeaderSemantics(
        weekday,
        day.date?.date ?? l10n.timetableDateMissing,
      ),
      selected: isToday,
      child: SizedBox(
        width: width,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 2),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            spacing: 2,
            children: [
              Text(
                l10n.timetableWeekdayTemplate(weekday),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTextStyle.caption2
                    .of(context, emphasized: effectiveWeekdayToday)
                    .copyWith(
                      color: effectiveWeekdayToday
                          ? colorScheme.primary
                          : colorScheme.onSurfaceVariant,
                    ),
              ),
              datePill,
            ],
          ),
        ),
      ),
    );
  }
}

class _GridCourseClusterTile extends StatelessWidget {
  const _GridCourseClusterTile({
    required this.day,
    required this.cluster,
    required this.columnWidth,
    required this.rowHeight,
    required this.reminder,
    required this.onTap,
    this.leftOverride,
    this.tileBuilder,
  });

  final TimetableDay day;
  final SpanCluster cluster;
  final double columnWidth;
  final double rowHeight;
  final ReminderTimetableTarget? reminder;
  final void Function(List<Course> courses, WeekDate? date) onTap;
  final double? leftOverride;
  final Widget Function(Widget child)? tileBuilder;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final colorScheme = context.colorScheme;
    final courses = <Course>[];
    final seen = <String>{};
    for (final span in cluster.spans) {
      if (seen.add(span.course.id)) {
        courses.add(span.course);
      }
    }
    if (courses.isEmpty) {
      return const SizedBox.shrink();
    }
    final primary = courses.first;
    final hasConflict = courses.length > 1;
    final isReminder =
        reminder != null &&
        day.dayOfWeek == reminder!.date.dayOfWeek &&
        courses.any((course) => reminder!.courseIds.contains(course.id));
    final accent = isReminder
        ? colorScheme.primary
        : subjectAccentColor(primary.name, colorScheme.brightness);
    final weekday = timetableWeekdayShort(l10n, day.dayOfWeek);
    final summary = courses
        .map(
          (course) => l10n.timetableCourseCellSemantics(
            course.name,
            weekday,
            formatPeriods(l10n, course.periods),
            course.location.trim().isEmpty
                ? l10n.timetableLocationMissing
                : course.location,
          ),
        )
        .join(' ');
    final semanticLabel = hasConflict
        ? l10n.timetableConflictCellSemantics(summary, courses.length)
        : l10n.timetableCourseDetailSemantics(summary);
    final top = cluster.start * rowHeight;
    final height = (cluster.end - cluster.start) * rowHeight;
    final left = leftOverride ?? (day.dayOfWeek - 1) * columnWidth;
    final location = primary.location.trim();

    Widget card = Padding(
      padding: const EdgeInsets.all(2),
      child: Semantics(
        button: true,
        label: semanticLabel,
        hint: isReminder ? l10n.timetableReminderHighlighted : null,
        excludeSemantics: true,
        child: PressSurface(
          fill: context.raisedSurfaceLevel.colorOf(colorScheme),
          shape: AppShape.sm,
          childFills: true,
          clipsChild: true,
          onPressed: () => onTap(courses, day.date),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(4, 4, 4, 4),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 4,
              children: [
                SizedBox(
                  width: isReminder ? 4 : 3,
                  child: DecoratedBox(
                    decoration: ShapeDecoration(
                      color: accent,
                      shape: AppShape.full,
                    ),
                  ),
                ),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    spacing: 2,
                    children: [
                      if (hasConflict || isReminder)
                        Align(
                          alignment: AlignmentDirectional.centerEnd,
                          child: Wrap(
                            spacing: 2,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              if (isReminder)
                                GlyphIcon(
                                  HatuGlyphs.bell,
                                  size: 12,
                                  color: colorScheme.primary,
                                ),
                              if (hasConflict)
                                DecoratedBox(
                                  decoration: ShapeDecoration(
                                    color: colorScheme.primary,
                                    shape: AppShape.full,
                                  ),
                                  child: Padding(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 4,
                                      vertical: 1,
                                    ),
                                    child: Text(
                                      l10n.timetableConflictBadge(
                                        courses.length,
                                      ),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: AppTextStyle.caption2
                                          .of(context, emphasized: true)
                                          .copyWith(
                                            color: colorScheme.onPrimary,
                                          ),
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                      Flexible(
                        child: Text(
                          primary.name,
                          maxLines: math.max(
                            2,
                            (cluster.end - cluster.start) * 2,
                          ),
                          overflow: TextOverflow.ellipsis,
                          style: AppTextStyle.caption1
                              .of(context, emphasized: true)
                              .copyWith(color: colorScheme.onSurface),
                        ),
                      ),
                      if (location.isNotEmpty && (height - 12) >= 56)
                        Flexible(
                          child: Text(
                            location,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: AppTextStyle.caption2
                                .of(context)
                                .copyWith(color: colorScheme.onSurfaceVariant),
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    if (tileBuilder != null) {
      card = tileBuilder!(card);
    }

    return Positioned(
      left: left,
      top: top,
      width: columnWidth,
      height: height,
      child: card,
    );
  }
}
