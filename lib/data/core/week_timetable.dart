import 'package:flutter/foundation.dart';

import 'course.dart';
import 'week_date.dart';

class WeekTimetable {
  WeekTimetable({
    required this.semesterId,
    required this.week,
    required this.currentWeek,
    required this.maxWeek,
    required Iterable<WeekDate> dates,
    required Iterable<int> periods,
    required Iterable<Course> courses,
    this.notes = '',
    required this.syncedAt,
  }) : dates = List.unmodifiable(dates),
       periods = List.unmodifiable(periods),
       courses = List.unmodifiable(courses);

  final String semesterId;
  final int week;
  final int currentWeek;
  final int maxWeek;
  final List<WeekDate> dates;
  final List<int> periods;
  final List<Course> courses;
  final String notes;
  final int syncedAt;

  bool sameContentAs(WeekTimetable other) =>
      other.semesterId == semesterId &&
      other.week == week &&
      other.currentWeek == currentWeek &&
      other.maxWeek == maxWeek &&
      listEquals(other.dates, dates) &&
      listEquals(other.periods, periods) &&
      listEquals(other.courses, courses) &&
      other.notes == notes;

  @override
  bool operator ==(Object other) =>
      other is WeekTimetable &&
      syncedAt == other.syncedAt &&
      sameContentAs(other);

  @override
  int get hashCode => Object.hash(
    semesterId,
    week,
    currentWeek,
    maxWeek,
    Object.hashAll(dates),
    Object.hashAll(periods),
    Object.hashAll(courses),
    notes,
    syncedAt,
  );
}
