import 'android_key_security_level_probe.dart';
import 'password_protection.dart';
import 'secure_secret_store.dart';

class CredentialVault {
  CredentialVault({
    SecretPurpose purpose = SecretPurpose.schoolPassword,
    SecretStorage storage = const FlutterSecretStorage(),
    KeySecurityLevelProbe? probe,
  }) : _store = SecureSecretStore(purpose, storage),
       _probe = probe ?? const AndroidKeySecurityLevelProbe() {
    if (purpose != SecretPurpose.schoolPassword &&
        purpose != SecretPurpose.libraryPassword) {
      throw ArgumentError('Unsupported password purpose');
    }
  }

  final SecureSecretStore _store;
  final KeySecurityLevelProbe _probe;

  Future<KeySecurityLevel> verifyProtection() =>
      _store.serial(() => _level(create: true));

  Future<bool> save(String account, String password) async {
    if (account.trim().isEmpty || password.isEmpty) return false;
    return _store.serial(() async {
      try {
        if (!(await _level(create: true)).canSavePassword) return false;
        await _store.write(account, password);
        return true;
      } on Object {
        await _store.discardInvalid();
        return false;
      }
    });
  }

  Future<String?> load(String account) async {
    if (account.trim().isEmpty) return null;
    return _store.serial(() async {
      try {
        if (!(await _level(create: false)).canSavePassword) return null;
        final envelope = await _store.read();
        return envelope?.account == account ? envelope?.value : null;
      } on Object {
        await _store.discardInvalid();
        return null;
      }
    });
  }

  Future<void> clear() => _store.serial(_store.clear);

  Future<KeySecurityLevel> _level({required bool create}) async {
    try {
      final level = await _probe.levelFor(_store.purpose, create: create);
      // 只有探测确认保护等级不足才删除；探测异常或通道失败时本次不用密码，但保留密文。
      if (!level.canSavePassword &&
          level != KeySecurityLevel.notSaved &&
          level != KeySecurityLevel.unavailable) {
        await _store.discardInvalid();
      }
      return level;
    } on Object {
      return KeySecurityLevel.unavailable;
    }
  }
}
