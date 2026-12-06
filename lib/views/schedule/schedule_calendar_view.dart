import 'package:flutter/widgets.dart';
import 'package:hatucampushub/data/homework/homework_aggregator.dart';
import 'package:hatucampushub/data/schedule/schedule_homework_projection.dart';
import 'package:hatucampushub/data/schedule/schedule_models.dart';
import 'package:hatucampushub/l10n/l10n.dart';
import 'package:hatucampushub/l10n/schedule_localizations.dart';
import 'package:hatucampushub/ui/icons/icons.dart';
import 'package:hatucampushub/ui/motion/reducible_animated_size.dart';
import 'package:hatucampushub/views/schedule/schedule_task_tile.dart';
import 'package:prism_ui/prism_ui.dart';

enum ScheduleCalendarMode { week, month }

class ScheduleCalendarView extends StatefulWidget {
  const ScheduleCalendarView({
    super.key,
    required this.data,
    required this.today,
    required this.mode,
    required this.anchor,
    required this.selectedDay,
    required this.onModeChanged,
    required this.onSelectedDayChanged,
    required this.onJumpToday,
    required this.onToggleDone,
    required this.onEditTask,
    required this.onDeleteTask,
    this.now,
    this.onAnchorChanged,
    this.teachingWeek,
    this.homeworkTodos = const [],
    this.onToggleSubtask,
    this.onRescheduleTask,
    this.onRolloverOverdue,
    this.onToggleHomeworkDone,
    this.onOpenHomework,
    this.onPlanHomework,
    this.onClearHomeworkPlan,
    this.onIgnoreHomework,
    this.highlightedTaskId,
    this.highlightedHomeworkKey,
    this.scrollController,
    this.topNotice,
    this.topExtraPadding = 0,
    this.bottomExtraPadding = 0,
  });

  final ScheduleData data;
  final DateTime today;
  final ScheduleCalendarMode mode;
  final DateTime anchor;
  final DateTime selectedDay;
  final ValueChanged<ScheduleCalendarMode> onModeChanged;
  final ValueChanged<DateTime> onSelectedDayChanged;
  final VoidCallback onJumpToday;
  final void Function(ScheduleTask task, DateTime occurrenceDate) onToggleDone;
  final ValueChanged<ScheduleTask> onEditTask;
  final ValueChanged<ScheduleTask> onDeleteTask;
  final DateTime Function()? now;
  final ValueChanged<DateTime>? onAnchorChanged;
  final int? teachingWeek;
  final List<AggregatedHomeworkTodo> homeworkTodos;
  final void Function(ScheduleTask task, String subtaskId)? onToggleSubtask;
  final ValueChanged<ScheduleTask>? onRescheduleTask;
  final VoidCallback? onRolloverOverdue;
  final ValueChanged<ProjectedHomeworkItem>? onToggleHomeworkDone;
  final ValueChanged<ProjectedHomeworkItem>? onOpenHomework;
  final ValueChanged<ProjectedHomeworkItem>? onPlanHomework;
  final ValueChanged<ProjectedHomeworkItem>? onClearHomeworkPlan;
  final ValueChanged<ProjectedHomeworkItem>? onIgnoreHomework;
  final String? highlightedTaskId;
  final String? highlightedHomeworkKey;
  final ScrollController? scrollController;
  final Widget? topNotice;
  final double topExtraPadding;
  final double bottomExtraPadding;

  @override
  State<ScheduleCalendarView> createState() => _ScheduleCalendarViewState();
}

class _ScheduleCalendarViewState extends State<ScheduleCalendarView> {
  var _unscheduledExpanded = false;
  var _completedExpanded = false;
  var _dragDeltaX = 0.0;
  var _dragIgnored = false;

  void _shiftPeriod(int delta) {
    final anchor = calendarDay(widget.anchor);
    final next = switch (widget.mode) {
      ScheduleCalendarMode.week => anchor.add(Duration(days: delta * 7)),
      ScheduleCalendarMode.month => _shiftMonth(anchor, delta),
    };
    if (widget.onAnchorChanged != null) {
      widget.onAnchorChanged!(next);
    } else {
      widget.onSelectedDayChanged(next);
    }
  }

  DateTime _shiftMonth(DateTime base, int delta) {
    var year = base.year;
    var month = base.month + delta;
    while (month < 1) {
      month += 12;
      year--;
    }
    while (month > 12) {
      month -= 12;
      year++;
    }
    return DateTime.utc(year, month, 1);
  }

  void _handleHorizontalDragStart(DragStartDetails details) {
    final insets = MediaQuery.systemGestureInsetsOf(context);
    final width = MediaQuery.sizeOf(context).width;
    final x = details.globalPosition.dx;
    if (x <= insets.left || x >= width - insets.right) {
      _dragIgnored = true;
      _dragDeltaX = 0;
      return;
    }
    _dragIgnored = false;
    _dragDeltaX = 0;
  }

  void _handleHorizontalDragUpdate(DragUpdateDetails details) {
    if (_dragIgnored) {
      return;
    }
    _dragDeltaX += details.delta.dx;
  }

  void _handleHorizontalDragEnd(DragEndDetails details) {
    if (_dragIgnored) {
      _dragIgnored = false;
      _dragDeltaX = 0;
      return;
    }
    final velocity = details.primaryVelocity ?? 0;
    if (velocity <= -260 || _dragDeltaX <= -36) {
      _shiftPeriod(1);
    } else if (velocity >= 260 || _dragDeltaX >= 36) {
      _shiftPeriod(-1);
    }
    _dragDeltaX = 0;
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final currentMoment = widget.now?.call() ?? DateTime.now();
    final isToday = widget.selectedDay == widget.today;

    final bodySlivers = isToday
        ? _buildTodaySlivers(context, moment: currentMoment)
        : _buildOtherDaySlivers(context, moment: currentMoment);

    return CustomScrollView(
      controller: widget.scrollController,
      slivers: [
        SliverPadding(
          padding: EdgeInsets.fromLTRB(
            context.listInsets.leading,
            context.contentTopPadding + widget.topExtraPadding,
            context.listInsets.trailing,
            context.bottomInset + widget.bottomExtraPadding + 24,
          ),
          sliver: SliverMainAxisGroup(
            slivers: [
              SliverToBoxAdapter(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  spacing: 12,
                  children: [
                    ?widget.topNotice,
                    _buildCalendarCard(context, moment: currentMoment),
                    if (!isToday)
                      Padding(
                        padding: const EdgeInsets.only(top: 2),
                        child: Text(
                          l10n.scheduleDateWithWeekdayTemplate(
                            l10n.formatScheduleDate(
                              widget.selectedDay,
                              widget.today,
                            ),
                            l10n.timetableWeekdayTemplate(
                              l10n.scheduleWeekdayShort(
                                widget.selectedDay.weekday,
                              ),
                            ),
                          ),
                          style: AppTextStyle.title3
                              .of(context, emphasized: true)
                              .copyWith(color: context.colorScheme.onSurface),
                        ),
                      ),
                  ],
                ),
              ),
              ...bodySlivers,
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildCalendarCard(BuildContext context, {required DateTime moment}) {
    final l10n = context.l10n;
    final colorScheme = context.colorScheme;
    final isMonth = widget.mode == ScheduleCalendarMode.month;
    final anchor = calendarDay(widget.anchor);

    final weekStart = anchor.subtract(Duration(days: anchor.weekday - 1));
    final weekEnd = weekStart.add(const Duration(days: 6));
    final headerDate = isMonth
        ? DateTime.utc(anchor.year, anchor.month, 1)
        : (!widget.selectedDay.isBefore(weekStart) &&
                  !widget.selectedDay.isAfter(weekEnd)
              ? widget.selectedDay
              : weekStart);

    final rows = <List<DateTime>>[];
    if (isMonth) {
      final firstOfMonth = DateTime.utc(anchor.year, anchor.month, 1);
      final lastOfMonth = DateTime.utc(anchor.year, anchor.month + 1, 0);
      final gridStart = firstOfMonth.subtract(
        Duration(days: firstOfMonth.weekday - 1),
      );
      final gridEnd = lastOfMonth.add(
        Duration(days: DateTime.sunday - lastOfMonth.weekday),
      );
      final rowCount = (gridEnd.difference(gridStart).inDays + 1) ~/ 7;
      for (var w = 0; w < rowCount; w++) {
        rows.add([
          for (var c = 0; c < 7; c++) gridStart.add(Duration(days: w * 7 + c)),
        ]);
      }
    } else {
      rows.add([for (var c = 0; c < 7; c++) weekStart.add(Duration(days: c))]);
    }

    final showTodayChip =
        widget.selectedDay != widget.today ||
        (!isMonth &&
            (widget.today.isBefore(weekStart) ||
                widget.today.isAfter(weekEnd))) ||
        (isMonth &&
            (widget.today.year != anchor.year ||
                widget.today.month != anchor.month));

    const navButtonStyle = ButtonStyle(
      padding: EdgeInsets.all(6),
      minimumSize: Size.square(32),
      tapTargetSize: TapTargetSize.shrinkWrap,
    );

    return Card(
      radius: AppCorner.lg,
      inert: true,
      padding: figureCardPadding,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 8,
        children: [
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 6,
            runSpacing: 4,
            children: [
              Wrap(
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 6,
                runSpacing: 4,
                children: [
                  Text(
                    l10n.classroomDateMonthYearTemplate(
                      headerDate.year,
                      headerDate.month,
                    ),
                    style: AppTextStyle.subheadline
                        .of(context, emphasized: true)
                        .toTabular
                        .copyWith(color: colorScheme.onSurface),
                  ),
                  if (widget.teachingWeek case final week?)
                    TonalChip(
                      label: l10n.scheduleTeachingWeekTemplate(week),
                      color: colorScheme.primary.withValues(alpha: 0.14),
                      foregroundColor: colorScheme.primary,
                    ),
                ],
              ),
              Wrap(
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 2,
                runSpacing: 4,
                children: [
                  if (showTodayChip)
                    IconButton(
                      tooltip: l10n.scheduleBackToToday,
                      style: const ButtonStyle(
                        padding: EdgeInsets.all(6),
                        minimumSize: Size(36, 32),
                        tapTargetSize: TapTargetSize.shrinkWrap,
                      ),
                      onPressed: widget.onJumpToday,
                      icon: Text(
                        l10n.timetableTodayShort,
                        style: AppTextStyle.subheadline
                            .of(context, emphasized: true)
                            .copyWith(color: colorScheme.primary),
                      ),
                    ),
                  IconButton(
                    tooltip: isMonth
                        ? l10n.classroomDatePrevMonth
                        : l10n.timetablePrevWeek,
                    style: navButtonStyle,
                    onPressed: () => _shiftPeriod(-1),
                    icon: const GlyphIcon(Glyphs.chevronBack, size: 18),
                  ),
                  IconButton(
                    tooltip: isMonth
                        ? l10n.classroomDateNextMonth
                        : l10n.timetableNextWeek,
                    style: navButtonStyle,
                    onPressed: () => _shiftPeriod(1),
                    icon: const GlyphIcon(Glyphs.chevronForward, size: 18),
                  ),
                  IconButton(
                    tooltip: isMonth
                        ? l10n.scheduleCollapseWeekTooltip
                        : l10n.scheduleExpandMonthTooltip,
                    style: navButtonStyle,
                    onPressed: () => widget.onModeChanged(
                      isMonth
                          ? ScheduleCalendarMode.week
                          : ScheduleCalendarMode.month,
                    ),
                    icon: GlyphIcon(
                      isMonth ? AppGlyphs.chevronUp : Glyphs.chevronDown,
                      size: 18,
                    ),
                  ),
                ],
              ),
            ],
          ),
          Row(
            children: [
              for (var day = DateTime.monday; day <= DateTime.sunday; day++)
                Expanded(
                  child: Text(
                    l10n.scheduleWeekdayShort(day),
                    textAlign: TextAlign.center,
                    style: AppTextStyle.caption1
                        .of(context, emphasized: true)
                        .copyWith(color: colorScheme.onSurfaceVariant),
                  ),
                ),
            ],
          ),
          GestureDetector(
            behavior: HitTestBehavior.opaque,
            onHorizontalDragStart: _handleHorizontalDragStart,
            onHorizontalDragUpdate: _handleHorizontalDragUpdate,
            onHorizontalDragEnd: _handleHorizontalDragEnd,
            child: ReducibleAnimatedSize(
              duration: midDuration,
              child: Column(
                key: ValueKey(
                  'cal-grid:${widget.mode.name}:${dayText(rows.first.first)}',
                ),
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: 4,
                children: [
                  for (final weekRow in rows)
                    Row(
                      children: [
                        for (final date in weekRow)
                          Expanded(
                            child: _buildDayCell(
                              context,
                              date: date,
                              inMonth:
                                  !isMonth ||
                                  (date.year == anchor.year &&
                                      date.month == anchor.month),
                              moment: moment,
                            ),
                          ),
                      ],
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDayCell(
    BuildContext context, {
    required DateTime date,
    required bool inMonth,
    required DateTime moment,
  }) {
    final colorScheme = context.colorScheme;
    final isSelected = date == widget.selectedDay;
    final isToday = date == widget.today;

    final hasTask = widget.data.hasScheduledOrOverdueOn(date, widget.today);
    final hasTaskOverdue =
        date == widget.today &&
        widget.data.overdueBefore(widget.today).isNotEmpty;
    final hwSummary = homeworkDaySummary(
      todos: widget.homeworkTodos,
      overlays: widget.data.homeworkOverlays,
      day: date,
      now: moment,
      today: widget.today,
    );
    final hasAny = hasTask || hwSummary.hasItems;
    final hasUrgent = hasTaskOverdue || hwSummary.hasUrgentOrOverdue;

    return Padding(
      padding: const EdgeInsets.all(2),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 44),
        child: PressSurface(
          key: ValueKey('calendar-day:${dayText(date)}'),
          fill: isSelected
              ? colorScheme.primary
              : isToday
              ? context.raisedSurfaceLevel.colorOf(colorScheme)
              : Colors.transparent,
          shape: AppShape.lg,
          childFills: true,
          selected: isSelected,
          onPressed: () => widget.onSelectedDayChanged(date),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 3,
              children: [
                Text(
                  '${date.day}',
                  textAlign: TextAlign.center,
                  style: AppTextStyle.footnote
                      .of(context, emphasized: isSelected || isToday)
                      .toTabular
                      .copyWith(
                        color: isSelected
                            ? colorScheme.onPrimary
                            : isToday
                            ? colorScheme.primary
                            : inMonth
                            ? colorScheme.onSurface
                            : colorScheme.onSurfaceVariant.withValues(
                                alpha: 0.42,
                              ),
                      ),
                ),
                Center(
                  child: SizedBox.square(
                    dimension: 5,
                    child: hasAny
                        ? DecoratedBox(
                            decoration: ShapeDecoration(
                              shape: const CircleBorder(),
                              color: isSelected
                                  ? colorScheme.onPrimary
                                  : hasUrgent
                                  ? colorScheme.error
                                  : colorScheme.primary,
                            ),
                          )
                        : null,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  List<Widget> _buildTodaySlivers(
    BuildContext context, {
    required DateTime moment,
  }) {
    final l10n = context.l10n;
    final colorScheme = context.colorScheme;
    final countdowns = widget.data.upcomingCountdowns(widget.today);
    final hwProj = projectTodayHomeworks(
      todos: widget.homeworkTodos,
      overlays: widget.data.homeworkOverlays,
      now: moment,
      today: widget.today,
    );

    final overduePersonal = widget.data.overdueBefore(widget.today);
    final todayOccs = widget.data.occurrencesOn(widget.today);
    final urgentPersonal = <ScheduleOccurrence>[];
    final otherPersonal = <ScheduleOccurrence>[];
    final completedPersonal = <ScheduleOccurrence>[];
    for (final occ in todayOccs) {
      if (occ.done) {
        completedPersonal.add(occ);
      } else if (occ.task.quadrant == Quadrant.importantUrgent ||
          occ.task.quadrant == Quadrant.important) {
        urgentPersonal.add(occ);
      } else {
        otherPersonal.add(occ);
      }
    }
    final unscheduled = widget.data.unscheduledTasks();

    final overdueCount = hwProj.overdue.length + overduePersonal.length;
    final urgentCount = hwProj.urgentAndPlanned.length + urgentPersonal.length;
    final completedCount =
        completedPersonal.length + hwProj.completedToday.length;

    final slivers = <Widget>[];
    if (countdowns.isNotEmpty) {
      slivers.add(
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.only(top: 12),
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                spacing: 8,
                children: [
                  for (final entry in countdowns)
                    PressSurface(
                      fill: context.raisedSurfaceLevel.colorOf(colorScheme),
                      shape: AppShape.md,
                      onPressed: () => widget.onEditTask(entry.task),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 6,
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          spacing: 6,
                          children: [
                            GlyphIcon(
                              HatuGlyphs.calendarDays,
                              size: 14,
                              color: entry.daysLeft == 0
                                  ? colorScheme.error
                                  : colorScheme.primary,
                            ),
                            Text(
                              entry.daysLeft == 0
                                  ? l10n.scheduleCountdownTodayTemplate(
                                      entry.task.title,
                                    )
                                  : l10n.scheduleCountdownDaysTemplate(
                                      entry.task.title,
                                      entry.daysLeft,
                                    ),
                              style: AppTextStyle.caption1
                                  .of(context, emphasized: true)
                                  .toTabular
                                  .copyWith(
                                    color: entry.daysLeft == 0
                                        ? colorScheme.error
                                        : colorScheme.onSurface,
                                  ),
                            ),
                          ],
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      );
    }

    if (overdueCount == 0 &&
        urgentCount == 0 &&
        otherPersonal.isEmpty &&
        unscheduled.isEmpty &&
        completedCount == 0) {
      slivers.add(_buildEmptyDaySliver(context));
      return slivers;
    }

    if (overdueCount > 0) {
      slivers.add(
        SliverToBoxAdapter(
          child: _GroupHeader(
            title: l10n.scheduleGroupOverdueTemplate(overdueCount),
            color: colorScheme.error,
            trailing: widget.onRolloverOverdue == null
                ? null
                : TextButton(
                    onPressed: widget.onRolloverOverdue,
                    child: Text(l10n.scheduleRolloverAllAction),
                  ),
          ),
        ),
      );
      slivers.add(
        _buildMixedItemsSliver(
          context,
          moment: moment,
          homeworks: hwProj.overdue,
          occurrences: overduePersonal,
          prefix: 'today-overdue',
        ),
      );
    }

    if (urgentCount > 0) {
      slivers.add(
        SliverToBoxAdapter(
          child: _GroupHeader(title: l10n.scheduleGroupUrgent),
        ),
      );
      slivers.add(
        _buildMixedItemsSliver(
          context,
          moment: moment,
          homeworks: hwProj.urgentAndPlanned,
          occurrences: urgentPersonal,
          prefix: 'today-urgent',
        ),
      );
    }

    if (otherPersonal.isNotEmpty) {
      slivers.add(
        SliverToBoxAdapter(
          child: _GroupHeader(title: l10n.scheduleGroupTodayOther),
        ),
      );
      slivers.add(
        _buildMixedItemsSliver(
          context,
          moment: moment,
          homeworks: const [],
          occurrences: otherPersonal,
          prefix: 'today-other',
        ),
      );
    }

    if (unscheduled.isNotEmpty) {
      slivers.add(
        SliverToBoxAdapter(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _CollapsibleGroupHeader(
                title: l10n.scheduleGroupUnscheduledTemplate(
                  unscheduled.length,
                ),
                expanded: _unscheduledExpanded,
                onToggle: () => setState(
                  () => _unscheduledExpanded = !_unscheduledExpanded,
                ),
              ),
              ReducibleAnimatedSize(
                duration: midDuration,
                child: _unscheduledExpanded
                    ? Padding(
                        padding: const EdgeInsets.only(top: 8),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          spacing: 8,
                          children: [
                            for (final task in unscheduled)
                              _buildPersonalTile(
                                occurrence: (
                                  task: task,
                                  date: widget.today,
                                  overdueDays: 0,
                                ),
                                keyPrefix: 'today-unscheduled',
                              ),
                          ],
                        ),
                      )
                    : const SizedBox.shrink(),
              ),
            ],
          ),
        ),
      );
    }

    if (completedCount > 0) {
      slivers.add(
        SliverToBoxAdapter(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _CollapsibleGroupHeader(
                title: l10n.scheduleGroupCompletedTemplate(completedCount),
                expanded: _completedExpanded,
                onToggle: () =>
                    setState(() => _completedExpanded = !_completedExpanded),
              ),
              ReducibleAnimatedSize(
                duration: midDuration,
                child: _completedExpanded
                    ? Padding(
                        padding: const EdgeInsets.only(top: 8),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          spacing: 8,
                          children: [
                            for (final occ in completedPersonal)
                              _buildPersonalTile(
                                occurrence: occ,
                                keyPrefix: 'today-done',
                              ),
                            for (final item in hwProj.completedToday)
                              _buildHomeworkTile(
                                item,
                                moment: moment,
                                keyPrefix: 'today-done-hw',
                              ),
                          ],
                        ),
                      )
                    : const SizedBox.shrink(),
              ),
            ],
          ),
        ),
      );
    }

    return slivers;
  }

  Widget _buildEmptyDaySliver(BuildContext context) {
    final l10n = context.l10n;
    if (widget.mode == ScheduleCalendarMode.month) {
      final colorScheme = context.colorScheme;
      return SliverPadding(
        padding: const EdgeInsets.only(top: 12),
        sliver: SliverToBoxAdapter(
          child: Card(
            radius: AppCorner.lg,
            inert: true,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              spacing: 8,
              children: [
                GlyphIcon(
                  HatuGlyphs.calendarCheck,
                  size: 18,
                  color: colorScheme.onSurfaceVariant,
                ),
                Flexible(
                  child: Text(
                    l10n.scheduleDayEmpty,
                    style: AppTextStyle.footnote
                        .of(context)
                        .copyWith(color: colorScheme.onSurfaceVariant),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }
    return SliverFillRemaining(
      hasScrollBody: false,
      child: Center(
        child: IntrinsicHeight(
          child: NullStatus(
            label: l10n.scheduleDayEmpty,
            illustration: const ScheduleIllustration(),
          ),
        ),
      ),
    );
  }

  List<Widget> _buildOtherDaySlivers(
    BuildContext context, {
    required DateTime moment,
  }) {
    final l10n = context.l10n;
    final dayHw = projectDayHomeworks(
      todos: widget.homeworkTodos,
      overlays: widget.data.homeworkOverlays,
      day: widget.selectedDay,
      now: moment,
      today: widget.today,
    );
    final dayOccs = widget.data.occurrencesOn(widget.selectedDay);
    final pendingOccs = <ScheduleOccurrence>[];
    final completedOccs = <ScheduleOccurrence>[];
    for (final occ in dayOccs) {
      if (occ.done) {
        completedOccs.add(occ);
      } else {
        pendingOccs.add(occ);
      }
    }

    final pendingCount = dayHw.pending.length + pendingOccs.length;
    final completedCount = completedOccs.length + dayHw.completed.length;

    if (pendingCount == 0 && completedCount == 0) {
      return [_buildEmptyDaySliver(context)];
    }

    return [
      if (pendingCount > 0)
        SliverPadding(
          padding: const EdgeInsets.only(top: 12),
          sliver: _buildMixedItemsSliver(
            context,
            moment: moment,
            homeworks: dayHw.pending,
            occurrences: pendingOccs,
            prefix: 'day-pending',
          ),
        ),
      if (completedCount > 0)
        SliverToBoxAdapter(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _CollapsibleGroupHeader(
                title: l10n.scheduleGroupCompletedTemplate(completedCount),
                expanded: _completedExpanded,
                onToggle: () =>
                    setState(() => _completedExpanded = !_completedExpanded),
              ),
              ReducibleAnimatedSize(
                duration: midDuration,
                child: _completedExpanded
                    ? Padding(
                        padding: const EdgeInsets.only(top: 8),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          spacing: 8,
                          children: [
                            for (final occ in completedOccs)
                              _buildPersonalTile(
                                occurrence: occ,
                                keyPrefix: 'day-done',
                              ),
                            for (final item in dayHw.completed)
                              _buildHomeworkTile(
                                item,
                                moment: moment,
                                keyPrefix: 'day-done-hw',
                              ),
                          ],
                        ),
                      )
                    : const SizedBox.shrink(),
              ),
            ],
          ),
        ),
    ];
  }

  Widget _buildMixedItemsSliver(
    BuildContext context, {
    required DateTime moment,
    required List<ProjectedHomeworkItem> homeworks,
    required List<ScheduleOccurrence> occurrences,
    required String prefix,
  }) {
    final total = homeworks.length + occurrences.length;
    return SliverList.separated(
      itemCount: total,
      separatorBuilder: (_, _) => const SizedBox(height: 8),
      itemBuilder: (context, index) {
        if (index < homeworks.length) {
          return _buildHomeworkTile(
            homeworks[index],
            moment: moment,
            keyPrefix: prefix,
          );
        }
        return _buildPersonalTile(
          occurrence: occurrences[index - homeworks.length],
          keyPrefix: prefix,
        );
      },
    );
  }

  Widget _buildPersonalTile({
    required ScheduleOccurrence occurrence,
    required String keyPrefix,
  }) {
    final task = occurrence.task;
    return ScheduleTaskTile(
      key: ValueKey('$keyPrefix:task:${task.id}:${dayText(occurrence.date)}'),
      occurrence: occurrence,
      today: widget.today,
      highlighted: widget.highlightedTaskId == task.id,
      onToggleDone: () => widget.onToggleDone(task, occurrence.date),
      onEdit: () => widget.onEditTask(task),
      onDelete: () => widget.onDeleteTask(task),
      onToggleSubtask: widget.onToggleSubtask == null
          ? null
          : (subtaskId) => widget.onToggleSubtask!(task, subtaskId),
      onReschedule: widget.onRescheduleTask == null
          ? null
          : () => widget.onRescheduleTask!(task),
    );
  }

  Widget _buildHomeworkTile(
    ProjectedHomeworkItem item, {
    required DateTime moment,
    required String keyPrefix,
  }) {
    final itemKey = '${item.todo.task.pluginId}:${item.todo.task.taskId}';
    return ScheduleHomeworkTile(
      key: ValueKey('$keyPrefix:hw:$itemKey'),
      item: item,
      today: widget.today,
      now: moment,
      highlighted: widget.highlightedHomeworkKey == itemKey,
      onToggleDone: () => widget.onToggleHomeworkDone?.call(item),
      onOpen: () => widget.onOpenHomework?.call(item),
      onPlan: () => widget.onPlanHomework?.call(item),
      onClearPlan: item.overlay?.plannedDate == null
          ? null
          : () => widget.onClearHomeworkPlan?.call(item),
      onIgnore: () => widget.onIgnoreHomework?.call(item),
    );
  }
}

class _GroupHeader extends StatelessWidget {
  const _GroupHeader({required this.title, this.color, this.trailing});

  final String title;
  final Color? color;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final colorScheme = context.colorScheme;
    return Padding(
      padding: const EdgeInsets.only(top: 14, bottom: 6),
      child: Row(
        spacing: 8,
        children: [
          Expanded(
            child: Text(
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppTextStyle.subheadline
                  .of(context, emphasized: true)
                  .toTabular
                  .copyWith(color: color ?? colorScheme.onSurfaceVariant),
            ),
          ),
          ?trailing,
        ],
      ),
    );
  }
}

class _CollapsibleGroupHeader extends StatelessWidget {
  const _CollapsibleGroupHeader({
    required this.title,
    required this.expanded,
    required this.onToggle,
  });

  final String title;
  final bool expanded;
  final VoidCallback onToggle;

  @override
  Widget build(BuildContext context) {
    final colorScheme = context.colorScheme;
    return Padding(
      padding: const EdgeInsets.only(top: 14),
      child: PressSurface(
        fill: Colors.transparent,
        shape: AppShape.md,
        onPressed: onToggle,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
          child: Row(
            spacing: 6,
            children: [
              Expanded(
                child: Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTextStyle.subheadline
                      .of(context, emphasized: true)
                      .toTabular
                      .copyWith(color: colorScheme.onSurfaceVariant),
                ),
              ),
              AnimatedRotation(
                turns: expanded ? 0.5 : 0,
                duration: context.motionDuration(
                  const Duration(milliseconds: 180),
                ),
                curve: Curves.easeOutCubic,
                child: GlyphIcon(
                  Glyphs.chevronDown,
                  size: 16,
                  color: colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
