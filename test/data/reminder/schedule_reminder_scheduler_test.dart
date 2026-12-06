import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hatucampushub/data/app/app_store.dart';
import 'package:hatucampushub/data/core/school_cache_database.dart';
import 'package:hatucampushub/data/core/school_clock.dart';
import 'package:hatucampushub/data/reminder/reminder_identity.dart';
import 'package:hatucampushub/data/reminder/reminder_models.dart';
import 'package:hatucampushub/data/reminder/schedule_reminder_scheduler.dart';
import 'package:hatucampushub/data/schedule/schedule_controller.dart';
import 'package:hatucampushub/data/schedule/schedule_models.dart';

import 'fake_reminder_platform.dart';
import 'reminder_fixtures.dart';

void main() {
  const account = 'account';
  final owner = AccountScheduleOwner(account);
  final key = scheduleReminderOwnerKey(owner);
  const guestOwner = GuestScheduleOwner();
  final guestKey = scheduleReminderOwnerKey(guestOwner);
  final day = DateTime.utc(2026, 10, 15);
  late int now;
  late AppStore store;
  late FakeReminderPlatform platform;
  late ScheduleReminderScheduler scheduler;
  late ScheduleController controller;

  ScheduleTask task(
    String id, {
    bool repeating = false,
    String time = '10:00',
    String courseName = '',
    String note = '',
  }) => ScheduleTask(
    id: id,
    title: id,
    when: ScheduleOnDay(day, time: time),
    courseName: courseName,
    note: note,
    reminderMinutes: 15,
    repeat: repeating ? RepeatRule(RepeatKind.daily) : null,
  );

  setUp(() async {
    final database = SchoolCacheDatabase(NativeDatabase.memory());
    addTearDown(database.close);
    store = AppStore(database);
    await store.setActiveAccount(account);
    platform = FakeReminderPlatform();
    now = at(7);
    scheduler = ScheduleReminderScheduler(
      store: store.reminders,
      schedules: store.schedules,
      platform: platform,
      activeAccount: store.activeAccount,
      now: () => DateTime.fromMillisecondsSinceEpoch(now, isUtc: true),
    );
    controller = ScheduleController(
      owner,
      store.schedules,
      (_, _) async => throw StateError('unexpected import'),
      current: () => true,
      onSaved: (acc) => scheduler.reconcile(expectedAccount: acc),
    );
    addTearDown(controller.dispose);
    await controller.load();
  });

  test('任务提交、完成和删除重排 431，已完成任务不投递且撤下通知', () async {
    await controller.saveTask(task('single'));
    expect(platform.scheduleAlarms['single']?.atMillis, at(9, 45));
    now = at(9, 45);
    await controller.toggle('single', day);
    expect(platform.scheduleAlarms, isEmpty);
    expect(platform.cancelledScheduleNotices, contains('single'));
    await scheduler.onAlarm(key, 'single', now);
    expect(platform.scheduleNotices, isEmpty);
    await controller.saveTask(task('late', time: '11:00'));
    expect(platform.scheduleAlarms['late']?.atMillis, at(10, 45));
    await controller.delete('late');
    expect(platform.scheduleAlarms, isEmpty);
    expect(platform.cancelledScheduleNotices, contains('late'));
  });

  test('重复任务到点后安排下一次，同刻其他任务仍可投递且不会重复', () async {
    await controller.saveTask(task('daily', repeating: true));
    await controller.saveTask(task('single'));
    now = at(9, 45);
    await scheduler.onAlarm(key, 'daily', now);
    expect(platform.scheduleNotices, [(key, 'daily', 'daily')]);
    expect(
      platform.scheduleAlarms['daily']?.atMillis,
      now + Duration.millisecondsPerDay,
    );
    expect(platform.scheduleAlarms['single']?.atMillis, now);
    await scheduler.onAlarm(key, 'single', now);
    await scheduler.onAlarm(key, 'single', now);
    await scheduler.onAlarm(key, 'daily', now);
    expect(platform.scheduleNotices, [
      (key, 'daily', 'daily'),
      (key, 'single', 'single'),
    ]);
    expect(platform.scheduleAlarms.keys, ['daily']);
  });

  test('漏触发的过期闹钟在下一次回调时续排下一个周期', () async {
    await controller.saveTask(task('missed', repeating: true));
    await controller.saveTask(task('other', time: '11:00'));
    expect(platform.scheduleAlarms['missed']?.atMillis, at(9, 45));
    expect(platform.scheduleAlarms['other']?.atMillis, at(10, 45));
    // missed 的 431 丢失（关机），other 到点触发。
    now = at(10, 45);
    await scheduler.onAlarm(key, 'other', now);
    expect(platform.scheduleNotices, [(key, 'other', 'other')]);
    expect(
      platform.scheduleAlarms['missed']?.atMillis,
      at(9, 45) + Duration.millisecondsPerDay,
    );
  });

  test('跨午夜迟到的闹钟按原触发日判断完成态', () async {
    final alarmAt = at(23, 35);
    await controller.saveTask(task('night', repeating: true, time: '23:50'));
    expect(platform.scheduleAlarms['night']?.atMillis, alarmAt);
    // 次日那次已提前勾选，当天这次仍未完成；431 被 Doze 拖到次日 00:05。
    await store.schedules.save(
      owner,
      1,
      ScheduleData([
        ScheduleTask(
          id: 'night',
          title: 'night',
          when: ScheduleOnDay(day, time: '23:50'),
          reminderMinutes: 15,
          repeat: RepeatRule(RepeatKind.daily),
          doneDates: {day.add(const Duration(days: 1))},
        ),
      ]),
      () => true,
    );
    now = alarmAt + 30 * Duration.millisecondsPerMinute;
    await scheduler.onAlarm(key, 'night', alarmAt);
    expect(platform.scheduleNotices, [(key, 'night', 'night')]);
  });

  test('任务刚改期但尚未重排时拦下旧闹钟', () async {
    await controller.saveTask(task('edit'));
    await store.schedules.save(
      owner,
      1,
      ScheduleData([task('edit', time: '11:00')]),
      () => true,
    );
    now = at(9, 45);
    await scheduler.onAlarm(key, 'edit', now);
    expect(platform.scheduleNotices, isEmpty);
    expect(platform.scheduleAlarms['edit']?.atMillis, at(10, 45));
  });

  test('恢复从已落盘任务重排，换号取消旧任务并拒绝旧回调', () async {
    await store.schedules.save(
      owner,
      0,
      ScheduleData([task('same')]),
      () => true,
    );
    await scheduler.reconcile();
    expect(platform.scheduleAlarms['same']?.atMillis, at(9, 45));
    await store.setActiveAccount('other');
    await store.schedules.save(
      AccountScheduleOwner('other'),
      0,
      ScheduleData([task('same', time: '11:00')]),
      () => true,
    );
    await scheduler.reconcile();
    now = at(9, 45);
    await scheduler.onAlarm(key, 'same', now);
    expect(platform.scheduleNotices, isEmpty);
    expect(platform.scheduleAlarms['same']?.atMillis, at(10, 45));
    await scheduler.clearAccount('other');
    expect(platform.scheduleAlarms, isEmpty);
  });

  test('访客模式排程、触发与切换账号和登出恢复互不误清', () async {
    await store.setActiveAccount('');
    final guestController = ScheduleController(
      guestOwner,
      store.schedules,
      (_, _) async => throw StateError('unexpected import'),
      current: () => true,
      onSaved: (acc) => scheduler.reconcile(expectedAccount: acc),
    );
    addTearDown(guestController.dispose);
    await guestController.load();

    await guestController.saveTask(
      task('guest-task', courseName: '高数', note: '带作业'),
    );
    expect(platform.scheduleAlarms['guest-task']?.atMillis, at(9, 45));
    expect((await store.reminders.scheduleAlarms()).accountKey, guestKey);

    // 非匹配账号的重排或清理不得影响访客闹钟。
    await scheduler.reconcile(expectedAccount: account);
    await scheduler.clearAccount(account);
    expect(platform.scheduleAlarms['guest-task']?.atMillis, at(9, 45));

    now = at(9, 45);
    await scheduler.onAlarm(guestKey, 'guest-task', now);
    expect(platform.scheduleNoticePayloads, hasLength(1));
    final notice = platform.scheduleNoticePayloads.single;
    expect(notice.accountKey, guestKey);
    expect(notice.taskId, 'guest-task');
    expect(notice.title, 'guest-task');
    expect(notice.subtitle, '高数 · 10:00 · 带作业');
    expect(notice.dateText, '2026-10-15');
    expect(notice.dueMillis, at(10, 0));
    expect(notice.hideLockScreenDetails, isFalse);

    // 重新保存一个未来访客任务，切账号后清空访客闹钟，再退出回访客自动重调恢复。
    await guestController.saveTask(task('guest-future', time: '12:00'));
    expect(platform.scheduleAlarms['guest-future']?.atMillis, at(11, 45));

    await store.setActiveAccount(account);
    await store.schedules.save(
      owner,
      0,
      ScheduleData([task('acc-task', time: '14:00')]),
      () => true,
    );
    await scheduler.reconcile(expectedAccount: account);
    expect(platform.scheduleAlarms.keys, ['acc-task']);
    expect(platform.scheduleAlarms['acc-task']?.atMillis, at(13, 45));

    await scheduler.clearAccount(account);
    expect(platform.scheduleAlarms, isEmpty);
    await store.setActiveAccount('');
    await scheduler.reconcile(expectedAccount: '');
    expect(platform.scheduleAlarms.keys, ['guest-future']);
    expect(platform.scheduleAlarms['guest-future']?.atMillis, at(11, 45));
  });

  test('作业覆盖层排程、触发、隐私模式及完成删除撤回通知', () async {
    await store.reminders.saveSettings(
      ReminderSettings(hideLockScreenDetails: true),
    );
    const rawHwId = 'work::https://mooc1.chaoxing.com/work?id=99';
    final plannedOverlay = HomeworkScheduleOverlay(
      pluginId: 'chaoxing',
      taskId: rawHwId,
      plannedDate: day,
      plannedTime: '15:00',
      reminderMinutes: 30,
      titleSnapshot: '第三章习题',
      courseSnapshot: '高等数学',
    );
    final plannedAlarmId = homeworkReminderTaskId('chaoxing', rawHwId);
    expect(plannedAlarmId.contains('\u0000'), isFalse);

    final deadlineDue = shanghaiWallTime(day, 23, 59).millisecondsSinceEpoch;
    final deadlineOverlay = HomeworkScheduleOverlay(
      pluginId: 'ityxb',
      taskId: 'hw-2',
      deadlineMillis: deadlineDue,
      reminderMinutes: 60,
      titleSnapshot: '实验报告',
      courseSnapshot: '大学物理',
    );
    final deadlineAlarmId = homeworkReminderTaskId('ityxb', 'hw-2');

    await controller.upsertHomeworkOverlay(plannedOverlay);
    await controller.upsertHomeworkOverlay(deadlineOverlay);

    expect(platform.scheduleAlarms[plannedAlarmId]?.atMillis, at(14, 30));
    expect(platform.scheduleAlarms[deadlineAlarmId]?.atMillis, at(22, 59));

    now = at(14, 30);
    await scheduler.onAlarm(key, plannedAlarmId, now);
    expect(platform.scheduleNoticePayloads, hasLength(1));
    final notice = platform.scheduleNoticePayloads.single;
    expect(notice.accountKey, key);
    expect(notice.taskId, plannedAlarmId);
    expect(notice.title, '第三章习题');
    expect(notice.subtitle, '高等数学 · 15:00');
    expect(notice.dateText, '2026-10-15');
    expect(notice.dueMillis, at(15, 0));
    expect(notice.hideLockScreenDetails, isTrue);

    // 触发后若用户把该作业标为手动完成，应立即撤掉已投递通知。
    await controller.upsertHomeworkOverlay(
      plannedOverlay.copyWith(
        disposition: HomeworkOverlayDisposition.manuallyDone,
        doneDate: day,
      ),
    );
    expect(platform.cancelledScheduleNotices, contains(plannedAlarmId));
    expect(platform.activeScheduleNotices.containsKey(plannedAlarmId), isFalse);

    // 未触发的截止提醒在取消提醒分钟数或删除覆盖层时撤下闹钟与通知。
    await controller.upsertHomeworkOverlay(
      deadlineOverlay.copyWith(clearReminderMinutes: true),
    );
    expect(platform.scheduleAlarms.containsKey(deadlineAlarmId), isFalse);
    expect(platform.cancelledScheduleNotices, contains(deadlineAlarmId));
  });

  test('个人日程触发后完成当次或删除任务时调用 cancelScheduleNotice', () async {
    await controller.saveTask(task('rep', repeating: true));
    now = at(9, 45);
    await scheduler.onAlarm(key, 'rep', now);
    expect(platform.activeScheduleNotices.containsKey('rep'), isTrue);

    await controller.toggle('rep', day);
    expect(platform.cancelledScheduleNotices, contains('rep'));
    expect(platform.activeScheduleNotices.containsKey('rep'), isFalse);
    // 下一天重复闹钟仍然保留。
    expect(
      platform.scheduleAlarms['rep']?.atMillis,
      at(9, 45) + Duration.millisecondsPerDay,
    );
  });
}
