import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

const _kotlin = 'android/app/src/main/kotlin/com/fireflyneko/hatucampushub';

String _section(String path, String start, String end) {
  final source = File(path).readAsStringSync().replaceAll('\r\n', '\n');
  final from = source.indexOf(start);
  expect(from, isNonNegative, reason: '$path 缺少 $start');
  final to = source.indexOf(end, from + start.length);
  expect(to, greaterThan(from), reason: '$path 缺少 $end');
  return source.substring(from, to);
}

void main() {
  test('安全存储在后台执行，每个出错分支回主线程后立即返回', () {
    final channel = _section(
      '$_kotlin/MainActivity.kt',
      'internal fun registerSecureStorageChannel',
      'private fun keySecurityLevel',
    );
    expect(channel, contains('Handler(Looper.getMainLooper())'));
    expect(channel, contains('messenger.makeBackgroundTaskQueue()'));
    for (final code in [
      'missing_namespace',
      'invalid_namespace',
      'secure_storage_failure',
    ]) {
      expect(
        channel,
        contains(
          'main.post { result.error("$code", null, null) }\n            return@setMethodCallHandler',
        ),
      );
    }
    expect('result.'.allMatches(channel), hasLength(5));
    final work = _section(
      '$_kotlin/MainActivity.kt',
      'val value: Any? = try',
      'catch (_: Exception)',
    );
    expect(work, isNot(contains('main.post')));
    expect(work, contains('.exists()'));
    expect(work, contains('keySecurityLevel(context, namespace)'));
    expect(work, contains('prefs.edit().commit()'));
    expect(
      channel,
      contains(
        'main.post {\n            if (value == null) result.notImplemented() else result.success(value)',
      ),
    );
  });

  test('空 PNG 仅回送失败，非空才进入保存流程', () {
    final png = _section(
      '$_kotlin/NativeBridgeHost.kt',
      '"savePngFile" ->',
      '"listSystemFonts" ->',
    );
    expect(
      png.replaceAll(RegExp(r'\s+'), ' '),
      contains(
        'if (bytes == null || bytes.isEmpty()) { main.post { result.success(false) } } '
        'else { main.post { startSaveFile(fileName, "image/png", bytes, result) } }',
      ),
    );
    expect('result.'.allMatches(png), hasLength(1));
    expect('startSaveFile('.allMatches(png), hasLength(1));
  });

  test('正式发布禁止调试签名，测试入口须显式启用并标注用途', () {
    const option = 'ORG_GRADLE_PROJECT_allowDebugReleaseSigning';
    final release = File('.github/workflows/release.yml').readAsStringSync();
    final nightly = File('.github/workflows/nightly-apk.yml')
        .readAsStringSync();
    final gradle = File('android/app/build.gradle.kts').readAsStringSync();
    expect(release, isNot(contains('allowDebugReleaseSigning')));
    expect(release, contains('ANDROID_KEYSTORE_BASE64'));
    expect(release, contains('verify --print-certs'));
    expect(nightly, contains("$option: 'true'"));
    expect(nightly, contains('调试签名仅供测试'));
    expect(
      gradle,
      contains('if (!hasReleaseSigning && !allowDebugReleaseSigning)'),
    );
    expect(gradle, contains('else if (allowDebugReleaseSigning)'));
    for (final path in ['tool/workflow_common.ps1', 'tool/release_build.ps1']) {
      expect(
        File(path).readAsStringSync(),
        contains('Invoke-HatuTestSigning '),
      );
    }
  });
}
