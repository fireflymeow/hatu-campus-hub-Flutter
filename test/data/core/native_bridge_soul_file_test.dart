import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hatucampushub/data/core/native_bridge.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

  void mockChannel(Future<Object?> Function(MethodCall call) handler) {
    messenger.setMockMethodCallHandler(nativeBridgeChannel, handler);
    addTearDown(
      () => messenger.setMockMethodCallHandler(nativeBridgeChannel, null),
    );
  }

  setUp(() {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
  });

  tearDown(() {
    debugDefaultTargetPlatformOverride = null;
    NativeBridge.resetTestOverrides();
  });

  test('pickSoulFile 返回原生下发的 Markdown 正文', () async {
    mockChannel((call) async {
      expect(call.method, 'pickSoulFile');
      expect(call.arguments, isNull);
      return '# SOUL\n\n温和的校园助手。';
    });

    expect(await NativeBridge.pickSoulFile(), '# SOUL\n\n温和的校园助手。');
  });

  test('pickSoulFile 在用户取消时返回 null', () async {
    mockChannel((_) async => null);

    expect(await NativeBridge.pickSoulFile(), isNull);
  });

  test('pickSoulFile 让原生无效文件错误透传，与取消可区分', () async {
    mockChannel((_) async {
      throw PlatformException(code: 'not_markdown');
    });

    await expectLater(
      NativeBridge.pickSoulFile(),
      throwsA(
        isA<PlatformException>().having(
          (error) => error.code,
          'code',
          'not_markdown',
        ),
      ),
    );
  });

  test('pickSoulFile 测试 override 优先于原生通道', () async {
    mockChannel((_) async => throw StateError('不应访问原生通道'));
    NativeBridge.pickSoulFileOverride = () async => '# 覆盖的人设';

    expect(await NativeBridge.pickSoulFile(), '# 覆盖的人设');
  });

  test('pickSoulFile 在非 Android 平台直接返回 null', () async {
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    mockChannel((_) async => throw StateError('不应访问原生通道'));

    expect(await NativeBridge.pickSoulFile(), isNull);
  });
}
