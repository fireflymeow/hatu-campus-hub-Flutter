import 'package:flutter_test/flutter_test.dart';
import 'package:hatucampushub/data/core/school_endpoints.dart';

void main() {
  group('SchoolEndpoints.checkFeature 参数白名单校验', () {
    test('放行全部合法端点与合法参数组合', () {
      expect(
        () => SchoolEndpoints.checkFeature('/student/my', const {}),
        returnsNormally,
      );
      expect(
        () => SchoolEndpoints.checkFeature('/getzzdzdb', const {
          'table': 'zzdjslx',
        }),
        returnsNormally,
      );
      expect(
        () => SchoolEndpoints.checkFeature('/student/termGPA', const {
          'semester': '2025-2026-2',
          'type': '1',
        }),
        returnsNormally,
      );
      expect(
        () => SchoolEndpoints.checkFeature('/student/termGPA', const {
          'semester': '',
          'type': '',
        }),
        returnsNormally,
      );
      expect(
        () => SchoolEndpoints.checkFeature('/student/statueWaring', const {
          'isCurrent': '0',
        }),
        returnsNormally,
      );
      expect(
        () => SchoolEndpoints.checkFeature('/student/warningDetail', const {
          'warningId': 'warn_01-abc',
          'dxid': '',
        }),
        returnsNormally,
      );
      expect(
        () => SchoolEndpoints.checkFeature('/student/alinationDetail', const {
          'alienationId': 'A001_test-2',
        }),
        returnsNormally,
      );
      expect(
        () => SchoolEndpoints.checkFeature('/student/teachingCourse', const {
          'semester': '2025-2026-1',
        }),
        returnsNormally,
      );
      expect(
        () => SchoolEndpoints.checkFeature('/student/teachingMaterial', const {
          'semester': '2099-2100-2',
          'nameOrAuthor': '',
          'courseName': 'TEST-COURSE-A（一）',
        }),
        returnsNormally,
      );
      expect(
        () => SchoolEndpoints.checkFeature('/annualMajorList', const {
          'academyId': '1001',
          'grade': '2024',
        }),
        returnsNormally,
      );
      expect(
        () => SchoolEndpoints.checkFeature('/classList', const {
          'academyId': '1001',
          'gradeId': '2024',
          'majorId': 'M_01',
        }),
        returnsNormally,
      );
      expect(
        () => SchoolEndpoints.checkFeature('/classtimetable', const {
          'classid': 'C_2401',
          'week': '12',
          'kbjcmsid': 'MODE_DEFAULT',
          'semesterid': '2025-2026-2',
        }),
        returnsNormally,
      );
      expect(
        () => SchoolEndpoints.checkFeature('/sys/getYfggck', const {
          'ggid': 'gg_001',
        }),
        returnsNormally,
      );
      for (final validNode in [
        'M',
        'A',
        'E',
        'allday',
        '11',
        '12',
        '910',
        '1012',
        '130',
      ]) {
        expect(
          () => SchoolEndpoints.checkFeature('/student/getIdleClassroom', {
            'date': '2024-02-29',
            'nodeId': validNode,
            'campusId': '',
            'buildingId': '',
          }),
          returnsNormally,
          reason: 'nodeId=$validNode',
        );
      }
      expect(
        () => SchoolEndpoints.checkFeature('/selectReviewer', const {
          'jsbh': 'TEST-ROOM-01',
          'ywcode': '007',
          'ywid': '',
        }),
        returnsNormally,
      );
    });

    test('拒绝未知端点与未知参数', () {
      expect(
        () => SchoolEndpoints.checkFeature('/student/unknown', const {}),
        throwsArgumentError,
      );
      expect(
        () => SchoolEndpoints.checkFeature('/student/my', const {'foo': 'bar'}),
        throwsArgumentError,
      );
      expect(
        () =>
            SchoolEndpoints.checkFeature('/semesterList', const {'page': '1'}),
        throwsArgumentError,
      );
      expect(
        () => SchoolEndpoints.checkFeature('/student/alinationDetail', const {
          'alienationId': 'A001',
          'extra': '1',
        }),
        throwsArgumentError,
      );
      expect(
        () => SchoolEndpoints.checkFeature('/getzzdzdb', const {
          'table': 'zzdjslx',
          'extra': '1',
        }),
        throwsArgumentError,
      );
    });

    test('拒绝缺少必填参数的请求', () {
      expect(
        () => SchoolEndpoints.checkFeature('/getzzdzdb', const {}),
        throwsArgumentError,
      );
      expect(
        () => SchoolEndpoints.checkFeature('/student/statueWaring', const {}),
        throwsArgumentError,
      );
      expect(
        () => SchoolEndpoints.checkFeature('/student/warningDetail', const {
          'dxid': 'd1',
        }),
        throwsArgumentError,
      );
      expect(
        () =>
            SchoolEndpoints.checkFeature('/student/alinationDetail', const {}),
        throwsArgumentError,
      );
      expect(
        () => SchoolEndpoints.checkFeature('/student/teachingCourse', const {}),
        throwsArgumentError,
      );
      expect(
        () => SchoolEndpoints.checkFeature('/annualMajorList', const {
          'academyId': '1001',
        }),
        throwsArgumentError,
      );
      expect(
        () => SchoolEndpoints.checkFeature('/classList', const {
          'academyId': '1001',
          'gradeId': '2024',
        }),
        throwsArgumentError,
      );
      expect(
        () => SchoolEndpoints.checkFeature('/classtimetable', const {
          'week': '1',
        }),
        throwsArgumentError,
      );
      expect(
        () => SchoolEndpoints.checkFeature('/sys/getYfggck', const {}),
        throwsArgumentError,
      );
      expect(
        () => SchoolEndpoints.checkFeature('/student/getIdleClassroom', const {
          'nodeId': '12',
        }),
        throwsArgumentError,
      );
      expect(
        () => SchoolEndpoints.checkFeature('/student/getIdleClassroom', const {
          'date': '2026-04-06',
        }),
        throwsArgumentError,
      );
      expect(
        () => SchoolEndpoints.checkFeature('/selectReviewer', const {
          'ywcode': '007',
        }),
        throwsArgumentError,
      );
      expect(
        () => SchoolEndpoints.checkFeature('/selectReviewer', const {
          'jsbh': 'TEST-ROOM-01',
        }),
        throwsArgumentError,
      );
    });

    test('拒绝非法参数值（非安全 ASCII ID、非法学期、越界周次与非法枚举）', () {
      // ID 为空或含非法字符
      for (final badId in ['', 'id with space', '../etc', 'id&x=1', '中文ID']) {
        expect(
          () => SchoolEndpoints.checkFeature('/sys/getYfggck', {'ggid': badId}),
          throwsArgumentError,
          reason: 'ggid=$badId',
        );
        expect(
          () => SchoolEndpoints.checkFeature('/student/alinationDetail', {
            'alienationId': badId,
          }),
          throwsArgumentError,
          reason: 'alienationId=$badId',
        );
      }

      // 学期格式非法
      for (final badSemester in ['2025', '2025-2026', '2025/2026/1', '历史']) {
        expect(
          () => SchoolEndpoints.checkFeature('/student/teachingCourse', {
            'semester': badSemester,
          }),
          throwsArgumentError,
          reason: 'semester=$badSemester',
        );
        expect(
          () => SchoolEndpoints.checkFeature('/student/ScoreRanking', {
            'xnxq01id': badSemester,
          }),
          throwsArgumentError,
          reason: 'xnxq01id=$badSemester',
        );
      }
      // 必填学期不允许为空
      expect(
        () => SchoolEndpoints.checkFeature('/student/teachingCourse', const {
          'semester': '',
        }),
        throwsArgumentError,
      );

      // 周次非法或越界
      for (final badWeek in ['0', '61', '-1', 'abc']) {
        expect(
          () => SchoolEndpoints.checkFeature('/classtimetable', {
            'classid': 'C01',
            'week': badWeek,
          }),
          throwsArgumentError,
          reason: 'week=$badWeek',
        );
      }

      // 枚举与常量值非法
      expect(
        () => SchoolEndpoints.checkFeature('/getzzdzdb', const {
          'table': 'other',
        }),
        throwsArgumentError,
      );
      expect(
        () => SchoolEndpoints.checkFeature('/student/statueWaring', const {
          'isCurrent': '2',
        }),
        throwsArgumentError,
      );
      expect(
        () =>
            SchoolEndpoints.checkFeature('/noticeList', const {'msgType': '3'}),
        throwsArgumentError,
      );
      expect(
        () => SchoolEndpoints.checkFeature('/student/termGPA', const {
          'type': '9',
        }),
        throwsArgumentError,
      );
      expect(
        () => SchoolEndpoints.checkFeature('/student/teachingMaterial', const {
          'courseName': 'bad\nline',
        }),
        throwsArgumentError,
      );

      // 真实日期校验：拒绝不存在的公历日期与非 YYYY-MM-DD 格式
      for (final badDate in [
        '',
        '2026-99-99',
        '2026-02-29',
        '2026-04-31',
        '2026-00-10',
        '2026-13-01',
        '2026-04-00',
        '0000-01-01',
        '2026-4-6',
      ]) {
        expect(
          () => SchoolEndpoints.checkFeature('/student/getIdleClassroom', {
            'date': badDate,
            'nodeId': '12',
          }),
          throwsArgumentError,
          reason: 'date=$badDate',
        );
      }

      // 节次编码校验：拒绝 0000/9999、前导零、倒序与越界节次
      for (final badNode in [
        '',
        '0',
        '1',
        '00',
        '0000',
        '0102',
        '100',
        '102',
        '53',
        '131',
        '3131',
        '9999',
        '12345',
        'noon',
      ]) {
        expect(
          () => SchoolEndpoints.checkFeature('/student/getIdleClassroom', {
            'date': '2026-04-06',
            'nodeId': badNode,
          }),
          throwsArgumentError,
          reason: 'nodeId=$badNode',
        );
      }
    });
  });
}
