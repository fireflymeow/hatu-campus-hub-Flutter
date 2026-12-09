import 'package:flutter_test/flutter_test.dart';
import 'package:hatucampushub/data/academic_progress/academic_progress.dart';
import 'package:hatucampushub/data/cultivate/cultivate_plan.dart';
import 'package:hatucampushub/data/syllabus/syllabus.dart';
import 'package:hatucampushub/data/textbook/textbook.dart';

// 夹具来源口径：
// - 结构来自实测响应：/student/targetAndExplain、/student/guidanceTeaching、
//   /student/getAcademicProgress、/student/teachingMaterial、/student/teachingCourse，
//   以及 /student/teachingProgress 无数据时的空结果边界（字段值均为明显合成占位值）。
// - 结构仅由前端源码推断（未经真实非空响应核对）：/student/teachingProgress 非空项（ProgressName）。
void main() {
  group('培养方案解析（结构来自实测响应，字段为明显合成值）', () {
    test('parseCultivateOverview 解析 /student/targetAndExplain 并清洗 HTML', () {
      final overview = parseCultivateOverview({
        'code': '1',
        'Msg': 'success',
        'data': [
          {
            'explain': '<div>测试培养说明：TEST-CREDITS&nbsp;学分</div>',
            'target': '<p>测试培养目标-01。</p><p>测试培养目标-02。</p>',
          },
        ],
      });

      expect(overview, isNotNull);
      expect(overview!.targetText, '测试培养目标-01。\n测试培养目标-02。');
      expect(overview.explainText, '测试培养说明：TEST-CREDITS 学分');
    });

    test('parseCultivateCourses 解析 /student/guidanceTeaching 课程设置总表', () {
      final courses = parseCultivateCourses({
        'code': '1',
        'Msg': 'success',
        'data': [
          {
            'courseAttribute': '必修',
            'openSemester': '1',
            'courseName': 'TEST-COURSE-CORE',
            'courseSpecialty': 'TEST-MAJOR-A',
            'totalHours': 'TEST-H-TOTAL',
            'courseCode': 'TEST-CODE-0001',
            'classHourClassification': [
              {
                'xsflid': '1',
                'name': 'TEST-HOUR-TYPE-1',
                'classHour': 'TEST-H-1',
              },
              {
                'xsflid': '2',
                'name': 'TEST-HOUR-TYPE-2',
                'classHour': 'TEST-H-2',
              },
            ],
            'courseUnits': 'TEST-UNIT-A',
            'whetherTest': '是',
            'credit': 'TEST-CREDIT-A',
            'evaluationMode': 'TEST-EVAL-A',
          },
        ],
      });

      expect(courses, hasLength(1));
      expect(courses.first.courseName, 'TEST-COURSE-CORE');
      expect(courses.first.hourBreakdown, hasLength(2));
      expect(courses.first.hourBreakdown[1].name, 'TEST-HOUR-TYPE-2');
      expect(courses.first.matchesQuery('test-code-0001'), isTrue);
    });
  });

  group('学业进度解析（结构来自实测响应，字段为明显合成值）', () {
    test('parseAcademicProgress 解析 /student/getAcademicProgress 汇总与色调', () {
      final report = parseAcademicProgress({
        'code': 1,
        'Msg': 'success',
        'data': {
          'studentInfo': {
            'rxnf': '2099',
            'nj': '2099',
            'zymc': 'TEST-MAJOR-A',
            'ksnd': '2099',
            'xm': '测试学生甲',
            'yxmc': 'TEST-ACADEMY-A',
            'bjmc': 'TEST-CLASS-01',
            'xh': 'TEST-STU-0001',
            'zydm': 'TEST-ZYDM-01',
            'bjbh': 'TEST-BJBH-01',
            'xs0101id': 'TEST-XS0101-01',
            'xbmc': '测试性别-A',
            'yxdm': '01',
          },
          'detail': [
            {
              'xf': 'TEST-CR-1',
              'kcmc': 'TEST-COURSE-A',
              'kcxzmc': 'TEST-NATURE-A',
              'zcj': '1.00',
              'kclbmc': '必修',
              'kcbh': 'TEST-CODE-101',
              'cjxs': 'TEST-FAIL-1',
            },
            {
              'xf': 'TEST-CR-2',
              'kcmc': 'TEST-COURSE-B',
              'kcxzmc': 'TEST-NATURE-A',
              'zcj': '-1',
              'kclbmc': '必修',
              'kcbh': 'TEST-CODE-102',
              'cjxs': 'TEST-PENDING-1',
            },
          ],
          'complete': [
            {
              'dmmc': 'TEST-NATURE-A',
              'yxzxf': 'TEST-EARNED-1',
              'dm': '01',
              'zxdkcxf': 'TEST-INPROG-1',
            },
          ],
          'completeSun': {'dmmc': '总计', 'sumYxzxf': 999.5, 'sumZxdkcxf': 888.0},
        },
      });

      expect(report.studentName, '测试学生甲');
      expect(report.studentId, 'TEST-STU-0001');
      expect(report.totalEarnedCredits, '999.5');
      expect(report.totalInProgressCredits, '888.0');
      expect(report.categories, hasLength(1));
      expect(report.courses[0].scoreTone, AcademicScoreTone.failed);
      expect(report.courses[1].scoreTone, AcademicScoreTone.pending);
      expect(report.courses[0].matchesCategory('必修'), isTrue);
    });
  });

  group('教学进度与教材查询解析', () {
    test('parseSyllabusWeeks 解析教学进度（无数据边界来自实测；非空项结构仅由前端源码推断）', () {
      // 实测无数据时返回 data: "[]"
      expect(
        parseSyllabusWeeks({
          'code': '1',
          'Msg': '当前学年学期还没有教学进度!',
          'data': '[]',
        }),
        isEmpty,
      );

      final weeks = parseSyllabusWeeks({
        'code': '1',
        'data': [
          {'ProgressName': 'TEST-CHAPTER-01'},
          {'ProgressName': 'TEST-CHAPTER-02'},
        ],
      });

      expect(weeks, hasLength(2));
      expect(weeks[0].weekNumber, 1);
      expect(weeks[1].weekNumber, 2);
      expect(weeks[1].progressName, 'TEST-CHAPTER-02');
    });

    test('parseTextbooks 与 parseTeachingCourseNames（结构来自实测响应，字段为明显合成值）', () {
      final books = parseTextbooks({
        'code': '1',
        'Msg': 'success',
        'data': [
          {'teachingMaterialName': ''},
          {
            'unitPrice': '999.00',
            'courseName': 'TEST-COURSE-C',
            'author': '测试作者甲',
            'teachingMaterialName': 'TEST-BOOK-A',
            'isbn': 'TEST-ISBN-001',
            'courseNature': 'TEST-NATURE-A',
            'publishingHouse': 'TEST-PRESS-A',
            'edition': 'TEST-EDITION-1',
          },
        ],
      });

      expect(books, hasLength(1));
      expect(books.first.isbn, 'TEST-ISBN-001');
      expect(books.first.matchesQuery('test-press-a'), isTrue);

      final courseNames = parseTeachingCourseNames({
        'code': '1',
        'Msg': 'success',
        'data': [
          {'courseName': 'TEST-COURSE-C'},
          {'courseName': 'TEST-COURSE-C'},
          {'courseName': 'TEST-COURSE-D'},
        ],
      });
      expect(courseNames, ['TEST-COURSE-C', 'TEST-COURSE-D']);
    });
  });
}
