import 'dart:convert';
import 'dart:io';
import 'dart:isolate';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hatucampushub/data/app/app_store.dart';
import 'package:hatucampushub/data/core/school_cache_database.dart';
import 'package:hatucampushub/data/schedule/schedule_models.dart';
import 'package:hatucampushub/data/schedule/schedule_store.dart';

void main() {
  late SchoolCacheDatabase db;
  late AppStore app;
  late ScheduleStore store;
  final ownerA = AccountScheduleOwner('a');
  final ownerB = AccountScheduleOwner('b');
  const guestOwner = GuestScheduleOwner();
  final date = DateTime.utc(2026, 9, 30);
  final sample = ScheduleTask(
    id: 't1',
    title: '交作业',
    when: ScheduleOnDay(date, time: '20:00'),
    quadrant: Quadrant.urgent,
    note: '第三章',
    category: '作业',
    repeat: RepeatRule(RepeatKind.weekly, {1, 3}, DateTime.utc(2026, 12, 31)),
    courseId: 'c1',
    courseName: '高等数学',
    subtasks: [
      (id: 's1', title: '写第一题', done: true),
      (id: 's2', title: '写第二题', done: false),
    ],
    reminderMinutes: 15,
    createdAt: 1234,
  );
  final sampleOverlay = HomeworkScheduleOverlay(
    pluginId: 'chaoxing',
    courseId: 'c1',
    taskId: 'hw1',
    plannedDate: date,
    plannedTime: '21:00',
    reminderMinutes: 30,
    titleSnapshot: '线性代数练习',
    courseSnapshot: '线性代数',
    updatedAt: 200,
  );

  group('内存数据库', () {
    setUp(() {
      db = SchoolCacheDatabase(NativeDatabase.memory());
      app = AppStore(db);
      store = app.schedules;
      addTearDown(db.close);
    });

    test('全部字段、未排期、类别与作业覆盖层往返', () async {
      final unscheduled = ScheduleTask(
        id: 'u1',
        title: '收集箱任务',
        when: const ScheduleUnscheduled(),
      );
      await store.save(
        ownerA,
        0,
        ScheduleData([sample, unscheduled], ['社团'], [sampleOverlay]),
        () => true,
      );
      final result = await store.read(ownerA);
      expect(result.data.tasks.first.toJson(), sample.toJson());
      expect(result.data.tasks.last.toJson(), unscheduled.toJson());
      expect(result.data.customCategories, ['社团']);
      expect(result.data.homeworkOverlays.values.single, sampleOverlay);
    });

    test('无可选字段', () async {
      final task = ScheduleTask(
        id: 't2',
        title: '买牛奶',
        when: ScheduleOnDay(date),
      );
      await store.save(ownerA, 0, ScheduleData([task]), () => true);
      expect(
        (await store.read(ownerA)).data.tasks.single.toJson(),
        task.toJson(),
      );
    });

    test('访客槽读写与清空隔离', () async {
      await store.save(
        guestOwner,
        0,
        ScheduleData([sample], ['兴趣'], [sampleOverlay]),
        () => true,
      );
      expect(await store.guestContentCount(), 2);
      expect(await store.reminderRevision(guestOwner), 1);
      final guestSnap = await store.read(guestOwner);
      expect(guestSnap.data.tasks.single.id, 't1');
      expect((await store.read(ownerA)).data.tasks, isEmpty);

      await store.clear(guestOwner);
      expect(await store.guestContentCount(), 0);
      expect(await store.reminderRevision(guestOwner), isNull);
    });

    Future<void> inject(
      ScheduleOwner owner,
      List<Object?> tasks, {
      int schema = 2,
      String? ownerTag,
    }) => db.replaceEntry(
      owner.storageAccount,
      owner.storageKey,
      jsonEncode({
        'schema': schema,
        'owner': ownerTag ?? owner.snapshotOwnerTag,
        'tasks': tasks,
        'categories': const <String>[],
        'homeworkOverlays': const <Object>[],
      }),
    );

    test('拒绝串号', () async {
      await inject(ownerA, [], ownerTag: 'b');
      await expectLater(store.read(ownerA), throwsFormatException);
    });

    test('拒绝重复 ID', () async {
      await inject(ownerA, [sample.toJson(), sample.toJson()]);
      await expectLater(store.read(ownerA), throwsFormatException);
    });

    test('拒绝 schema v1 及未知版本', () async {
      await inject(ownerA, [], schema: 1);
      await expectLater(store.read(ownerA), throwsFormatException);
      await inject(ownerA, [], schema: 99);
      await expectLater(store.read(ownerA), throwsFormatException);
    });

    test('损坏的访客数据 guestContentCount 安全返回 0', () async {
      await inject(guestOwner, [], schema: 1);
      expect(await store.guestContentCount(), 0);
    });

    test('逐日完成集往返', () async {
      final t = sample.toggle(date, 1).toggle(DateTime.utc(2026, 10, 1), 2);
      await store.save(ownerA, 0, ScheduleData([t]), () => true);
      expect(
        (await store.read(ownerA)).data.tasks.single.doneDates,
        t.doneDates,
      );
    });

    test('AppStore.clearAccount 保留个人日程与作业覆盖层且版本隔离', () async {
      for (final owner in [ownerA, ownerB]) {
        await store.save(owner, 0, ScheduleData([sample]), () => true);
        expect(await store.reminderRevision(owner), 1);
      }
      await app.clearAccount('a');
      expect((await store.read(ownerA)).data.tasks.single.id, 't1');
      expect(await store.reminderRevision(ownerA), 1);
      expect(await store.reminderRevision(ownerB), 1);
      expect((await store.read(ownerB)).data.tasks, hasLength(1));

      // 旧 revision 1 已被 clearAccount 之外的正常递增检查保护。
      await expectLater(
        store.save(ownerA, 0, ScheduleData([sample]), () => true),
        throwsStateError,
      );
    });

    test('提醒写入失败整笔回滚', () async {
      await store.save(ownerA, 0, ScheduleData([sample]), () => true);
      await db.customStatement(
        "CREATE TRIGGER fail BEFORE INSERT ON cache_entries WHEN NEW.entry_key='schedule:431' BEGIN SELECT RAISE(ABORT,'fixture'); END",
      );
      await expectLater(
        store.save(ownerA, 1, ScheduleData(), () => true),
        throwsA(anything),
      );
      expect((await store.read(ownerA)).revision, 1);
      expect((await store.read(ownerA)).data.tasks.single.id, 't1');
    });

    test('访客合并进账号处理 ID 冲突、类别去重与覆盖层时间戳择新，并清空访客槽', () async {
      final accountTask = ScheduleTask(
        id: 't1',
        title: '账号任务',
        when: ScheduleOnDay(date),
      );
      final accountOverlayNewer = HomeworkScheduleOverlay(
        pluginId: 'cx',
        courseId: 'c1',
        taskId: 'hw1',
        plannedDate: date,
        updatedAt: 300,
      );
      final accountOverlayOlder = HomeworkScheduleOverlay(
        pluginId: 'cx',
        courseId: 'c1',
        taskId: 'hw2',
        plannedDate: date,
        updatedAt: 100,
      );
      await store.save(
        ownerA,
        0,
        ScheduleData([accountTask], ['科研'], [
          accountOverlayNewer,
          accountOverlayOlder,
        ]),
        () => true,
      );

      final guestTaskCollide = ScheduleTask(
        id: 't1',
        title: '访客冲突任务',
        when: const ScheduleUnscheduled(),
      );
      final guestTaskUnique = ScheduleTask(
        id: 'g2',
        title: '访客独有',
        when: ScheduleOnDay(date),
      );
      final guestOverlayOlder = HomeworkScheduleOverlay(
        pluginId: 'cx',
        courseId: 'c1',
        taskId: 'hw1',
        plannedDate: date.add(const Duration(days: 1)),
        updatedAt: 150,
      );
      final guestOverlayNewer = HomeworkScheduleOverlay(
        pluginId: 'cx',
        courseId: 'c1',
        taskId: 'hw2',
        plannedDate: date.add(const Duration(days: 2)),
        updatedAt: 250,
      );
      final guestOverlayExtra = HomeworkScheduleOverlay(
        pluginId: 'ityxb',
        courseId: 'c1',
        taskId: 'hw3',
        plannedDate: date,
        updatedAt: 50,
      );
      await store.save(
        guestOwner,
        0,
        ScheduleData([guestTaskCollide, guestTaskUnique], ['社团', '科研'], [
          guestOverlayOlder,
          guestOverlayNewer,
          guestOverlayExtra,
        ]),
        () => true,
      );

      final merged = await store.mergeGuestIntoAccount(
        'a',
        discardOnly: false,
        current: () => true,
      );
      expect(merged.revision, 2);
      expect(merged.data.tasks.map((t) => t.id), ['t1', 't1-guest', 'g2']);
      expect(merged.data.customCategories, ['科研', '社团']);
      expect(merged.data.homeworkOverlays['hw:cx:c1:hw1']?.plannedDate, date);
      expect(
        merged.data.homeworkOverlays['hw:cx:c1:hw2']?.plannedDate,
        date.add(const Duration(days: 2)),
      );
      expect(
        merged.data.homeworkOverlays['hw:ityxb:c1:hw3']?.plannedDate,
        date,
      );
      expect(await store.reminderRevision(ownerA), 2);
      expect(await store.guestContentCount(), 0);
      expect(await store.reminderRevision(guestOwner), isNull);
    });

    test('仅丢弃访客数据时清空访客槽且不改动账号快照', () async {
      await store.save(ownerA, 0, ScheduleData([sample]), () => true);
      await store.save(
        guestOwner,
        0,
        ScheduleData([
          ScheduleTask(
            id: 'g1',
            title: '访客待删',
            when: const ScheduleUnscheduled(),
          ),
        ]),
        () => true,
      );
      final kept = await store.mergeGuestIntoAccount(
        'a',
        discardOnly: true,
        current: () => true,
      );
      expect(kept.revision, 1);
      expect(kept.data.tasks.single.id, 't1');
      expect(await store.guestContentCount(), 0);
      expect(await store.reminderRevision(ownerA), 1);
    });
  });

  test('另一 isolate 的旧版本不能覆盖已提交数据', () async {
    final dir = await Directory.systemTemp.createTemp();
    addTearDown(() => dir.delete(recursive: true));
    final file = File.fromUri(dir.uri.resolve('cache.sqlite'));
    final disk = SchoolCacheDatabase.file(file);
    addTearDown(disk.close);
    await ScheduleStore(disk)
        .save(ownerA, 0, ScheduleData([sample]), () => true);
    expect(await _stale(file, ownerA), isTrue);
    expect((await ScheduleStore(disk).read(ownerA)).data.tasks.single.id, 't1');
  });
}

Future<bool> _stale(File file, ScheduleOwner owner) => Isolate.run(() async {
  final db = SchoolCacheDatabase.file(file);
  try {
    await ScheduleStore(db).save(owner, 0, ScheduleData(), () => true);
    return false;
  } on StateError {
    return true;
  } finally {
    await db.close();
  }
});
