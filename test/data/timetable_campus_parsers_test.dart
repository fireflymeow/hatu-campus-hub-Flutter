import 'package:flutter_test/flutter_test.dart';
import 'package:hatucampushub/data/announcement/announcement.dart';
import 'package:hatucampushub/data/class_timetable/class_timetable.dart';
import 'package:hatucampushub/data/core/school_parser.dart';
import 'package:hatucampushub/data/grade_ranking/grade_ranking.dart';
import 'package:hatucampushub/data/lab_timetable/lab_timetable.dart';
import 'package:hatucampushub/data/syllabus/syllabus.dart';

// 夹具来源口径：
// - 结构来自实测响应：/teachingWeek、/Get_sjkbms、/classcxtjList、/annualMajorList、
//   /classList、/classtimetable、/msgCenter，以及 /student/ScoreRanking、
//   /student/additionalPoints、/student/teachingProgress 的无数据边界（字段值均为明显合成占位值）。
// - 结构仅由前端源码推断（未经真实非空响应核对）：/student/getSycurriculum 的非空课程子项（item）、
//   /sys/getYfgggd、/sys/getYfggck。
void main() {
  group('实验课表与周次模式解析', () {
    test('parseTeachingWeeks 与 parseTimeModes（结构来自实测响应，字段为明显合成值）', () {
      final weeks = parseTeachingWeeks({
        'code': '1',
        'Msg': 'success',
        'data': [
          {'week': '1'},
          {'week': '2'},
        ],
      });
      expect(weeks.map((w) => w.week), ['1', '2']);

      final modes = parseTimeModes({
        'code': 1,
        'Msg': 'success',
        'data': [
          {
            'mrms': '1',
            'kbjcmsid': 'TEST-MODE-01',
            'kbjcmsmc': 'TEST-MODE-NAME',
          },
        ],
      });
      expect(modes.single.isDefault, isTrue);
    });

    test('parseLabTimetableWeek（非空课程子项结构仅由前端源码推断，未经真实响应核对）', () {
      final week = parseLabTimetableWeek({
        'code': '1',
        'Msg': 'success',
        'needClassName': '1',
        'needClassRoomNub': '1',
        'data': [
          {
            'week': 6,
            'weekday': '三',
            'bz': '<p>测试实验备注-01</p>',
            'date': [
              {
                'xqmc': '一',
                'mxrq': '2099-01-01',
                'zc': '6',
                'xqid': '1',
                'rq': '01',
              },
            ],
            'courses': [],
            'nodesLst': [],
            'item': [
              [
                {
                  'courseName': 'TEST-LAB-COURSE-A',
                  'ktmc': 'TEST-CLASS-01',
                  'classTime': '30506',
                  'location': 'TEST-ROOM-1',
                  'teacherName': '测试教师甲',
                },
              ],
            ],
          },
        ],
      });
      expect(week, isNotNull);
      expect(week!.week, '6');
      expect(week.remark, '测试实验备注-01');
      expect(week.courses.single.courseName, 'TEST-LAB-COURSE-A');
      expect(week.courses.single.location, 'TEST-ROOM-1');
      expect(week.courses.single.teacherName, '测试教师甲');
      expect(week.courses.single.weekday, 3);
      expect(week.courses.single.periods, '0506');
    });
  });

  group('班级课表解析（结构来自实测响应，字段为明显合成值）', () {
    test('parseClassTimetableFilters、级联下拉与 parseClassTimetableWeek', () {
      final filters = parseClassTimetableFilters({
        'code': '1',
        'Msg': 'success',
        'xnxqdata': [
          {'semesterid': '2099-2100-2', 'semestername': '2099-2100-2'},
        ],
        'sjmsdata': [
          {'mrms': '1', 'kbjcmsid': 'TEST-MODE-01', 'kbjcmsmc': '默认节次模式'},
        ],
        'yxdata': [
          {'academyname': 'TEST-ACADEMY-A', 'academyid': 'TEST-ACAD-01'},
        ],
        'njdata': [
          {'gradeid': '2099', 'gradename': '2099'},
        ],
      });
      expect(filters.defaultTimeModeId, 'TEST-MODE-01');
      expect(filters.academies.single.id, 'TEST-ACAD-01');

      final majors = parseAnnualMajors({
        'code': '1',
        'Msg': 'success',
        'data': [
          {'annumajorId': 'TEST-MAJOR-ID-01', 'annumajorName': 'TEST-MAJOR-A'},
        ],
      });
      expect(majors.single.name, 'TEST-MAJOR-A');

      final classes = parseSchoolClasses({
        'code': '1',
        'Msg': 'success',
        'data': [
          {'className': 'TEST-CLASS-01', 'calssId': 'TEST-CLASS-ID-01'},
        ],
      });
      expect(classes.single.id, 'TEST-CLASS-ID-01');

      final week = parseClassTimetableWeek({
        'code': '1',
        'Msg': 'success',
        'data': [
          {
            'date': [
              {'xqmc': '一', 'mxrq': '2099-01-01', 'zc': '1', 'xqid': '1'},
            ],
            'courses': [
              {
                'buildingName': 'TEST-BUILDING-A',
                'courseName': 'TEST-COURSE-A',
                'teacherName': '测试教师甲',
                'peopleNumber': '999',
                'weekNoteDetail': '01-02节',
                'classroomName': '测试教室-01',
                'weekDay': '2',
                'buttonCode': '0',
                'coursePlanId': 'TEST-PLAN-01',
                'startTime': '08:00',
                'endTIme': '09:40',
                'coursesNote': 1,
              },
            ],
            'nodes': [
              {'nodeName': '第1节', 'nodeNumber': '01'},
            ],
            'topInfo': [
              {
                'semesterId': '2099-2100-2',
                'week': 1,
                'today': '2099-01-01',
                'weekday': '星期一',
                'maxWeek': 18,
              },
            ],
            'remark': '',
          },
        ],
      });
      expect(week, isNotNull);
      expect(week!.week, '1');
      expect(week.courses.single.courseName, 'TEST-COURSE-A');
      expect(week.courses.single.classroomName, '测试教室-01');
      expect(week.courses.single.teacherName, '测试教师甲');
      expect(week.courses.single.endTime, '09:40');
    });
  });

  group('教务公告与消息汇总解析', () {
    test(
      'parseAnnouncements 与 parseAnnouncementDetail（结构仅由前端源码推断，未经真实响应核对）',
      () {
        final list = parseAnnouncements({
          'code': '1',
          'data': [
            {
              'ggid': 'TEST-GG-01',
              'ggbt': 'TEST-NOTICE-TITLE-01',
              'gglbname': 'TEST-NOTICE-CAT',
              'cjr': 'TEST-DEPT-A',
              'ggfbsj': '2099-01-01',
              'isck': '0',
              'sfzd': '1',
            },
          ],
        });
        expect(list.single.title, 'TEST-NOTICE-TITLE-01');
        expect(list.single.pinned, isTrue);
        expect(list.single.unread, isTrue);

        final detail = parseAnnouncementDetail({
          'code': '1',
          'data': [
            {
              'ggbt': 'TEST-NOTICE-TITLE-01',
              'gglbname': 'TEST-NOTICE-CAT',
              'ggfsr': 'TEST-DEPT-A',
              'ggfbsj': '2099-01-01',
              'ggkssj': '2099-01-01',
              'ggjssj': '2099-01-31',
              'ggnr': '<p>测试公告正文-01。</p>',
              'fjname': 'TEST-ATTACH-01.pdf',
            },
          ],
        });
        expect(detail!.bodyText, '测试公告正文-01。');
        expect(detail.attachmentName, 'TEST-ATTACH-01.pdf');
      },
    );

    test('parseMessageCenterSummary 解析 /msgCenter（结构来自实测响应，字段为明显合成值）', () {
      final summary = parseMessageCenterSummary({
        'code': '1',
        'Msg': 'success',
        'gglyNbData': 2,
        'data': [
          {'unReadNum': '3', 'readNum': '5'},
        ],
      });
      expect(summary, isNotNull);
      expect(summary!.unreadCount, '3');
      expect(summary.readCount, '5');
      expect(summary.unreadNoticeCount, '3');
      expect(summary.unreadAnnouncementCount, '2');
    });

    test('实测响应边界：null/空白字符串数组与认证提示', () {
      expect(
        parseGradeRankings({'code': '1', 'Msg': '成功', 'data': null}),
        isEmpty,
      );
      expect(
        parseAdditionalPoints({'code': '1', 'Msg': '成功', 'data': null}),
        isEmpty,
      );
      expect(
        parseSyllabusWeeks({'code': '1', 'Msg': '当前学年学期还没有教学进度!', 'data': ''}),
        isEmpty,
      );
      expect(SchoolParser.isAuthenticationMessage('未授权访问'), isTrue);
    });
  });
}
