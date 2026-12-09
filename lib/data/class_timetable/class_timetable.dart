import '../app/feature_rows.dart';
import '../core/feature_response.dart';
import '../core/school_read_helpers.dart';
import '../lab_timetable/lab_timetable.dart';

class ClassFilterOption {
  const ClassFilterOption({required this.id, required this.name});

  final String id;
  final String name;
}

class ClassTimetableFilterMetadata {
  const ClassTimetableFilterMetadata({
    required this.semesters,
    required this.timeModes,
    required this.academies,
    required this.grades,
    required this.defaultTimeModeId,
  });

  final List<ClassFilterOption> semesters;
  final List<ClassFilterOption> timeModes;
  final List<ClassFilterOption> academies;
  final List<ClassFilterOption> grades;
  final String defaultTimeModeId;
}

class ClassCourseItem {
  const ClassCourseItem({
    required this.courseName,
    required this.weekday,
    required this.periods,
    required this.classroomName,
    required this.teacherName,
    required this.startTime,
    required this.endTime,
    required this.classWeek,
  });

  final String courseName;
  final int weekday;
  final String periods;
  final String classroomName;
  final String teacherName;
  final String startTime;
  final String endTime;
  final String classWeek;
}

class ClassTimetableWeek {
  const ClassTimetableWeek({
    required this.week,
    required this.weekday,
    required this.dates,
    required this.courses,
  });

  final String week;
  final String weekday;
  final List<TimetableDateColumn> dates;
  final List<ClassCourseItem> courses;
}

ClassTimetableFilterMetadata parseClassTimetableFilters(JsonObject body) {
  final rawSemesters = readNamedArray(body, 'xnxqdata');
  final rawModes = readNamedArray(body, 'sjmsdata');
  final rawAcademies = readNamedArray(body, 'yxdata');
  final rawGrades = readNamedArray(body, 'njdata');

  var defaultModeId = '';
  final timeModes = <ClassFilterOption>[];
  for (final item in rawModes) {
    final row = requireRow(item);
    final id = readScalar(row, 'kbjcmsid').trim();
    final name = readScalar(row, 'kbjcmsmc').trim();
    if (id.isEmpty && name.isEmpty) continue;
    if (name == '默认节次模式' && defaultModeId.isEmpty) {
      defaultModeId = id;
    }
    timeModes.add(ClassFilterOption(id: id, name: name));
  }

  return ClassTimetableFilterMetadata(
    semesters: List.unmodifiable([
      for (final item in rawSemesters)
        if (requireRow(item) case final row)
          ClassFilterOption(
            id: readScalar(row, 'semesterid').trim(),
            name: readScalar(row, 'semestername').trim(),
          ),
    ]),
    timeModes: List.unmodifiable(timeModes),
    academies: List.unmodifiable([
      for (final item in rawAcademies)
        if (requireRow(item) case final row)
          ClassFilterOption(
            id: readScalar(row, 'academyid').trim(),
            name: readScalar(row, 'academyname').trim(),
          ),
    ]),
    grades: List.unmodifiable([
      for (final item in rawGrades)
        if (requireRow(item) case final row)
          ClassFilterOption(
            id: readScalar(row, 'gradeid').trim(),
            name: readScalar(row, 'gradename').trim(),
          ),
    ]),
    defaultTimeModeId: defaultModeId,
  );
}

List<ClassFilterOption> parseAnnualMajors(JsonObject body) => [
  for (final item in featureArray(body))
    if (requireRow(item) case final row)
      ClassFilterOption(
        id: readScalar(row, 'annumajorId').trim(),
        name: readScalar(row, 'annumajorName').trim(),
      ),
];

List<ClassFilterOption> parseSchoolClasses(JsonObject body) => [
  for (final item in featureArray(body))
    if (requireRow(item) case final row)
      ClassFilterOption(
        id: readScalar(row, 'calssId').trim(),
        name: readScalar(row, 'className').trim(),
      ),
];

ClassTimetableWeek? parseClassTimetableWeek(JsonObject body) {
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

  var week = '';
  var weekday = '';
  final rawTop = row['topInfo'];
  if (rawTop is List<Object?> &&
      rawTop.isNotEmpty &&
      rawTop.first is JsonObject) {
    final top = rawTop.first! as JsonObject;
    week = readScalar(top, 'week').trim();
    weekday = readScalar(top, 'weekday').trim();
  }

  final rawCourses = row['courses'] is List<Object?>
      ? row['courses']! as List<Object?>
      : const <Object?>[];
  final courses = <ClassCourseItem>[];
  for (final entry in rawCourses) {
    if (entry is! JsonObject) continue;
    final name = readScalar(entry, 'courseName').trim();
    if (name.isEmpty) continue;
    final parsedDay = int.tryParse(readScalar(entry, 'weekDay').trim()) ?? 1;
    courses.add(
      ClassCourseItem(
        courseName: name,
        weekday: parsedDay.clamp(1, 7),
        periods: readScalar(entry, 'weekNoteDetail').trim(),
        classroomName: readScalar(entry, 'classroomName').trim(),
        teacherName: readScalar(entry, 'teacherName').trim(),
        startTime: readScalar(entry, 'startTime').trim(),
        endTime: readScalar(entry, 'endTIme').trim(),
        classWeek: readScalar(entry, 'classWeek').trim(),
      ),
    );
  }
  courses.sort((a, b) {
    final dayCmp = a.weekday.compareTo(b.weekday);
    if (dayCmp != 0) return dayCmp;
    return a.periods.compareTo(b.periods);
  });

  return ClassTimetableWeek(
    week: week,
    weekday: weekday,
    dates: List.unmodifiable(dates),
    courses: List.unmodifiable(courses),
  );
}
