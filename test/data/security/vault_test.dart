import 'package:flutter_test/flutter_test.dart';
import 'package:hatucampushub/data/security/credential_vault.dart';
import 'package:hatucampushub/data/security/password_protection.dart';
import 'package:hatucampushub/data/security/secure_secret_store.dart';
import 'package:hatucampushub/data/security/session_vault.dart';

class _SecretStorage implements SecretStorage {
  final envelopes = <SecretPurpose, String>{};
  bool failWrite = false;

  @override
  Future<String?> read(SecretPurpose purpose) async => envelopes[purpose];

  @override
  Future<void> write(SecretPurpose purpose, String value) async {
    envelopes[purpose] = value;
    if (failWrite) throw StateError('Partial write');
  }

  @override
  Future<void> delete(SecretPurpose purpose) async {
    envelopes.remove(purpose);
  }
}

class _Probe implements KeySecurityLevelProbe {
  KeySecurityLevel level = KeySecurityLevel.tee;
  bool fails = false;

  @override
  Future<KeySecurityLevel> levelFor(
    SecretPurpose purpose, {
    required bool create,
  }) async {
    if (fails) throw StateError('Probe failure');
    return level;
  }
}

void main() {
  const account = 'synthetic';
  const password = ' synthetic-password\n ';
  late _SecretStorage storage;
  late _Probe probe;
  setUp(() {
    storage = _SecretStorage();
    probe = _Probe();
  });

  test('passwordRequiresVerifiedHardwareAndPreservesExactInput', () async {
    final vault = CredentialVault(storage: storage, probe: probe);
    for (final level in [
      KeySecurityLevel.software,
      KeySecurityLevel.unverified,
      KeySecurityLevel.unavailable,
    ]) {
      probe.level = level;
      expect(await vault.save(account, password), isFalse);
      expect(storage.envelopes, isEmpty);
    }
    probe.level = KeySecurityLevel.tee;
    expect(await vault.save(account, password), isTrue);
    expect(await vault.load('other'), isNull);
    expect(await vault.load(account), password);
    probe.level = KeySecurityLevel.software;
    expect(await vault.load(account), isNull);
    expect(storage.envelopes, isEmpty);
  });

  test('isolatesPurposesAndClearsFailedOrCorruptWrites', () async {
    final school = CredentialVault(storage: storage, probe: probe);
    final library = CredentialVault(
      storage: storage,
      probe: probe,
      purpose: SecretPurpose.libraryPassword,
    );
    expect(await school.save(account, password), isTrue);
    expect(await library.load(account), isNull);
    expect(await library.save(account, 'synthetic-library'), isTrue);
    storage.failWrite = true;
    expect(await school.save(account, 'synthetic-replacement'), isFalse);
    expect(await school.load(account), isNull);
    expect(await library.load(account), 'synthetic-library');
    probe.fails = true;
    expect(await library.load(account), isNull);
    expect(storage.envelopes.keys, [SecretPurpose.libraryPassword]);
    probe.fails = false;
    expect(await library.load(account), 'synthetic-library');
  });

  test('探测异常或不可用时不使用也不删除密文，确认等级不足才删', () async {
    final vault = CredentialVault(storage: storage, probe: probe);
    expect(await vault.save(account, password), isTrue);
    probe.fails = true;
    expect(await vault.load(account), isNull);
    expect(await vault.save(account, 'synthetic-other'), isFalse);
    expect(await vault.verifyProtection(), KeySecurityLevel.unavailable);
    probe
      ..fails = false
      ..level = KeySecurityLevel.unavailable;
    expect(await vault.load(account), isNull);
    expect(await vault.save(account, 'synthetic-other'), isFalse);
    probe.level = KeySecurityLevel.tee;
    expect(await vault.load(account), password);
    probe.level = KeySecurityLevel.unverified;
    expect(await vault.load(account), isNull);
    expect(storage.envelopes, isEmpty);
  });

  test('sessionUsesSoftwareKeyAndBindingWithoutPasswordProbe', () async {
    final session = SessionVault(storage: storage, probe: probe);
    expect(await session.protection(), KeySecurityLevel.notSaved);
    probe.level = KeySecurityLevel.software;
    expect(await session.save(account, 'synthetic-token'), isTrue);
    expect(await session.protection(), KeySecurityLevel.software);
    probe.fails = true;
    expect(await session.load('other'), isNull);
    expect(await session.load(account), 'synthetic-token');
    storage.envelopes[SecretPurpose.schoolSession] = '{}';
    expect(await session.load(account), isNull);
    expect(storage.envelopes, isEmpty);
  });
}
