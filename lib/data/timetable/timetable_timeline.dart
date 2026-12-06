import '../core/course.dart';
import 'timetable_grid.dart';

final _clockPattern = RegExp(r'^(\d{2}):(\d{2})(?::(\d{2})(?:\.\d{1,9})?)?$');

int? clockSeconds(String value) {
  final match = _clockPattern.firstMatch(value.trim());
  if (match == null) return null;
  final hour = int.parse(match[1]!);
  final minute = int.parse(match[2]!);
  final second = int.parse(match[3] ?? '0');
  if (hour >= 24 || minute >= 60 || second >= 60) return null;
  return (hour * 60 + minute) * 60 + second;
}

class TimelineCourse {
  TimelineCourse._(
    this.course,
    Iterable<int> periods,
    this.startSeconds,
    this.endSeconds,
  ) : periods = List.unmodifiable(periods);

  final Course course;
  final List<int> periods;
  final int? startSeconds;
  final int? endSeconds;

  bool get hasClock => startSeconds != null && endSeconds != null;

  // The clocks describe the outer boundaries only. A multi-period course
  // supplies no evidence about individual lessons or their breaks.
  String timeLabel({
    required String Function(String periods) periodLabel,
    required String unknownLabel,
  }) {
    if (hasClock) return '${course.startTime}–${course.endTime}';
    if (periods.isEmpty) return unknownLabel;
    return periodLabel(periods.join('、'));
  }
}

/// Builds a timeline for one school day.
List<TimelineCourse> timelineCourses(Iterable<Course> courses) {
  final entries = <TimelineCourse>[];
  for (final course in courses) {
    final runs = consecutiveRuns(course.periods).toList();
    if (runs.isEmpty) runs.add(const []);
    final start = runs.length == 1 ? clockSeconds(course.startTime) : null;
    final end = runs.length == 1 ? clockSeconds(course.endTime) : null;
    for (final run in runs) {
      entries.add(TimelineCourse._(course, run, start, end));
    }
  }

  final allClocks = entries.every((entry) => entry.hasClock);
  entries.sort((a, b) {
    final periodOrder = _compareNullable(
      a.periods.firstOrNull,
      b.periods.firstOrNull,
    );
    final clockOrder = _compareNullable(a.startSeconds, b.startSeconds);
    final primary = allClocks ? clockOrder : periodOrder;
    if (primary != 0) return primary;
    final secondary = allClocks ? periodOrder : clockOrder;
    return secondary != 0 ? secondary : a.course.id.compareTo(b.course.id);
  });
  return entries;
}

int _compareNullable(int? a, int? b) {
  if (a == null) return b == null ? 0 : 1;
  return b == null ? -1 : a.compareTo(b);
}
