import 'course.dart';
import 'feature_response.dart';
import 'student_profile.dart';
import 'week_date.dart';
import 'week_timetable.dart';

class CachedSchoolData {
  CachedSchoolData({
    required this.profile,
    required this.semesterId,
    required Map<int, WeekTimetable> timetables,
    List<int>? schoolWeeks,
  }) : timetables = Map.unmodifiable(timetables),
       schoolWeeks = schoolWeeks == null
           ? null
           : List.unmodifiable(schoolWeeks);

  final StudentProfile? profile;
  final String semesterId;
  final Map<int, WeekTimetable> timetables;
  final List<int>? schoolWeeks;
}

abstract final class TimetableCacheCodec {
  static JsonObject encode(String account, CachedSchoolData value) {
    final profile = value.profile;
    final weeks = value.timetables.values.toList()
      ..sort((a, b) => a.week.compareTo(b.week));
    return {
      'schema': 1,
      'account': account,
      'semester': value.semesterId,
      if (value.schoolWeeks != null) 'schoolWeeks': value.schoolWeeks,
      if (profile != null)
        'profile': {
          'name': profile.name,
          'account': profile.account,
          'school': profile.school,
          'department': profile.department,
          'major': profile.major,
          'className': profile.className,
          'enrollmentYear': profile.enrollmentYear,
          'birthday': profile.birthday,
        },
      'weeks': [
        for (final week in weeks)
          {
            'semester': week.semesterId,
            'week': week.week,
            'currentWeek': week.currentWeek,
            'maxWeek': week.maxWeek,
            'syncedAt': week.syncedAt,
            'notes': week.notes,
            'dates': [for (final date in week.dates) date.date],
            'periods': week.periods,
            'courses': [
              for (final course in week.courses)
                {
                  'id': course.id,
                  'courseId': course.courseId,
                  'name': course.name,
                  'teacher': course.teacher,
                  'location': course.location,
                  'day': course.dayOfWeek,
                  'periods': course.periods,
                  'start': course.startTime,
                  'end': course.endTime,
                  'teachingWeeks': course.teachingWeeks,
                  'weekNumbers': course.weekNumbers.toList(),
                },
            ],
          },
      ],
    };
  }

  static CachedSchoolData decode(JsonObject value, String account) {
    if (value['schema'] != 1 || value['account'] != account) {
      throw const FormatException(
        'Invalid timetable snapshot account or schema',
      );
    }
    final semester = value['semester'] as String;
    final schoolWeeks = (value['schoolWeeks'] as List?)?.cast<int>();
    if (schoolWeeks != null &&
        (semester.trim().isEmpty ||
            schoolWeeks.isEmpty ||
            schoolWeeks.any((week) => week < 1 || week > 60) ||
            schoolWeeks.toSet().length != schoolWeeks.length)) {
      throw const FormatException('Invalid cached school weeks');
    }
    final profile = value['profile'] as JsonObject?;
    if (profile != null && profile['account'] != account) {
      throw const FormatException('Invalid cached profile account');
    }
    final weeks = <int, WeekTimetable>{};
    for (final row in (value['weeks'] as List).cast<JsonObject>()) {
      final week = _decodeWeek(row, semester);
      weeks[week.week] = week;
    }
    return CachedSchoolData(
      profile: profile == null
          ? null
          : StudentProfile(
              name: profile['name'] as String,
              account: account,
              school: profile['school'] as String,
              department: profile['department'] as String,
              major: profile['major'] as String,
              className: profile['className'] as String,
              enrollmentYear: profile['enrollmentYear'] as String,
              birthday: profile['birthday'] as String,
            ),
      semesterId: semester,
      timetables: weeks,
      schoolWeeks: schoolWeeks,
    );
  }

  static WeekTimetable _decodeWeek(JsonObject row, String semester) {
    final dates = (row['dates'] as List)
        .cast<String>()
        .map(WeekDate.parse)
        .toList();
    final week = row['week'] as int;
    final maxWeek = row['maxWeek'] as int;
    if (row['semester'] != semester ||
        semester.trim().isEmpty ||
        week < 1 ||
        week > maxWeek ||
        dates.length != 7 ||
        dates.last != dates.first.addDays(6)) {
      throw const FormatException('Invalid timetable snapshot week');
    }
    return WeekTimetable(
      semesterId: semester,
      week: week,
      currentWeek: row['currentWeek'] as int,
      maxWeek: maxWeek,
      dates: dates,
      periods: (row['periods'] as List).cast<int>(),
      courses: (row['courses'] as List).cast<JsonObject>().map(_decodeCourse),
      notes: row['notes'] as String,
      syncedAt: row['syncedAt'] as int,
    );
  }

  static Course _decodeCourse(JsonObject row) => Course(
    id: row['id'] as String,
    courseId: row['courseId'] as String,
    name: row['name'] as String,
    teacher: row['teacher'] as String,
    location: row['location'] as String,
    dayOfWeek: row['day'] as int,
    periods: (row['periods'] as List).cast<int>(),
    startTime: row['start'] as String,
    endTime: row['end'] as String,
    teachingWeeks: row['teachingWeeks'] as String,
    weekNumbers: (row['weekNumbers'] as List).cast<int>(),
  );
}
