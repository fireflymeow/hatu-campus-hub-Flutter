import 'package:flutter_test/flutter_test.dart';
import 'package:hatucampushub/data/core/school_clock.dart';
import 'package:hatucampushub/data/reminder/schedule_reminder_planner.dart';
import 'package:hatucampushub/data/schedule/schedule_models.dart';

final _monday = DateTime.utc(2026, 10, 26);
DateTime _day(int offset) => _monday.add(Duration(days: offset));
int _at(int offset, int hour, [int minute = 0]) =>
    shanghaiWallTime(_day(offset), hour, minute).millisecondsSinceEpoch;
ScheduleTask _task({
  int offset = 0,
  String? time = '14:00',
  bool unscheduled = false,
  int? lead = 15,
  RepeatRule? repeat,
  bool done = false,
}) => ScheduleTask(
  id: 't',
  title: 't',
  when: unscheduled
      ? const ScheduleUnscheduled()
      : ScheduleOnDay(_day(offset), time: time),
  reminderMinutes: lead,
  repeat: repeat,
  done: done,
);

void main() {
  final now = _at(0, 10);
  test('singleTaskFiresFifteenMinutesBefore', () {
    expect(nextScheduleReminderAt(_task(), now), _at(0, 13, 45));
  });
  test('singleTaskWithoutLeadTimeFiresOnTheClock', () {
    expect(nextScheduleReminderAt(_task(lead: 0), now), _at(0, 14));
  });
  test('singleTaskStillAheadLaterToday', () {
    expect(nextScheduleReminderAt(_task(), _at(0, 8)), _at(0, 13, 45));
    expect(nextScheduleReminderAt(_task(), _at(0, 13, 50)), _at(0, 13, 45));
  });
  test('singleTaskAlreadyPastReturnsNull', () {
    expect(nextScheduleReminderAt(_task(), _at(0, 20)), isNull);
    expect(nextScheduleReminderAt(_task(offset: -1), now), isNull);
  });
  test('dailyRepeatSkipsToTomorrow', () {
    expect(
      nextScheduleReminderAt(
        _task(repeat: RepeatRule(RepeatKind.daily)),
        _at(0, 20),
      ),
      _at(1, 13, 45),
    );
  });
  test('weeklyRepeatPicksNextListedWeekday', () {
    final task = _task(repeat: RepeatRule(RepeatKind.weekly, {1, 3, 5}));
    expect(nextScheduleReminderAt(task, _at(0, 20)), _at(2, 13, 45));
    expect(nextScheduleReminderAt(task, _at(4, 20)), _at(7, 13, 45));
  });
  test('allDayTaskUsesNineOClock', () {
    expect(
      nextScheduleReminderAt(_task(time: null, lead: 0), _at(0, 6)),
      _at(0, 9),
    );
    expect(nextScheduleReminderAt(_task(time: null), _at(0, 6)), _at(0, 8, 45));
  });
  test('missingReminderOrDoneTaskReturnsNull', () {
    expect(nextScheduleReminderAt(_task(lead: null), now), isNull);
    expect(nextScheduleReminderAt(_task(done: true), now), isNull);
  });
  test('repeatStartingLaterDoesNotFireEarly', () {
    expect(
      nextScheduleReminderAt(
        _task(offset: 10, repeat: RepeatRule(RepeatKind.daily)),
        now,
      ),
      _at(10, 13, 45),
    );
  });
  test('doneOccurrenceOfRepeatingTaskSkipsOnlyThatDay', () {
    final daily = _task(repeat: RepeatRule(RepeatKind.daily))
        .toggle(_monday, now);
    expect(nextScheduleReminderAt(daily, now), _at(1, 13, 45));
  });
  test('alarmForCompletedOccurrenceIsNotPosted', () {
    final daily = _task(repeat: RepeatRule(RepeatKind.daily));
    final firing = _at(0, 13, 45);
    expect(scheduleReminderStillPending(daily, firing), isTrue);
    expect(
      scheduleReminderStillPending(daily.toggle(_monday, now), firing),
      isFalse,
    );
    expect(
      scheduleReminderStillPending(daily.toggle(_day(-1), now), firing),
      isTrue,
    );
  });

  test('unscheduledTaskAndExpiredRepeatUntilReturnNull', () {
    final unscheduled = _task(unscheduled: true, lead: null);
    expect(nextScheduleReminderAt(unscheduled, now), isNull);
    expect(scheduleReminderStillPending(unscheduled, now), isFalse);

    final untilDay = _day(2);
    final limited = _task(
      repeat: RepeatRule(RepeatKind.daily, const {}, untilDay),
    );
    expect(nextScheduleReminderAt(limited, _at(2, 10)), _at(2, 13, 45));
    expect(nextScheduleReminderAt(limited, _at(2, 13, 45)), isNull);
    expect(nextScheduleReminderAt(limited, _at(3, 8)), isNull);
    expect(scheduleReminderStillPending(limited, _at(2, 13, 45)), isTrue);
    expect(scheduleReminderStillPending(limited, _at(3, 13, 45)), isFalse);
  });

  test('homeworkOverlayReminderPlansFromPlannedOrRealUtcDeadline', () {
    final planned = HomeworkScheduleOverlay(
      pluginId: 'chaoxing',
      courseId: 'c1',
      taskId: 'hw1',
      plannedDate: _day(1),
      plannedTime: '20:00',
      reminderMinutes: 30,
      deadlineMillis: _at(5, 23, 59),
    );
    expect(homeworkOverlayDueMillis(planned), _at(1, 20));
    expect(nextHomeworkOverlayReminderAt(planned, now), _at(1, 19, 30));
    expect(nextHomeworkOverlayReminderAt(planned, _at(1, 19, 30)), isNull);
    expect(nextHomeworkOverlayReminderAt(planned, _at(1, 19, 45)), isNull);

    final allDayPlanned = HomeworkScheduleOverlay(
      pluginId: 'chaoxing',
      courseId: 'c1',
      taskId: 'hw-allday',
      plannedDate: _day(1),
      reminderMinutes: 15,
    );
    expect(homeworkOverlayDueMillis(allDayPlanned), _at(1, 9));
    expect(nextHomeworkOverlayReminderAt(allDayPlanned, now), _at(1, 8, 45));

    // deadlineMillis 与 nowMillis 同为真实 UTC epoch 毫秒：上海 23:59 对应 UTC 15:59。
    final shanghai2359 = shanghaiWallTime(
      _day(1),
      23,
      59,
    ).millisecondsSinceEpoch;
    final byDeadline = HomeworkScheduleOverlay(
      pluginId: 'ityxb',
      courseId: 'c1',
      taskId: 'hw2',
      deadlineMillis: shanghai2359,
      reminderMinutes: 60,
    );
    expect(homeworkOverlayDueMillis(byDeadline), shanghai2359);
    expect(
      nextHomeworkOverlayReminderAt(byDeadline, _at(1, 22, 0)),
      _at(1, 22, 59),
    );
    expect(nextHomeworkOverlayReminderAt(byDeadline, _at(1, 22, 59)), isNull);

    expect(
      nextHomeworkOverlayReminderAt(
        planned.copyWith(disposition: HomeworkOverlayDisposition.manuallyDone),
        now,
      ),
      isNull,
    );
    expect(
      nextHomeworkOverlayReminderAt(
        planned.copyWith(disposition: HomeworkOverlayDisposition.ignored),
        now,
      ),
      isNull,
    );
    expect(
      nextHomeworkOverlayReminderAt(
        planned.copyWith(clearReminderMinutes: true),
        now,
      ),
      isNull,
    );
  });
}
