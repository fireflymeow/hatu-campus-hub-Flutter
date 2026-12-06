import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hatucampushub/data/app/app_store.dart';
import 'package:hatucampushub/data/core/school_cache_database.dart';
import 'package:hatucampushub/data/core/timetable_cache_codec.dart';
import 'package:hatucampushub/data/reminder/course_reminder_scheduler.dart';
import 'package:hatucampushub/data/reminder/reminder_controller.dart';
import 'package:hatucampushub/data/reminder/reminder_identity.dart';
import 'package:hatucampushub/data/reminder/schedule_reminder_scheduler.dart';
import 'package:hatucampushub/data/schedule/schedule_models.dart';

import 'fake_reminder_platform.dart';
import 'reminder_fixtures.dart';

void main() {
  late String activeAccount;
  late AppStore store;
  late FakeReminderPlatform platform;
  late ReminderController controller;

  setUp(() {
    final db = SchoolCacheDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    activeAccount = '';
    store = AppStore(db);
    platform = FakeReminderPlatform();
    final now = at(7);
    DateTime clock() => DateTime.fromMillisecondsSinceEpoch(now, isUtc: true);
    final courses = CourseReminderScheduler(
      store: store.reminders,
      platform: platform,
      activeAccount: () async => activeAccount,
      readTimetable: (_) async => CachedSchoolData(
        profile: null,
        semesterId: 'term',
        timetables: {
          1: table([course()]),
        },
      ),
      now: clock,
    );
    final schedules = ScheduleReminderScheduler(
      store: store.reminders,
      schedules: store.schedules,
      platform: platform,
      activeAccount: () async => activeAccount,
      now: clock,
    );
    controller = ReminderController(courses, schedules);
    addTearDown(controller.dispose);
  });

  test('restoreAccount(\'\') 清空课程闹钟但保留并重调访客日程闹钟', () async {
    await store.schedules.save(
      const GuestScheduleOwner(),
      0,
      ScheduleData([
        ScheduleTask(
          id: 'guest-1',
          title: '访客提醒',
          when: ScheduleOnDay(DateTime.utc(2026, 10, 15), time: '10:00'),
          reminderMinutes: 15,
        ),
      ]),
      () => true,
    );

    activeAccount = '2025001';
    await controller.restoreAccount('2025001');
    await controller.onSuccessfulSync('2025001');
    expect(platform.courseAlarms, isNotEmpty);

    await store.schedules.save(
      AccountScheduleOwner('2025001'),
      0,
      ScheduleData([
        ScheduleTask(
          id: 'user-1',
          title: '账号提醒',
          when: ScheduleOnDay(DateTime.utc(2026, 10, 15), time: '11:00'),
          reminderMinutes: 15,
        ),
      ]),
      () => true,
    );
    await controller.scheduleChanged('2025001');
    expect(platform.scheduleAlarms.keys, ['user-1']);

    await controller.clearAccount('2025001');
    activeAccount = '';
    await controller.restoreAccount('');

    expect(platform.courseAlarms, isEmpty);
    expect(await store.reminders.courseOwner(), isNull);
    expect(platform.scheduleAlarms.keys, ['guest-1']);
    expect(platform.scheduleAlarms['guest-1']?.atMillis, at(9, 45));
    expect(
      (await store.reminders.scheduleAlarms()).accountKey,
      scheduleReminderOwnerKey(const GuestScheduleOwner()),
    );
  });

  test(
    'clearAccount 不误清访客或其他账号闹钟，scheduleChanged 校验 expectedAccount',
    () async {
      await store.schedules.save(
        const GuestScheduleOwner(),
        0,
        ScheduleData([
          ScheduleTask(
            id: 'guest-keep',
            title: '访客保留',
            when: ScheduleOnDay(DateTime.utc(2026, 10, 15), time: '10:00'),
            reminderMinutes: 15,
          ),
        ]),
        () => true,
      );
      await controller.restoreAccount('');
      expect(platform.scheduleAlarms.keys, ['guest-keep']);

      await controller.clearAccount('');
      await controller.clearAccount('other');
      expect(platform.scheduleAlarms.keys, ['guest-keep']);

      await controller.scheduleChanged('other');
      expect(platform.scheduleAlarms.keys, ['guest-keep']);
    },
  );
}
