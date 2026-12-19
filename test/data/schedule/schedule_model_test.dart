import 'dart:ui';

import 'package:flutter/foundation.dart' show debugPrint;
import 'package:flutter_test/flutter_test.dart';
import 'package:hatucampushub/data/schedule/schedule_import_api.dart';
import 'package:hatucampushub/data/schedule/schedule_models.dart';
import 'package:hatucampushub/l10n/l10n.dart';
import 'package:hatucampushub/l10n/schedule_localizations.dart';

final _l10n = lookupAppLocalizations(const Locale('zh'));

final today = DateTime.utc(2026, 9, 28);
DateTime day(int offset) => today.add(Duration(days: offset));

ScheduleTask task({
  String id = 't',
  DateTime? date,
  String? time,
  bool unscheduled = false,
  bool done = false,
  RepeatRule? repeat,
  Quadrant quadrant = Quadrant.important,
  int? reminderMinutes,
  bool isCountdown = false,
  List<ScheduleSubtask> subtasks = const [],
  String note = '',
  String courseName = '',
  String category = '其他',
  int createdAt = 0,
}) => ScheduleTask(
  id: id,
  title: id,
  when: unscheduled
      ? const ScheduleUnscheduled()
      : ScheduleOnDay(date ?? today, time: time),
  done: done,
  repeat: repeat,
  quadrant: quadrant,
  reminderMinutes: reminderMinutes,
  isCountdown: isCountdown,
  subtasks: subtasks,
  note: note,
  courseName: courseName,
  category: category,
  createdAt: createdAt,
);

void main() {
  test('日历标记与完整查询一致，快照之间不共享索引', () {
    for (final tasks in [
      [task(id: 'done', date: day(-2), done: true), task(unscheduled: true)],
      [task(date: day(-3))],
      for (final kind in RepeatKind.values)
        [
          task(date: day(-7), repeat: RepeatRule(kind, {2, 3}, day(45))),
        ],
    ]) {
      final data = ScheduleData(tasks);
      for (var i = -10; i <= 50; i++) {
        final date = day(i).add(const Duration(hours: 9));
        expect(
          data.hasOverdueBefore(date),
          data.overdueBefore(date).isNotEmpty,
        );
        expect(
          data.hasScheduledOrOverdueOn(date, today),
          data.occurrences(date, includeOverdue: i == 0).isNotEmpty,
        );
      }
    }
  });

  test('月历 42 格标记基准，首次查询包含惰性索引构建', () {
    final tasks = [
      for (var i = 0; i < 1000; i++) task(id: 't$i', date: day(i % 365 - 180)),
    ];
    final days = [for (var i = -14; i < 28; i++) day(i)];
    final original = <int>[];
    final originalWarm = <int>[];
    final indexed = <int>[];
    final warm = <int>[];
    for (var run = 0; run < 9; run++) {
      final before = ScheduleData(tasks);
      final after = ScheduleData(tasks);
      bool previousHasTask(DateTime day) {
        final date = calendarDay(day);
        if (before.occurrencesOn(date).isNotEmpty) return true;
        return date == calendarDay(today) &&
            before.overdueBefore(date).isNotEmpty;
      }

      List<(bool, bool)> previousMarkers() => [
        for (final date in days)
          (
            previousHasTask(date),
            date == today && before.overdueBefore(date).isNotEmpty,
          ),
      ];

      final watch = Stopwatch()..start();
      final expected = previousMarkers();
      original.add(watch.elapsedMicroseconds);
      watch.reset();
      final repeated = previousMarkers();
      originalWarm.add(watch.elapsedMicroseconds);
      expect(repeated, expected);
      for (final times in [indexed, warm]) {
        watch.reset();
        final actual = [
          for (final date in days)
            (
              after.hasScheduledOrOverdueOn(date, today),
              date == today && after.hasOverdueBefore(date),
            ),
        ];
        times.add(watch.elapsedMicroseconds);
        expect(actual, expected);
      }
    }
    // 耗时仅供同机对照，不对共享机器的调度抖动设置断言。
    original.sort();
    originalWarm.sort();
    indexed.sort();
    warm.sort();
    debugPrint(
      '月历标记中位数 µs 旧首次 ${original[4]} 旧热 ${originalWarm[4]} '
      '新首次 ${indexed[4]} 新热 ${warm[4]}',
    );
  });

  test('ScheduleOwner 区分访客与登录账号且校验非空', () {
    final guest = ScheduleOwner.fromAccount('   ');
    expect(guest, const GuestScheduleOwner());
    expect(guest.isGuest, isTrue);
    expect(guest.storageAccount, '');
    expect(guest.storageKey, 'schedule:guest');
    expect(guest.reminderRevisionKey, 'schedule:guest:431');
    expect(guest.snapshotOwnerTag, 'guest');

    final user = ScheduleOwner.fromAccount(' 20250001 ');
    expect(user, AccountScheduleOwner('20250001'));
    expect(user.isGuest, isFalse);
    expect(user.storageAccount, '20250001');
    expect(user.storageKey, 'schedule');
    expect(user.reminderRevisionKey, 'schedule:431');
    expect(user.snapshotOwnerTag, '20250001');

    expect(() => AccountScheduleOwner('  '), throwsArgumentError);
  });

  test('ScheduleWhen 与 ScheduleTask 不变式校验', () {
    expect(() => ScheduleOnDay(today, time: '24:00'), throwsFormatException);
    expect(() => task(id: '  '), throwsFormatException);
    expect(
      () => task(unscheduled: true, repeat: RepeatRule(RepeatKind.daily)),
      throwsFormatException,
    );
    expect(
      () => task(unscheduled: true, reminderMinutes: 15),
      throwsFormatException,
    );
    expect(
      () => task(unscheduled: true, isCountdown: true),
      throwsFormatException,
    );
    expect(
      () => task(isCountdown: true, repeat: RepeatRule(RepeatKind.daily)),
      throwsFormatException,
    );
    final unscheduled = task(unscheduled: true);
    expect(unscheduled.isUnscheduled, isTrue);
    expect(unscheduled.date, isNull);
    expect(unscheduled.time, isNull);
    expect(unscheduled.occursOn(today), isFalse);
  });

  test('单次仅在首日', () {
    expect(task().occursOn(today), isTrue);
    expect(task().occursOn(day(1)), isFalse);
  });

  test('日、周、隔周、指定星期与 until 截止日期', () {
    for (final (rule, yes, no) in [
      (RepeatRule(RepeatKind.daily), 3, -1),
      (RepeatRule(RepeatKind.biweekly), 14, 7),
      (RepeatRule(RepeatKind.weekly), 7, 3),
      (RepeatRule(RepeatKind.weekly, {1, 3}), 2, 1),
    ]) {
      expect(task(repeat: rule).occursOn(day(yes)), isTrue);
      expect(task(repeat: rule).occursOn(day(no)), isFalse);
    }

    final limited = task(
      repeat: RepeatRule(RepeatKind.daily, const {}, day(2)),
    );
    expect(limited.occursOn(day(2)), isTrue);
    expect(limited.occursOn(day(3)), isFalse);
    expect(
      RepeatRule(RepeatKind.weekly, {1, 3}, day(5)),
      RepeatRule(RepeatKind.weekly, {3, 1}, day(5)),
    );
  });

  test('重复不早于开始日', () {
    for (final kind in RepeatKind.values) {
      expect(task(repeat: RepeatRule(kind)).occursOn(day(-1)), isFalse);
    }
  });

  test('短月与闰年', () {
    expect(
      task(
        date: DateTime.utc(2026, 1, 31),
        repeat: RepeatRule(RepeatKind.monthly),
      ).occursOn(DateTime.utc(2026, 2, 28)),
      isTrue,
    );
    final leap = task(
      date: DateTime.utc(2024, 2, 29),
      repeat: RepeatRule(RepeatKind.yearly),
    );
    expect(leap.occursOn(DateTime.utc(2025, 2, 28)), isFalse);
    expect(leap.occursOn(DateTime.utc(2028, 2, 29)), isTrue);
  });

  test('仅未完成单次滚入逾期列表并按原日期升序排列', () {
    final data = ScheduleData([
      task(id: 'late1', date: day(-1), time: '10:00'),
      task(id: 'late2', date: day(-3), time: '18:00'),
      task(id: 'done', date: day(-2), done: true),
      task(id: 'repeat', date: day(-2), repeat: RepeatRule(RepeatKind.daily)),
      task(id: 'unscheduled', unscheduled: true),
    ]);
    final overdue = data.overdueBefore(today);
    expect(overdue.map((o) => o.task.id), ['late2', 'late1']);
    expect(overdue.first.overdueDays, 3);
    expect(overdue.last.overdueDays, 1);
  });

  test('今日面板区分 occurrencesOn 与 includeOverdue', () {
    final d = ScheduleData([task(), task(id: 'late', date: day(-1))]);
    expect(d.occurrences(today, includeOverdue: true), hasLength(2));
    expect(d.occurrencesOn(today), hasLength(1));
    expect(d.occurrences(today), hasLength(1));
    expect(d.hasScheduledOrOverdueOn(today, today), isTrue);
    expect(d.hasScheduledOrOverdueOn(day(-1), today), isTrue);
    expect(d.hasScheduledOrOverdueOn(day(1), today), isFalse);
  });

  test('未排期、倒计时与检索查询', () {
    final overlay = HomeworkScheduleOverlay(
      pluginId: 'cx',
      courseId: 'c1',
      taskId: 'hw1',
      plannedDate: day(1),
      titleSnapshot: '高数第三章作业',
      courseSnapshot: '高等数学',
    );
    final ignoredOverlay = HomeworkScheduleOverlay(
      pluginId: 'cx',
      courseId: 'c1',
      taskId: 'hw2',
      disposition: HomeworkOverlayDisposition.ignored,
      titleSnapshot: '高数忽略项',
    );
    final data = ScheduleData(
      [
        task(id: 'uDone', unscheduled: true, done: true),
        task(
          id: 'uLow',
          unscheduled: true,
          quadrant: Quadrant.neither,
          createdAt: 1,
        ),
        task(
          id: 'uHigh',
          unscheduled: true,
          quadrant: Quadrant.importantUrgent,
          createdAt: 2,
        ),
        task(id: 'cdPast', date: day(-1), isCountdown: true),
        task(id: 'cdDone', date: day(2), isCountdown: true, done: true),
        task(id: 'cdFar', date: day(10), isCountdown: true),
        task(id: 'cdNear', date: day(3), isCountdown: true, courseName: '高等数学'),
      ],
      const [],
      [overlay, ignoredOverlay],
    );
    expect(data.unscheduledTasks().map((t) => t.id), [
      'uHigh',
      'uLow',
      'uDone',
    ]);
    final countdowns = data.upcomingCountdowns(today);
    expect(countdowns.map((c) => (c.task.id, c.daysLeft)), [
      ('cdNear', 3),
      ('cdFar', 10),
    ]);
    final search = data.searchTasks('高等数学');
    expect(search.tasks.map((t) => t.id), ['cdNear']);
    expect(search.overlays.map((o) => o.taskId), ['hw1']);
    expect(data.searchTasks('高数').overlays.map((o) => o.taskId), ['hw1']);

    final richData = ScheduleData([
      task(
        id: 'timed',
        time: '18:30',
        subtasks: const [(id: 'sub-1', title: '核对实验数据', done: false)],
      ),
    ]);
    expect(richData.searchTasks('18:30').tasks.map((t) => t.id), ['timed']);
    expect(richData.searchTasks('实验数据').tasks.map((t) => t.id), ['timed']);
  });

  test('全天与午夜并列随后按时刻', () {
    final d = ScheduleData([
      task(id: 'b'),
      task(id: 'c', time: '20:00'),
      task(id: 'a', time: '00:00'),
      task(id: 'm', time: '08:00'),
    ]);
    expect(d.occurrences(today).map((o) => o.task.id), ['a', 'b', 'm', 'c']);
  });

  test('四象限筛选', () {
    expect(
      ScheduleData([task(), task(id: 'u', quadrant: Quadrant.urgent)])
          .occurrences(today, quadrant: Quadrant.urgent)
          .single
          .task
          .id,
      'u',
    );
  });

  test('日期、时刻、星期标签', () {
    expect([0, 1, 2, 5].map((i) => _l10n.formatScheduleDate(day(i), today)), [
      '今天',
      '明天',
      '后天',
      '10月3日',
    ]);
    expect(
      _l10n.formatScheduleDate(DateTime.utc(2027, 1, 5), today),
      '2027年1月5日',
    );
    expect(_l10n.formatScheduleTime(null), '全天');
    expect(_l10n.formatScheduleTime('08:05'), '08:05');
    expect(_l10n.formatRepeatRule(RepeatRule(RepeatKind.daily)), '每天');
    expect(_l10n.formatRepeatRule(RepeatRule(RepeatKind.weekly)), '每周');
    expect(
      _l10n.formatRepeatRule(RepeatRule(RepeatKind.weekly, {5, 1, 3})),
      '每周一三五',
    );
    expect(_l10n.formatScheduleReminder(null), '不提醒');
    expect(_l10n.formatScheduleReminder(0), '准时');
    expect(_l10n.formatScheduleReminder(15), '提前 15 分钟');
    expect(
      _l10n.formatImportFailure(
        const ImportFailure(ImportIssue.http, 'bad request', 400),
      ),
      '请求失败（400）：bad request',
    );
  });

  test('内置分类优先去重', () {
    expect(ScheduleData([], [' 社团 ', '', '社团', '作业']).categories, [
      ...builtInCategories,
      '社团',
    ]);
    expect(ScheduleData().categories, builtInCategories);
  });

  test('重复按日完成、幂等完成与 180 天裁剪', () {
    final oldDone = DateTime.utc(2026, 1, 1);
    final base = ScheduleTask(
      id: 'rep',
      title: '背单词',
      when: ScheduleOnDay(DateTime.utc(2025, 12, 1)),
      repeat: RepeatRule(RepeatKind.daily),
      doneDates: {oldDone},
    );
    final nowMillis = DateTime.utc(2026, 9, 28, 2).millisecondsSinceEpoch;
    final toggled = base.toggle(today, nowMillis);
    expect(toggled.isDoneOn(today), isTrue);
    expect(toggled.doneDates.contains(oldDone), isFalse);
    expect(toggled.isDoneOn(day(1)), isFalse);

    final idempotent = toggled.markDoneOn(today, nowMillis + 5000);
    expect(identical(idempotent, toggled), isTrue);

    expect(toggled.toggle(today, nowMillis + 1000).isDoneOn(today), isFalse);
  });

  test('单次完成、改期与子任务翻转', () {
    final single = task(
      subtasks: [(id: 's1', title: '第一步', done: false)],
      repeat: RepeatRule(RepeatKind.daily),
      reminderMinutes: 15,
    );
    final flippedSub = single.toggleSubtask('s1');
    expect(flippedSub.subtasks.single.done, isTrue);

    final unscheduled = flippedSub.rescheduleTo(const ScheduleUnscheduled());
    expect(unscheduled.isUnscheduled, isTrue);
    expect(unscheduled.repeat, isNull);
    expect(unscheduled.reminderMinutes, isNull);
    expect(unscheduled.isCountdown, isFalse);

    final completed = unscheduled.markDoneOn(today, 42);
    expect(completed.done, isTrue);
    expect(completed.doneAt, 42);
    expect(identical(completed.markDoneOn(today, 99), completed), isTrue);
    expect(completed.toggle(today, 45).doneAt, 0);
  });

  test('JSON 往返与 HomeworkScheduleOverlay 校验', () {
    final unscheduled = task(unscheduled: true, note: '收集箱');
    final decodedUnscheduled = ScheduleTask.fromJson(unscheduled.toJson());
    expect(decodedUnscheduled.when, const ScheduleUnscheduled());

    final withUntil = task(
      repeat: RepeatRule(RepeatKind.weekly, {1, 3}, day(14)),
      reminderMinutes: 10,
    );
    final decodedUntil = ScheduleTask.fromJson(withUntil.toJson());
    expect(decodedUntil.repeat, withUntil.repeat);

    final countdown = task(isCountdown: true, date: day(10));
    expect(ScheduleTask.fromJson(countdown.toJson()).isCountdown, isTrue);

    expect(
      () =>
          ScheduleTask.fromJson({'id': 'bad', 'title': 'bad', 'time': '09:00'}),
      throwsFormatException,
    );

    final overlay = HomeworkScheduleOverlay(
      pluginId: 'chaoxing',
      courseId: 'c1',
      taskId: 't-1',
      plannedDate: today,
      plannedTime: '19:30',
      reminderMinutes: 30,
      disposition: HomeworkOverlayDisposition.manuallyDone,
      titleSnapshot: '作业 1',
      courseSnapshot: '数据结构',
      deadlineMillis: 123456789,
      updatedAt: 500,
      doneDate: today,
    );
    expect(overlay.key, 'hw:chaoxing:c1:t-1');
    expect(HomeworkScheduleOverlay.fromJson(overlay.toJson()), overlay);

    expect(
      () => HomeworkScheduleOverlay(pluginId: ' ', courseId: 'c1', taskId: 't'),
      throwsFormatException,
    );
    expect(
      () => HomeworkScheduleOverlay(
        pluginId: 'cx',
        courseId: 'c1',
        taskId: 't',
        plannedTime: '10:00',
      ),
      throwsFormatException,
    );
    expect(
      () => HomeworkScheduleOverlay(
        pluginId: 'cx',
        courseId: 'c1',
        taskId: 't',
        reminderMinutes: 15,
      ),
      throwsFormatException,
    );
  });

  test('今天在上海日历下折算', () {
    expect(
      scheduleDay(DateTime.utc(2026, 9, 28, 15, 59)),
      DateTime.utc(2026, 9, 28),
    );
    expect(
      scheduleDay(DateTime.utc(2026, 9, 28, 16)),
      DateTime.utc(2026, 9, 29),
    );
  });
}
