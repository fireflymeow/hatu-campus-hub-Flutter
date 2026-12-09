import 'dart:convert';

import 'course.dart';
import 'feature_response.dart';
import 'school_errors.dart';
import 'student_profile.dart';
import 'week_date.dart';
import 'week_timetable.dart';

abstract final class SchoolParser {
  static final _decimal = RegExp(r'^[+-]?[0-9]+$');
  static final _weekRange = RegExp(r'^([+-]?[0-9]+)\s*-\s*([+-]?[0-9]+)$');
  static final _weekDetail = RegExp(r'^[0-9]{3}(,[0-9]{3})*$');
  static final _classTime = RegExp(r'^[0-9]+$');

  static JsonObject jsonObject(String raw) {
    try {
      final value = jsonDecode(raw);
      if (value is JsonObject) return value;
    } on FormatException {
      throw const SchoolResponseException.incomplete();
    }
    throw const SchoolResponseException.incomplete();
  }

  static bool isSuccess(JsonObject value) => text(value, 'code') == '1';

  static String message(JsonObject value) =>
      value['Msg']?.toString() ?? text(value, 'msg');

  static bool isDirectAuthenticationMessage(String message) =>
      message.contains('登录') ||
      message.contains('会话') ||
      message.toLowerCase().contains('token');

  static bool isUnauthorizedMessage(String message) => message.contains('未授权');

  static bool isAuthenticationMessage(
    String message, {
    bool submission = false,
  }) =>
      isDirectAuthenticationMessage(message) ||
      (!submission && isUnauthorizedMessage(message));

  static JsonObject envelope(String raw, {bool login = false}) {
    final value = jsonObject(raw);
    if (isSuccess(value)) return value;
    final detail = message(value);
    if (login) throw SchoolLoginException(needsCaptcha: detail.contains('验证码'));
    if (isDirectAuthenticationMessage(detail)) {
      throw const SchoolAuthenticationException();
    }
    if (isUnauthorizedMessage(detail)) {
      throw const SchoolAuthenticationException(requiresSessionProbe: true);
    }
    throw const SchoolResponseException.unavailable();
  }

  static StudentProfile profile(JsonObject value, String account) {
    final data =
        _firstObject(value['data']) ??
        (value['data'] is JsonObject ? value['data'] as JsonObject : null);
    if (data == null) throw const SchoolResponseException.incomplete();
    final studentId = text(data, 'studentID');
    if (studentId.trim().isNotEmpty && studentId != account) {
      throw const SchoolResponseException(
        SchoolResponseProblem.profileMismatch,
      );
    }
    return StudentProfile(
      name: text(data, 'name'),
      account: account,
      school: _ifBlank(
        text(data, 'school'),
        _ifBlank(text(data, 'schoolName'), StudentProfile.defaultSchool),
      ),
      department: text(data, 'academy'),
      major: text(data, 'majorName'),
      className: text(data, 'className'),
      enrollmentYear: text(data, 'inGrade'),
      birthday: text(data, 'dateBirth'),
    );
  }

  static List<int> weeks(JsonObject value) {
    final weeks = _sortedUnique(
      _array(value['data']).whereType<JsonObject>().map(
        (row) => _integer(text(row, 'week').replaceAll(RegExp(r'[^0-9]'), '')),
      ),
    );
    _require(weeks.isNotEmpty && weeks.every((week) => _inRange(week, 60)));
    return weeks;
  }

  static WeekTimetable timetable(
    JsonObject value, {
    int? requestedWeek,
    int? syncedAt,
  }) {
    final data = _firstObject(value['data']);
    final top = _firstObject(data?['topInfo']);
    if (data == null || top == null) {
      throw const SchoolResponseException.incomplete();
    }
    final semester = text(top, 'semesterId');
    final current = _requiredInteger(top, 'week');
    final max = _requiredInteger(top, 'maxWeek');
    final rows = _array(data['date']);
    _require(rows.length == 7 && semester.trim().isNotEmpty);
    final dates = <WeekDate>[];
    final dateWeeks = <int>{};
    for (final row in rows) {
      if (row is! JsonObject) throw const SchoolResponseException.incomplete();
      dateWeeks.add(_requiredInteger(row, 'zc'));
      try {
        dates.add(WeekDate.parse(text(row, 'mxrq')));
      } on FormatException {
        throw const SchoolResponseException.incomplete();
      }
    }
    dates.sort();
    _require(
      dates.toSet().length == 7 &&
          dates.first.dayOfWeek == DateTime.monday &&
          dates.last == dates.first.addDays(6) &&
          dateWeeks.length == 1,
    );
    final week = dateWeeks.single;
    _require(
      _inRange(max, 60) && _inRange(current, max) && _inRange(week, max),
    );
    _require(requestedWeek == null || week == requestedWeek);
    final periods = _sortedUnique(
      _array(data['nodesLst'])
          .whereType<JsonObject>()
          .map((node) => _integer(text(node, 'nodeNumber'))),
    );
    _require(
      periods.isNotEmpty && periods.every((period) => _inRange(period, 30)),
    );
    final courses = <String, Course>{};
    for (final row in _courseRows(_array(data['courses']))) {
      final course = _course(row, periods);
      courses.putIfAbsent(course.id, () => course);
    }

    return WeekTimetable(
      semesterId: semester,
      week: week,
      currentWeek: current,
      maxWeek: max,
      dates: dates,
      periods: periods,
      courses: courses.values,
      notes: text(data, 'bz'),
      syncedAt: syncedAt ?? DateTime.now().millisecondsSinceEpoch,
    );
  }

  static Iterable<JsonObject> _courseRows(List<Object?> rows) sync* {
    for (final row in rows) {
      if (row is JsonObject) {
        yield row;
      } else if (row is List<Object?>) {
        yield* _courseRows(row);
      } else {
        throw const SchoolResponseException.incomplete();
      }
    }
  }

  static Course _course(JsonObject data, List<int> weekPeriods) {
    final dayRaw = _requiredInteger(data, 'weekDay');
    final day = dayRaw == 0 ? DateTime.sunday : dayRaw;
    final detail = text(data, 'weekNoteDetail');
    final encoded = text(data, 'classTime');
    final List<int> periods;
    if (_weekDetail.hasMatch(detail)) {
      periods = _sortedUnique(
        detail.split(',').map((item) => _integer(item.substring(1))),
      );
    } else {
      _require(
        encoded.length >= 3 &&
            encoded.length.isOdd &&
            _classTime.hasMatch(encoded),
      );
      periods = _sortedUnique([
        for (var i = 1; i < encoded.length; i += 2)
          _integer(encoded.substring(i, i + 2)),
      ]);
    }
    final name = text(data, 'courseName');
    _require(
      _inRange(day, 7) &&
          periods.isNotEmpty &&
          periods.every(weekPeriods.contains) &&
          name.trim().isNotEmpty,
    );
    final courseId = text(data, 'jx0404id');
    final teacher = text(data, 'teacherName');
    final location = text(data, 'location');
    final start = text(data, 'startTime');
    final weekNumbers = <int>{};
    for (final item in text(data, 'classWeekDetails').split(',')) {
      final fragment = item.trim();
      final week = _integer(fragment);
      if (week != null) {
        weekNumbers.add(week);
        continue;
      }
      final range = _weekRange.firstMatch(fragment);
      if (range == null) continue;
      final first = _integer(range[1]!);
      final last = _integer(range[2]!);
      if (first == null ||
          last == null ||
          !_inRange(first, last) ||
          last > 60) {
        continue;
      }
      for (var week = first; week <= last; week++) {
        weekNumbers.add(week);
      }
    }
    _require(weekNumbers.every((week) => _inRange(week, 60)));
    return Course(
      id: _ifBlank(
        text(data, 'jx0408id'),
        [courseId, name, day, periods, start, location, teacher].join('|'),
      ),
      courseId: courseId,
      name: name,
      teacher: teacher,
      location: _ifBlank(location, text(data, 'classroomName')),
      dayOfWeek: day,
      periods: periods,
      startTime: start,
      endTime: text(data, 'endTIme'),
      teachingWeeks: text(data, 'classWeek'),
      weekNumbers: weekNumbers,
    );
  }

  static String text(JsonObject value, String key) =>
      value[key]?.toString() ?? '';

  static JsonObject? _firstObject(Object? value) =>
      value is List<Object?> && value.isNotEmpty && value.first is JsonObject
      ? value.first as JsonObject
      : null;

  static List<Object?> _array(Object? value) => value is List<Object?>
      ? value
      : throw const SchoolResponseException.incomplete();

  static int? _integer(String text) {
    if (!_decimal.hasMatch(text)) return null;
    final value = int.tryParse(text);
    return value != null && value >= -2147483648 && value <= 2147483647
        ? value
        : null;
  }

  static int _requiredInteger(JsonObject value, String key) =>
      _integer(text(value, key)) ??
      (throw const SchoolResponseException.incomplete());

  static List<int> _sortedUnique(Iterable<int?> numbers) =>
      numbers.whereType<int>().toSet().toList()..sort();

  static bool _inRange(int value, int max) => value >= 1 && value <= max;

  static String _ifBlank(String value, String fallback) =>
      value.trim().isEmpty ? fallback : value;

  static void _require(bool valid) {
    if (!valid) throw const SchoolResponseException.incomplete();
  }
}
