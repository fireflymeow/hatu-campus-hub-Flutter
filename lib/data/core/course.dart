import 'package:flutter/foundation.dart';

class Course {
  Course({
    required this.id,
    required this.courseId,
    required this.name,
    required this.teacher,
    required this.location,
    required this.dayOfWeek,
    required Iterable<int> periods,
    required this.startTime,
    required this.endTime,
    required this.teachingWeeks,
    Iterable<int> weekNumbers = const [],
  }) : periods = List.unmodifiable(periods.toSet().toList()..sort()),
       weekNumbers = Set.unmodifiable(weekNumbers);

  final String id;
  final String courseId;
  final String name;
  final String teacher;
  final String location;
  final int dayOfWeek;
  final List<int> periods;
  final String startTime;
  final String endTime;
  final String teachingWeeks;
  final Set<int> weekNumbers;

  int get startPeriod => periods.isEmpty ? 1 : periods.first;

  @override
  bool operator ==(Object other) =>
      other is Course &&
      other.id == id &&
      other.courseId == courseId &&
      other.name == name &&
      other.teacher == teacher &&
      other.location == location &&
      other.dayOfWeek == dayOfWeek &&
      listEquals(other.periods, periods) &&
      other.startTime == startTime &&
      other.endTime == endTime &&
      other.teachingWeeks == teachingWeeks &&
      setEquals(other.weekNumbers, weekNumbers);

  @override
  int get hashCode => Object.hash(
    id,
    courseId,
    name,
    teacher,
    location,
    dayOfWeek,
    Object.hashAll(periods),
    startTime,
    endTime,
    teachingWeeks,
    Object.hashAllUnordered(weekNumbers),
  );
}
