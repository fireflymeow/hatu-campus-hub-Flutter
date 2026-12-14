import 'package:flutter_test/flutter_test.dart';
import 'package:hatucampushub/data/diagnostics/diagnostic_redactor.dart';

void main() {
  group('redactText', () {
    test('遮蔽认证头、Cookie 与常见键值凭据', () {
      final redacted = redactText(
        'Authorization: Bearer abc.def.ghi\n'
        'Cookie: sid=secret-cookie\n'
        'apiKey=abc123 x-api-key: xyz-secret access_token=tok-secret '
        'refresh_token=ref-secret password=pw-secret',
      );

      expect(redacted, contains('Authorization: Bearer <redacted>'));
      expect(redacted, contains('Cookie: <redacted>'));
      expect(redacted, contains('apiKey=<redacted>'));
      expect(redacted, contains('x-api-key: <redacted>'));
      expect(redacted, contains('access_token=<redacted>'));
      expect(redacted, contains('refresh_token=<redacted>'));
      expect(redacted, contains('password=<redacted>'));
      for (final secret in [
        'abc.def.ghi',
        'secret-cookie',
        'abc123',
        'xyz-secret',
        'tok-secret',
        'ref-secret',
        'pw-secret',
      ]) {
        expect(redacted, isNot(contains(secret)));
      }
    });

    test('遮蔽带下划线前缀的环境变量、无前缀认证头及更多 Android 路径', () {
      final redacted = redactText(
        'OPENAI_API_KEY=sk_env_123 GITHUB_TOKEN=gh_env_456 MYSECRET=sec_789\n'
        'Authorization: raw-auth-val\n'
        'Proxy-Authorization: proxy-auth-val\n'
        '/data/data/com.fireflyneko.hatucampushub/files/db.sqlite /sdcard/Download/a.txt',
      );

      for (final leaked in [
        'sk_env_123',
        'gh_env_456',
        'sec_789',
        'raw-auth-val',
        'proxy-auth-val',
        'com.fireflyneko.hatucampushub',
        '/sdcard/Download/a.txt',
      ]) {
        expect(redacted, isNot(contains(leaked)));
      }
      expect(redacted, contains('Authorization: <redacted>'));
      expect(redacted, contains('Proxy-Authorization: <redacted>'));
      expect(redacted, contains('<redacted-path>'));
    });

    test('遮蔽 JSON 字符串内非引号敏感键值且保持幂等与校验通过', () {
      const raw =
          '{"token": 12345, "api_key": 9988, "authorization": true, "accountKey": 42}';
      final redacted = redactText(raw);

      expect(redacted, isNot(contains('12345')));
      expect(redacted, isNot(contains('9988')));
      expect(redacted, contains('"token": "<redacted>"'));
      expect(redacted, contains('"api_key": "<redacted>"'));
      expect(redacted, contains('"authorization": "<redacted>"'));
      expect(redacted, contains('"accountKey": 42'));
      expect(redactText(redacted), redacted);
      expect(
        () => assertNoSensitivePayload({'payload': redacted}),
        returnsNormally,
      );
    });

    test('遮蔽常见供应商 token 与 JWT', () {
      const jwt = 'eyJhbGciOiJIUzI1NiJ9.eyJzdWIiOiIxMjM0NTY3ODkwIn0.signature';
      final redacted = redactText(
        'sk-testsecret sk-proj-abcdef sk-ant-abcdef github_pat_abc123 '
        'ghp_abc123 AIzaSyAbcdef123 ya29.a0AfH6SMBabc $jwt',
      );

      expect(redacted, isNot(contains('sk-testsecret')));
      expect(redacted, isNot(contains('sk-proj-abcdef')));
      expect(redacted, isNot(contains('sk-ant-abcdef')));
      expect(redacted, isNot(contains('github_pat_abc123')));
      expect(redacted, isNot(contains('ghp_abc123')));
      expect(redacted, isNot(contains('AIzaSyAbcdef123')));
      expect(redacted, isNot(contains('ya29.a0AfH6SMBabc')));
      expect(redacted, isNot(contains(jwt)));
      expect(redacted, contains('<redacted-token>'));
    });

    test('遮蔽邮箱、手机号、身份证与疑似学号', () {
      final redacted = redactText(
        'email student@example.com phone 13812345678 '
        'id 11010119900307888X student 2023123456',
      );

      expect(redacted, contains('<redacted-email>'));
      expect(redacted, contains('<redacted-phone>'));
      expect(redacted, contains('<redacted-id-card>'));
      expect(redacted, contains('<redacted-student-id>'));
      expect(redacted, isNot(contains('student@example.com')));
      expect(redacted, isNot(contains('13812345678')));
      expect(redacted, isNot(contains('11010119900307888X')));
      expect(redacted, isNot(contains('2023123456')));
    });

    test('遮蔽 Windows、macOS、Linux 与 Android 本地用户路径', () {
      final redacted = redactText(
        'C:\\'
        'Users\\Alice\\secret.txt '
        '/Users/'
        'alice/Library/config '
        '/home/bob/.config/app '
        '/data/user/0/com.example/files/x '
        '/storage/emulated/0/Download/x',
      );

      expect(redacted, isNot(contains('Alice')));
      expect(redacted, isNot(contains('alice')));
      expect(redacted, isNot(contains('bob')));
      expect(redacted, isNot(contains('com.example')));
      expect(redacted, isNot(contains('Download')));
      expect(redacted, contains('<redacted-path>'));
    });

    test('遮蔽带 userinfo 的 URL 与敏感 query 参数', () {
      final redacted = redactText(
        'https://user:pass@example.com/private '
        'https://example.com/callback?access_token=abc123&ok=1',
      );

      expect(redacted, contains('<redacted-url>'));
      expect(redacted, isNot(contains('user:pass')));
      expect(redacted, isNot(contains('abc123')));
      expect(redacted, contains('ok=1'));
    });

    test('重复执行保持幂等且不残留敏感内容', () {
      final once = redactText('Bearer abc123 13812345678');
      final twice = redactText(once);

      expect(twice, once);
      expect(() => assertNoSensitivePayload({'safe': once}), returnsNormally);
    });
  });

  group('assertNoSensitivePayload', () {
    test('接受仅含 JSON 标量、数组与字符串键对象的安全载荷', () {
      expect(
        () => assertNoSensitivePayload({
          'schemaVersion': 1,
          'enabled': true,
          'nullable': null,
          'device': {'manufacturer': 'Google', 'sdkInt': 35},
          'events': [
            {'code': 'network_error', 'statusCode': 503},
          ],
        }),
        returnsNormally,
      );
    });

    test('递归拒绝残留的敏感字符串', () {
      final payloads = [
        {
          'nested': ['Bearer abc123'],
        },
        {
          'nested': {'phone': '13812345678'},
        },
        {
          'nested': {
            'path':
                'C:\\'
                'Users\\Alice\\secret.txt',
          },
        },
        {
          'nested': {'token': 'sk-testsecret'},
        },
        {'header': 'Authorization: Token raw-secret-value'},
        {'header': 'Proxy-Authorization: Custom proxy-secret'},
        {'rawJson': '{"token": 12345}'},
        {'rawJson': '{"authorization": 9999}'},
        {'rawJson': '{"api_key": true}'},
      ];

      for (final payload in payloads) {
        expect(
          () => assertNoSensitivePayload(payload),
          throwsA(isA<DiagnosticRedactionException>()),
        );
      }
      expect(
        () => assertNoSensitivePayload({
          'header': 'Authorization: <redacted>',
          'proxyHeader': 'Proxy-Authorization: <redacted>',
          'bearerHeader': 'Authorization: Bearer <redacted>',
          'rawJson': '{"token": "<redacted>", "accountKey": 42}',
        }),
        returnsNormally,
      );
    });

    test('拒绝敏感键名，即使值本身看似普通字符串', () {
      for (final key in [
        'apiKey',
        'access_token',
        'Authorization',
        'password',
      ]) {
        expect(
          () => assertNoSensitivePayload({key: 'ordinary-value'}),
          throwsA(isA<DiagnosticRedactionException>()),
        );
      }
    });

    test('拒绝非字符串键、非 JSON 对象与疑似长数字标量', () {
      expect(
        () => assertNoSensitivePayload({1: 'safe'}),
        throwsA(isA<DiagnosticRedactionException>()),
      );
      expect(
        () => assertNoSensitivePayload({'object': Object()}),
        throwsA(isA<DiagnosticRedactionException>()),
      );
      expect(
        () => assertNoSensitivePayload({'timestampMillis': 1767225600000}),
        throwsA(isA<DiagnosticRedactionException>()),
      );
    });
  });
}
