import 'package:flutter_test/flutter_test.dart';
import 'package:hatucampushub/data/core/school_errors.dart';
import 'package:hatucampushub/data/exam/exam_schedule.dart';
import 'package:hatucampushub/data/grade_ranking/grade_ranking.dart';
import 'package:hatucampushub/data/level_exam/level_exam.dart';
import 'package:hatucampushub/data/resit/resit_relearn.dart';

// 夹具来源口径：
// - 以下端点的非空数据项结构均仅由前端源码推断，未经真实非空响应核对：
//   /student/examinationArrangement、/student/socialTestScores、
//   /student/myExamination、/student/getRelearn、
//   /student/ScoreRanking、/student/additionalPoints。
// - 全部字段值均为明显合成占位值（无数据边界的实测核对见 timetable_campus_parsers_test.dart）。
void main() {
  group('考试安排解析器（结构仅由前端源码推断，未经真实响应核对）', () {
    test('解析常规考试安排与多字段时间兜底并支持搜索', () {
      final result = parseExamArrangements({
        'code': '1',
        'data': [
          {
            'courseName': 'TEST-COURSE-A',
            'examinationPlace': '测试教室-01',
            'time': 'TEST-TIME-01',
            'jsxm': '测试教师甲',
          },
          {
            'courseName': 'TEST-COURSE-B',
            'examinationPlace': '测试教室-02',
            'ksqssj': 'TEST-DATE-02',
            'zssj1': 'TEST-START-02',
            'zssj2': 'TEST-END-02',
          },
        ],
      });
      expect(result, hasLength(2));
      expect(result.first.courseName, 'TEST-COURSE-A');
      expect(result.first.place, '测试教室-01');
      expect(result.first.time, 'TEST-TIME-01');
      expect(result.first.teacher, '测试教师甲');
      expect(result.last.time, 'TEST-DATE-02 TEST-START-02 TEST-END-02');
      expect(searchExamArrangements(result, '测试教室-01'), hasLength(1));
    });

    test('非成功状态抛出异常', () {
      expect(
        () => parseExamArrangements({'code': '0', 'Msg': '请先登录'}),
        throwsA(isA<SchoolAuthenticationException>()),
      );
    });
  });

  group('等级考试解析器（结构仅由前端源码推断，未经真实响应核对）', () {
    test('解析等级考试成绩与我的报名记录', () {
      final scores = parseLevelExamScores({
        'code': '1',
        'data': [
          {
            'courseName': 'TEST-LEVEL-COURSE-A',
            'socialExaminationGradeName': 'TEST-GRADE-A',
            'date': 'TEST-DATE-01',
            'overallResult': 'TEST-SCORE-A',
            'writtenTestScore': 'TEST-SCORE-A',
            'practiceScore': 'TEST-SCORE-0',
            'admissionTicketNumber': 'TEST-TICKET-0001',
          },
        ],
      });
      expect(scores.single.overallResult, 'TEST-SCORE-A');
      expect(scores.single.ticketNumber, 'TEST-TICKET-0001');
      expect(searchLevelExamScores(scores, 'test-grade-a'), hasLength(1));

      final apps = parseLevelExamApplications({
        'code': '1',
        'data': [
          {
            'examinationType': 'TEST-LEVEL-TYPE-B',
            'examinationGrade': 'TEST-GRADE-B',
            'deadline': 'TEST-DDL-01',
            'time': 'TEST-TIME-02',
            'status': '通过',
          },
        ],
      });
      expect(apps.single.examinationType, 'TEST-LEVEL-TYPE-B');
      expect(isLevelExamApplicationApproved(apps.single), isTrue);
    });
  });

  group('重修查询解析器（结构仅由前端源码推断，未经真实响应核对）', () {
    test('解析重修课程列表', () {
      final relearn = parseRelearnCourses({
        'code': '1',
        'data': [
          {
            'kcmc': 'TEST-COURSE-C',
            'xnxq': '2099-2100-1',
            'kkxq': '2099-2100-2',
            'xs': 'TEST-HOURS-1',
            'xf': 'TEST-CREDIT-1',
            'zhcj': 'TEST-SCORE-C',
            'sfbm': '是',
            'sfjf': '是',
            'sfxk': '是',
          },
        ],
      });
      expect(relearn.single.courseName, 'TEST-COURSE-C');
      expect(relearn.single.bestScore, 'TEST-SCORE-C');
      expect(relearn.single.enrolled, '是');
    });
  });

  group('成绩排名与附加分解析器（非空项结构仅由前端源码推断，未经真实响应核对）', () {
    test('解析排名明细与附加分', () {
      final items = parseGradeRankings({
        'code': '1',
        'data': [
          {
            'kcmc': 'TEST-COURSE-D',
            'kch': 'TEST-CODE-01',
            'kcxzm': '必修',
            'xf': 'TEST-CREDIT-2',
            'dyccj': 'TEST-SCORE-D',
            'sfcyjs': '参与',
            'mx': '否',
            'zm': 'TEST-GROUP-A',
            'cyjscj': 'TEST-SCORE-D',
            'bz': '',
          },
        ],
      });
      expect(items.single.courseCode, 'TEST-CODE-01');
      expect(isRankingParticipant(items.single), isTrue);
      expect(searchGradeRankings(items, 'test-code-01'), hasLength(1));

      final points = parseAdditionalPoints({
        'code': '1',
        'data': [
          {'xnxqid': '2099-2100-1', 'fjf': 'TEST-POINTS-1', 'bz': '测试加分备注-01'},
        ],
      });
      expect(points.single.points, 'TEST-POINTS-1');
      expect(points.single.remark, '测试加分备注-01');
    });
  });
}
