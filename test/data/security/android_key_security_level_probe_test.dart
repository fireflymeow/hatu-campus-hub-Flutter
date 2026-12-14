import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hatucampushub/data/security/android_key_security_level_probe.dart';
import 'package:hatucampushub/data/security/credential_vault.dart';
import 'package:hatucampushub/data/security/password_protection.dart';
import 'package:hatucampushub/data/security/secure_secret_store.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const plugin = MethodChannel('plugins.it_nomads.com/flutter_secure_storage');
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  const probe = AndroidKeySecurityLevelProbe();

  setUp(() => debugDefaultTargetPlatformOverride = TargetPlatform.android);
  tearDown(() {
    debugDefaultTargetPlatformOverride = null;
    messenger.setMockMethodCallHandler(plugin, null);
    messenger.setMockMethodCallHandler(secureStorageChannel, null);
  });

  test('仅 debug 标记软件或未确认的密钥为可保存的 debug 软件保护', () {
    const levels = {
      'strongBox': (KeySecurityLevel.strongBox, KeySecurityLevel.strongBox),
      'tee': (KeySecurityLevel.tee, KeySecurityLevel.tee),
      'legacyHardware': (
        KeySecurityLevel.legacyHardware,
        KeySecurityLevel.legacyHardware,
      ),
      'software': (KeySecurityLevel.debugSoftware, KeySecurityLevel.software),
      'unknownSecure': (
        KeySecurityLevel.debugSoftware,
        KeySecurityLevel.unverified,
      ),
      'unknown': (KeySecurityLevel.debugSoftware, KeySecurityLevel.unverified),
      'debuggerAttached': (
        KeySecurityLevel.unverified,
        KeySecurityLevel.unverified,
      ),
      'missing': (KeySecurityLevel.notSaved, KeySecurityLevel.notSaved),
      null: (KeySecurityLevel.unavailable, KeySecurityLevel.unavailable),
      'unexpected': (
        KeySecurityLevel.unavailable,
        KeySecurityLevel.unavailable,
      ),
    };
    for (final MapEntry(key: raw, value: (debug, release)) in levels.entries) {
      expect(
        AndroidKeySecurityLevelProbe.mapLevel(raw, debug: true, create: false),
        debug,
      );
      expect(
        AndroidKeySecurityLevelProbe.mapLevel(raw, debug: false, create: false),
        release,
      );
    }
    expect(
      AndroidKeySecurityLevelProbe.mapLevel(
        'missing',
        debug: true,
        create: true,
      ),
      KeySecurityLevel.unavailable,
    );
    expect(KeySecurityLevel.debugSoftware.canSavePassword, isTrue);
    expect(KeySecurityLevel.software.canSavePassword, isFalse);
    expect(KeySecurityLevel.unverified.canSavePassword, isFalse);
    expect(
      AndroidKeySecurityLevelProbe.fallbackOnError(debug: true),
      KeySecurityLevel.unavailable,
    );
    expect(
      AndroidKeySecurityLevelProbe.fallbackOnError(debug: false),
      KeySecurityLevel.unverified,
    );
  });

  test('原生返回 debuggerAttached 时降级为 unverified 并拒绝保存密码', () async {
    messenger.setMockMethodCallHandler(plugin, (_) async => false);
    messenger.setMockMethodCallHandler(
      secureStorageChannel,
      (_) async => 'debuggerAttached',
    );
    expect(
      await probe.levelFor(SecretPurpose.schoolPassword, create: false),
      KeySecurityLevel.unverified,
    );
    expect(
      await probe.levelFor(SecretPurpose.schoolPassword, create: true),
      KeySecurityLevel.unverified,
    );
    expect(await CredentialVault().save('synthetic', 'value'), isFalse);
  });

  test('按用途查询，只有 create 为 true 才先初始化插件', () async {
    final calls = <String>[];
    messenger.setMockMethodCallHandler(plugin, (call) async {
      calls.add(call.method);
      expect(call.arguments['key'], 'envelope');
      final options = call.arguments['options'] as Map;
      expect(
        options['storageNamespace'],
        SecretPurpose.homeworkVault.namespace,
      );
      expect(
        options['keyCipherAlgorithm'],
        'RSA_ECB_OAEPwithSHA_256andMGF1Padding',
      );
      expect(options['migrateOnAlgorithmChange'], 'false');
      return false;
    });
    messenger.setMockMethodCallHandler(secureStorageChannel, (call) async {
      calls.add(call.method);
      expect(call.arguments, SecretPurpose.homeworkVault.namespace);
      return 'software';
    });
    for (final create in [false, true]) {
      expect(
        await probe.levelFor(SecretPurpose.homeworkVault, create: create),
        KeySecurityLevel.debugSoftware,
      );
    }
    expect(calls, ['keySecurityLevel', 'containsKey', 'keySecurityLevel']);
  });

  test('插件初始化或原生探测异常时拒绝保存，调试版也不降级', () async {
    messenger.setMockMethodCallHandler(plugin, (_) async {
      throw PlatformException(code: 'init_failed');
    });
    messenger.setMockMethodCallHandler(secureStorageChannel, (_) async {
      throw PlatformException(code: 'probe_failed');
    });
    expect(
      await probe.levelFor(SecretPurpose.schoolPassword, create: true),
      KeySecurityLevel.unavailable,
    );
    expect(
      await probe.levelFor(SecretPurpose.schoolPassword, create: false),
      KeySecurityLevel.unavailable,
    );
    messenger.setMockMethodCallHandler(plugin, (call) async {
      expect(call.method, anyOf('containsKey', 'delete'));
      return call.method == 'containsKey' ? false : null;
    });
    expect(await CredentialVault().save('synthetic', 'value'), isFalse);
  });

  test('同命名空间中两套教务的密文独立写入、读取和删除', () async {
    const a = FlutterSecretStorage.academicSuite('a');
    const b = FlutterSecretStorage.academicSuite('b');
    const purpose = SecretPurpose.schoolSession;
    final records = <String, String>{};
    messenger.setMockMethodCallHandler(secureStorageChannel, (_) async => true);
    messenger.setMockMethodCallHandler(plugin, (call) async {
      final key = call.arguments['key'] as String;
      switch (call.method) {
        case 'write':
          records[key] = call.arguments['value'] as String;
          return null;
        case 'read':
          return records[key];
        case 'delete':
          records.remove(key);
          return null;
        case 'containsKey':
          return records.containsKey(key);
        default:
          throw UnsupportedError(call.method);
      }
    });
    await a.write(purpose, 'first');
    await b.write(purpose, 'second');
    expect(await a.read(purpose), 'first');
    await a.delete(purpose);
    expect(await a.read(purpose), isNull);
    expect(await b.read(purpose), 'second');
  });

  test('写入先等待同步提交，再回读确认，提交失败时回报写入失败', () async {
    const storage = FlutterSecretStorage();
    const purpose = SecretPurpose.schoolSession;
    final calls = <String>[];
    var committed = true;
    messenger.setMockMethodCallHandler(plugin, (call) async {
      calls.add(call.method);
      return call.method == 'read' ? 'synthetic' : null;
    });
    messenger.setMockMethodCallHandler(secureStorageChannel, (call) async {
      calls.add(call.method);
      expect(call.arguments, purpose.namespace);
      return committed;
    });
    await storage.write(purpose, 'synthetic');
    expect(calls, ['write', 'commit', 'read']);
    calls.clear();
    committed = false;
    await expectLater(storage.write(purpose, 'synthetic'), throwsStateError);
    expect(calls, ['write', 'commit']);
  });

  test('删除后同步提交并确认记录已不存在，否则回报删除失败', () async {
    const storage = FlutterSecretStorage();
    const purpose = SecretPurpose.schoolPassword;
    final calls = <String>[];
    var committed = true;
    var remains = false;
    messenger.setMockMethodCallHandler(plugin, (call) async {
      calls.add(call.method);
      return call.method == 'containsKey' ? remains : null;
    });
    messenger.setMockMethodCallHandler(secureStorageChannel, (call) async {
      calls.add(call.method);
      expect(call.arguments, purpose.namespace);
      return committed;
    });
    await storage.delete(purpose);
    expect(calls, ['delete', 'commit', 'containsKey']);
    calls.clear();
    committed = false;
    await expectLater(storage.delete(purpose), throwsStateError);
    expect(calls, ['delete', 'commit']);
    committed = true;
    remains = true;
    await expectLater(storage.delete(purpose), throwsStateError);
  });

  test('空命名空间先经原生探测跳过插件读取，避免冷启触发 Keystore 生成密钥', () async {
    const storage = FlutterSecretStorage();
    const purpose = SecretPurpose.homeworkVault;
    final calls = <String>[];
    var exists = false;
    messenger.setMockMethodCallHandler(plugin, (call) async {
      calls.add('plugin:${call.method}');
      return 'stored-envelope';
    });
    messenger.setMockMethodCallHandler(secureStorageChannel, (call) async {
      calls.add('native:${call.method}');
      expect(call.arguments, purpose.namespace);
      return exists;
    });

    expect(await storage.read(purpose), isNull);
    expect(calls, ['native:hasStoredNamespace']);

    calls.clear();
    exists = true;
    expect(await storage.read(purpose), 'stored-envelope');
    expect(calls, ['native:hasStoredNamespace', 'plugin:read']);
  });
}
