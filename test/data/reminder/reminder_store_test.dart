import 'dart:async';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hatucampushub/data/core/school_cache_database.dart';
import 'package:hatucampushub/data/core/student_profile.dart';
import 'package:hatucampushub/data/core/timetable_cache_codec.dart';
import 'package:hatucampushub/data/reminder/reminder_identity.dart';
import 'package:hatucampushub/data/reminder/reminder_models.dart';
import 'package:hatucampushub/data/reminder/reminder_store.dart';

import 'reminder_fixtures.dart';

void main() {
  late SchoolCacheDatabase db;
  late ReminderStore store;
  final key = reminderAccountKey('account');
  setUp(() {
    db = SchoolCacheDatabase(NativeDatabase.memory());
    store = ReminderStore(db);
    addTearDown(db.close);
  });

  test('设置全局保存，损坏设置读回默认', () async {
    await store.saveSettings(
      ReminderSettings(
        enabled: false,
        nodesMinutes: [10, 30, 10],
        hideLockScreenDetails: true,
      ),
    );
    final read = await ReminderStore(db).settings();
    expect(read.enabled, isFalse);
    expect(read.nodesMinutes, [30, 10]);
    expect(read.hideLockScreenDetails, isTrue);
    await db.replaceEntry(
      '',
      'reminder:settings',
      '{"enabled":false,"nodes":[0]}',
    );
    expect((await store.settings()).enabled, isTrue);
    expect((await store.settings()).nodesMinutes, [15]);
  });

  test('快照去掉资料，退号清内容并保留匿名决策和权限标记', () async {
    final snapshot = CachedSchoolData(
      profile: const StudentProfile(account: 'account', name: 'person'),
      semesterId: 'term',
      timetables: {
        1: table([course()]),
      },
      schoolWeeks: [1],
    );
    await store.saveSuccessfulSnapshot('account', snapshot);
    final read = await store.successfulSnapshot('account');
    expect(read?.profile, isNull);
    expect(read?.timetables[1], snapshot.timetables[1]);
    expect(await store.successfulSnapshot('other'), isNull);
    expect(
      (await db.readEntry(key, 'reminder:successful-timetable')).body,
      isNot(contains('person')),
    );
    await store.savePermissionGuide(key, ReminderPermissionGuide.consumed);
    await store.saveLedger(
      key,
      ReminderLedger(
        states: {
          'x': ReminderInstanceState(
            sentNodes: [15],
            stopped: true,
            liveStartedAtMillis: at(9, 45),
          ),
        },
        dormant: {'x'},
      ),
    );
    await store.deactivate(key);
    expect(await store.successfulSnapshot('account'), isNull);
    expect(await store.isInactive(key), isTrue);
    expect(await store.permissionGuide(key), ReminderPermissionGuide.consumed);
    final ledger = await store.ledger(key);
    expect(ledger.states['x']?.stopped, isTrue);
    expect(ledger.states['x']?.sentNodes, {15});
    expect(ledger.states['x']?.liveStartedAtMillis, at(9, 45));
    expect(ledger.dormant, {'x'});
    expect((await store.ledger(reminderAccountKey('other'))).states, isEmpty);
    await store.activate(key);
    expect(await store.isInactive(key), isFalse);
  });

  test('损坏的课程账本与日程闹钟记录回退为空，不阻断后续重排', () async {
    await db.replaceEntry(key, 'reminder:course-ledger', 'not json');
    await db.replaceEntry('', 'reminder:schedule-alarms', '{"accountKey":1}');
    final ledger = await store.ledger(key);
    expect(ledger.states, isEmpty);
    expect(ledger.dormant, isEmpty);
    expect(ledger.posted, isEmpty);
    final alarms = await store.scheduleAlarms();
    expect(alarms.accountKey, isNull);
    expect(alarms.times, isEmpty);
    await store.saveLedger(key, ReminderLedger(dormant: {'x'}));
    expect((await store.ledger(key)).dormant, {'x'});
    await store.saveScheduleAlarms(key, {'t': at(9, 45)});
    expect((await store.scheduleAlarms()).times, {'t': at(9, 45)});
  });

  test('同一数据库的写入队列保持次序且失败不会阻塞后续', () async {
    final entered = Completer<void>();
    final release = Completer<void>();
    final first = store.runExclusive(() async {
      entered.complete();
      await release.future;
      await store.saveSettings(ReminderSettings(nodesMinutes: [10]));
      throw StateError('first');
    });
    final failed = expectLater(first, throwsStateError);
    await entered.future;
    final second = ReminderStore(db).runExclusive(() async {
      expect((await store.settings()).nodesMinutes, [10]);
      await store.saveSettings(ReminderSettings(nodesMinutes: [20]));
    });
    expect((await store.settings()).nodesMinutes, [15]);
    release.complete();
    await failed;
    await second;
    expect((await store.settings()).nodesMinutes, [20]);
  });
}
