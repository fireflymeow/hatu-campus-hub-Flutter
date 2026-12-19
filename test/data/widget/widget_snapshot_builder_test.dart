import 'dart:convert';
import 'dart:ui' show Brightness;

import 'package:flutter_test/flutter_test.dart';
import 'package:hatucampushub/app/appearance_preferences.dart';
import 'package:hatucampushub/app/brand.dart';
import 'package:hatucampushub/data/app/app_state.dart';
import 'package:hatucampushub/data/core/course.dart';
import 'package:hatucampushub/data/core/week_date.dart';
import 'package:hatucampushub/data/core/week_timetable.dart';
import 'package:hatucampushub/data/homework/homework_aggregator.dart';
import 'package:hatucampushub/data/homework/homework_platform_runner.dart';
import 'package:hatucampushub/data/homework/homework_plugin.dart';
import 'package:hatucampushub/data/homework/homework_time.dart';
import 'package:hatucampushub/data/plugins/runtime/plugin_timetable_store.dart';
import 'package:hatucampushub/data/plugins/specs/timetable_spec.dart';
import 'package:hatucampushub/data/reminder/reminder_identity.dart';
import 'package:hatucampushub/data/schedule/schedule_models.dart';
import 'package:hatucampushub/data/widget/widget_models.dart';
import 'package:hatucampushub/data/widget/widget_snapshot_builder.dart';
import 'package:hatucampushub/views/timetable/timetable_format.dart';
import 'package:prism_ui/prism_ui.dart';

class _FakeSession extends Fake implements HomeworkPlatformSession {
  _FakeSession(this.manifest);

  @override
  final HomeworkPluginManifest manifest;
}

AggregatedHomeworkTodo _homework({
  required String taskId,
  required String title,
  String courseTitle = '高等数学',
  DateTime? deadline,
}) {
  final session = _FakeSession(
    const HomeworkPluginManifest(
      id: 'cx',
      name: '学习通',
      shortName: '学习通',
      loginUrl: 'https://example.invalid',
      loginTitle: 'login',
      loginHint: 'hint',
    ),
  );
  return AggregatedHomeworkTodo(
    session: session,
    course: UnifiedHomeworkCourse(
      pluginId: 'cx',
      courseId: 'c1',
      title: courseTitle,
    ),
    task: UnifiedHomeworkTask(
      pluginId: 'cx',
      courseId: 'c1',
      courseTitle: courseTitle,
      taskId: taskId,
      title: title,
      kind: HomeworkTaskKind.assignment,
      status: HomeworkTaskStatus.pending,
      deadline: deadline,
    ),
  );
}

WeekTimetable _sampleWeek({
  int week = 3,
  String semesterId = '2026-2027-1',
  required List<Course> courses,
}) => WeekTimetable(
  semesterId: semesterId,
  week: week,
  currentWeek: week,
  maxWeek: 18,
  dates: [for (var i = 0; i < 7; i++) WeekDate.parse('2026-09-28').addDays(i)],
  periods: const [1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12],
  courses: courses,
  syncedAt: 1000,
);

void main() {
  // 上海时间 2026-09-28 09:00（UTC 01:00）
  final fixedNow = DateTime.utc(2026, 9, 28, 1, 0);

  test('教务课表快照正确映射连堂课程、学科色与内容签名去重', () {
    final table = _sampleWeek(
      courses: [
        Course(
          id: 'course-1',
          courseId: 'MATH101',
          name: '高等数学',
          teacher: '张老师',
          location: 'A101',
          dayOfWeek: DateTime.monday,
          periods: const [1, 2],
          startTime: '08:00',
          endTime: '09:40',
          teachingWeeks: '1-16周',
        ),
        Course(
          id: 'course-split',
          courseId: 'CS202',
          name: '数据结构',
          teacher: '李老师',
          location: 'B202',
          dayOfWeek: DateTime.monday,
          periods: const [3, 4, 7, 8],
          startTime: '10:00',
          endTime: '16:00',
          teachingWeeks: '1-16周',
        ),
      ],
    );

    final state = AppState(
      account: '20260001',
      restoring: false,
      semesterId: '2026-2027-1',
      currentWeek: 3,
      timetables: {3: table},
    );

    final s1 = buildWidgetSnapshot(
      appState: state,
      isPluginTimetable: false,
      scheduleData: ScheduleData(),
      scheduleOwner: AccountScheduleOwner('20260001'),
      homeworkTodos: const [],
      appearance: const AppearanceSettings(
        pureBlack: true,
        mode: ThemeMode.dark,
      ),
      now: fixedNow,
    );
    final s2 = buildWidgetSnapshot(
      appState: state,
      isPluginTimetable: false,
      scheduleData: ScheduleData(),
      scheduleOwner: AccountScheduleOwner('20260001'),
      homeworkTodos: const [],
      appearance: const AppearanceSettings(
        pureBlack: true,
        mode: ThemeMode.dark,
      ),
      now: fixedNow.add(const Duration(minutes: 5)),
    );

    expect(s1.schemaVersion, WidgetSnapshot.currentSchemaVersion);
    expect(s1.hasTimetable, isTrue);
    expect(s1.isPluginTimetable, isFalse);
    expect(s1.accountKey, reminderAccountKey('20260001'));
    expect(s1.currentWeek, 3);
    expect(s1.maxWeek, 18);
    expect(s1.weeks, hasLength(1));

    final courses = s1.weeks.first.courses;
    expect(courses, hasLength(3));
    expect(courses.first.startSection, 1);
    expect(courses.first.endSection, 2);
    expect(courses.first.startTime, '08:00');
    expect(courses.first.endTime, '09:40');
    // 学科色索引必须与课表页 subjectAccentColor 完全一致
    expect(
      lightSubjectAccents[courses.first.colorIndex],
      subjectAccentColor('高等数学', Brightness.light),
    );
    // 多段非连续节次拆分后清空起止外边界时间
    expect(courses[1].startSection, 3);
    expect(courses[1].endSection, 4);
    expect(courses[1].startTime, isEmpty);
    expect(courses[2].startSection, 7);
    expect(courses[2].endSection, 8);

    // 仅 generatedAtEpochMs 不同时内容签名必须一致
    expect(s1.generatedAtEpochMs, isNot(s2.generatedAtEpochMs));
    expect(s1.contentSignature(), s2.contentSignature());
    expect(s1.theme.pureBlack, isTrue);
    expect(s1.theme.themeMode, 'dark');
    expect(s1.theme.darkSurface, 0xFF000000);
    expect(jsonDecode(s1.toJsonString()), isA<Map<String, dynamic>>());
  });

  test('插件课表模式优先读取插件课表且未导入时不串读教务课表', () {
    final pluginTable = _sampleWeek(
      week: 5,
      semesterId: 'plugin-2026',
      courses: [
        Course(
          id: 'p1',
          courseId: 'P1',
          name: '大学英语',
          teacher: '王老师',
          location: '外语楼301',
          dayOfWeek: DateTime.tuesday,
          periods: const [1, 2],
          startTime: '08:00',
          endTime: '09:35',
          teachingWeeks: '1-16周',
        ),
      ],
    );
    final pluginData = PluginTimetableData(
      suiteId: 'custom.school',
      payload: TimetableSpecPayload(
        semesterId: 'plugin-2026',
        currentWeek: 5,
        maxWeek: 16,
      ),
      report: TimetableValidationReport(
        level: TimetableComplianceLevel.fullLive,
        hasCalendarDates: true,
        hasSectionTimes: true,
        tables: {5: pluginTable},
        semesterId: 'plugin-2026',
        currentWeek: 5,
        maxWeek: 16,
      ),
      syncedAt: 2000,
    );

    final withPlugin = buildWidgetSnapshot(
      appState: AppState(
        restoring: false,
        timetables: {1: _sampleWeek(week: 1, courses: const [])},
      ),
      isPluginTimetable: true,
      pluginTimetable: pluginData,
      scheduleData: ScheduleData(),
      scheduleOwner: const GuestScheduleOwner(),
      homeworkTodos: const [],
      appearance: const AppearanceSettings(),
      now: fixedNow,
    );

    expect(withPlugin.hasTimetable, isTrue);
    expect(withPlugin.isPluginTimetable, isTrue);
    expect(withPlugin.semesterId, 'plugin-2026');
    expect(withPlugin.currentWeek, 5);
    expect(withPlugin.weeks.single.courses.single.name, '大学英语');
    expect(
      withPlugin.accountKey,
      scheduleReminderOwnerKey(const GuestScheduleOwner()),
    );

    final withoutPlugin = buildWidgetSnapshot(
      appState: AppState(
        restoring: false,
        timetables: {1: _sampleWeek(week: 1, courses: const [])},
      ),
      isPluginTimetable: true,
      pluginTimetable: null,
      scheduleData: ScheduleData(),
      scheduleOwner: const GuestScheduleOwner(),
      homeworkTodos: const [],
      appearance: const AppearanceSettings(),
      now: fixedNow,
    );
    expect(withoutPlugin.hasTimetable, isFalse);
    expect(withoutPlugin.weeks, isEmpty);
  });

  test('聚合双归属今日/逾期日程与临近作业并正确统计待办数', () {
    final today = DateTime.utc(2026, 9, 28);
    final yesterday = DateTime.utc(2026, 9, 27);

    final scheduleData = ScheduleData(
      [
        ScheduleTask(
          id: 't-done',
          title: '已完成任务',
          when: ScheduleOnDay(today, time: '08:00'),
          done: true,
        ),
        ScheduleTask(
          id: 't-today-normal',
          title: '普通今日日程',
          when: ScheduleOnDay(today, time: '14:00'),
          quadrant: Quadrant.important,
        ),
        ScheduleTask(
          id: 't-today-urgent',
          title: '紧急今日日程',
          when: ScheduleOnDay(today, time: '16:00'),
          quadrant: Quadrant.importantUrgent,
        ),
        ScheduleTask(
          id: 't-overdue',
          title: '昨日逾期日程',
          when: ScheduleOnDay(yesterday, time: '20:00'),
          quadrant: Quadrant.neither,
        ),
      ],
      const [],
      [
        HomeworkScheduleOverlay(
          pluginId: 'cx',
          courseId: 'c1',
          taskId: 'hw-ignored',
          disposition: HomeworkOverlayDisposition.ignored,
        ),
      ],
    );

    final todos = [
      _homework(
        taskId: 'hw-ignored',
        title: '被忽略作业',
        deadline: checkedTime(2026, 9, 28, 22, 0, 0),
      ),
      _homework(
        taskId: 'hw-due-today',
        title: '微积分作业3',
        deadline: checkedTime(2026, 9, 28, 23, 59, 0),
      ),
      _homework(
        taskId: 'hw-due-far',
        title: '下周作业',
        deadline: checkedTime(2026, 10, 5, 23, 59, 0),
      ),
    ];

    final snapshot = buildWidgetSnapshot(
      appState: const AppState(restoring: false),
      isPluginTimetable: false,
      scheduleData: scheduleData,
      scheduleOwner: const GuestScheduleOwner(),
      homeworkTodos: todos,
      appearance: const AppearanceSettings(),
      now: fixedNow,
    );

    // 排序：逾期未完成 -> 今日紧急 -> 今日普通 -> 今日已完成
    expect(snapshot.scheduleItems.map((e) => e.id).toList(), [
      't-overdue',
      't-today-urgent',
      't-today-normal',
      't-done',
    ]);
    expect(snapshot.scheduleItems.first.overdue, isTrue);
    expect(snapshot.scheduleItems.first.urgent, isTrue);

    // 作业投影：仅保留 72 小时内且未被忽略的 hw-due-today
    expect(snapshot.homeworkItems, hasLength(1));
    expect(snapshot.homeworkItems.single.title, '微积分作业3');
    expect(snapshot.homeworkItems.single.deadlineLabel, '23:59');
    expect(snapshot.homeworkItems.single.urgent, isTrue);

    // 待办总数：3 条未完成日程 + 1 条临近作业 = 4
    expect(snapshot.pendingTodoCount, 4);
  });
}
