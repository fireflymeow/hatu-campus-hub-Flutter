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
  });

  test('listSupportedAbis 按原生顺序返回有效 ABI 字符串', () async {
    mockChannel((call) async {
      expect(call.method, 'listSupportedAbis');
      return const <Object?>['arm64-v8a', 'armeabi-v7a', 42, ' ', 'x86_64'];
    });

    final abis = await NativeBridge.listSupportedAbis();
    expect(abis, ['arm64-v8a', 'armeabi-v7a', 'x86_64']);
    expect(() => abis.add('x86'), throwsUnsupportedError);
  });

  test('listSupportedAbis 在非 Android 平台直接返回空列表', () async {
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    mockChannel((_) async => throw StateError('不应访问原生通道'));

    expect(await NativeBridge.listSupportedAbis(), isEmpty);
  });

  test('listSupportedAbis 在通道异常时安全回退空列表', () async {
    mockChannel((_) async {
      throw PlatformException(code: 'native_bridge_error');
    });

    expect(await NativeBridge.listSupportedAbis(), isEmpty);
  });

  test('listSupportedAbis 在通道缺失时安全回退空列表', () async {
    messenger.setMockMethodCallHandler(nativeBridgeChannel, null);

    expect(await NativeBridge.listSupportedAbis(), isEmpty);
  });

  test('getDeviceDiagnostics 仅保留白名单设备字段', () async {
    mockChannel((call) async {
      expect(call.method, 'getDeviceDiagnostics');
      return const <String, Object?>{
        'manufacturer': ' Google ',
        'brand': 'google',
        'model': 'Pixel 8',
        'release': '15',
        'sdkInt': 35,
        'supportedAbis': <Object?>['arm64-v8a', 42, 'x86_64'],
        'fingerprint': 'must-not-export',
        'serial': 'must-not-export',
      };
    });

    final diagnostics = await NativeBridge.getDeviceDiagnostics();

    expect(diagnostics, {
      'manufacturer': 'Google',
      'brand': 'google',
      'model': 'Pixel 8',
      'release': '15',
      'sdkInt': 35,
      'supportedAbis': ['arm64-v8a', 'x86_64'],
    });
    expect(diagnostics, isNot(contains('fingerprint')));
    expect(diagnostics, isNot(contains('serial')));
    expect(
      () => (diagnostics['supportedAbis']! as List).add('x86'),
      throwsUnsupportedError,
    );
  });

  test('getDeviceDiagnostics 在通道异常时安全回退空表', () async {
    mockChannel((_) async {
      throw PlatformException(code: 'native_bridge_error');
    });

    expect(await NativeBridge.getDeviceDiagnostics(), isEmpty);
  });
}
