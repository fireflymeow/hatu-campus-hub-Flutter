import 'package:flutter_test/flutter_test.dart';
import 'package:hatucampushub/data/status_alerts/status_alerts.dart';
import 'package:hatucampushub/data/student_status/student_status.dart';

// 夹具来源口径：
// - 结构来自实测响应：/student/xsXjxx_ck、/student/statueWaring、
//   /student/statueAlienation、/student/alinationDetail（字段值均为明显合成占位值）。
// - 结构仅由前端源码推断（未经真实非空响应核对）：/student/warningDetail。
void main() {
  group('学籍信息解析器（结构来自实测响应，字段为明显合成值）', () {
    test('解析 /student/xsXjxx_ck 学籍档案', () {
      final roll = parseStudentRollInfo({
        'code': '1',
        'Msg': '操作成功',
        'data': [
          {
            'csrq': 'TEST-BIRTH-0001',
            'jx0301zxjhid': '',
            'mz': '测试民族-A',
            'zyfx': '',
            'zymc': 'TEST-MAJOR-A',
            'xm': '测试学生甲',
            'xb': '测试性别-A',
            'yx': 'TEST-ACADEMY-A',
            'xh': 'TEST-STU-0001',
            'sfzjh': 'TEST-ID-0001',
            'bj': 'TEST-CLASS-01',
            'jx01ndid': 'TEST-NDID-0001',
          },
        ],
      });
      expect(roll, isNotNull);
      expect(roll!.studentId, 'TEST-STU-0001');
      expect(roll.name, '测试学生甲');
      expect(roll.birthday, 'TEST-BIRTH-0001');
      expect(roll.ethnicity, '测试民族-A');
      expect(roll.major, 'TEST-MAJOR-A');
      expect(roll.idNumber, 'TEST-ID-0001');
    });

    test('maskSensitiveIdentifier 对高敏感证件号按前 3 后 4 规则掩码', () {
      expect(maskSensitiveIdentifier(''), '');
      expect(maskSensitiveIdentifier('   '), '');
      expect(maskSensitiveIdentifier('A'), '*');
      expect(maskSensitiveIdentifier('AB'), '**');
      expect(maskSensitiveIdentifier('ABC12'), 'A***2');
      expect(maskSensitiveIdentifier('TEST-ID-0001'), 'TES*****0001');
      expect(
        maskSensitiveIdentifier('  ABC00000000000WXYZ  '),
        'ABC***********WXYZ',
      );
      expect(maskSensitiveIdentifier('TESTPHONE01'), 'TES****NE01');
    });
  });

  group('学籍预警与学籍异动解析器', () {
    test('解析 /student/statueWaring 预警列表（结构来自实测响应，字段为明显合成值）', () {
      final warnings = parseStatusWarnings({
        'code': '1',
        'Msg': 'success',
        'data': [
          {
            'warningName': 'TEST-WARNING-A',
            'semester': '2099-2100-1',
            'majorName': 'TEST-MAJOR-A',
            'tjsj': '',
            'tjzdname': '测试条件说明-01',
            'warningId': 'TEST-WARN-ID-01',
            'resultName': '<span>测试预警结果-01</span>',
          },
        ],
      });
      expect(warnings.single.warningId, 'TEST-WARN-ID-01');
      expect(warnings.single.resultName, '测试预警结果-01');
      expect(warnings.single.majorName, 'TEST-MAJOR-A');
    });

    test('解析 /student/warningDetail 预警详情（结构仅由前端源码推断，未经真实响应核对）', () {
      final detail = parseStatusWarningDetail({
        'code': '1',
        'Msg': 'success',
        'data': [
          {
            'warningName': 'TEST-WARNING-B',
            'semester': '2099-2100-1',
            'majorName': 'TEST-MAJOR-A',
            'resultName': '<p>测试预警详情-01</p>',
          },
        ],
      });
      expect(detail, isNotNull);
      expect(detail!.warningName, 'TEST-WARNING-B');
      expect(detail.resultName, '测试预警详情-01');
    });

    test('解析 /student/statueAlienation 与 /student/alinationDetail（结构来自实测响应，字段为明显合成值）', () {
      final list = parseStatusAlienations({
        'code': '1',
        'Msg': 'success',
        'data': [
          {
            'alienationType': 'TEST-ALIEN-TYPE-A',
            'semesterName': '2099-2100-1',
            'alienationId': 'TEST-ALIEN-ID-01',
            'auditState': '通过',
          },
        ],
      });
      expect(list.single.alienationType, 'TEST-ALIEN-TYPE-A');
      expect(isAlienationApproved(list.single), isTrue);

      final detail = parseStatusAlienationDetail({
        'code': '1',
        'Msg': 'success',
        'data': [
          {
            'oldMajor': 'TEST-OLD-MAJOR',
            'semesterName': '2099-2100-1',
            'newAcademy': 'TEST-NEW-ACADEMY',
            'newMajor': 'TEST-NEW-MAJOR',
            'oldInschoolStatue': 'TEST-STATUS-IN-1',
            'alienationType': 'TEST-ALIEN-TYPE-A',
            'oldAcademy': 'TEST-OLD-ACADEMY',
            'newClass': 'TEST-NEW-CLASS-01',
            'newStudentStatue': 'TEST-STATUS-REG-2',
            'newInschoolStatue': 'TEST-STATUS-IN-2',
            'alienatioReason': '测试异动原因-01',
            'oldStudent|Statue': 'TEST-STATUS-REG-1',
            'oldClass': '',
            'alienationId': 'TEST-ALIEN-ID-01',
          },
        ],
      });
      expect(detail, isNotNull);
      expect(detail!.reason, '测试异动原因-01');
      expect(detail.oldStudentStatus, 'TEST-STATUS-REG-1');
      expect(detail.newMajor, 'TEST-NEW-MAJOR');
      expect(detail.oldClass, isEmpty);
    });
  });
}
