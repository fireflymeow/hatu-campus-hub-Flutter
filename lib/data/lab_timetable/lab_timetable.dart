import '../app/feature_rows.dart';
import '../core/feature_response.dart';
import '../core/school_read_helpers.dart';

typedef LabTimetableQuery = ({String semester, String week, String timeModeId});

class TeachingWeekOption {
  const TeachingWeekOption({required this.week});

  final String week;
}

class TimeModeOption {
  const TimeModeOption({
    required this.id,
    required this.name,
    required this.isDefault,
  });

  final String id;
  final String name;
  final bool isDefault;
}

class TimetableDateColumn {
  const TimetableDateColumn({required this.date, required this.weekdayLabel});

  final String date;
  final String weekdayLabel;
}

class LabCourseEntry {
  const LabCourseEntry({
    required this.courseName,
    required this.classGroup,
    required this.classTime,
    required this.weekday,
    required this.periods,
    required this.location,
    required this.teacherName,
  });

  final String courseName;
  final String classGroup;
  final String classTime;
  final int weekday;
  final String periods;
  final String location;
  final String teacherName;
}

class LabTimetableWeek {
  const LabTimetableWeek({
    required this.week,
    required this.weekday,
    required this.remark,
    required this.dates,
    required this.courses,
  });

  final String week;
  final String weekday;
  final String remark;
  final List<TimetableDateColumn> dates;
  final List<LabCourseEntry> courses;
}

List<TeachingWeekOption> parseTeachingWeeks(JsonObject body) => [
  for (final item in featureArray(body))
    if (readScalar(requireRow(item), 'week').trim() case final w
        when w.isNotEmpty)
      TeachingWeekOption(week: w),
];

List<TimeModeOption> parseTimeModes(JsonObject body) => [
  for (final item in featureArray(body)) _parseTimeMode(item),
];

TimeModeOption _parseTimeMode(Object? item) {
  final row = requireRow(item);
  return TimeModeOption(
    id: readScalar(row, 'kbjcmsid').trim(),
    name: readScalar(row, 'kbjcmsmc').trim(),
    isDefault: readScalar(row, 'mrms').trim() == '1',
  );
}

LabTimetableWeek? parseLabTimetableWeek(JsonObject body) {
  final row = readFirstObjectData(body);
  if (row == null) return null;

  final rawDates = row['date'] is List<Object?>
      ? row['date']! as List<Object?>
      : const <Object?>[];
  final dates = [
    for (final entry in rawDates)
      if (entry is JsonObject)
        TimetableDateColumn(
          date: readScalar(entry, 'mxrq').trim(),
          weekdayLabel: readScalar(entry, 'xqmc').trim(),
        ),
  ];

  final courses = <LabCourseEntry>[];
  final rawItem = row['item'];
  if (rawItem is List<Object?>) {
    for (var dayIndex = 0; dayIndex < rawItem.length; dayIndex++) {
      final bucket = rawItem[dayIndex];
      if (bucket is! List<Object?>) continue;
      for (final entry in bucket) {
        if (entry is! JsonObject) continue;
        final courseName = readScalar(entry, 'courseName').trim();
        if (courseName.isEmpty) continue;
        final classTime = readScalar(entry, 'classTime').trim();
        final parsedWeekday = _weekdayFromClassTime(classTime, dayIndex + 1);
        final periods = classTime.length > 1 ? classTime.substring(1) : '';
        courses.add(
          LabCourseEntry(
            courseName: courseName,
            classGroup: readScalar(entry, 'ktmc').trim(),
            classTime: classTime,
            weekday: parsedWeekday,
            periods: periods,
            location: readScalar(entry, 'location').trim(),
            teacherName: readScalar(entry, 'teacherName').trim(),
          ),
        );
      }
    }
  }
  courses.sort((a, b) {
    final dayCmp = a.weekday.compareTo(b.weekday);
    if (dayCmp != 0) return dayCmp;
    return a.periods.compareTo(b.periods);
  });

  return LabTimetableWeek(
    week: readScalar(row, 'week').trim(),
    weekday: readScalar(row, 'weekday').trim(),
    remark: stripHtmlText(readScalar(row, 'bz')),
    dates: List.unmodifiable(dates),
    courses: List.unmodifiable(courses),
  );
}

int _weekdayFromClassTime(String classTime, int fallback) {
  if (classTime.isEmpty) return fallback.clamp(1, 7);
  final parsed = int.tryParse(classTime.substring(0, 1));
  if (parsed != null && parsed >= 1 && parsed <= 7) return parsed;
  return fallback.clamp(1, 7);
}
