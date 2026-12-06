import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:hatucampushub/app/appearance_preferences.dart';
import 'package:hatucampushub/data/core/course.dart';
import 'package:hatucampushub/data/core/week_date.dart';
import 'package:hatucampushub/data/reminder/reminder_timetable_target.dart';
import 'package:hatucampushub/data/timetable/timetable_timeline.dart';
import 'package:hatucampushub/data/timetable/timetable_week.dart';
import 'package:hatucampushub/l10n/l10n.dart';
import 'package:hatucampushub/ui/icons/icons.dart';
import 'package:hatucampushub/views/timetable/timetable_animations.dart';
import 'package:hatucampushub/views/timetable/timetable_format.dart';
import 'package:prism_ui/prism_ui.dart';

enum _TimelineTransitionKind { none, entrance, week, day }

class TimetableTimelineView extends StatefulWidget {
  const TimetableTimelineView({
    super.key,
    required this.week,
    required this.today,
    required this.now,
    required this.isDayView,
    required this.selectedDay,
    required this.onSelectDay,
    required this.reminder,
    required this.todayNavigationVersion,
    required this.scrollController,
    required this.dayStripController,
    required this.onTapCourse,
    required this.onTapUnscheduledCourse,
    required this.onTapUnscheduledNote,
    this.topBanner,
    this.topExtraPadding = 0,
    this.weekDirection = 1,
    this.dayDirection = 1,
    this.timelineAnimation = TimetableTimelineAnimation.axisGrowth,
    this.dayAnimation = TimetableDayAnimation.directionalPage,
  });

  final TimetableWeek week;
  final WeekDate today;
  final DateTime now;
  final bool isDayView;
  final int selectedDay;
  final ValueChanged<int> onSelectDay;
  final ReminderTimetableTarget? reminder;
  final int todayNavigationVersion;
  final ScrollController scrollController;
  final ScrollController dayStripController;
  final void Function(Course course, WeekDate? date) onTapCourse;
  final ValueChanged<Course> onTapUnscheduledCourse;
  final ValueChanged<String> onTapUnscheduledNote;
  final Widget? topBanner;
  final double topExtraPadding;
  final int weekDirection;
  final int dayDirection;
  final TimetableTimelineAnimation timelineAnimation;
  final TimetableDayAnimation dayAnimation;

  @override
  State<TimetableTimelineView> createState() => _TimetableTimelineViewState();
}

class _TimetableTimelineViewState extends State<TimetableTimelineView>
    with SingleTickerProviderStateMixin {
  late final AnimationController _entrance = AnimationController(
    vsync: this,
    value: 1,
  );
  int _handledTodayVersion = 0;
  String? _handledReminderToken;
  final _todaySectionKey = GlobalKey();
  final _reminderItemKey = GlobalKey();
  final _dayChipKeys = {
    for (var day = DateTime.monday; day <= DateTime.sunday; day++)
      day: GlobalKey(),
  };
  late List<Course> _unscheduledCourses = unscheduledCoursesOf(
    widget.week.snapshot,
  );
  late List<String> _noteEntries = unscheduledNoteEntries(widget.week);

  TimetableWeek? _previousWeek;
  int? _previousDay;
  List<Course> _previousUnscheduledCourses = const [];
  List<String> _previousNoteEntries = const [];
  _TimelineTransitionKind _transitionKind = _TimelineTransitionKind.none;
  int _transitionDir = 1;
  int _transitionDurationMs = 450;

  @override
  void initState() {
    super.initState();
    _entrance.addStatusListener(_onAnimationStatus);
    if (widget.isDayView) _scheduleRevealSelectedDay();
  }

  void _onAnimationStatus(AnimationStatus status) {
    if (status == AnimationStatus.completed &&
        (_previousWeek != null ||
            _transitionKind != _TimelineTransitionKind.none) &&
        mounted) {
      setState(() {
        _previousWeek = null;
        _previousDay = null;
        _previousUnscheduledCourses = const [];
        _previousNoteEntries = const [];
        _transitionKind = _TimelineTransitionKind.none;
      });
    }
  }

  @override
  void didUpdateWidget(TimetableTimelineView oldWidget) {
    super.didUpdateWidget(oldWidget);
    final oldUnscheduled = _unscheduledCourses;
    final oldNotes = _noteEntries;
    if (oldWidget.week != widget.week) {
      _unscheduledCourses = unscheduledCoursesOf(widget.week.snapshot);
      _noteEntries = unscheduledNoteEntries(widget.week);
    }

    final weekChanged =
        oldWidget.week.snapshot.week != widget.week.snapshot.week;
    final viewChanged = oldWidget.isDayView != widget.isDayView;
    final dayChanged =
        widget.isDayView &&
        !viewChanged &&
        oldWidget.selectedDay != widget.selectedDay;

    if (weekChanged) {
      _handledTodayVersion = 0;
      _handledReminderToken = null;
      _startTransition(
        kind: _TimelineTransitionKind.week,
        previousWeek: oldWidget.week,
        previousDay: oldWidget.selectedDay,
        previousUnscheduled: oldUnscheduled,
        previousNotes: oldNotes,
        direction: widget.weekDirection,
        dayDistance: 1,
      );
    } else if (viewChanged) {
      _handledTodayVersion = 0;
      _handledReminderToken = null;
      _startTransition(
        kind: _TimelineTransitionKind.entrance,
        previousWeek: null,
        previousDay: null,
        previousUnscheduled: const [],
        previousNotes: const [],
        direction: 1,
        dayDistance: 1,
      );
    } else if (dayChanged) {
      _startTransition(
        kind: _TimelineTransitionKind.day,
        previousWeek: oldWidget.week,
        previousDay: oldWidget.selectedDay,
        previousUnscheduled: oldUnscheduled,
        previousNotes: oldNotes,
        direction: widget.dayDirection,
        dayDistance: (widget.selectedDay - oldWidget.selectedDay).abs().clamp(
          1,
          6,
        ),
      );
    }

    if (widget.isDayView &&
        (!oldWidget.isDayView ||
            oldWidget.selectedDay != widget.selectedDay ||
            oldWidget.todayNavigationVersion !=
                widget.todayNavigationVersion)) {
      _scheduleRevealSelectedDay();
    }
    if (oldWidget.reminder?.token != widget.reminder?.token) {
      _handledReminderToken = null;
    }
  }

  @override
  void dispose() {
    _entrance.removeStatusListener(_onAnimationStatus);
    _entrance.dispose();
    super.dispose();
  }

  int _visibleItemCount() {
    if (widget.isDayView) {
      final index = (widget.selectedDay - 1).clamp(
        0,
        widget.week.days.length - 1,
      );
      return math.min(8, math.max(1, widget.week.days[index].timeline.length));
    }
    var count = 0;
    for (final day in widget.week.days) {
      count += math.max(1, day.timeline.length);
      if (count >= 10) {
        return 10;
      }
    }
    return count;
  }

  void _startTransition({
    required _TimelineTransitionKind kind,
    required TimetableWeek? previousWeek,
    required int? previousDay,
    required List<Course> previousUnscheduled,
    required List<String> previousNotes,
    required int direction,
    required int dayDistance,
  }) {
    if (context.disableAnimations) {
      _previousWeek = null;
      _previousDay = null;
      _previousUnscheduledCourses = const [];
      _previousNoteEntries = const [];
      _transitionKind = _TimelineTransitionKind.none;
      _entrance.value = 1.0;
      return;
    }
    _previousWeek = previousWeek;
    _previousDay = previousDay;
    _previousUnscheduledCourses = previousUnscheduled;
    _previousNoteEntries = previousNotes;
    _transitionKind = kind;
    _transitionDir = direction >= 0 ? 1 : -1;
    _transitionDurationMs = widget.isDayView
        ? TimetableMotion.dayDurationMs(
            widget.dayAnimation,
            isWeekSwitch: kind == _TimelineTransitionKind.week,
            dayDistance: dayDistance,
          )
        : TimetableMotion.timelineDurationMs(
            widget.timelineAnimation,
            _visibleItemCount(),
          );
    _entrance
      ..duration = Duration(milliseconds: _transitionDurationMs)
      ..forward(from: 0.0);
  }

  void _scheduleRevealSelectedDay() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final chipContext = _dayChipKeys[widget.selectedDay]?.currentContext;
      if (chipContext == null || !widget.dayStripController.hasClients) {
        return;
      }
      unawaited(
        widget.dayStripController.position.ensureVisible(
          chipContext.findRenderObject()!,
          alignment: 0.5,
          duration: context.motionDuration(commonDuration),
          curve: Curves.easeOutCubic,
        ),
      );
    });
  }

  void _scheduleRevealTodaySection() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final targetContext = _todaySectionKey.currentContext;
      if (!mounted ||
          targetContext == null ||
          !widget.scrollController.hasClients) {
        return;
      }
      _handledTodayVersion = widget.todayNavigationVersion;
      unawaited(
        Scrollable.ensureVisible(
          targetContext,
          alignment: 0.05,
          duration: context.motionDuration(commonDuration),
          curve: Curves.easeOutCubic,
        ),
      );
    });
  }

  void _scheduleRevealReminder(String token) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final targetContext = _reminderItemKey.currentContext;
      if (!mounted ||
          targetContext == null ||
          !widget.scrollController.hasClients) {
        return;
      }
      if (widget.reminder?.token != token) return;
      _handledReminderToken = token;
      _handledTodayVersion = widget.todayNavigationVersion;
      unawaited(
        Scrollable.ensureVisible(
          targetContext,
          alignment: 0.25,
          duration: context.motionDuration(commonDuration),
          curve: Curves.easeOutCubic,
        ),
      );
    });
  }

  Widget _buildWeekTimelineLayer(
    BuildContext context, {
    required TimetableWeek week,
    required List<Course> unscheduledCourses,
    required List<String> noteEntries,
    required int nowSeconds,
    required bool isOutgoing,
    required _WeekTimelineMotionSpec? motion,
  }) {
    var orderCounter = 0;
    var reminderKeyUsed = false;
    final days = week.days;
    final unscheduled = UnscheduledCoursesSection(
      courses: unscheduledCourses,
      noteEntries: noteEntries,
      onTapCourse: widget.onTapUnscheduledCourse,
      onTapNote: widget.onTapUnscheduledNote,
    );

    final children = <Widget>[
      for (final (dayIndex, day) in days.indexed) ...[
        if (dayIndex > 0) const SizedBox(height: infoSectionSpacing),
        _TimelineDaySection(
          key: !isOutgoing && day.date == widget.today
              ? _todaySectionKey
              : null,
          day: day,
          dayIndex: dayIndex,
          today: widget.today,
          now: widget.now,
          nowSeconds: nowSeconds,
          isDayView: false,
          showDateHeader: true,
          reminder: isOutgoing ? null : widget.reminder,
          nextItemOrder: () => orderCounter++,
          takeReminderKey: () {
            if (isOutgoing || reminderKeyUsed) {
              return null;
            }
            reminderKeyUsed = true;
            return _reminderItemKey;
          },
          onTapCourse: widget.onTapCourse,
          weekMotion: motion,
          dayMotion: null,
          isOutgoing: isOutgoing,
        ),
      ],
      if (unscheduledCourses.isNotEmpty || noteEntries.isNotEmpty)
        motion != null
            ? _AnimatedWeekUnscheduled(
                motion: motion,
                isOutgoing: isOutgoing,
                order: orderCounter,
                dayCount: days.length,
                child: unscheduled,
              )
            : unscheduled,
    ];

    final column = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: children,
    );
    return isOutgoing ? IgnorePointer(child: column) : column;
  }

  Widget _buildDayContentLayer(
    BuildContext context, {
    required TimetableWeek week,
    required int selectedDay,
    required List<Course> unscheduledCourses,
    required List<String> noteEntries,
    required int nowSeconds,
    required bool isOutgoing,
    required _DayRelayMotionSpec? relayMotion,
    required bool hideRowRailLines,
  }) {
    final day = week.days[(selectedDay - 1).clamp(0, week.days.length - 1)];
    var orderCounter = 0;
    var reminderKeyUsed = false;
    final unscheduled = UnscheduledCoursesSection(
      courses: unscheduledCourses,
      noteEntries: noteEntries,
      onTapCourse: widget.onTapUnscheduledCourse,
      onTapNote: widget.onTapUnscheduledNote,
    );

    final section = _TimelineDaySection(
      day: day,
      dayIndex: 0,
      today: widget.today,
      now: widget.now,
      nowSeconds: nowSeconds,
      isDayView: true,
      showDateHeader: false,
      reminder: isOutgoing ? null : widget.reminder,
      nextItemOrder: () => orderCounter++,
      takeReminderKey: () {
        if (isOutgoing || reminderKeyUsed) {
          return null;
        }
        reminderKeyUsed = true;
        return _reminderItemKey;
      },
      onTapCourse: widget.onTapCourse,
      weekMotion: null,
      dayMotion: relayMotion,
      isOutgoing: isOutgoing,
      hideRowRailLines: hideRowRailLines,
    );

    Widget unscheduledWidget = unscheduled;
    if (relayMotion != null &&
        (unscheduledCourses.isNotEmpty || noteEntries.isNotEmpty)) {
      unscheduledWidget = _AnimatedDayRelayElement(
        motion: relayMotion,
        isOutgoing: isOutgoing,
        rowIndex: day.timeline.length + 1,
        isUnscheduled: true,
        child: unscheduled,
      );
    }

    final column = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [section, unscheduledWidget],
    );
    return isOutgoing ? IgnorePointer(child: column) : column;
  }

  Widget _buildWeekTimelineBody(BuildContext context, int nowSeconds) {
    final week = widget.week;
    final animating =
        _transitionKind != _TimelineTransitionKind.none &&
        _entrance.value < 1.0;

    if (!animating) {
      return _buildWeekTimelineLayer(
        context,
        week: week,
        unscheduledCourses: _unscheduledCourses,
        noteEntries: _noteEntries,
        nowSeconds: nowSeconds,
        isOutgoing: false,
        motion: null,
      );
    }

    final totalMs = _transitionDurationMs.toDouble();
    final style = widget.timelineAnimation;

    if (style == TimetableTimelineAnimation.liquidReveal &&
        _previousWeek != null) {
      final oldLayer = _buildWeekTimelineLayer(
        context,
        week: _previousWeek!,
        unscheduledCourses: _previousUnscheduledCourses,
        noteEntries: _previousNoteEntries,
        nowSeconds: nowSeconds,
        isOutgoing: true,
        motion: null,
      );
      final newLayer = _buildWeekTimelineLayer(
        context,
        week: week,
        unscheduledCourses: _unscheduledCourses,
        noteEntries: _noteEntries,
        nowSeconds: nowSeconds,
        isOutgoing: false,
        motion: null,
      );
      final primaryColor = context.colorScheme.primary;
      final dir = _transitionDir.toDouble();
      return AnimatedBuilder(
        animation: _entrance,
        builder: (context, _) {
          final p = Curves.easeInOutCubic.transform(_entrance.value);
          final outScale = ui.lerpDouble(1.0, 0.94, p)!;
          final outOpacity = (1.0 - 0.85 * p).clamp(0.0, 1.0);
          return Stack(
            clipBehavior: Clip.hardEdge,
            children: [
              Positioned(
                left: 0,
                right: 0,
                top: 0,
                child: Opacity(
                  opacity: outOpacity,
                  child: Transform.translate(
                    offset: Offset(-dir * 16.0 * p, 0),
                    child: Transform.scale(
                      scale: outScale,
                      alignment: _transitionDir > 0
                          ? Alignment.centerLeft
                          : Alignment.centerRight,
                      child: oldLayer,
                    ),
                  ),
                ),
              ),
              CustomPaint(
                foregroundPainter: LiquidRingPainter(
                  progress: p,
                  originRight: _transitionDir > 0,
                  color: primaryColor,
                ),
                child: ClipPath(
                  clipper: LiquidCircleClipper(
                    progress: p,
                    originRight: _transitionDir > 0,
                  ),
                  child: newLayer,
                ),
              ),
            ],
          );
        },
      );
    }

    final motion = _WeekTimelineMotionSpec(
      animation: _entrance,
      style: style,
      totalMs: totalMs,
      direction: _transitionDir,
    );

    final newLayer = _buildWeekTimelineLayer(
      context,
      week: week,
      unscheduledCourses: _unscheduledCourses,
      noteEntries: _noteEntries,
      nowSeconds: nowSeconds,
      isOutgoing: false,
      motion: motion,
    );

    if (_previousWeek == null) {
      return newLayer;
    }

    final oldLayer = _buildWeekTimelineLayer(
      context,
      week: _previousWeek!,
      unscheduledCourses: _previousUnscheduledCourses,
      noteEntries: _previousNoteEntries,
      nowSeconds: nowSeconds,
      isOutgoing: true,
      motion: style == TimetableTimelineAnimation.axisGrowth ? null : motion,
    );

    Widget outgoingWidget = oldLayer;
    if (style == TimetableTimelineAnimation.axisGrowth) {
      outgoingWidget = AnimatedBuilder(
        animation: _entrance,
        child: oldLayer,
        builder: (context, child) {
          final elapsed = _entrance.value * totalMs;
          final p = TimetableMotion.curved(elapsed, 0, 180, Curves.easeInCubic);
          if (p >= 1.0) return const SizedBox.shrink();
          return Opacity(
            opacity: (1.0 - p).clamp(0.0, 1.0),
            child: Transform.translate(
              offset: Offset(0, -8.0 * p),
              child: child,
            ),
          );
        },
      );
    }

    return Stack(
      clipBehavior: Clip.hardEdge,
      children: [
        Positioned(left: 0, right: 0, top: 0, child: outgoingWidget),
        newLayer,
      ],
    );
  }

  double _estimatedRelayRailBottom(TimetableDay day) {
    final count = day.timeline.length;
    if (count <= 1) {
      return 20.0;
    }
    return 20.0 + (count - 1) * 102.0;
  }

  Widget _buildDayViewBody(BuildContext context, int nowSeconds) {
    final week = widget.week;
    final style = widget.dayAnimation;
    final isRelay = style == TimetableDayAnimation.timelineRelay;
    final currentDay =
        week.days[(widget.selectedDay - 1).clamp(0, week.days.length - 1)];
    final textScale = MediaQuery.textScalerOf(context).scale(1).clamp(1.0, 1.5);
    final railWidth = 68.0 * textScale;
    final railCenterX = railWidth - 7.0;
    final lineColor = context.colorScheme.outlineVariant;

    final animating =
        _transitionKind != _TimelineTransitionKind.none &&
        _entrance.value < 1.0;

    if (!animating) {
      final content = _buildDayContentLayer(
        context,
        week: week,
        selectedDay: widget.selectedDay,
        unscheduledCourses: _unscheduledCourses,
        noteEntries: _noteEntries,
        nowSeconds: nowSeconds,
        isOutgoing: false,
        relayMotion: null,
        hideRowRailLines: false,
      );
      return content;
    }

    final totalMs = _transitionDurationMs.toDouble();
    final isWeekSwitch = _transitionKind == _TimelineTransitionKind.week;
    final dir = _transitionDir.toDouble();
    final prevWeek = _previousWeek;
    final prevDayNum = _previousDay ?? widget.selectedDay;

    if (prevWeek == null) {
      // 刚切入日视图时的入场过渡
      final content = _buildDayContentLayer(
        context,
        week: week,
        selectedDay: widget.selectedDay,
        unscheduledCourses: _unscheduledCourses,
        noteEntries: _noteEntries,
        nowSeconds: nowSeconds,
        isOutgoing: false,
        relayMotion: null,
        hideRowRailLines: false,
      );
      return AnimatedBuilder(
        animation: _entrance,
        child: content,
        builder: (context, child) {
          final p = Curves.easeOutCubic.transform(_entrance.value);
          return Opacity(
            opacity: p.clamp(0.0, 1.0),
            child: Transform.translate(
              offset: Offset(0, 10.0 * (1.0 - p)),
              child: child,
            ),
          );
        },
      );
    }

    if (isRelay) {
      final prevDayObj =
          prevWeek.days[(prevDayNum - 1).clamp(0, prevWeek.days.length - 1)];
      final fromBottom = prevDayObj.timeline.length <= 1
          ? 20.0
          : _estimatedRelayRailBottom(prevDayObj);
      final toBottom = currentDay.timeline.length <= 1
          ? 20.0
          : _estimatedRelayRailBottom(currentDay);
      final fromHasRail = prevDayObj.timeline.length > 1;
      final toHasRail = currentDay.timeline.length > 1;

      final relayMotion = _DayRelayMotionSpec(
        animation: _entrance,
        totalMs: totalMs,
        direction: _transitionDir,
        offsetDistance: isWeekSwitch ? 40.0 : 24.0,
      );
      final oldLayer = _buildDayContentLayer(
        context,
        week: prevWeek,
        selectedDay: prevDayNum,
        unscheduledCourses: _previousUnscheduledCourses,
        noteEntries: _previousNoteEntries,
        nowSeconds: nowSeconds,
        isOutgoing: true,
        relayMotion: relayMotion,
        hideRowRailLines: true,
      );
      final newLayer = _buildDayContentLayer(
        context,
        week: week,
        selectedDay: widget.selectedDay,
        unscheduledCourses: _unscheduledCourses,
        noteEntries: _noteEntries,
        nowSeconds: nowSeconds,
        isOutgoing: false,
        relayMotion: relayMotion,
        hideRowRailLines: true,
      );

      return AnimatedBuilder(
        animation: _entrance,
        builder: (context, _) {
          final elapsed = _entrance.value * totalMs;
          final railP = TimetableMotion.curved(
            elapsed,
            60,
            440,
            TimetableMotion.emphasized,
          );
          final bottomY = ui.lerpDouble(fromBottom, toBottom, railP)!;
          final railOpacity = fromHasRail && toHasRail
              ? 1.0
              : toHasRail
              ? railP.clamp(0.0, 1.0)
              : fromHasRail
              ? (1.0 - railP).clamp(0.0, 1.0)
              : 0.0;
          return CustomPaint(
            painter: PersistentRelayRailPainter(
              lineColor: lineColor,
              railCenterX: railCenterX,
              topY: 20.0,
              bottomY: bottomY,
              opacity: railOpacity,
            ),
            child: Stack(
              clipBehavior: Clip.hardEdge,
              children: [
                Positioned(left: 0, right: 0, top: 0, child: oldLayer),
                newLayer,
              ],
            ),
          );
        },
      );
    }

    final oldLayer = _buildDayContentLayer(
      context,
      week: prevWeek,
      selectedDay: prevDayNum,
      unscheduledCourses: _previousUnscheduledCourses,
      noteEntries: _previousNoteEntries,
      nowSeconds: nowSeconds,
      isOutgoing: true,
      relayMotion: null,
      hideRowRailLines: false,
    );
    final newLayer = _buildDayContentLayer(
      context,
      week: week,
      selectedDay: widget.selectedDay,
      unscheduledCourses: _unscheduledCourses,
      noteEntries: _noteEntries,
      nowSeconds: nowSeconds,
      isOutgoing: false,
      relayMotion: null,
      hideRowRailLines: false,
    );

    final colorScheme = context.colorScheme;
    final cardSurface = SurfaceLevel.card.colorOf(colorScheme);
    final pageBg = SurfaceLevel.page.colorOf(colorScheme);

    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth.isFinite
            ? constraints.maxWidth
            : MediaQuery.sizeOf(context).width;

        return AnimatedBuilder(
          animation: _entrance,
          builder: (context, _) {
            final t = _entrance.value;
            final elapsed = t * totalMs;

            switch (style) {
              case TimetableDayAnimation.directionalPage:
                final p = TimetableMotion.outQuint.transform(t);
                final slideW = width + 8.0;
                if (isWeekSwitch) {
                  return Stack(
                    clipBehavior: Clip.hardEdge,
                    children: [
                      Positioned(
                        left: 0,
                        right: 0,
                        top: 0,
                        child: Opacity(
                          opacity: (1.0 - p).clamp(0.0, 1.0),
                          child: Transform.translate(
                            offset: Offset(-dir * slideW * 0.3 * p, 0),
                            child: Transform.scale(
                              scale: ui.lerpDouble(1.0, 0.94, p)!,
                              child: oldLayer,
                            ),
                          ),
                        ),
                      ),
                      Transform.translate(
                        offset: Offset(dir * slideW * (1.0 - p), 0),
                        child: newLayer,
                      ),
                    ],
                  );
                }
                return Stack(
                  clipBehavior: Clip.hardEdge,
                  children: [
                    Positioned(
                      left: 0,
                      right: 0,
                      top: 0,
                      child: Transform.translate(
                        offset: Offset(-dir * slideW * p, 0),
                        child: oldLayer,
                      ),
                    ),
                    Transform.translate(
                      offset: Offset(dir * slideW * (1.0 - p), 0),
                      child: newLayer,
                    ),
                  ],
                );

              case TimetableDayAnimation.liquidPill:
                if (isWeekSwitch) {
                  final outP = TimetableMotion.curved(
                    elapsed,
                    0,
                    130,
                    Curves.easeInCubic,
                  );
                  final inP = TimetableMotion.curved(
                    elapsed,
                    120,
                    340,
                    TimetableMotion.emphasized,
                  );
                  return Stack(
                    clipBehavior: Clip.hardEdge,
                    children: [
                      if (outP < 1.0)
                        Positioned(
                          left: 0,
                          right: 0,
                          top: 0,
                          child: Opacity(
                            opacity: (1.0 - outP).clamp(0.0, 1.0),
                            child: Transform.scale(
                              scale: ui.lerpDouble(1.0, 1.03, outP)!,
                              alignment: Alignment.topCenter,
                              child: oldLayer,
                            ),
                          ),
                        ),
                      Opacity(
                        opacity: inP.clamp(0.0, 1.0),
                        child: Transform.scale(
                          scale: ui.lerpDouble(1.05, 1.0, inP)!,
                          alignment: Alignment.topCenter,
                          child: newLayer,
                        ),
                      ),
                    ],
                  );
                }
                final outP = TimetableMotion.curved(
                  elapsed,
                  0,
                  120,
                  Curves.easeInCubic,
                );
                final inP = TimetableMotion.curved(
                  elapsed,
                  110,
                  320,
                  TimetableMotion.emphasized,
                );
                return Stack(
                  clipBehavior: Clip.hardEdge,
                  children: [
                    if (outP < 1.0)
                      Positioned(
                        left: 0,
                        right: 0,
                        top: 0,
                        child: Opacity(
                          opacity: (1.0 - outP).clamp(0.0, 1.0),
                          child: oldLayer,
                        ),
                      ),
                    Opacity(
                      opacity: inP.clamp(0.0, 1.0),
                      child: Transform.scale(
                        scale: ui.lerpDouble(0.92, 1.0, inP)!,
                        alignment: Alignment.topCenter,
                        child: newLayer,
                      ),
                    ),
                  ],
                );

              case TimetableDayAnimation.timelineRelay:
                return newLayer;

              case TimetableDayAnimation.tearCalendar:
                if (isWeekSwitch) {
                  // 切周：顶部装订线翻页（rotateX）
                  if (_transitionDir > 0) {
                    final outP = TimetableMotion.curved(
                      elapsed,
                      0,
                      520,
                      TimetableMotion.binderOut,
                    );
                    final inP = TimetableMotion.curved(
                      elapsed,
                      0,
                      520,
                      Curves.easeOutCubic,
                    );
                    final angle = (92.0 * math.pi / 180.0) * outP;
                    return Stack(
                      clipBehavior: Clip.none,
                      children: [
                        Opacity(
                          opacity: ui
                              .lerpDouble(0.35, 1.0, inP)!
                              .clamp(0.0, 1.0),
                          child: Transform.scale(
                            scale: ui.lerpDouble(0.97, 1.0, inP)!,
                            alignment: Alignment.topCenter,
                            child: newLayer,
                          ),
                        ),
                        if (outP < 0.99)
                          Positioned(
                            left: 0,
                            right: 0,
                            top: 0,
                            child: Opacity(
                              opacity: ui
                                  .lerpDouble(1.0, 0.45, outP)!
                                  .clamp(0.0, 1.0),
                              child: Transform(
                                alignment: Alignment.topCenter,
                                transform: TimetableMotion.perspective(0.0007)
                                  ..rotateX(angle),
                                child: DecoratedBox(
                                  decoration: ShapeDecoration(
                                    color: pageBg,
                                    shape: AppShape.all(14),
                                  ),
                                  child: oldLayer,
                                ),
                              ),
                            ),
                          ),
                      ],
                    );
                  } else {
                    final inP = TimetableMotion.curved(
                      elapsed,
                      0,
                      560,
                      TimetableMotion.binderIn,
                    );
                    final outP = TimetableMotion.curved(
                      elapsed,
                      0,
                      560,
                      Curves.easeOutCubic,
                    );
                    final angle = (92.0 * math.pi / 180.0) * (1.0 - inP);
                    return Stack(
                      clipBehavior: Clip.none,
                      children: [
                        Positioned(
                          left: 0,
                          right: 0,
                          top: 0,
                          child: Opacity(
                            opacity: ui
                                .lerpDouble(1.0, 0.2, outP)!
                                .clamp(0.0, 1.0),
                            child: Transform.scale(
                              scale: ui.lerpDouble(1.0, 0.97, outP)!,
                              alignment: Alignment.topCenter,
                              child: oldLayer,
                            ),
                          ),
                        ),
                        Opacity(
                          opacity: ui
                              .lerpDouble(0.55, 1.0, inP)!
                              .clamp(0.0, 1.0),
                          child: Transform(
                            alignment: Alignment.topCenter,
                            transform: TimetableMotion.perspective(0.0007)
                              ..rotateX(angle),
                            child: DecoratedBox(
                              decoration: ShapeDecoration(
                                color: pageBg,
                                shape: AppShape.all(14),
                              ),
                              child: newLayer,
                            ),
                          ),
                        ),
                      ],
                    );
                  }
                }
                // 切日：撕页台历（前进撕下坠落，后退贴回）
                if (_transitionDir > 0) {
                  final outP = TimetableMotion.tearOut.transform(t);
                  final inP = Curves.easeOutCubic.transform(t);
                  final double dx;
                  final double dy;
                  final double deg;
                  final double outAlpha;
                  if (t <= 0.2) {
                    final u = t / 0.2;
                    dx = 0;
                    dy = 0;
                    deg = -2.5 * u;
                    outAlpha = 1.0;
                  } else {
                    final u = TimetableMotion.tearOut.transform(
                      (t - 0.2) / 0.8,
                    );
                    dx = -30.0 * u;
                    dy = 280.0 * u;
                    deg = ui.lerpDouble(-2.5, -18.0, u)!;
                    outAlpha = (1.0 - u).clamp(0.0, 1.0);
                  }
                  return Stack(
                    clipBehavior: Clip.hardEdge,
                    children: [
                      Opacity(
                        opacity: ui.lerpDouble(0.4, 1.0, inP)!.clamp(0.0, 1.0),
                        child: Transform.scale(
                          scale: ui.lerpDouble(0.965, 1.0, inP)!,
                          alignment: Alignment.topCenter,
                          child: newLayer,
                        ),
                      ),
                      if (outP < 0.995)
                        Positioned(
                          left: 0,
                          right: 0,
                          top: 0,
                          child: Opacity(
                            opacity: outAlpha,
                            child: Transform.translate(
                              offset: Offset(dx, dy),
                              child: Transform.rotate(
                                angle: deg * math.pi / 180.0,
                                alignment: Alignment.topLeft,
                                child: DecoratedBox(
                                  decoration: ShapeDecoration(
                                    color: pageBg,
                                    shape: AppShape.all(14),
                                  ),
                                  child: oldLayer,
                                ),
                              ),
                            ),
                          ),
                        ),
                    ],
                  );
                } else {
                  final inP = TimetableMotion.outQuint.transform(t);
                  final outP = Curves.easeOutCubic.transform(t);
                  final dx = ui.lerpDouble(30.0, 0.0, inP)!;
                  final dy = ui.lerpDouble(-240.0, 0.0, inP)!;
                  final deg = t <= 0.75
                      ? ui.lerpDouble(
                          14.0,
                          -1.5,
                          TimetableMotion.outQuint.transform(t / 0.75),
                        )!
                      : ui.lerpDouble(-1.5, 0.0, (t - 0.75) / 0.25)!;
                  return Stack(
                    clipBehavior: Clip.hardEdge,
                    children: [
                      Positioned(
                        left: 0,
                        right: 0,
                        top: 0,
                        child: Opacity(
                          opacity: (1.0 - outP).clamp(0.0, 1.0),
                          child: Transform.scale(
                            scale: ui.lerpDouble(1.0, 0.965, outP)!,
                            alignment: Alignment.topCenter,
                            child: oldLayer,
                          ),
                        ),
                      ),
                      Opacity(
                        opacity: (inP * 1.4).clamp(0.0, 1.0),
                        child: Transform.translate(
                          offset: Offset(dx, dy),
                          child: Transform.rotate(
                            angle: deg * math.pi / 180.0,
                            alignment: Alignment.topRight,
                            child: DecoratedBox(
                              decoration: ShapeDecoration(
                                color: pageBg,
                                shape: AppShape.all(14),
                              ),
                              child: newLayer,
                            ),
                          ),
                        ),
                      ),
                    ],
                  );
                }

              case TimetableDayAnimation.containerTransform:
                if (isWeekSwitch) {
                  final outP = TimetableMotion.curved(
                    elapsed,
                    0,
                    280,
                    Curves.easeInCubic,
                  );
                  final inP = TimetableMotion.curved(
                    elapsed,
                    60,
                    540,
                    TimetableMotion.springSlideWeek,
                  );
                  final inFade = TimetableMotion.fade(
                    elapsed,
                    60,
                    260,
                    Curves.easeOutCubic,
                  );
                  return Stack(
                    clipBehavior: Clip.hardEdge,
                    children: [
                      if (outP < 1.0)
                        Positioned(
                          left: 0,
                          right: 0,
                          top: 0,
                          child: Opacity(
                            opacity: (1.0 - outP).clamp(0.0, 1.0),
                            child: Transform.translate(
                              offset: Offset(-dir * width * 0.4 * outP, 0),
                              child: oldLayer,
                            ),
                          ),
                        ),
                      Opacity(
                        opacity: inFade,
                        child: Transform.translate(
                          offset: Offset(dir * width * 0.5 * (1.0 - inP), 0),
                          child: newLayer,
                        ),
                      ),
                    ],
                  );
                }
                final dayIndex = (widget.selectedDay - 1).clamp(0, 6);
                final pillAlignX = -1.0 + (dayIndex + 0.5) / 7.0 * 2.0;
                final outP = TimetableMotion.curved(
                  elapsed,
                  0,
                  210,
                  Curves.easeInCubic,
                );
                final inP = TimetableMotion.curved(
                  elapsed,
                  240,
                  360,
                  Curves.easeOutCubic,
                );
                return Stack(
                  clipBehavior: Clip.hardEdge,
                  children: [
                    if (outP < 1.0)
                      Positioned(
                        left: 0,
                        right: 0,
                        top: 0,
                        child: Opacity(
                          opacity: (1.0 - outP).clamp(0.0, 1.0),
                          child: Transform.scale(
                            scale: ui.lerpDouble(1.0, 0.97, outP)!,
                            child: oldLayer,
                          ),
                        ),
                      ),
                    Positioned(
                      left: 0,
                      right: 0,
                      top: 0,
                      child: ContainerTransformOverlay(
                        progress: t,
                        dayIndex: dayIndex,
                        accentColor: colorScheme.primary,
                        cardColor: cardSurface,
                      ),
                    ),
                    Opacity(
                      opacity: inP.clamp(0.0, 1.0),
                      child: Transform.translate(
                        offset: Offset(0, -6.0 * (1.0 - inP)),
                        child: Transform.scale(
                          scale: ui.lerpDouble(0.94, 1.0, inP)!,
                          alignment: Alignment(pillAlignX, -1.0),
                          child: newLayer,
                        ),
                      ),
                    ),
                  ],
                );
            }
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final token = widget.reminder?.token;
    if (token != null && token != _handledReminderToken) {
      _scheduleRevealReminder(token);
    } else if (token == null &&
        !widget.isDayView &&
        widget.todayNavigationVersion != _handledTodayVersion) {
      _scheduleRevealTodaySection();
    }
    final week = widget.week;
    final nowSeconds = shanghaiClockSeconds(widget.now);
    final insets = context.listInsets;
    final padding = insets.page(
      top: context.contentTopPadding + widget.topExtraPadding,
      bottom: 20 + context.bottomInset,
    );

    return SingleChildScrollView(
      controller: widget.scrollController,
      padding: padding,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (widget.topBanner case final banner?) ...[
            banner,
            const SizedBox(height: infoSectionContentGap),
          ],
          if (widget.isDayView) ...[
            AnimatedDayDateStrip(
              days: week.days,
              today: widget.today,
              selectedDay: widget.selectedDay,
              weekNumber: week.snapshot.week,
              weekDirection: widget.weekDirection,
              animationStyle: widget.dayAnimation,
              controller: widget.dayStripController,
              chipKeys: _dayChipKeys,
              onSelectDay: widget.onSelectDay,
            ),
            const SizedBox(height: infoSectionSpacing),
            _buildDayViewBody(context, nowSeconds),
          ] else
            _buildWeekTimelineBody(context, nowSeconds),
        ],
      ),
    );
  }
}

class _WeekTimelineMotionSpec {
  const _WeekTimelineMotionSpec({
    required this.animation,
    required this.style,
    required this.totalMs,
    required this.direction,
  });

  final Animation<double> animation;
  final TimetableTimelineAnimation style;
  final double totalMs;
  final int direction;
}

class _DayRelayMotionSpec {
  const _DayRelayMotionSpec({
    required this.animation,
    required this.totalMs,
    required this.direction,
    required this.offsetDistance,
  });

  final Animation<double> animation;
  final double totalMs;
  final int direction;
  final double offsetDistance;
}

class _AnimatedWeekUnscheduled extends StatelessWidget {
  const _AnimatedWeekUnscheduled({
    required this.motion,
    required this.isOutgoing,
    required this.order,
    required this.dayCount,
    required this.child,
  });

  final _WeekTimelineMotionSpec motion;
  final bool isOutgoing;
  final int order;
  final int dayCount;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: motion.animation,
      child: child,
      builder: (context, child) {
        final elapsed = motion.animation.value * motion.totalMs;
        final dir = motion.direction.toDouble();
        switch (motion.style) {
          case TimetableTimelineAnimation.axisGrowth:
            if (isOutgoing) return const SizedBox.shrink();
            final dl = 100.0 + math.min(order, 9) * 42.0 + 90.0;
            final p = TimetableMotion.curved(
              elapsed,
              dl,
              300,
              Curves.easeOutCubic,
            );
            return Opacity(
              opacity: p.clamp(0.0, 1.0),
              child: Transform.translate(
                offset: Offset(0, 10.0 * (1.0 - p)),
                child: child,
              ),
            );

          case TimetableTimelineAnimation.staggerSlide:
            if (isOutgoing) {
              final dl = math.min(order, 12) * 20.0;
              final p = TimetableMotion.curved(
                elapsed,
                dl,
                210,
                Curves.easeInCubic,
              );
              if (p >= 1.0) return const SizedBox.shrink();
              return Opacity(
                opacity: (1.0 - p).clamp(0.0, 1.0),
                child: Transform.translate(
                  offset: Offset(-dir * 48.0 * p, 0),
                  child: child,
                ),
              );
            }
            final dl = 110.0 + math.min(order, 12) * 30.0;
            final p = TimetableMotion.curved(
              elapsed,
              dl,
              420,
              TimetableMotion.outExpoSoft,
            );
            return Opacity(
              opacity: p.clamp(0.0, 1.0),
              child: Transform.translate(
                offset: Offset(dir * 64.0 * (1.0 - p), 0),
                child: child,
              ),
            );

          case TimetableTimelineAnimation.blindFold:
            if (isOutgoing) {
              final p = TimetableMotion.curved(
                elapsed,
                0,
                220,
                Curves.easeInCubic,
              );
              if (p >= 1.0) return const SizedBox.shrink();
              return Opacity(
                opacity: (1.0 - p).clamp(0.0, 1.0),
                child: Transform(
                  alignment: Alignment.topCenter,
                  transform: Matrix4.diagonal3Values(
                    1.0,
                    (1.0 - p).clamp(0.001, 1.0),
                    1.0,
                  ),
                  child: child,
                ),
              );
            }
            final dl = 200.0 + math.min(dayCount, 6) * 52.0 + 70.0;
            final p = TimetableMotion.curved(
              elapsed,
              dl,
              320,
              TimetableMotion.outQuint,
            );
            return Opacity(
              opacity: p.clamp(0.0, 1.0),
              child: Transform(
                alignment: Alignment.topCenter,
                transform: Matrix4.diagonal3Values(
                  1.0,
                  p.clamp(0.001, 1.0),
                  1.0,
                ),
                child: child,
              ),
            );

          case TimetableTimelineAnimation.liquidReveal:
            return child!;
        }
      },
    );
  }
}

class _AnimatedDayRelayElement extends StatelessWidget {
  const _AnimatedDayRelayElement({
    required this.motion,
    required this.isOutgoing,
    required this.rowIndex,
    this.isUnscheduled = false,
    required this.child,
  });

  final _DayRelayMotionSpec motion;
  final bool isOutgoing;
  final int rowIndex;
  final bool isUnscheduled;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: motion.animation,
      child: child,
      builder: (context, child) {
        final elapsed = motion.animation.value * motion.totalMs;
        final dir = motion.direction.toDouble();
        if (isOutgoing) {
          final dl = isUnscheduled ? 0.0 : math.min(rowIndex, 6) * 28.0;
          final p = TimetableMotion.curved(
            elapsed,
            dl,
            isUnscheduled ? 190 : 230,
            Curves.easeInCubic,
          );
          if (p >= 1.0) return const SizedBox.shrink();
          return Opacity(
            opacity: (1.0 - p).clamp(0.0, 1.0),
            child: Transform.translate(
              offset: Offset(
                0,
                isUnscheduled ? 0 : -dir * motion.offsetDistance * p,
              ),
              child: child,
            ),
          );
        }
        final dl =
            160.0 + math.min(rowIndex, 6) * 52.0 + (isUnscheduled ? 50 : 0);
        final p = TimetableMotion.curved(
          elapsed,
          dl,
          isUnscheduled ? 280 : 420,
          isUnscheduled ? Curves.easeOutCubic : TimetableMotion.springRelayCard,
        );
        final fade = TimetableMotion.fade(
          elapsed,
          dl,
          220,
          Curves.easeOutCubic,
        );
        final dy = isUnscheduled
            ? 8.0 * (1.0 - p)
            : dir * motion.offsetDistance * 1.2 * (1.0 - p);
        return Opacity(
          opacity: fade,
          child: Transform.translate(offset: Offset(0, dy), child: child),
        );
      },
    );
  }
}

class _TimelineDaySection extends StatelessWidget {
  const _TimelineDaySection({
    super.key,
    required this.day,
    required this.dayIndex,
    required this.today,
    required this.now,
    required this.nowSeconds,
    required this.isDayView,
    required this.showDateHeader,
    required this.reminder,
    required this.nextItemOrder,
    required this.takeReminderKey,
    required this.onTapCourse,
    required this.weekMotion,
    required this.dayMotion,
    required this.isOutgoing,
    this.hideRowRailLines = false,
  });

  final TimetableDay day;
  final int dayIndex;
  final WeekDate today;
  final DateTime now;
  final int nowSeconds;
  final bool isDayView;
  final bool showDateHeader;
  final ReminderTimetableTarget? reminder;
  final int Function() nextItemOrder;
  final GlobalKey? Function() takeReminderKey;
  final void Function(Course course, WeekDate? date) onTapCourse;
  final _WeekTimelineMotionSpec? weekMotion;
  final _DayRelayMotionSpec? dayMotion;
  final bool isOutgoing;
  final bool hideRowRailLines;

  Widget _wrapHeader(Widget header, int headerOrder) {
    final motion = weekMotion;
    if (motion == null) return header;
    return AnimatedBuilder(
      animation: motion.animation,
      child: header,
      builder: (context, child) {
        final elapsed = motion.animation.value * motion.totalMs;
        final dir = motion.direction.toDouble();
        switch (motion.style) {
          case TimetableTimelineAnimation.axisGrowth:
            if (isOutgoing) return const SizedBox.shrink();
            final t0 = 100.0 + math.min(headerOrder, 10) * 48.0;
            final p = TimetableMotion.curved(
              elapsed,
              t0,
              240,
              Curves.easeOutCubic,
            );
            return Opacity(
              opacity: p.clamp(0.0, 1.0),
              child: Transform.translate(
                offset: Offset(-6.0 * (1.0 - p), 0),
                child: child,
              ),
            );

          case TimetableTimelineAnimation.staggerSlide:
            if (isOutgoing) {
              final dl = math.min(headerOrder, 12) * 20.0;
              final p = TimetableMotion.curved(
                elapsed,
                dl,
                210,
                Curves.easeInCubic,
              );
              if (p >= 1.0) return const SizedBox.shrink();
              return Opacity(
                opacity: (1.0 - p).clamp(0.0, 1.0),
                child: Transform.translate(
                  offset: Offset(-dir * 48.0 * p, 0),
                  child: child,
                ),
              );
            }
            final dl = 100.0 + math.min(headerOrder, 12) * 30.0;
            final p = TimetableMotion.curved(
              elapsed,
              dl,
              420,
              TimetableMotion.outExpoSoft,
            );
            return Opacity(
              opacity: p.clamp(0.0, 1.0),
              child: Transform.translate(
                offset: Offset(dir * 64.0 * (1.0 - p), 0),
                child: child,
              ),
            );

          case TimetableTimelineAnimation.blindFold:
            if (isOutgoing) {
              final dl = math.min(dayIndex, 6) * 28.0 + 80.0;
              final p = TimetableMotion.curved(
                elapsed,
                dl,
                160,
                Curves.easeInCubic,
              );
              if (p >= 1.0) return const SizedBox.shrink();
              return Opacity(
                opacity: (1.0 - p).clamp(0.0, 1.0),
                child: Transform.translate(
                  offset: Offset(0, -4.0 * p),
                  child: child,
                ),
              );
            }
            final dl = 200.0 + math.min(dayIndex, 6) * 52.0;
            final p = TimetableMotion.curved(
              elapsed,
              dl,
              240,
              Curves.easeOutCubic,
            );
            return Opacity(
              opacity: p.clamp(0.0, 1.0),
              child: Transform.translate(
                offset: Offset(0, -6.0 * (1.0 - p)),
                child: child,
              ),
            );

          case TimetableTimelineAnimation.liquidReveal:
            return child!;
        }
      },
    );
  }

  Widget _wrapEmpty(Widget emptyWidget, int itemOrder) {
    final relay = dayMotion;
    if (relay != null) {
      return _AnimatedDayRelayElement(
        motion: relay,
        isOutgoing: isOutgoing,
        rowIndex: 0,
        child: emptyWidget,
      );
    }
    final motion = weekMotion;
    if (motion == null) return emptyWidget;
    return AnimatedBuilder(
      animation: motion.animation,
      child: emptyWidget,
      builder: (context, child) {
        final elapsed = motion.animation.value * motion.totalMs;
        final dir = motion.direction.toDouble();
        switch (motion.style) {
          case TimetableTimelineAnimation.axisGrowth:
            if (isOutgoing) return const SizedBox.shrink();
            final t0 = 100.0 + math.min(itemOrder, 10) * 48.0 + 50.0;
            final p = TimetableMotion.curved(
              elapsed,
              t0,
              300,
              Curves.easeOutCubic,
            );
            return Opacity(
              opacity: p.clamp(0.0, 1.0),
              child: Transform.scale(
                scale: ui.lerpDouble(0.97, 1.0, p)!,
                child: child,
              ),
            );

          case TimetableTimelineAnimation.staggerSlide:
            if (isOutgoing) {
              final dl = math.min(itemOrder, 12) * 20.0;
              final p = TimetableMotion.curved(
                elapsed,
                dl,
                210,
                Curves.easeInCubic,
              );
              if (p >= 1.0) return const SizedBox.shrink();
              return Opacity(
                opacity: (1.0 - p).clamp(0.0, 1.0),
                child: Transform.translate(
                  offset: Offset(-dir * 48.0 * p, 0),
                  child: child,
                ),
              );
            }
            final dl = 100.0 + math.min(itemOrder, 12) * 30.0;
            final p = TimetableMotion.curved(
              elapsed,
              dl,
              420,
              TimetableMotion.outExpoSoft,
            );
            return Opacity(
              opacity: p.clamp(0.0, 1.0),
              child: Transform.translate(
                offset: Offset(dir * 64.0 * (1.0 - p), 0),
                child: child,
              ),
            );

          case TimetableTimelineAnimation.blindFold:
            if (isOutgoing) {
              final dl = math.min(dayIndex, 6) * 28.0;
              final p = TimetableMotion.curved(
                elapsed,
                dl,
                220,
                Curves.easeInCubic,
              );
              if (p >= 1.0) return const SizedBox.shrink();
              return Opacity(
                opacity: (1.0 - p).clamp(0.0, 1.0),
                child: Transform(
                  alignment: Alignment.topCenter,
                  transform: Matrix4.diagonal3Values(
                    1.0,
                    (1.0 - p).clamp(0.001, 1.0),
                    1.0,
                  ),
                  child: child,
                ),
              );
            }
            final dl = 200.0 + math.min(dayIndex, 6) * 52.0 + 52.0;
            final p = TimetableMotion.curved(
              elapsed,
              dl,
              320,
              TimetableMotion.outQuint,
            );
            return Opacity(
              opacity: p.clamp(0.0, 1.0),
              child: Transform(
                alignment: Alignment.topCenter,
                transform: Matrix4.diagonal3Values(
                  1.0,
                  p.clamp(0.001, 1.0),
                  1.0,
                ),
                child: child,
              ),
            );

          case TimetableTimelineAnimation.liquidReveal:
            return child!;
        }
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final colorScheme = context.colorScheme;
    final isToday = day.date == today;
    final weekday = timetableWeekdayShort(l10n, day.dayOfWeek);
    final dateText = day.date?.date ?? l10n.timetableDateMissing;
    final textScale = MediaQuery.textScalerOf(context).scale(1).clamp(1.0, 1.5);
    final railWidth = 68.0 * textScale;
    final headerOrder = showDateHeader ? nextItemOrder() : 0;

    final Widget body;
    if (day.timeline.isEmpty) {
      final emptyOrder = showDateHeader ? nextItemOrder() : 0;
      final emptyCard = isDayView
          ? SizedBox(
              height: 280,
              child: NullStatus(
                label: l10n.timetableDayEmpty,
                illustration: const TimetableIllustration(),
              ),
            )
          : Card(
              inert: true,
              radius: AppCorner.md,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              child: Row(
                spacing: 12,
                children: [
                  EmptyIllustration(
                    key: ValueKey((day.dayOfWeek, day.date)),
                    type: const TimetableIllustration(),
                    dimension: 44,
                  ),
                  Expanded(
                    child: Text(
                      l10n.timetableDayEmpty,
                      style: AppTextStyle.subheadline
                          .of(context)
                          .copyWith(color: colorScheme.onSurfaceVariant),
                    ),
                  ),
                ],
              ),
            );
      body = _wrapEmpty(emptyCard, emptyOrder);
    } else {
      final rowsColumn = Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final (index, entry) in day.timeline.indexed)
            _TimelineCourseRow(
              key:
                  reminder != null &&
                      day.dayOfWeek == reminder!.date.dayOfWeek &&
                      reminder!.courseIds.contains(entry.course.id)
                  ? takeReminderKey()
                  : null,
              entry: entry,
              date: day.date,
              today: today,
              now: now,
              nowSeconds: nowSeconds,
              isDayView: isDayView,
              isFirst: index == 0,
              isLast: index == day.timeline.length - 1,
              dayIndex: dayIndex,
              rowIndexInDay: index,
              itemOrder: nextItemOrder(),
              railWidth: railWidth,
              isReminder:
                  reminder != null &&
                  day.dayOfWeek == reminder!.date.dayOfWeek &&
                  reminder!.courseIds.contains(entry.course.id),
              onTap: () => onTapCourse(entry.course, day.date),
              weekMotion: weekMotion,
              dayMotion: dayMotion,
              isOutgoing: isOutgoing,
              hideRowRailLines: hideRowRailLines,
            ),
        ],
      );
      if (weekMotion != null &&
          weekMotion!.style == TimetableTimelineAnimation.blindFold &&
          isOutgoing) {
        body = AnimatedBuilder(
          animation: weekMotion!.animation,
          child: rowsColumn,
          builder: (context, child) {
            final elapsed = weekMotion!.animation.value * weekMotion!.totalMs;
            final dl = math.min(dayIndex, 6) * 28.0;
            final p = TimetableMotion.curved(
              elapsed,
              dl,
              220,
              Curves.easeInCubic,
            );
            if (p >= 1.0) return const SizedBox.shrink();
            return Opacity(
              opacity: (1.0 - p).clamp(0.0, 1.0),
              child: Transform(
                alignment: Alignment.topCenter,
                transform: Matrix4.diagonal3Values(
                  1.0,
                  (1.0 - p).clamp(0.001, 1.0),
                  1.0,
                ),
                child: child,
              ),
            );
          },
        );
      } else {
        body = rowsColumn;
      }
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (showDateHeader)
          _wrapHeader(
            Padding(
              padding: const EdgeInsets.only(bottom: infoSectionContentGap),
              child: Text(
                isToday
                    ? l10n.timetableWeekDateTodayHeader(weekday, dateText)
                    : l10n.timetableWeekDateHeader(weekday, dateText),
                style: AppTextStyle.headline
                    .of(context)
                    .copyWith(
                      color: isToday
                          ? colorScheme.primary
                          : colorScheme.onSurface,
                    ),
              ),
            ),
            headerOrder,
          ),
        body,
      ],
    );
  }
}

class _TimelineCourseRow extends StatelessWidget {
  const _TimelineCourseRow({
    super.key,
    required this.entry,
    required this.date,
    required this.today,
    required this.now,
    required this.nowSeconds,
    required this.isDayView,
    required this.isFirst,
    required this.isLast,
    required this.dayIndex,
    required this.rowIndexInDay,
    required this.itemOrder,
    required this.railWidth,
    required this.isReminder,
    required this.onTap,
    required this.weekMotion,
    required this.dayMotion,
    required this.isOutgoing,
    required this.hideRowRailLines,
  });

  final TimelineCourse entry;
  final WeekDate? date;
  final WeekDate today;
  final DateTime now;
  final int nowSeconds;
  final bool isDayView;
  final bool isFirst;
  final bool isLast;
  final int dayIndex;
  final int rowIndexInDay;
  final int itemOrder;
  final double railWidth;
  final bool isReminder;
  final VoidCallback onTap;
  final _WeekTimelineMotionSpec? weekMotion;
  final _DayRelayMotionSpec? dayMotion;
  final bool isOutgoing;
  final bool hideRowRailLines;

  Widget _buildRail(
    BuildContext context, {
    required List<String> timeLines,
    required bool isCurrent,
    required Color accent,
    required double upperLineProgress,
    required double nodeScale,
    required double lowerLineProgress,
    required double timeOpacity,
  }) {
    final colorScheme = context.colorScheme;
    return SizedBox(
      width: railWidth,
      child: Stack(
        children: [
          Padding(
            padding: const EdgeInsetsDirectional.only(top: 12, end: 22),
            child: Align(
              alignment: AlignmentDirectional.topEnd,
              child: Opacity(
                opacity: timeOpacity.clamp(0.0, 1.0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    for (final line in timeLines)
                      Text(
                        line,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        textAlign: TextAlign.end,
                        style: AppTextStyle.caption1
                            .of(context, emphasized: isCurrent)
                            .toTabular
                            .copyWith(
                              color: isCurrent
                                  ? colorScheme.primary
                                  : colorScheme.onSurfaceVariant,
                            ),
                      ),
                  ],
                ),
              ),
            ),
          ),
          PositionedDirectional(
            end: 0,
            top: 0,
            bottom: 0,
            width: 14,
            child: CustomPaint(
              painter: _TimelineAxisPainter(
                lineColor: colorScheme.outlineVariant,
                nodeColor: accent,
                isFirst: isFirst || hideRowRailLines,
                isLast: isLast || hideRowRailLines,
                isHighlighted: isCurrent || isReminder,
                upperLineProgress: upperLineProgress,
                nodeScale: nodeScale,
                lowerLineProgress: lowerLineProgress,
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final colorScheme = context.colorScheme;
    final course = entry.course;
    final progress = currentCourseProgress(
      entry,
      date,
      now,
      today: today,
      nowSeconds: nowSeconds,
    );
    final isCurrent = progress != null;
    final accent = isReminder || isCurrent
        ? colorScheme.primary
        : subjectAccentColor(course.name, colorScheme.brightness);
    final timeLabel = entry.timeLabel(
      periodLabel: l10n.timetablePeriodsTemplate,
      unknownLabel: l10n.timetableTimeUnknown,
    );
    final timeLines = entry.hasClock
        ? [course.startTime, course.endTime]
        : [timeLabel];
    final location = course.location.trim().isEmpty
        ? l10n.timetableLocationMissing
        : course.location;
    final periodSummary = entry.hasClock && entry.periods.isNotEmpty
        ? formatPeriods(l10n, entry.periods)
        : null;
    final metaParts = [
      if (course.teacher.trim().isNotEmpty) course.teacher.trim(),
      ?periodSummary,
    ];
    final barWidth = isReminder || isCurrent ? 4.0 : 3.0;

    final staticCard = Semantics(
      button: true,
      hint: isReminder
          ? l10n.timetableReminderHighlighted
          : isCurrent
          ? l10n.timetableCourseInProgress
          : null,
      child: Card(
        radius: AppCorner.md,
        padding: const EdgeInsets.all(14),
        onPressed: onTap,
        child: Stack(
          children: [
            PositionedDirectional(
              start: 0,
              top: 0,
              bottom: 0,
              width: barWidth,
              child: DecoratedBox(
                decoration: ShapeDecoration(
                  color: accent,
                  shape: AppShape.full,
                ),
              ),
            ),
            Padding(
              padding: EdgeInsetsDirectional.only(start: barWidth + 10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                spacing: 4,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    spacing: 8,
                    children: [
                      Expanded(
                        child: Text(
                          course.name,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: AppTextStyle.callout
                              .of(context, emphasized: true)
                              .copyWith(color: colorScheme.onSurface),
                        ),
                      ),
                      if (isCurrent)
                        _StatusTag(
                          glyph: AppGlyphs.clock,
                          label: l10n.timetableCourseInProgress,
                          color: colorScheme.primary,
                        )
                      else if (isReminder)
                        _StatusTag(
                          glyph: HatuGlyphs.bell,
                          label: l10n.timetableReminderHighlighted,
                          color: colorScheme.primary,
                        ),
                    ],
                  ),
                  if (isCurrent && isReminder)
                    _StatusTag(
                      glyph: HatuGlyphs.bell,
                      label: l10n.timetableReminderHighlighted,
                      color: colorScheme.primary,
                    ),
                  Text(
                    location,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: AppTextStyle.subheadline
                        .of(context)
                        .copyWith(color: colorScheme.onSurfaceVariant),
                  ),
                  if (metaParts.isNotEmpty)
                    Text(
                      metaParts.join(' · '),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTextStyle.footnote
                          .of(context)
                          .copyWith(color: colorScheme.onSurfaceVariant),
                    ),
                  if (isDayView && progress != null) ...[
                    const SizedBox(height: 4),
                    LinearProgressIndicator(
                      value: progress,
                      backgroundColor: context.raisedSurfaceLevel.colorOf(
                        colorScheme,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );

    // 日视图「时间轴接力」行动画
    final relay = dayMotion;
    if (relay != null) {
      final animatedRail = AnimatedBuilder(
        animation: relay.animation,
        builder: (context, _) {
          final elapsed = relay.animation.value * relay.totalMs;
          if (isOutgoing) {
            final dl = math.min(rowIndexInDay, 6) * 28.0;
            final p = TimetableMotion.curved(
              elapsed,
              dl,
              180,
              Curves.easeInCubic,
            );
            return _buildRail(
              context,
              timeLines: timeLines,
              isCurrent: isCurrent,
              accent: accent,
              upperLineProgress: 0,
              nodeScale: (1.0 - p).clamp(0.0, 1.0),
              lowerLineProgress: 0,
              timeOpacity: 1.0 - p,
            );
          }
          final dl = 160.0 + math.min(rowIndexInDay, 6) * 52.0;
          final dotScale = TimetableMotion.curved(
            elapsed,
            dl + 35,
            340,
            TimetableMotion.springRelayDot,
          ).clamp(0.0, 1.4);
          final timeFade = TimetableMotion.fade(
            elapsed,
            dl + 35,
            210,
            Curves.easeOutCubic,
          );
          return _buildRail(
            context,
            timeLines: timeLines,
            isCurrent: isCurrent,
            accent: accent,
            upperLineProgress: 0,
            nodeScale: dotScale,
            lowerLineProgress: 0,
            timeOpacity: timeFade,
          );
        },
      );
      final animatedCard = _AnimatedDayRelayElement(
        motion: relay,
        isOutgoing: isOutgoing,
        rowIndex: rowIndexInDay,
        child: staticCard,
      );
      return _TimelineRowLayout(
        railWidth: railWidth,
        spacing: 10,
        rail: animatedRail,
        card: Padding(
          padding: EdgeInsets.only(bottom: isLast ? 0 : 10),
          child: animatedCard,
        ),
      );
    }

    // 周时间线行动画
    final motion = weekMotion;
    if (motion != null) {
      switch (motion.style) {
        case TimetableTimelineAnimation.axisGrowth:
          final t = 100.0 + math.min(itemOrder, 10) * 48.0 + 30.0;
          final animatedRail = AnimatedBuilder(
            animation: motion.animation,
            builder: (context, _) {
              final elapsed = motion.animation.value * motion.totalMs;
              final l1 = TimetableMotion.unit(elapsed, t, 100);
              final dot = TimetableMotion.curved(
                elapsed,
                t + 80,
                320,
                TimetableMotion.springDotPop,
              ).clamp(0.0, 1.4);
              final l2 = TimetableMotion.curved(
                elapsed,
                t + 120,
                210,
                Curves.easeOutCubic,
              );
              final timeFade = TimetableMotion.fade(
                elapsed,
                t + 80,
                210,
                Curves.easeOutCubic,
              );
              return _buildRail(
                context,
                timeLines: timeLines,
                isCurrent: isCurrent,
                accent: accent,
                upperLineProgress: l1,
                nodeScale: dot,
                lowerLineProgress: l2,
                timeOpacity: timeFade,
              );
            },
          );
          final animatedCard = AnimatedBuilder(
            animation: motion.animation,
            child: staticCard,
            builder: (context, child) {
              final elapsed = motion.animation.value * motion.totalMs;
              final p = TimetableMotion.curved(
                elapsed,
                t + 100,
                350,
                Curves.easeOutCubic,
              );
              return Opacity(
                opacity: p.clamp(0.0, 1.0),
                child: Transform.translate(
                  offset: Offset(0, 12.0 * (1.0 - p)),
                  child: child,
                ),
              );
            },
          );
          return _TimelineRowLayout(
            railWidth: railWidth,
            spacing: 10,
            rail: animatedRail,
            card: Padding(
              padding: EdgeInsets.only(bottom: isLast ? 0 : 10),
              child: animatedCard,
            ),
          );

        case TimetableTimelineAnimation.staggerSlide:
          final dir = motion.direction.toDouble();
          final staticRail = _buildRail(
            context,
            timeLines: timeLines,
            isCurrent: isCurrent,
            accent: accent,
            upperLineProgress: 1.0,
            nodeScale: 1.0,
            lowerLineProgress: 1.0,
            timeOpacity: 1.0,
          );
          final animatedRail = AnimatedBuilder(
            animation: motion.animation,
            child: staticRail,
            builder: (context, child) {
              final elapsed = motion.animation.value * motion.totalMs;
              final opacity = isOutgoing
                  ? (1.0 - TimetableMotion.unit(elapsed, 0, 190)).clamp(
                      0.0,
                      1.0,
                    )
                  : TimetableMotion.fade(
                      elapsed,
                      140.0 + math.min(itemOrder, 10) * 26.0,
                      270,
                      Curves.easeOutCubic,
                    );
              return Opacity(opacity: opacity, child: child);
            },
          );
          final animatedCard = AnimatedBuilder(
            animation: motion.animation,
            child: staticCard,
            builder: (context, child) {
              final elapsed = motion.animation.value * motion.totalMs;
              if (isOutgoing) {
                final dl = math.min(itemOrder, 12) * 20.0;
                final p = TimetableMotion.curved(
                  elapsed,
                  dl,
                  210,
                  Curves.easeInCubic,
                );
                if (p >= 1.0) return const SizedBox.shrink();
                return Opacity(
                  opacity: (1.0 - p).clamp(0.0, 1.0),
                  child: Transform.translate(
                    offset: Offset(-dir * 48.0 * p, 0),
                    child: child,
                  ),
                );
              }
              final dl = 100.0 + math.min(itemOrder, 12) * 30.0;
              final p = TimetableMotion.curved(
                elapsed,
                dl,
                420,
                TimetableMotion.outExpoSoft,
              );
              return Opacity(
                opacity: p.clamp(0.0, 1.0),
                child: Transform.translate(
                  offset: Offset(dir * 64.0 * (1.0 - p), 0),
                  child: child,
                ),
              );
            },
          );
          return _TimelineRowLayout(
            railWidth: railWidth,
            spacing: 10,
            rail: animatedRail,
            card: Padding(
              padding: EdgeInsets.only(bottom: isLast ? 0 : 10),
              child: animatedCard,
            ),
          );

        case TimetableTimelineAnimation.blindFold:
          final row = _TimelineRowLayout(
            railWidth: railWidth,
            spacing: 10,
            rail: _buildRail(
              context,
              timeLines: timeLines,
              isCurrent: isCurrent,
              accent: accent,
              upperLineProgress: 1.0,
              nodeScale: 1.0,
              lowerLineProgress: 1.0,
              timeOpacity: 1.0,
            ),
            card: Padding(
              padding: EdgeInsets.only(bottom: isLast ? 0 : 10),
              child: staticCard,
            ),
          );
          if (isOutgoing) {
            return row;
          }
          return AnimatedBuilder(
            animation: motion.animation,
            child: row,
            builder: (context, child) {
              final elapsed = motion.animation.value * motion.totalMs;
              final dl =
                  200.0 +
                  math.min(dayIndex, 6) * 52.0 +
                  52.0 +
                  math.min(rowIndexInDay, 6) * 40.0;
              final p = TimetableMotion.curved(
                elapsed,
                dl,
                320,
                TimetableMotion.outQuint,
              );
              return Opacity(
                opacity: p.clamp(0.0, 1.0),
                child: Transform(
                  alignment: Alignment.topCenter,
                  transform: Matrix4.diagonal3Values(
                    1.0,
                    p.clamp(0.001, 1.0),
                    1.0,
                  ),
                  child: child,
                ),
              );
            },
          );

        case TimetableTimelineAnimation.liquidReveal:
          break;
      }
    }

    return _TimelineRowLayout(
      railWidth: railWidth,
      spacing: 10,
      rail: _buildRail(
        context,
        timeLines: timeLines,
        isCurrent: isCurrent,
        accent: accent,
        upperLineProgress: 1.0,
        nodeScale: 1.0,
        lowerLineProgress: 1.0,
        timeOpacity: 1.0,
      ),
      card: Padding(
        padding: EdgeInsets.only(bottom: isLast ? 0 : 10),
        child: staticCard,
      ),
    );
  }
}

class _TimelineRowParentData extends ContainerBoxParentData<RenderBox> {}

/// 单趟布局：先测量卡片，再让时间轴拉伸至同一高度，替代双层 IntrinsicHeight。
class _TimelineRowLayout extends MultiChildRenderObjectWidget {
  _TimelineRowLayout({
    required this.railWidth,
    required this.spacing,
    required Widget rail,
    required Widget card,
  }) : super(children: [rail, card]);

  final double railWidth;
  final double spacing;

  @override
  _RenderTimelineRowLayout createRenderObject(BuildContext context) =>
      _RenderTimelineRowLayout(railWidth, spacing, Directionality.of(context));

  @override
  void updateRenderObject(
    BuildContext context,
    _RenderTimelineRowLayout renderObject,
  ) {
    renderObject
      ..railWidth = railWidth
      ..spacing = spacing
      ..textDirection = Directionality.of(context);
  }
}

class _RenderTimelineRowLayout extends RenderBox
    with
        ContainerRenderObjectMixin<RenderBox, _TimelineRowParentData>,
        RenderBoxContainerDefaultsMixin<RenderBox, _TimelineRowParentData> {
  _RenderTimelineRowLayout(this._railWidth, this._spacing, this._textDirection);

  double _railWidth;
  set railWidth(double value) {
    if (_railWidth == value) return;
    _railWidth = value;
    markNeedsLayout();
  }

  double _spacing;
  set spacing(double value) {
    if (_spacing == value) return;
    _spacing = value;
    markNeedsLayout();
  }

  TextDirection _textDirection;
  set textDirection(TextDirection value) {
    if (_textDirection == value) return;
    _textDirection = value;
    markNeedsLayout();
  }

  @override
  void setupParentData(RenderBox child) {
    if (child.parentData is! _TimelineRowParentData) {
      child.parentData = _TimelineRowParentData();
    }
  }

  @override
  void performLayout() {
    final rail = firstChild!;
    final card = childAfter(rail)!;
    final maxWidth = constraints.maxWidth;
    final cardWidth = math.max(0.0, maxWidth - _railWidth - _spacing);

    card.layout(
      BoxConstraints(
        minWidth: cardWidth,
        maxWidth: cardWidth,
        minHeight: 0,
        maxHeight: constraints.maxHeight,
      ),
      parentUsesSize: true,
    );
    rail.layout(
      BoxConstraints(
        minWidth: _railWidth,
        maxWidth: _railWidth,
        minHeight: card.size.height,
        maxHeight: constraints.maxHeight,
      ),
      parentUsesSize: true,
    );
    final rowHeight = math.max(card.size.height, rail.size.height);
    if (rail.size.height > card.size.height) {
      card.layout(
        BoxConstraints.tightFor(width: cardWidth, height: rowHeight),
        parentUsesSize: true,
      );
    }

    final railData = rail.parentData! as _TimelineRowParentData;
    final cardData = card.parentData! as _TimelineRowParentData;
    if (_textDirection == TextDirection.rtl) {
      cardData.offset = Offset.zero;
      railData.offset = Offset(cardWidth + _spacing, 0);
    } else {
      railData.offset = Offset.zero;
      cardData.offset = Offset(_railWidth + _spacing, 0);
    }
    size = constraints.constrain(Size(maxWidth, rowHeight));
  }

  @override
  Size computeDryLayout(covariant BoxConstraints constraints) {
    final rail = firstChild!;
    final card = childAfter(rail)!;
    final maxWidth = constraints.maxWidth;
    final cardWidth = math.max(0.0, maxWidth - _railWidth - _spacing);
    final cardSize = card.getDryLayout(
      BoxConstraints(
        minWidth: cardWidth,
        maxWidth: cardWidth,
        minHeight: 0,
        maxHeight: constraints.maxHeight,
      ),
    );
    final railSize = rail.getDryLayout(
      BoxConstraints(
        minWidth: _railWidth,
        maxWidth: _railWidth,
        minHeight: cardSize.height,
        maxHeight: constraints.maxHeight,
      ),
    );
    return constraints.constrain(
      Size(maxWidth, math.max(cardSize.height, railSize.height)),
    );
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    defaultPaint(context, offset);
  }

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) {
    return defaultHitTestChildren(result, position: position);
  }
}

class _StatusTag extends StatelessWidget {
  const _StatusTag({
    required this.glyph,
    required this.label,
    required this.color,
  });

  final Glyph glyph;
  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      spacing: 4,
      children: [
        GlyphIcon(glyph, size: 14, color: color),
        Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: AppTextStyle.caption1
              .of(context, emphasized: true)
              .copyWith(color: color),
        ),
      ],
    );
  }
}

class _TimelineAxisPainter extends CustomPainter {
  const _TimelineAxisPainter({
    required this.lineColor,
    required this.nodeColor,
    required this.isFirst,
    required this.isLast,
    required this.isHighlighted,
    this.upperLineProgress = 1.0,
    this.nodeScale = 1.0,
    this.lowerLineProgress = 1.0,
  });

  final Color lineColor;
  final Color nodeColor;
  final bool isFirst;
  final bool isLast;
  final bool isHighlighted;
  final double upperLineProgress;
  final double nodeScale;
  final double lowerLineProgress;

  @override
  void paint(Canvas canvas, Size size) {
    final centerX = size.width / 2;
    const nodeY = 20.0;
    final baseRadius = isHighlighted ? 5.0 : 4.0;
    final linePaint = Paint()
      ..color = lineColor
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round;

    if (!isFirst && upperLineProgress > 0.005) {
      final endY = (nodeY - baseRadius - 2) * upperLineProgress.clamp(0.0, 1.0);
      if (endY > 0.5) {
        canvas.drawLine(Offset(centerX, 0), Offset(centerX, endY), linePaint);
      }
    }
    if (!isLast &&
        size.height > nodeY + baseRadius + 2 &&
        lowerLineProgress > 0.005) {
      final startY = nodeY + baseRadius + 2;
      final endY =
          startY + (size.height - startY) * lowerLineProgress.clamp(0.0, 1.0);
      if (endY > startY + 0.5) {
        canvas.drawLine(
          Offset(centerX, startY),
          Offset(centerX, endY),
          linePaint,
        );
      }
    }
    final radius = baseRadius * nodeScale;
    if (radius > 0.2) {
      if (isHighlighted) {
        canvas.drawCircle(
          Offset(centerX, nodeY),
          radius + 3 * nodeScale.clamp(0.0, 1.2),
          Paint()..color = nodeColor.withValues(alpha: 0.18),
        );
      }
      canvas.drawCircle(
        Offset(centerX, nodeY),
        radius,
        Paint()..color = nodeColor,
      );
    }
  }

  @override
  bool shouldRepaint(_TimelineAxisPainter oldDelegate) =>
      lineColor != oldDelegate.lineColor ||
      nodeColor != oldDelegate.nodeColor ||
      isFirst != oldDelegate.isFirst ||
      isLast != oldDelegate.isLast ||
      isHighlighted != oldDelegate.isHighlighted ||
      upperLineProgress != oldDelegate.upperLineProgress ||
      nodeScale != oldDelegate.nodeScale ||
      lowerLineProgress != oldDelegate.lowerLineProgress;
}
