import 'package:flutter_test/flutter_test.dart';
import 'package:hatucampushub/data/homework/homework_aggregator.dart';
import 'package:hatucampushub/data/homework/homework_platform_runner.dart';
import 'package:hatucampushub/data/homework/homework_plugin.dart';
import 'package:hatucampushub/data/homework/homework_time.dart';
import 'package:hatucampushub/data/schedule/schedule_homework_projection.dart';
import 'package:hatucampushub/data/schedule/schedule_models.dart';

class _FakeSession extends Fake implements HomeworkPlatformSession {
  _FakeSession(this.manifest);

  @override
  final HomeworkPluginManifest manifest;
}

AggregatedHomeworkTodo _todo({
  String pluginId = 'cx',
  String shortName = '学习通',
  String courseTitle = '高等数学',
  required String taskId,
  String title = '作业',
  DateTime? deadline,
}) {
  final session = _FakeSession(
    HomeworkPluginManifest(
      id: pluginId,
      name: shortName,
      shortName: shortName,
      loginUrl: 'https://example.invalid',
      loginTitle: 'login',
      loginHint: 'hint',
    ),
  );
  final course = UnifiedHomeworkCourse(
    pluginId: pluginId,
    courseId: 'c1',
    title: courseTitle,
  );
  final task = UnifiedHomeworkTask(
    pluginId: pluginId,
    courseId: 'c1',
    courseTitle: courseTitle,
    taskId: taskId,
    title: title,
    kind: HomeworkTaskKind.assignment,
    status: HomeworkTaskStatus.pending,
    deadline: deadline,
  );
  return AggregatedHomeworkTodo(session: session, course: course, task: task);
}

void main() {
  // 上海时间 2026-09-28 10:00 (02:00 UTC)
  final now = DateTime.utc(2026, 9, 28, 2, 0);
  final today = DateTime.utc(2026, 9, 28);

  test('今日投影按覆盖层与 72 小时紧急窗口精确分桶', () {
    final todos = [
      _todo(taskId: 'ignored', deadline: checkedTime(2026, 9, 28, 23, 59, 0)),
      _todo(taskId: 'doneToday'),
      _todo(taskId: 'doneYesterday'),
      _todo(
        taskId: 'plannedOverdue',
        deadline: checkedTime(2026, 10, 5, 23, 59, 0),
      ),
      _todo(
        taskId: 'plannedToday',
        deadline: checkedTime(2026, 10, 10, 23, 59, 0),
      ),
      _todo(
        taskId: 'plannedFuture',
        deadline: checkedTime(2026, 9, 29, 23, 59, 0),
      ),
      _todo(taskId: 'noDeadline'),
      _todo(taskId: 'expired', deadline: checkedTime(2026, 9, 27, 23, 59, 0)),
      _todo(taskId: 'due72h', deadline: checkedTime(2026, 10, 1, 9, 0, 0)),
      _todo(taskId: 'dueLater', deadline: checkedTime(2026, 10, 3, 23, 59, 0)),
    ];

    final overlays = {
      'hw:cx:c1:ignored': HomeworkScheduleOverlay(
        pluginId: 'cx',
        courseId: 'c1',
        taskId: 'ignored',
        disposition: HomeworkOverlayDisposition.ignored,
      ),
      'hw:cx:c1:doneToday': HomeworkScheduleOverlay(
        pluginId: 'cx',
        courseId: 'c1',
        taskId: 'doneToday',
        disposition: HomeworkOverlayDisposition.manuallyDone,
        doneDate: today,
      ),
      'hw:cx:c1:doneYesterday': HomeworkScheduleOverlay(
        pluginId: 'cx',
        courseId: 'c1',
        taskId: 'doneYesterday',
        disposition: HomeworkOverlayDisposition.manuallyDone,
        doneDate: today.subtract(const Duration(days: 1)),
      ),
      'hw:cx:c1:plannedOverdue': HomeworkScheduleOverlay(
        pluginId: 'cx',
        courseId: 'c1',
        taskId: 'plannedOverdue',
        plannedDate: today.subtract(const Duration(days: 2)),
      ),
      'hw:cx:c1:plannedToday': HomeworkScheduleOverlay(
        pluginId: 'cx',
        courseId: 'c1',
        taskId: 'plannedToday',
        plannedDate: today,
      ),
      'hw:cx:c1:plannedFuture': HomeworkScheduleOverlay(
        pluginId: 'cx',
        courseId: 'c1',
        taskId: 'plannedFuture',
        plannedDate: today.add(const Duration(days: 3)),
      ),
    };

    // 单独验证每条作业，避免同一日期的紧急项掩盖其他标记错误。
    for (final batch in [
      todos,
      for (final todo in todos) [todo],
      [_todo(taskId: 'boundary', deadline: checkedTime(2026, 10, 1, 10, 0, 0))],
    ]) {
      final markers = homeworkCalendarMarkers(
        todos: batch,
        overlays: overlays,
        now: now,
        today: today,
      );
      for (var offset = -3; offset <= 14; offset++) {
        final day = today.add(Duration(days: offset));
        final summary = homeworkDaySummary(
          todos: batch,
          overlays: overlays,
          day: day,
          now: now,
          today: today,
        );
        expect(markers.containsKey(day), summary.hasItems);
        expect(markers[day] ?? false, summary.hasUrgentOrOverdue);
      }
    }

    final todayView = projectTodayHomeworks(
      todos: todos,
      overlays: overlays,
      now: now,
      today: today,
    );

    expect(todayView.overdue.map((e) => e.todo.task.taskId), [
      'plannedOverdue',
    ]);
    expect(todayView.overdue.single.overdueDays, 2);
    expect(todayView.overdue.single.isOverdue, isTrue);

    expect(todayView.urgentAndPlanned.map((e) => e.todo.task.taskId), [
      'expired',
      'due72h',
      'plannedToday',
      'noDeadline',
    ]);
    expect(
      todayView.urgentAndPlanned
          .firstWhere((e) => e.todo.task.taskId == 'due72h')
          .isUrgent72h,
      isTrue,
    );
    expect(todayView.completedToday.map((e) => e.todo.task.taskId), [
      'doneToday',
    ]);
  });

  test('23:59 上海墙钟截止时间按当天口径落日，不误加 8 小时跨天', () {
    final lateNight = _todo(
      taskId: 'late2359',
      deadline: checkedTime(2026, 9, 28, 23, 59, 0),
    );
    final res = projectDayHomeworks(
      todos: [lateNight],
      overlays: const {},
      day: today,
      now: now,
      today: today,
    );
    expect(res.pending.single.effectiveDay, today);
    expect(res.pending.single.todo.task.taskId, 'late2359');

    final nextDay = projectDayHomeworks(
      todos: [lateNight],
      overlays: const {},
      day: today.add(const Duration(days: 1)),
      now: now,
      today: today,
    );
    expect(nextDay.pending, isEmpty);
  });

  test('非今日按日投影、日历打点摘要与检索过滤忽略项', () {
    final targetDay = DateTime.utc(2026, 10, 3);
    final todos = [
      _todo(
        taskId: 'a',
        title: '实验报告',
        courseTitle: '物理实验',
        deadline: checkedTime(2026, 10, 5, 23, 59, 0),
      ),
      _todo(
        taskId: 'b',
        title: '忽略实验',
        courseTitle: '物理实验',
        deadline: checkedTime(2026, 10, 3, 23, 59, 0),
      ),
      _todo(taskId: 'c', title: '已完成测试', courseTitle: '大学物理'),
    ];
    final overlays = {
      'hw:cx:c1:a': HomeworkScheduleOverlay(
        pluginId: 'cx',
        courseId: 'c1',
        taskId: 'a',
        plannedDate: targetDay,
        plannedTime: '14:00',
      ),
      'hw:cx:c1:b': HomeworkScheduleOverlay(
        pluginId: 'cx',
        courseId: 'c1',
        taskId: 'b',
        disposition: HomeworkOverlayDisposition.ignored,
      ),
      'hw:cx:c1:c': HomeworkScheduleOverlay(
        pluginId: 'cx',
        courseId: 'c1',
        taskId: 'c',
        disposition: HomeworkOverlayDisposition.manuallyDone,
        doneDate: targetDay,
      ),
    };

    final dayView = projectDayHomeworks(
      todos: todos,
      overlays: overlays,
      day: targetDay,
      now: now,
      today: today,
    );
    expect(dayView.pending.map((e) => e.todo.task.taskId), ['a']);
    expect(dayView.completed.map((e) => e.todo.task.taskId), ['c']);

    final summary = homeworkDaySummary(
      todos: todos,
      overlays: overlays,
      day: targetDay,
      now: now,
      today: today,
    );
    expect(summary.hasItems, isTrue);
    expect(summary.hasUrgentOrOverdue, isFalse);

    final searched = searchHomeworks(
      query: '实验',
      todos: todos,
      overlays: overlays,
      now: now,
      today: today,
    );
    expect(searched.map((e) => e.todo.task.taskId), ['a']);
  });
}
