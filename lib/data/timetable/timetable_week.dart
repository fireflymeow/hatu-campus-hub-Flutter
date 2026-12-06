import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../app/app_providers.dart';
import '../app/sync_status.dart';
import '../core/course.dart';
import '../core/week_date.dart';
import '../core/week_timetable.dart';
import '../plugins/plugin_manager.dart';
import '../plugins/runtime/plugin_timetable_store.dart';
import 'timetable_grid.dart';
import 'timetable_timeline.dart';

final timetableWeekProvider = Provider<TimetableWeek?>((ref) {
  final activeSuite = ref.watch(activeTimetableSuiteProvider);
  final driver = activeSuite?.contributes.timetable?.driver;
  if (activeSuite != null && driver != 'qiangzhi_app') {
    final pluginData = ref.watch(pluginTimetableProvider).value;
    if (pluginData == null || pluginData.report.tables.isEmpty) {
      return null;
    }
    final requestedWeek = ref.watch(pluginSelectedWeekProvider);
    final targetWeek = requestedWeek ?? pluginData.report.currentWeek;
    final table =
        pluginData.report.tables[targetWeek] ??
        pluginData.report.tables[pluginData.report.currentWeek] ??
        pluginData.report.tables.values.first;
    return TimetableWeek(table);
  }
  final selected = ref.watch(
    appStateProvider.select((value) {
      final state = value.value;
      return state?.timetables[state.selectedWeek];
    }),
  );
  return selected == null ? null : TimetableWeek(selected);
});

class TimetableWeek {
  factory TimetableWeek(WeekTimetable snapshot) {
    final dates = {for (final date in snapshot.dates) date.dayOfWeek: date};
    final courses = <int, List<Course>>{};
    for (final course in snapshot.courses) {
      (courses[course.dayOfWeek] ??= []).add(course);
    }

    final periods =
        (snapshot.periods.isEmpty
                ? snapshot.courses.expand((course) => course.periods)
                : snapshot.periods)
            .toSet()
            .toList()
          ..sort();
    return TimetableWeek._(snapshot, periods, [
      for (var day = DateTime.monday; day <= DateTime.sunday; day++)
        TimetableDay._(day, dates[day], courses[day] ?? const [], periods),
    ]);
  }

  TimetableWeek._(this.snapshot, List<int> periods, List<TimetableDay> days)
    : periods = List.unmodifiable(periods),
      days = List.unmodifiable(days);

  final WeekTimetable snapshot;
  final List<int> periods;
  final List<TimetableDay> days;

  late final String unscheduledNotes = unscheduledCourseNotes(snapshot.notes);
}

class TimetableDay {
  TimetableDay._(
    this.dayOfWeek,
    this.date,
    List<Course> courses,
    List<int> periods,
  ) : grid = List.unmodifiable(spanClusters(courseSpans(courses, periods))),
      timeline = List.unmodifiable(timelineCourses(courses));

  final int dayOfWeek;
  final WeekDate? date;
  final List<SpanCluster> grid;
  final List<TimelineCourse> timeline;
}

int initialTimetableDay(WeekTimetable? table, WeekDate today) =>
    table?.dates.contains(today) == true ? today.dayOfWeek : DateTime.monday;

final _unscheduledPrefixPattern = RegExp(r'^未安排上课的课程[：:]');
final _unscheduledSplitPattern = RegExp(r'[;；\n]+');

String unscheduledCourseNotes(String notes) => notes
    .trim()
    .replaceFirst(_unscheduledPrefixPattern, '')
    .split(_unscheduledSplitPattern)
    .map((item) => item.trim())
    .where((item) => item.isNotEmpty)
    .join('\n');

List<String> timetableWarnings({
  required String? syncError,
  required Iterable<SyncWarning> warnings,
  required String Function(SyncWarning) warningLabel,
}) => {
  for (final message in [?syncError, ...warnings.map(warningLabel)])
    if (message.trim().isNotEmpty) message.trim(),
}.toList();
