import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:hatucampushub/data/grade/grades.dart';
import 'package:hatucampushub/data/plugins/extension_executor.dart';
import 'package:hatucampushub/data/plugins/plugin_package.dart';
import 'package:hatucampushub/data/plugins/runtime/ai_schedule_extractor.dart';

List<SectionTimeSlot> _standardSectionTimes() => const [
  SectionTimeSlot(period: 1, startTime: '08:00', endTime: '08:45'),
  SectionTimeSlot(period: 2, startTime: '08:55', endTime: '09:40'),
  SectionTimeSlot(period: 3, startTime: '10:00', endTime: '10:45'),
  SectionTimeSlot(period: 4, startTime: '10:55', endTime: '11:40'),
];

TimetableCourseDraft _sampleCourse({
  String id = 'c1',
  String name = '数据结构',
  int dayOfWeek = 1,
  List<int> periods = const [1, 2],
  String? startTime,
  String? endTime,
  Set<int> weekNumbers = const {1, 2, 3},
  String teachingWeeks = '',
}) => TimetableCourseDraft(
  id: id,
  courseId: 'CS101',
  name: name,
  teacher: '张老师',
  location: '一教 302',
  dayOfWeek: dayOfWeek,
  periods: periods,
  weekNumbers: weekNumbers,
  teachingWeeks: teachingWeeks,
  startTime: startTime,
  endTime: endTime,
);

void main() {
  group('TimetableSpecValidator.validate 三级合规状态机', () {
    test('rejected：非法星期、空/倒挂节次区间、非法课程时间、非周一开学日与空课程列表均被拒绝', () {
      final invalidWeekday = TimetableSpecValidator.validate(
        TimetableSpecPayload(
          semesterId: '2026-2027-1',
          semesterStartMonday: '2026-09-07',
          sectionTimes: _standardSectionTimes(),
          courses: [_sampleCourse(dayOfWeek: 8)],
        ),
      );
      expect(invalidWeekday.level, TimetableComplianceLevel.rejected);
      expect(invalidWeekday.isRejected, isTrue);
      expect(
        invalidWeekday.issueCodes,
        contains(TimetableIssueCode.invalidDayOfWeek),
      );
      expect(invalidWeekday.canScheduleNotifications, isFalse);
      expect(invalidWeekday.canExportIcs, isFalse);

      final invalidPeriods = TimetableSpecValidator.validate(
        TimetableSpecPayload(
          semesterId: '2026-2027-1',
          semesterStartMonday: '2026-09-07',
          sectionTimes: _standardSectionTimes(),
          courses: [_sampleCourse(periods: const [])],
        ),
      );
      expect(invalidPeriods.isRejected, isTrue);
      expect(
        invalidPeriods.issueCodes,
        contains(TimetableIssueCode.invalidPeriods),
      );

      final nonPositivePeriod = TimetableSpecValidator.validate(
        TimetableSpecPayload(
          semesterId: '2026-2027-1',
          courses: [
            _sampleCourse(periods: const [0, 1]),
          ],
        ),
      );
      expect(nonPositivePeriod.isRejected, isTrue);
      expect(
        nonPositivePeriod.issueCodes,
        contains(TimetableIssueCode.invalidPeriods),
      );

      // 节次范围倒挂（endSection < startSection，如 "5-3"）在提取后为空节次，校验必被拒绝。
      final reversedRangePayload = AiScheduleExtractor.convertAiScheduleOutput(
        parserResult: [
          {
            'name': '无效节次课程',
            'day': 1,
            'sections': '5-3',
            'weeks': [1],
          },
        ],
        semesterId: '2026-2027-1',
        schoolName: '测试学校',
      );
      final reversedReport = TimetableSpecValidator.validate(
        reversedRangePayload,
      );
      expect(reversedReport.isRejected, isTrue);
      expect(
        reversedReport.issueCodes,
        contains(TimetableIssueCode.emptyCourses),
      );

      final reversedCourseTime = TimetableSpecValidator.validate(
        TimetableSpecPayload(
          semesterId: '2026-2027-1',
          semesterStartMonday: '2026-09-07',
          courses: [_sampleCourse(startTime: '11:00', endTime: '09:00')],
        ),
      );
      expect(reversedCourseTime.isRejected, isTrue);
      expect(
        reversedCourseTime.issueCodes,
        contains(TimetableIssueCode.invalidCourseTime),
      );

      final emptyCourses = TimetableSpecValidator.validate(
        TimetableSpecPayload(
          semesterId: '2026-2027-1',
          semesterStartMonday: '2026-09-07',
          sectionTimes: _standardSectionTimes(),
          courses: const [],
        ),
      );
      expect(emptyCourses.isRejected, isTrue);
      expect(
        emptyCourses.issueCodes,
        contains(TimetableIssueCode.emptyCourses),
      );

      final notMonday = TimetableSpecValidator.validate(
        TimetableSpecPayload(
          semesterId: '2026-2027-1',
          semesterStartMonday: '2026-09-08', // 周二
          sectionTimes: _standardSectionTimes(),
          courses: [_sampleCourse()],
        ),
      );
      expect(notMonday.isRejected, isTrue);
      expect(
        notMonday.issueCodes,
        contains(TimetableIssueCode.invalidSemesterStartMonday),
      );

      expect(TimetableSpecPayload.tryParse('not_a_map').payload, isNull);
      expect(
        TimetableSpecPayload.tryParse({
          'semesterId': '2026-2027-1',
          'sectionTimes': [
            {'period': 1, 'startTime': '10:00', 'endTime': '09:00'},
          ],
        }).payload,
        isNull,
      );
      expect(
        TimetableSpecPayload.tryParse({
          'semesterId': '2026-2027-1',
          'explicitWeekDates': {
            '1': ['bad-date'],
          },
        }).payload,
        isNull,
      );
    });

    test('AI 提取结果不把来源元数据写入未安排课程备注', () {
      final payload = AiScheduleExtractor.convertAiScheduleOutput(
        parserResult: [
          {
            'name': '数据结构',
            'day': 1,
            'sections': '1-2',
            'weeks': [1],
          },
        ],
        semesterId: '2026-2027-1',
        schoolName: '测试学校',
      );

      expect(payload.courses, hasLength(1));
      expect(payload.notes, isEmpty);
    });

    test('staticOnly：缺少周历日期或缺少作息时刻表时禁用通知与 ICS 导出', () {
      final missingCalendar = TimetableSpecValidator.validate(
        TimetableSpecPayload(
          semesterId: '2026-2027-1',
          maxWeek: 4,
          sectionTimes: _standardSectionTimes(),
          courses: [_sampleCourse()],
        ),
      );
      expect(missingCalendar.level, TimetableComplianceLevel.staticOnly);
      expect(missingCalendar.isStaticOnly, isTrue);
      expect(missingCalendar.hasCalendarDates, isFalse);
      expect(missingCalendar.hasSectionTimes, isTrue);
      expect(missingCalendar.canScheduleNotifications, isFalse);
      expect(missingCalendar.canExportIcs, isFalse);
      expect(
        missingCalendar.issueCodes,
        contains(TimetableIssueCode.missingCalendarDates),
      );
      expect(missingCalendar.tables, hasLength(4));

      final missingTimes = TimetableSpecValidator.validate(
        TimetableSpecPayload(
          semesterId: '2026-2027-1',
          maxWeek: 4,
          semesterStartMonday: '2026-09-07',
          courses: [
            _sampleCourse(periods: const [1, 2]),
          ],
        ),
      );
      expect(missingTimes.isStaticOnly, isTrue);
      expect(missingTimes.hasCalendarDates, isTrue);
      expect(missingTimes.hasSectionTimes, isFalse);
      expect(missingTimes.canScheduleNotifications, isFalse);
      expect(missingTimes.canExportIcs, isFalse);
      expect(
        missingTimes.issueCodes,
        contains(TimetableIssueCode.missingSectionTimes),
      );

      final partialTimes = TimetableSpecValidator.validate(
        TimetableSpecPayload(
          semesterId: '2026-2027-1',
          maxWeek: 4,
          semesterStartMonday: '2026-09-07',
          sectionTimes: const [
            SectionTimeSlot(period: 1, startTime: '08:00', endTime: '08:45'),
          ],
          courses: [
            _sampleCourse(periods: const [1, 2]),
          ],
        ),
      );
      expect(partialTimes.isStaticOnly, isTrue);
      expect(partialTimes.canScheduleNotifications, isFalse);
      expect(partialTimes.canExportIcs, isFalse);
      expect(partialTimes.missingRequirements.join(' '), contains('2'));
    });

    test('fullLive：东八区 UTC+8 周次推算（含学期前/跨零点/学期中/学期后）与节次时间自动回填', () {
      final payload = TimetableSpecPayload(
        semesterId: '2026-2027-1',
        maxWeek: 18,
        semesterStartMonday: '2026-09-07',
        sectionTimes: _standardSectionTimes(),
        courses: [
          _sampleCourse(
            id: 'auto-backfill',
            name: '计算机组成原理',
            dayOfWeek: 1,
            periods: const [1, 2],
            weekNumbers: const {},
            teachingWeeks: '1-2, 4',
          ),
        ],
      );

      // 学期前：UTC 2026-09-06 15:59 == 东八区 2026-09-06 23:59（周日），回落至第 1 周。
      final beforeSemester = TimetableSpecValidator.validate(
        payload,
        now: DateTime.utc(2026, 9, 6, 15, 59),
      );
      expect(beforeSemester.isFullLive, isTrue);
      expect(beforeSemester.currentWeek, 1);
      expect(beforeSemester.canScheduleNotifications, isTrue);
      expect(beforeSemester.canExportIcs, isTrue);

      // 东八区跨零点边界：UTC 2026-09-13 16:00 == 东八区 2026-09-14 00:00（第 2 周周一）。
      final week2Start = TimetableSpecValidator.validate(
        payload,
        now: DateTime.utc(2026, 9, 13, 16, 0),
      );
      expect(week2Start.isFullLive, isTrue);
      expect(week2Start.currentWeek, 2);

      // 学期中：第 3 周。
      final midSemester = TimetableSpecValidator.validate(
        payload,
        now: DateTime.utc(2026, 9, 24, 4, 0),
      );
      expect(midSemester.currentWeek, 3);

      // 学期结束后超过 maxWeek 时封顶为 maxWeek。
      final afterSemester = TimetableSpecValidator.validate(
        payload,
        now: DateTime.utc(2027, 3, 1, 0, 0),
      );
      expect(afterSemester.currentWeek, 18);

      // 验证缺省课程起止时间已依据 sectionTimes 自动回填，且按 teachingWeeks 展开。
      final week1Courses = beforeSemester.tables[1]!.courses;
      expect(week1Courses, hasLength(1));
      expect(week1Courses.single.startTime, '08:00');
      expect(week1Courses.single.endTime, '09:40');
      expect(week1Courses.single.weekNumbers, {1, 2, 4});
      expect(beforeSemester.tables[3]!.courses, isEmpty);
      expect(beforeSemester.tables[4]!.courses, hasLength(1));
    });
  });

  group('PluginExtensionExecutor 格式化导出', () {
    test('formatTimetableIcs 正确转换 UTC+8 至 UTC DTSTART/DTEND 并转义换行、逗号与分号', () {
      final report = TimetableSpecValidator.validate(
        TimetableSpecPayload(
          semesterId: '2026-2027-1',
          maxWeek: 1,
          semesterStartMonday: '2026-09-07',
          sectionTimes: _standardSectionTimes(),
          courses: [
            _sampleCourse(
              id: 'ics-c1',
              name: '离散数学,进阶;专题',
              dayOfWeek: 1,
              periods: const [1, 2],
              weekNumbers: const {1},
              teachingWeeks: '1周',
            ),
            TimetableCourseDraft(
              id: 'ics-c2',
              name: '编译原理\\导论',
              teacher: '李;老师',
              location: '主楼A,301\n北侧',
              dayOfWeek: 2,
              periods: const [3],
              weekNumbers: const {1},
              startTime: '10:00',
              endTime: '10:45',
            ),
          ],
        ),
        now: DateTime.utc(2026, 9, 7, 1, 0),
      );

      final ics = PluginExtensionExecutor.formatTimetableIcs(
        report.tables,
        DateTime.utc(2026, 9, 7, 1, 0),
      );

      expect(ics, startsWith('BEGIN:VCALENDAR\r\n'));
      expect(ics, endsWith('END:VCALENDAR\r\n'));
      expect(ics, contains('X-WR-TIMEZONE:Asia/Shanghai\r\n'));

      // 2026-09-07 08:00..09:40 CST -> 20260907T000000Z..20260907T014000Z
      expect(ics, contains('DTSTART:20260907T000000Z\r\n'));
      expect(ics, contains('DTEND:20260907T014000Z\r\n'));
      expect(
        ics,
        contains(
          r'SUMMARY:离散数学\,进阶\;专题'
          '\r\n',
        ),
      );

      // 2026-09-08 10:00..10:45 CST -> 20260908T020000Z..20260908T024500Z
      expect(ics, contains('DTSTART:20260908T020000Z\r\n'));
      expect(ics, contains('DTEND:20260908T024500Z\r\n'));
      expect(
        ics,
        contains(
          r'SUMMARY:编译原理\\导论'
          '\r\n',
        ),
      );
      expect(
        ics,
        contains(
          r'LOCATION:主楼A\,301\n北侧'
          '\r\n',
        ),
      );
      expect(
        ics,
        contains(
          r'DESCRIPTION:教师：李\;老师\n周次：1周\n节次：第3节'
          '\r\n',
        ),
      );
    });

    test('formatGradesCsv 包含 UTF-8 BOM 并正确转义双引号、逗号与换行符', () {
      const courses = <GradeCourse>[
        (
          key: 'k1',
          id: '1',
          name: '算法设计与"分析",提高班',
          code: 'CS202',
          score: '95',
          credit: '3.5',
          semester: '2026-2027-1',
          attribute: '必修',
          nature: '专业\n核心',
          examination: '正常考试',
        ),
      ];

      final csv = PluginExtensionExecutor.formatGradesCsv(courses);
      expect(csv.codeUnitAt(0), 0xFEFF);
      expect(
        csv.substring(1),
        startsWith('课程名称,课程代码,学期,学分,成绩,修读属性,课程性质,考试性质\n'),
      );
      expect(csv, contains('"算法设计与""分析"",提高班"'));
      expect(csv, contains('"专业\n核心"'));

      // 检查 UTF-8 编码后的前 3 字节为标准 UTF-8 BOM (EF BB BF)。
      expect(utf8.encode(csv).take(3).toList(), [0xEF, 0xBB, 0xBF]);
    });
  });
}
