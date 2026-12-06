import 'package:flutter_test/flutter_test.dart';
import 'package:hatucampushub/data/reminder/reminder_identity.dart';
import 'package:hatucampushub/data/reminder/reminder_timetable_target.dart';

import 'reminder_fixtures.dart';

void main() {
  final payload = <String, Object>{
    'action': ReminderTimetableTarget.action,
    'reminder_account_key': reminderAccountKey('account'),
    'reminder_semester': 'term',
    'reminder_week': 1,
    'reminder_date': date.date,
    'reminder_course_ids': ['a'],
  };
  ReminderTimetableTarget parse([Map<String, Object> changes = const {}]) =>
      ReminderTimetableTarget.parse({...payload, ...changes})!;

  test('onlyCurrentAccountAndActualDatedCachedCourseCanBeFocused', () {
    final tables = [
      table([course()]),
    ];
    final target = parse();
    expect(target.matches('account', tables), isTrue);
    expect(target.matches('other', tables), isFalse);
    expect(target.matches('', tables), isFalse);
    for (final change in <Map<String, Object>>[
      {'reminder_semester': 'old'},
      {'reminder_week': 4},
      {'reminder_date': date.addDays(1).date},
      {
        'reminder_course_ids': ['removed'],
      },
    ]) {
      expect(parse(change).matches('account', tables), isFalse);
    }
  });

  test('conflictTargetRemainsUsableWhenOneMemberWasRemoved', () {
    final target = parse({
      'reminder_course_ids': ['a', 'removed'],
    });
    expect(
      target.matches('account', [
        table([course()]),
      ]),
      isTrue,
    );
    expect(
      target.matches('account', [
        table([course(weekday: 5)]),
      ]),
      isFalse,
    );
  });

  test('payload rejects invalid fields and bounds the source list', () {
    for (final change in <Map<String, Object>>[
      {'action': 'other'},
      {'reminder_account_key': reminderAccountKey('account').toUpperCase()},
      {'reminder_account_key': 'short'},
      {'reminder_week': 0},
      {'reminder_semester': ' '},
      {'reminder_date': '2026-02-30'},
      {
        'reminder_course_ids': ['', ' '],
      },
      {
        'reminder_course_ids': [0],
      },
    ]) {
      expect(ReminderTimetableTarget.parse({...payload, ...change}), isNull);
    }
    final target = parse({
      'reminder_course_ids': [
        '',
        'a',
        'a',
        ...List.generate(128, (i) => i.toString()),
      ],
    });
    expect(target.courseIds.length, 127);
    expect(target.courseIds, contains('a'));
    expect(parse().token, isNot(parse().token));
  });
}
