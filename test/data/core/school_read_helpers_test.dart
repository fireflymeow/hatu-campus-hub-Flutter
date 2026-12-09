import 'package:flutter_test/flutter_test.dart';
import 'package:hatucampushub/data/core/school_errors.dart';
import 'package:hatucampushub/data/core/school_read_helpers.dart';

void main() {
  group('readOptionalArray 严格边界校验', () {
    test('允许 null、空串、纯空白字符串与合法数组', () {
      expect(readOptionalArray({'code': '1', 'data': null}), isEmpty);
      expect(readOptionalArray({'code': '1', 'data': ''}), isEmpty);
      expect(readOptionalArray({'code': '1', 'data': '   \t\n  '}), isEmpty);
      expect(
        readOptionalArray({
          'code': '1',
          'data': [
            {'k': 'v'},
          ],
        }),
        [
          {'k': 'v'},
        ],
      );
    });

    test('拒绝非空白字符串与其他非数组类型并抛出 incomplete', () {
      for (final invalid in const <Object?>[
        'invalid',
        '[]',
        'null',
        '暂无数据',
        123,
        true,
        <String, Object?>{'a': 1},
      ]) {
        expect(
          () => readOptionalArray({'code': '1', 'data': invalid}),
          throwsA(
            isA<SchoolResponseException>().having(
              (e) => e.problem,
              'problem',
              SchoolResponseProblem.incomplete,
            ),
          ),
          reason: 'data=$invalid',
        );
      }
    });

    test('非成功状态按既定规则抛出认证或不可用异常', () {
      expect(
        () => readOptionalArray({'code': '0', 'Msg': '请重新登录'}),
        throwsA(isA<SchoolAuthenticationException>()),
      );
      expect(
        () => readOptionalArray({'code': '0', 'Msg': '系统维护中'}),
        throwsA(
          isA<SchoolResponseException>().having(
            (e) => e.problem,
            'problem',
            SchoolResponseProblem.unavailable,
          ),
        ),
      );
    });
  });
}
