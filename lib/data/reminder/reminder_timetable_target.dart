import 'dart:math';

import '../core/week_date.dart';
import '../core/week_timetable.dart';
import 'reminder_identity.dart';

class ReminderTimetableTarget {
  ReminderTimetableTarget._(
    this.accountKey,
    this.semesterId,
    this.week,
    this.date,
    Set<String> ids,
  ) : courseIds = Set.unmodifiable(ids),
      token = List.generate(
        16,
        (_) => _random.nextInt(256),
      ).map((byte) => byte.toRadixString(16).padLeft(2, '0')).join();

  static const action = 'com.fireflyneko.hatucampushub.OPEN_COURSE_REMINDER';
  static final _accountPattern = RegExp(r'^[0-9a-f]{64}$');
  static final _random = Random.secure();

  final String accountKey, semesterId, token;
  final WeekDate date;
  final int week;
  final Set<String> courseIds;

  static ReminderTimetableTarget? parse(Map<Object?, Object?> payload) {
    if (payload
        case {
          'action': action,
          'reminder_account_key': final String account,
          'reminder_semester': final String semester,
          'reminder_week': final int week,
          'reminder_date': final String date,
          'reminder_course_ids': final List ids,
        }
        when account.length == 64 &&
            _accountPattern.hasMatch(account) &&
            semester.trim().isNotEmpty &&
            week > 0) {
      if (ids.any((id) => id is! String)) return null;
      final sources = ids
          .cast<String>()
          .where((id) => id.trim().isNotEmpty)
          .take(128)
          .toSet();
      if (sources.isEmpty) return null;
      try {
        return ReminderTimetableTarget._(
          account,
          semester,
          week,
          WeekDate.parse(date),
          sources,
        );
      } on FormatException {
        return null;
      }
    }
    return null;
  }

  bool matches(
    String account,
    Iterable<WeekTimetable> tables, {
    String Function(String) keyFor = reminderAccountKey,
  }) =>
      account.trim().isNotEmpty &&
      keyFor(account) == accountKey &&
      tables.any(
        (table) =>
            table.semesterId == semesterId &&
            table.week == week &&
            table.dates.contains(date) &&
            table.courses.any(
              (course) =>
                  course.dayOfWeek == date.dayOfWeek &&
                  courseIds.contains(course.id),
            ),
      );
}
