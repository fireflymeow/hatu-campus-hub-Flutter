import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hatucampushub/data/app/app_store.dart';
import 'package:hatucampushub/data/core/school_cache_database.dart';
import 'package:hatucampushub/data/core/school_clock.dart';
import 'package:hatucampushub/data/reminder/course_reminder_scheduler.dart';
import 'package:hatucampushub/data/reminder/reminder_controller.dart';
import 'package:hatucampushub/data/reminder/reminder_identity.dart';
import 'package:hatucampushub/data/reminder/reminder_models.dart';
import 'package:hatucampushub/data/reminder/reminder_ports.dart';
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

  ScheduleReminderScheduler newScheduler() => ScheduleReminderScheduler(
    store: store.reminders,
    schedules: store.schedules,
    platform: platform,
    activeAccount: store.activeAccount,
    now: () => DateTime.fromMillisecondsSinceEpoch(now, isUtc: true),
  );

  setUp(() async {
    final database = SchoolCacheDatabase(NativeDatabase.memory());
    addTearDown(database.close);
    store = AppStore(database);
    await store.setActiveAccount(account);
    platform = FakeReminderPlatform();
    now = at(7);
    scheduler = newScheduler();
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

  test('续排失败仍投递当前提醒，后续对账恢复闹钟且不重复投递', () async {
    await controller.saveTask(task('daily', repeating: true));
    now = at(9, 45);
    platform.beforeScheduleAlarms = () => throw StateError('register failed');

    await expectLater(scheduler.onAlarm(key, 'daily', now), throwsStateError);
    expect(platform.scheduleNotices, [(key, 'daily', 'daily')]);
    final notices = await store.reminders.scheduleNotices();
    expect(notices.pending, isEmpty);
    expect(notices.posted, {'daily': now});

    platform.beforeScheduleAlarms = null;
    await scheduler.reconcile();
    expect(platform.scheduleNotices, hasLength(1));
    expect(
      platform.scheduleAlarms['daily']?.atMillis,
      now + Duration.millisecondsPerDay,
    );
  });

  test('切换账号时系统撤销闹钟失败仍会移除旧账号通知', () async {
    await controller.saveTask(task('daily', repeating: true));
    now = at(9, 45);
    await scheduler.onAlarm(key, 'daily', now);
    expect(platform.activeScheduleNotices, contains('daily'));

    await store.setActiveAccount('other');
    platform.beforeScheduleAlarms = () => throw StateError('cancel failed');
    await expectLater(scheduler.reconcile(), throwsStateError);
    expect(platform.activeScheduleNotices, isEmpty);
    expect((await store.reminders.scheduleNotices()).accountKey, isNull);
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

  test('前台对账保留尚未到达的闹钟，原回调投递一次且重复任务照常续排', () async {
    await controller.saveTask(task('single'));
    await controller.saveTask(task('daily', repeating: true));
    final alarmAt = at(9, 45);
    now = at(9, 50);

    await scheduler.reconcile();
    expect(platform.scheduleNotices, isEmpty);
    expect((await store.reminders.scheduleAlarms()).times, {
      'single': alarmAt,
      'daily': alarmAt,
    });
    expect(platform.scheduleAlarms['single']?.atMillis, alarmAt);
    expect(platform.scheduleAlarms['daily']?.atMillis, alarmAt);

    await scheduler.onAlarm(key, 'single', alarmAt);
    await scheduler.onAlarm(key, 'daily', alarmAt);
    await scheduler.onAlarm(key, 'single', alarmAt);
    await scheduler.onAlarm(key, 'daily', alarmAt);
    expect(platform.scheduleNotices, [
      (key, 'single', 'single'),
      (key, 'daily', 'daily'),
    ]);
    expect(platform.scheduleAlarms['single'], isNull);
    expect(
      platform.scheduleAlarms['daily']?.atMillis,
      alarmAt + Duration.millisecondsPerDay,
    );
  });

  test('系统恢复时不等待已经丢失的过期闹钟，下一次重复仍会注册', () async {
    await controller.saveTask(task('single'));
    await controller.saveTask(task('daily', repeating: true));
    platform.scheduleAlarms.clear();
    now = at(9, 50);

    await scheduler.reconcile(preserveDueAlarms: false);
    expect(platform.scheduleNotices, isEmpty);
    expect((await store.reminders.scheduleAlarms()).times, {
      'daily': at(9, 45) + Duration.millisecondsPerDay,
    });
    expect(
      platform.scheduleAlarms['daily']?.atMillis,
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
      courseId: 'c1',
      taskId: rawHwId,
      plannedDate: day,
      plannedTime: '15:00',
      reminderMinutes: 30,
      titleSnapshot: '第三章习题',
      courseSnapshot: '高等数学',
    );
    final plannedAlarmId = plannedOverlay.key;
    expect(plannedAlarmId.contains('\u0000'), isFalse);

    final deadlineDue = shanghaiWallTime(day, 23, 59).millisecondsSinceEpoch;
    final deadlineOverlay = HomeworkScheduleOverlay(
      pluginId: 'ityxb',
      courseId: 'c1',
      taskId: 'hw-2',
      deadlineMillis: deadlineDue,
      reminderMinutes: 60,
      titleSnapshot: '实验报告',
      courseSnapshot: '大学物理',
    );
    final deadlineAlarmId = deadlineOverlay.key;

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

  test('无后续闹钟时，新调度器仍可在完成单次任务后撤回已投递通知', () async {
    await controller.saveTask(task('single'));
    now = at(9, 45);
    await scheduler.onAlarm(key, 'single', now);
    expect(platform.scheduleAlarms, isEmpty);
    expect(platform.activeScheduleNotices, contains('single'));

    scheduler = newScheduler();
    await scheduler.reconcile();
    expect(platform.activeScheduleNotices, contains('single'));
    await controller.toggle('single', day);

    expect(platform.activeScheduleNotices, isEmpty);
    expect((await store.reminders.scheduleNotices()).posted, isEmpty);
  });

  test('无后续闹钟时，新调度器退出账号也能撤回已投递通知', () async {
    await controller.saveTask(task('single'));
    now = at(9, 45);
    await scheduler.onAlarm(key, 'single', now);
    expect(platform.scheduleAlarms, isEmpty);
    expect(platform.activeScheduleNotices, contains('single'));

    await newScheduler().clearAccount(account);

    expect(platform.activeScheduleNotices, isEmpty);
    expect((await store.reminders.scheduleNotices()).posted, isEmpty);
  });

  test('开启锁屏隐私立即隐藏已投递日程详情，保留原通知和下一次提醒', () async {
    await controller.saveTask(task('daily', repeating: true));
    now = at(9, 45);
    await scheduler.onAlarm(key, 'daily', now);
    final notice = platform.activeScheduleNotices['daily']!;
    final nextAlarm = platform.scheduleAlarms['daily']?.atMillis;
    expect(notice.hideLockScreenDetails, isFalse);

    final reminders = ReminderController(
      CourseReminderScheduler(
        store: store.reminders,
        platform: platform,
        activeAccount: store.activeAccount,
        readTimetable: store.timetable.load,
      ),
      scheduler,
    );
    addTearDown(reminders.dispose);
    await reminders.updateSettings(
      ReminderSettings(hideLockScreenDetails: true),
    );

    expect(platform.activeScheduleNotices.keys, ['daily']);
    expect(
      platform.activeScheduleNotices['daily']?.hideLockScreenDetails,
      isTrue,
    );
    expect(platform.scheduleNoticePayloads, [notice]);
    expect(platform.scheduleAlarms['daily']?.atMillis, nextAlarm);
    expect((await store.reminders.scheduleNotices()).posted, {'daily': now});
  });

  test('重启重投已持久化的提醒，沿用通知 ID 和最新锁屏隐私，忽略重复闹钟', () async {
    await controller.saveTask(task('single'));
    now = at(9, 45);
    platform.beforeSchedulePost = (payload) async {
      // 模拟 Android 已投递，但进程尚未标记成功。
      platform.activeScheduleNotices[payload.taskId] = payload;
      throw StateError('post interrupted');
    };
    await expectLater(scheduler.onAlarm(key, 'single', now), throwsStateError);
    final interrupted = await store.reminders.scheduleNotices();
    expect(interrupted.pending, {'single': now});
    expect(interrupted.posted, isEmpty);
    expect(
      platform.activeScheduleNotices['single']?.hideLockScreenDetails,
      isFalse,
    );

    await store.reminders.saveSettings(
      ReminderSettings(hideLockScreenDetails: true),
    );
    platform.beforeSchedulePost = null;
    scheduler = newScheduler();
    await scheduler.onAlarm(key, 'single', now);
    expect(platform.scheduleNoticePayloads, isEmpty);
    await scheduler.reconcile();
    expect(platform.activeScheduleNotices.keys, ['single']);
    expect(
      platform.activeScheduleNotices['single']?.hideLockScreenDetails,
      isTrue,
    );
    final recovered = await store.reminders.scheduleNotices();
    expect(recovered.pending, isEmpty);
    expect(recovered.posted, {'single': now});

    await scheduler.reconcile();
    await scheduler.onAlarm(key, 'single', now);
    expect(platform.scheduleNoticePayloads, hasLength(1));
  });

  test('恢复前任务已删除，撤回同 ID 可能已投递的通知', () async {
    await controller.saveTask(task('single'));
    now = at(9, 45);
    platform.beforeSchedulePost = (payload) async {
      platform.activeScheduleNotices[payload.taskId] = payload;
      throw StateError('post interrupted');
    };
    await expectLater(scheduler.onAlarm(key, 'single', now), throwsStateError);
    scheduler = newScheduler();
    await controller.delete('single');

    expect(platform.activeScheduleNotices, isEmpty);
    expect((await store.reminders.scheduleNotices()).pending, isEmpty);
    expect(platform.scheduleNoticePayloads, isEmpty);
  });

  test('恢复前已切换账号，不投递旧账号的待投递通知', () async {
    await controller.saveTask(task('single'));
    now = at(9, 45);
    platform.beforeSchedulePost = (_) async =>
        throw StateError('post interrupted');
    await expectLater(scheduler.onAlarm(key, 'single', now), throwsStateError);
    await store.setActiveAccount('other');
    platform.beforeSchedulePost = null;
    await newScheduler().reconcile();

    expect((await store.reminders.scheduleNotices()).pending, isEmpty);
    expect(platform.scheduleNoticePayloads, isEmpty);
  });

  test('通知权限拒绝时放弃当次待投递，重复任务照常续排', () async {
    await controller.saveTask(task('daily', repeating: true));
    now = at(9, 45);
    platform.beforeSchedulePost = (_) async =>
        throw const ReminderPermissionDenied();
    await scheduler.onAlarm(key, 'daily', now);
    final notices = await store.reminders.scheduleNotices();
    expect(notices.posted, isEmpty);
    expect(notices.pending, isEmpty);
    expect(
      platform.scheduleAlarms['daily']?.atMillis,
      now + Duration.millisecondsPerDay,
    );

    platform.beforeSchedulePost = null;
    await newScheduler().reconcile();
    expect(platform.scheduleNoticePayloads, isEmpty);
  });
}
