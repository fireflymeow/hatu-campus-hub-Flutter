import 'dart:async';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hatucampushub/data/core/school_cache_database.dart';
import 'package:hatucampushub/data/core/timetable_cache_codec.dart';
import 'package:hatucampushub/data/reminder/course_reminder_scheduler.dart';
import 'package:hatucampushub/data/reminder/reminder_identity.dart';
import 'package:hatucampushub/data/reminder/reminder_models.dart';
import 'package:hatucampushub/data/reminder/reminder_ports.dart';
import 'package:hatucampushub/data/reminder/reminder_store.dart';

import 'fake_reminder_platform.dart';
import 'reminder_fixtures.dart';

void main() {
  const account = 'account';
  final key = reminderAccountKey(account);
  late int now;
  late String active;
  late ReminderStore store;
  late FakeReminderPlatform platform;
  late CachedSchoolData mainCache;
  late CourseReminderScheduler scheduler;
  setUp(() {
    final db = SchoolCacheDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    now = at(7);
    active = account;
    store = ReminderStore(db);
    platform = FakeReminderPlatform();
    mainCache = CachedSchoolData(
      profile: null,
      semesterId: 'term',
      timetables: {
        1: table([course()]),
      },
    );
    scheduler = CourseReminderScheduler(
      store: store,
      platform: platform,
      activeAccount: () async => active,
      readTimetable: (_) async => mainCache,
      now: () => DateTime.fromMillisecondsSinceEpoch(now, isUtc: true),
    );
  });

  Future<void> fire(CourseAlarm alarm, {int delay = 0}) {
    now = alarm.atMillis + delay;
    return scheduler.onAlarm(alarm.accountKey, alarm.events);
  }

  test('只在成功同步后读主缓存，重排沿用上次成功副本', () async {
    await scheduler.reconcile();
    expect(platform.courseAlarms[CourseAlarmKind.chain], isNull);
    expect(await scheduler.permissionGuidePending(account), isFalse);
    expect(
      (await scheduler.diagnostics()).dataIssue,
      ReminderDataIssue.noSnapshot,
    );
    await scheduler.onSuccessfulSync('other');
    expect(await store.successfulSnapshot(account), isNull);
    await scheduler.onSuccessfulSync(account);
    expect(platform.chain.atMillis, at(9, 45));
    expect(
      platform.courseAlarms[CourseAlarmKind.day]?.atMillis,
      DateTime.utc(2026, 10, 15, 16).millisecondsSinceEpoch,
    );
    mainCache = CachedSchoolData(
      profile: null,
      semesterId: 'term',
      timetables: {},
    );
    await scheduler.onDay(key);
    expect(platform.chain.atMillis, at(9, 45));
  });

  test('权限拒绝或异常回滚节点，后续节点仍能送达', () async {
    await scheduler.updateSettings(ReminderSettings(nodesMinutes: [30, 15, 5]));
    await scheduler.onSuccessfulSync(account);
    final instance = platform.chain.events.single.instanceKey;
    platform.notificationsAllowed = false;
    await fire(platform.chain);
    expect((await store.ledger(key)).states, isEmpty);
    expect((await store.ledger(key)).posted, isEmpty);
    platform.notificationsAllowed = true;
    platform.beforeCoursePost = (_) async =>
        throw const ReminderPermissionDenied();
    await fire(platform.chain);
    expect((await store.ledger(key)).states, isEmpty);
    platform.beforeCoursePost = null;
    await fire(platform.chain);
    expect(platform.coursePosts.single.alert, isTrue);
    expect((await store.ledger(key)).states[instance]?.sentNodes, {5});
    expect(
      (await store.ledger(key)).states[instance]?.liveStartedAtMillis,
      at(9, 55),
    );
  });

  test('迟到节点过窗跳过，重排不会补发', () async {
    await scheduler.onSuccessfulSync(account);
    final first = platform.chain;
    await fire(first, delay: 60001);
    expect(platform.coursePosts, isEmpty);
    expect(platform.chain.events.single.type, ReminderEventType.start);
    await scheduler.reconcile();
    await scheduler.onAlarm(key, first.events);
    expect(platform.coursePosts, isEmpty);
  });

  test('换号与回调串行，清理后拒绝已排队旧回调', () async {
    await scheduler.onSuccessfulSync(account);
    final first = platform.chain;
    final started = Completer<void>();
    final unblock = Completer<bool>();
    platform.beforeCoursePost = (_) {
      started.complete();
      return unblock.future;
    };
    final firing = fire(first);
    await started.future;
    final clear = scheduler.clearAccount(account);
    final queued = scheduler.onAlarm(key, first.events);
    unblock.complete(true);
    await Future.wait([firing, clear, queued]);
    expect(platform.coursePosts, hasLength(1));
    expect(platform.courseNotices, isEmpty);
    expect(platform.courseAlarms, isEmpty);
    expect(await store.successfulSnapshot(account), isNull);
    expect(
      (await store.ledger(key))
          .states[first.events.single.instanceKey]
          ?.sentNodes,
      {15},
    );
    active = 'other';
    await scheduler.restoreAccount(active);
    await scheduler.onSuccessfulSync(active);
    await scheduler.onAlarm(key, first.events);
    expect(platform.coursePosts, hasLength(1));
  });

  test('总开关休眠到下一次节点实际投递', () async {
    final enabled = ReminderSettings(nodesMinutes: [30, 15]);
    await scheduler.updateSettings(enabled);
    await scheduler.onSuccessfulSync(account);
    final first = platform.chain;
    await fire(first);
    final instance = first.events.single.instanceKey;
    await scheduler.updateSettings(ReminderSettings(enabled: false));
    expect(platform.courseNotices, isEmpty);
    expect(platform.courseAlarms, isEmpty);
    expect((await store.ledger(key)).dormant, {instance});
    await scheduler.updateSettings(enabled);
    expect(platform.coursePosts, hasLength(1));
    expect(platform.courseAlarms[CourseAlarmKind.progress], isNull);
    await fire(platform.chain);
    expect(platform.coursePosts, hasLength(2));
    expect(platform.coursePosts.last.alert, isTrue);
    expect((await store.ledger(key)).dormant, isEmpty);
  });

  test('过期或改时的删除不写停止，当前已投递时刻可以停止', () async {
    await scheduler.onSuccessfulSync(account);
    await fire(platform.chain);
    final original = platform.coursePosts.single;
    mainCache = CachedSchoolData(
      profile: null,
      semesterId: 'term',
      timetables: {
        1: table([course(start: '10:10')]),
      },
    );
    await scheduler.onSuccessfulSync(account);
    await scheduler.dismiss(key, original.instanceKey, original.startMillis);
    expect(
      (await store.ledger(key)).states[original.instanceKey]?.stopped,
      isFalse,
    );
    await scheduler.dismiss(key, original.instanceKey, at(10, 10));
    expect(
      (await store.ledger(key)).states[original.instanceKey]?.stopped,
      isTrue,
    );
    expect(platform.courseNotices, isEmpty);
  });

  test('开课撤下与新节点同刻并只提醒一次', () async {
    mainCache = CachedSchoolData(
      profile: null,
      semesterId: 'term',
      timetables: {
        1: table([course(), course(id: 'b', start: '10:15', end: '11:00')]),
      },
    );
    await scheduler.onSuccessfulSync(account);
    await fire(platform.chain);
    final first = platform.coursePosts.single;
    expect(
      platform.chain.events.map((e) => e.type),
      unorderedEquals([ReminderEventType.start, ReminderEventType.node]),
    );
    await fire(platform.chain);
    await scheduler.dismiss(key, first.instanceKey, first.startMillis);
    expect(
      (await store.ledger(key)).states[first.instanceKey]?.stopped,
      isFalse,
    );
    expect(platform.coursePosts, hasLength(2));
    expect(platform.courseNotices, hasLength(1));
    expect(platform.courseNotices.containsKey(first.instanceKey), isFalse);
    expect(platform.coursePosts.last.promote, isTrue);
  });

  test('进度避开节点窗口，回调在窗口内只续排 423', () async {
    await scheduler.updateSettings(ReminderSettings(nodesMinutes: [15, 10, 5]));
    await scheduler.onSuccessfulSync(account);
    await fire(platform.chain);
    expect(
      platform.courseAlarms[CourseAlarmKind.progress]?.atMillis,
      at(9, 50) + 60001,
    );
    final node = platform.chain;
    now = at(9, 54);
    await scheduler.onProgress(key);
    expect(platform.coursePosts, hasLength(1));
    expect(platform.chain, same(node));
    expect(
      platform.courseAlarms[CourseAlarmKind.progress]?.atMillis,
      at(9, 55) + 60001,
    );
  });

  test('总开关关闭后进度回调兜底撤掉残留闹钟', () async {
    await scheduler.onSuccessfulSync(account);
    await fire(platform.chain);
    expect(platform.courseAlarms[CourseAlarmKind.progress], isNotNull);
    expect(platform.courseNotices, isNotEmpty);
    // 绕过 updateSettings 直接落盘关闭总开关，留下旧闹钟。
    await store.saveSettings(ReminderSettings(enabled: false));
    now = at(9, 50);
    await scheduler.onProgress(key);
    expect(platform.courseAlarms, isEmpty);
    expect(platform.courseNotices, isEmpty);
    expect(await store.courseOwner(), isNull);
  });

  test('权限引导每账号消费一次，已允许与暂不授权都消费', () async {
    platform.notificationsAllowed = false;
    await scheduler.onSuccessfulSync(account);
    expect(await scheduler.permissionGuidePending(account), isTrue);
    await scheduler.finishPermissionGuide(account, request: false);
    await scheduler.onSuccessfulSync(account);
    expect(await scheduler.permissionGuidePending(account), isFalse);
    expect(platform.requests, 0);
    active = 'other';
    await scheduler.restoreAccount(active);
    await scheduler.onSuccessfulSync(active);
    platform.notificationsAllowed = true;
    expect(await scheduler.permissionGuidePending(active), isFalse);
    expect(
      await store.permissionGuide(reminderAccountKey(active)),
      ReminderPermissionGuide.consumed,
    );
  });

  test('diagnostics 透传 scheduleChannelEnabled', () async {
    platform.scheduleChannelEnabled = false;
    expect((await scheduler.diagnostics()).scheduleChannelEnabled, isFalse);
    platform.scheduleChannelEnabled = true;
    expect((await scheduler.diagnostics()).scheduleChannelEnabled, isTrue);
  });
}
