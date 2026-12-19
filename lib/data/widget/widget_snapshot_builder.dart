import 'dart:math' as math;
import 'dart:ui' show Brightness;

import 'package:prism_ui/prism_ui.dart';

import '../../app/appearance_preferences.dart';
import '../../app/brand.dart';
import '../app/app_state.dart';
import '../core/school_clock.dart';
import '../core/week_timetable.dart';
import '../homework/homework_aggregator.dart';
import '../homework/homework_time.dart';
import '../plugins/runtime/plugin_timetable_store.dart';
import '../reminder/reminder_identity.dart';
import '../schedule/schedule_homework_projection.dart';
import '../schedule/schedule_models.dart';
import '../timetable/timetable_grid.dart';
import 'widget_models.dart';

const int _maxScheduleItemsInSnapshot = 20;
const int _maxHomeworkItemsInSnapshot = 12;

/// 与课表页 `timetable_format.dart` 保持一致的 FNV-1a 学科色索引映射（0..6）。
int widgetSubjectColorIndex(String subject) {
  var hash = 2166136261;
  for (final unit in subject.trim().codeUnits) {
    hash ^= unit;
    hash = (hash * 16777619) & 0x7fffffff;
  }
  return hash % lightSubjectAccents.length;
}

/// 纯函数构建桌面小组件快照：统一兼容教务课表与插件课表、聚合双归属日程与临近作业。
WidgetSnapshot buildWidgetSnapshot({
  required AppState appState,
  required bool isPluginTimetable,
  PluginTimetableData? pluginTimetable,
  required ScheduleData scheduleData,
  required ScheduleOwner scheduleOwner,
  required List<AggregatedHomeworkTodo> homeworkTodos,
  required AppearanceSettings appearance,
  bool homeworkIncluded = true,
  DateTime? now,
}) {
  final effectiveNow = now ?? DateTime.now();
  final shanghaiNow = shanghaiTime(effectiveNow);
  final today = scheduleDay(effectiveNow);

  final Map<int, WeekTimetable> rawTables;
  final String semesterId;
  final int currentWeek;
  final int maxWeek;

  if (isPluginTimetable) {
    final report = pluginTimetable?.report;
    if (report != null && !report.isRejected && report.tables.isNotEmpty) {
      rawTables = report.tables;
      semesterId = report.semesterId;
      currentWeek = math.max(1, report.currentWeek);
      maxWeek = math.max(currentWeek, report.maxWeek);
    } else {
      rawTables = const {};
      semesterId = '';
      currentWeek = 1;
      maxWeek = 20;
    }
  } else {
    rawTables = appState.timetables;
    semesterId = appState.semesterId;
    currentWeek = math.max(1, appState.currentWeek ?? appState.selectedWeek);
    var resolvedMax = currentWeek;
    for (final table in rawTables.values) {
      if (table.maxWeek > resolvedMax) {
        resolvedMax = table.maxWeek;
      }
      if (table.week > resolvedMax) {
        resolvedMax = table.week;
      }
    }
    maxWeek = math.max(1, resolvedMax);
  }

  final weeks = _buildWeeks(rawTables);
  final scheduleResult = _buildScheduleItems(scheduleData, today);
  final homeworkResult = _buildHomeworkItems(
    todos: homeworkTodos,
    overlays: scheduleData.homeworkOverlays,
    now: effectiveNow,
    today: today,
  );

  return WidgetSnapshot(
    generatedAtEpochMs: shanghaiNow.millisecondsSinceEpoch,
    accountKey: scheduleReminderOwnerKey(scheduleOwner),
    semesterId: semesterId,
    currentWeek: currentWeek,
    maxWeek: maxWeek,
    hasTimetable: weeks.isNotEmpty,
    isPluginTimetable: isPluginTimetable,
    weeks: weeks,
    scheduleItems: scheduleResult.items,
    homeworkItems: homeworkResult.items,
    homeworkIncluded: homeworkIncluded,
    pendingTodoCount: scheduleResult.pendingCount + homeworkResult.pendingCount,
    theme: _buildThemePalette(appearance),
  );
}

List<WidgetWeekData> _buildWeeks(Map<int, WeekTimetable> rawTables) {
  if (rawTables.isEmpty) return const [];
  final weekNumbers = rawTables.keys.toList()..sort();
  return List.unmodifiable([
    for (final weekNumber in weekNumbers) _buildWeek(rawTables[weekNumber]!),
  ]);
}

WidgetWeekData _buildWeek(WeekTimetable table) {
  var maxSection = table.periods.isEmpty ? 12 : table.periods.reduce(math.max);
  final courses = <WidgetCourseItem>[];
  for (final course in table.courses) {
    if (course.dayOfWeek < DateTime.monday ||
        course.dayOfWeek > DateTime.sunday) {
      continue;
    }
    final runs = consecutiveRuns(course.periods).toList();
    if (runs.isEmpty) continue;
    final hasExactClock = runs.length == 1;
    final colorIndex = widgetSubjectColorIndex(course.name);
    for (final run in runs) {
      final startSection = run.first;
      final endSection = run.last;
      if (endSection > maxSection) {
        maxSection = endSection;
      }
      courses.add(
        WidgetCourseItem(
          id: course.id,
          name: course.name.trim(),
          location: course.location.trim(),
          teacher: course.teacher.trim(),
          dayOfWeek: course.dayOfWeek,
          startSection: startSection,
          endSection: endSection,
          startTime: hasExactClock ? course.startTime.trim() : '',
          endTime: hasExactClock ? course.endTime.trim() : '',
          colorIndex: colorIndex,
        ),
      );
    }
  }
  courses.sort((a, b) {
    final dayCmp = a.dayOfWeek.compareTo(b.dayOfWeek);
    if (dayCmp != 0) return dayCmp;
    final secCmp = a.startSection.compareTo(b.startSection);
    if (secCmp != 0) return secCmp;
    return a.id.compareTo(b.id);
  });
  return WidgetWeekData(
    week: table.week,
    dates: List.unmodifiable([for (final d in table.dates) d.date]),
    maxSection: math.max(8, maxSection),
    courses: List.unmodifiable(courses),
  );
}

({List<WidgetScheduleItem> items, int pendingCount}) _buildScheduleItems(
  ScheduleData scheduleData,
  DateTime today,
) {
  final occurrences = scheduleData.occurrences(today, includeOverdue: true);
  if (occurrences.isEmpty) {
    return (items: const [], pendingCount: 0);
  }
  final ordered = occurrences.toList()
    ..sort((a, b) {
      final aDone = a.done;
      final bDone = b.done;
      if (aDone != bDone) return aDone ? 1 : -1;
      final aOverdue = a.overdueDays > 0;
      final bOverdue = b.overdueDays > 0;
      if (aOverdue != bOverdue) return aOverdue ? -1 : 1;
      final aUrgent = _isUrgentQuadrant(a.task.quadrant);
      final bUrgent = _isUrgentQuadrant(b.task.quadrant);
      if (aUrgent != bUrgent) return aUrgent ? -1 : 1;
      final timeCmp = (a.task.time ?? '99:99').compareTo(
        b.task.time ?? '99:99',
      );
      if (timeCmp != 0) return timeCmp;
      return a.task.id.compareTo(b.task.id);
    });

  var pendingCount = 0;
  final items = <WidgetScheduleItem>[];
  for (final occ in ordered) {
    final done = occ.done;
    if (!done) pendingCount++;
    if (items.length >= _maxScheduleItemsInSnapshot) continue;
    final overdue = occ.overdueDays > 0;
    final urgent = overdue || _isUrgentQuadrant(occ.task.quadrant);
    items.add(
      WidgetScheduleItem(
        id: occ.task.id,
        title: occ.task.title.trim(),
        timeLabel: occ.task.time ?? '',
        dateText: dayText(occ.date),
        done: done,
        overdue: overdue,
        urgent: urgent,
      ),
    );
  }
  return (items: List.unmodifiable(items), pendingCount: pendingCount);
}

bool _isUrgentQuadrant(Quadrant quadrant) =>
    quadrant == Quadrant.importantUrgent || quadrant == Quadrant.urgent;

({List<WidgetHomeworkItem> items, int pendingCount}) _buildHomeworkItems({
  required List<AggregatedHomeworkTodo> todos,
  required Map<String, HomeworkScheduleOverlay> overlays,
  required DateTime now,
  required DateTime today,
}) {
  if (todos.isEmpty) {
    return (items: const [], pendingCount: 0);
  }
  final projected = projectTodayHomeworks(
    todos: todos,
    overlays: overlays,
    now: now,
    today: today,
  );
  final seen = <String>{};
  final combined = <ProjectedHomeworkItem>[];
  for (final item in [...projected.overdue, ...projected.urgentAndPlanned]) {
    if (seen.add(item.key)) {
      combined.add(item);
    }
  }
  final items = <WidgetHomeworkItem>[
    for (final item in combined.take(_maxHomeworkItemsInSnapshot))
      WidgetHomeworkItem(
        id: item.key,
        title: item.todo.task.title.trim(),
        courseName: item.todo.course.title.trim(),
        deadlineLabel: _formatHomeworkDeadline(item, today),
        urgent: item.isOverdue || item.isUrgent72h,
      ),
  ];
  return (items: List.unmodifiable(items), pendingCount: combined.length);
}

String _formatHomeworkDeadline(ProjectedHomeworkItem item, DateTime today) {
  final deadline = item.todo.task.deadline;
  if (deadline != null) {
    final wall = wallTime(deadline);
    final deadlineDay = calendarDay(wall);
    final hh = wall.hour.toString().padLeft(2, '0');
    final mm = wall.minute.toString().padLeft(2, '0');
    if (deadlineDay == today) {
      return '$hh:$mm';
    }
    final month = wall.month.toString().padLeft(2, '0');
    final day = wall.day.toString().padLeft(2, '0');
    return '$month-$day $hh:$mm';
  }
  return item.todo.task.deadlineText.trim();
}

WidgetThemePalette _buildThemePalette(AppearanceSettings appearance) {
  final seed = appearance.effectiveSeedColor;
  final light = seededColorScheme(
    seedColor: seed,
    brightness: Brightness.light,
    style: appearance.style,
  ).toPureBlack(appearance.pureBlack);
  final dark = seededColorScheme(
    seedColor: seed,
    brightness: Brightness.dark,
    style: appearance.style,
  ).toPureBlack(appearance.pureBlack);

  return WidgetThemePalette(
    lightSurface: light.surface.toARGB32(),
    lightOnSurface: light.onSurface.toARGB32(),
    lightSecondary: light.onSurfaceVariant.toARGB32(),
    lightPrimary: light.primary.toARGB32(),
    darkSurface: dark.surface.toARGB32(),
    darkOnSurface: dark.onSurface.toARGB32(),
    darkSecondary: dark.onSurfaceVariant.toARGB32(),
    darkPrimary: dark.primary.toARGB32(),
    themeMode: appearance.mode.name,
    pureBlack: appearance.pureBlack,
    lightSubjectColors: List.unmodifiable([
      for (final c in lightSubjectAccents) c.toARGB32(),
    ]),
    darkSubjectColors: List.unmodifiable([
      for (final c in darkSubjectAccents) c.toARGB32(),
    ]),
  );
}
