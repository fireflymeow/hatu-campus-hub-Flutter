import '../homework/homework_aggregator.dart';
import '../homework/homework_time.dart';
import 'schedule_models.dart';

class ProjectedHomeworkItem {
  const ProjectedHomeworkItem({
    required this.todo,
    required this.overlay,
    required this.effectiveDay,
    required this.isPlanned,
    required this.isOverdue,
    required this.isUrgent72h,
    required this.isManuallyDone,
    required this.overdueDays,
  });

  final AggregatedHomeworkTodo todo;
  final HomeworkScheduleOverlay? overlay;
  final DateTime? effectiveDay;
  final bool isPlanned;
  final bool isOverdue;
  final bool isUrgent72h;
  final bool isManuallyDone;
  final int overdueDays;

  String get key => projectedHomeworkKey(todo);
}

String projectedHomeworkKey(AggregatedHomeworkTodo todo) => homeworkScheduleKey(
  todo.task.pluginId,
  todo.task.courseId,
  todo.task.taskId,
);

/// `UnifiedHomeworkTask.deadline` 使用上海墙钟编码在 UTC 字段中，对比时先将瞬时 `now` 转为同口径墙钟。
DateTime? _deadlineWallTime(DateTime? deadline) =>
    deadline == null ? null : wallTime(deadline);

bool _isWithin72Hours(DateTime? deadlineWall, DateTime wallNow) =>
    deadlineWall != null &&
    !deadlineWall.isBefore(wallNow) &&
    !deadlineWall.isAfter(wallNow.add(const Duration(hours: 72)));

int _compareProjectedActive(ProjectedHomeworkItem a, ProjectedHomeworkItem b) {
  final deadlineCmp = compareDeadline(
    a.todo.task.deadline,
    b.todo.task.deadline,
  );
  if (deadlineCmp != 0) return deadlineCmp;
  final courseCmp = a.todo.course.title.compareTo(b.todo.course.title);
  if (courseCmp != 0) return courseCmp;
  final titleCmp = a.todo.task.title.compareTo(b.todo.task.title);
  if (titleCmp != 0) return titleCmp;
  return projectedHomeworkKey(a.todo).compareTo(projectedHomeworkKey(b.todo));
}

ProjectedHomeworkItem _buildItem({
  required AggregatedHomeworkTodo todo,
  required HomeworkScheduleOverlay? overlay,
  required DateTime? deadlineWall,
  required DateTime wallNow,
  required DateTime todayDay,
  bool isManuallyDone = false,
}) {
  final plannedDate = overlay?.plannedDate;
  final effectiveDay =
      plannedDate ?? (deadlineWall != null ? calendarDay(deadlineWall) : null);
  final plannedOverdue = plannedDate != null && plannedDate.isBefore(todayDay);
  final deadlineExpired =
      deadlineWall != null && deadlineWall.isBefore(wallNow);
  final isOverdue = !isManuallyDone && (plannedOverdue || deadlineExpired);
  final overdueDays = plannedOverdue
      ? todayDay.difference(plannedDate).inDays
      : (deadlineExpired &&
            !isManuallyDone &&
            calendarDay(deadlineWall).isBefore(todayDay))
      ? todayDay.difference(calendarDay(deadlineWall)).inDays
      : 0;
  return ProjectedHomeworkItem(
    todo: todo,
    overlay: overlay,
    effectiveDay: effectiveDay,
    isPlanned: plannedDate != null,
    isOverdue: isOverdue,
    isUrgent72h: !isManuallyDone && _isWithin72Hours(deadlineWall, wallNow),
    isManuallyDone: isManuallyDone,
    overdueDays: overdueDays,
  );
}

({
  List<ProjectedHomeworkItem> overdue,
  List<ProjectedHomeworkItem> urgentAndPlanned,
  List<ProjectedHomeworkItem> completedToday,
})
projectTodayHomeworks({
  required List<AggregatedHomeworkTodo> todos,
  required Map<String, HomeworkScheduleOverlay> overlays,
  required DateTime now,
  required DateTime today,
}) {
  final todayDay = calendarDay(today);
  final wallNow = schoolWallTime(now);
  final horizon = wallNow.add(const Duration(hours: 72));

  final overdue = <ProjectedHomeworkItem>[];
  final urgentAndPlanned = <ProjectedHomeworkItem>[];
  final completedToday = <ProjectedHomeworkItem>[];

  for (final todo in todos) {
    final overlay = overlays[projectedHomeworkKey(todo)];
    final disposition =
        overlay?.disposition ?? HomeworkOverlayDisposition.normal;
    if (disposition == HomeworkOverlayDisposition.ignored) continue;

    final deadlineWall = _deadlineWallTime(todo.task.deadline);
    if (disposition == HomeworkOverlayDisposition.manuallyDone) {
      final doneDay = calendarDay(overlay!.doneDate ?? todayDay);
      if (doneDay == todayDay) {
        completedToday.add(
          _buildItem(
            todo: todo,
            overlay: overlay,
            deadlineWall: deadlineWall,
            wallNow: wallNow,
            todayDay: todayDay,
            isManuallyDone: true,
          ),
        );
      }
      continue;
    }

    final plannedDate = overlay?.plannedDate;
    if (plannedDate != null) {
      if (plannedDate.isBefore(todayDay)) {
        overdue.add(
          _buildItem(
            todo: todo,
            overlay: overlay,
            deadlineWall: deadlineWall,
            wallNow: wallNow,
            todayDay: todayDay,
          ),
        );
      } else if (plannedDate == todayDay) {
        urgentAndPlanned.add(
          _buildItem(
            todo: todo,
            overlay: overlay,
            deadlineWall: deadlineWall,
            wallNow: wallNow,
            todayDay: todayDay,
          ),
        );
      }
      continue;
    }

    if (deadlineWall == null || !deadlineWall.isAfter(horizon)) {
      urgentAndPlanned.add(
        _buildItem(
          todo: todo,
          overlay: overlay,
          deadlineWall: deadlineWall,
          wallNow: wallNow,
          todayDay: todayDay,
        ),
      );
    }
  }

  overdue.sort((a, b) {
    final plannedCmp = a.overlay!.plannedDate!.compareTo(
      b.overlay!.plannedDate!,
    );
    if (plannedCmp != 0) return plannedCmp;
    return _compareProjectedActive(a, b);
  });
  urgentAndPlanned.sort(_compareProjectedActive);
  completedToday.sort(_compareProjectedActive);

  return (
    overdue: List.unmodifiable(overdue),
    urgentAndPlanned: List.unmodifiable(urgentAndPlanned),
    completedToday: List.unmodifiable(completedToday),
  );
}

({List<ProjectedHomeworkItem> pending, List<ProjectedHomeworkItem> completed})
projectDayHomeworks({
  required List<AggregatedHomeworkTodo> todos,
  required Map<String, HomeworkScheduleOverlay> overlays,
  required DateTime day,
  required DateTime now,
  required DateTime today,
}) {
  final targetDay = calendarDay(day);
  final todayDay = calendarDay(today);
  final wallNow = schoolWallTime(now);

  final pending = <ProjectedHomeworkItem>[];
  final completed = <ProjectedHomeworkItem>[];

  for (final todo in todos) {
    final overlay = overlays[projectedHomeworkKey(todo)];
    final disposition =
        overlay?.disposition ?? HomeworkOverlayDisposition.normal;
    if (disposition == HomeworkOverlayDisposition.ignored) continue;

    final deadlineWall = _deadlineWallTime(todo.task.deadline);
    if (disposition == HomeworkOverlayDisposition.manuallyDone) {
      final doneDay = calendarDay(overlay!.doneDate ?? todayDay);
      if (doneDay == targetDay) {
        completed.add(
          _buildItem(
            todo: todo,
            overlay: overlay,
            deadlineWall: deadlineWall,
            wallNow: wallNow,
            todayDay: todayDay,
            isManuallyDone: true,
          ),
        );
      }
      continue;
    }

    final effectiveDay =
        overlay?.plannedDate ??
        (deadlineWall != null ? calendarDay(deadlineWall) : null);
    if (effectiveDay == targetDay) {
      pending.add(
        _buildItem(
          todo: todo,
          overlay: overlay,
          deadlineWall: deadlineWall,
          wallNow: wallNow,
          todayDay: todayDay,
        ),
      );
    }
  }

  pending.sort((a, b) {
    final timeCmp = (a.overlay?.plannedTime ?? '99:99').compareTo(
      b.overlay?.plannedTime ?? '99:99',
    );
    if (timeCmp != 0) return timeCmp;
    return _compareProjectedActive(a, b);
  });
  completed.sort(_compareProjectedActive);

  return (
    pending: List.unmodifiable(pending),
    completed: List.unmodifiable(completed),
  );
}

/// 日期存在表示有作业，值表示是否紧急或逾期。每次日历构建只扫描一次。
Map<DateTime, bool> homeworkCalendarMarkers({
  required List<AggregatedHomeworkTodo> todos,
  required Map<String, HomeworkScheduleOverlay> overlays,
  required DateTime now,
  required DateTime today,
}) {
  final todayDay = calendarDay(today);
  final horizon = schoolWallTime(now).add(const Duration(hours: 72));
  final markers = <DateTime, bool>{};
  void mark(DateTime day, bool urgent) {
    markers[day] = urgent || (markers[day] ?? false);
  }

  for (final todo in todos) {
    final overlay = overlays[projectedHomeworkKey(todo)];
    if (overlay?.disposition == HomeworkOverlayDisposition.ignored) continue;
    if (overlay?.disposition == HomeworkOverlayDisposition.manuallyDone) {
      mark(overlay!.doneDate ?? todayDay, false);
      continue;
    }

    final planned = overlay?.plannedDate;
    final deadline = _deadlineWallTime(todo.task.deadline);
    final dueSoonOrExpired = deadline != null && !deadline.isAfter(horizon);
    final overdue = planned != null && planned.isBefore(todayDay);
    final urgent = overdue || dueSoonOrExpired;
    final effective =
        planned ?? (deadline == null ? null : calendarDay(deadline));
    if (effective != null && effective != todayDay) mark(effective, urgent);

    // 今日聚合逾期计划、今日计划，以及无计划且无截止或在窗口内的作业。
    if (planned == null
        ? deadline == null || dueSoonOrExpired
        : overdue || planned == todayDay) {
      mark(todayDay, urgent);
    }
  }
  return markers;
}

({bool hasItems, bool hasUrgentOrOverdue}) homeworkDaySummary({
  required List<AggregatedHomeworkTodo> todos,
  required Map<String, HomeworkScheduleOverlay> overlays,
  required DateTime day,
  required DateTime now,
  required DateTime today,
}) {
  final targetDay = calendarDay(day);
  final todayDay = calendarDay(today);
  if (targetDay == todayDay) {
    final todayProjection = projectTodayHomeworks(
      todos: todos,
      overlays: overlays,
      now: now,
      today: todayDay,
    );
    return (
      hasItems:
          todayProjection.overdue.isNotEmpty ||
          todayProjection.urgentAndPlanned.isNotEmpty ||
          todayProjection.completedToday.isNotEmpty,
      hasUrgentOrOverdue:
          todayProjection.overdue.isNotEmpty ||
          todayProjection.urgentAndPlanned.any(
            (item) => item.isOverdue || item.isUrgent72h,
          ),
    );
  }
  final dayProjection = projectDayHomeworks(
    todos: todos,
    overlays: overlays,
    day: targetDay,
    now: now,
    today: todayDay,
  );
  return (
    hasItems:
        dayProjection.pending.isNotEmpty || dayProjection.completed.isNotEmpty,
    hasUrgentOrOverdue: dayProjection.pending.any(
      (item) => item.isOverdue || item.isUrgent72h,
    ),
  );
}

List<ProjectedHomeworkItem> searchHomeworks({
  required String query,
  required List<AggregatedHomeworkTodo> todos,
  required Map<String, HomeworkScheduleOverlay> overlays,
  required DateTime now,
  required DateTime today,
}) {
  final q = query.trim().toLowerCase();
  if (q.isEmpty) return const [];
  final todayDay = calendarDay(today);
  final wallNow = schoolWallTime(now);

  final results = <ProjectedHomeworkItem>[];
  for (final todo in todos) {
    final overlay = overlays[projectedHomeworkKey(todo)];
    final disposition =
        overlay?.disposition ?? HomeworkOverlayDisposition.normal;
    if (disposition == HomeworkOverlayDisposition.ignored) continue;

    final matches =
        todo.task.title.toLowerCase().contains(q) ||
        todo.course.title.toLowerCase().contains(q) ||
        todo.session.manifest.shortName.toLowerCase().contains(q) ||
        todo.session.manifest.name.toLowerCase().contains(q);
    if (!matches) continue;

    results.add(
      _buildItem(
        todo: todo,
        overlay: overlay,
        deadlineWall: _deadlineWallTime(todo.task.deadline),
        wallNow: wallNow,
        todayDay: todayDay,
        isManuallyDone: disposition == HomeworkOverlayDisposition.manuallyDone,
      ),
    );
  }

  results.sort(_compareProjectedActive);
  return List.unmodifiable(results);
}
