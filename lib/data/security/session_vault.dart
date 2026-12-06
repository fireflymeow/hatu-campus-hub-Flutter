import 'android_key_security_level_probe.dart';
import 'password_protection.dart';
import 'secure_secret_store.dart';

class SessionVault {
  SessionVault({
    SecretStorage storage = const FlutterSecretStorage(),
    KeySecurityLevelProbe? probe,
  }) : _store = SecureSecretStore(SecretPurpose.schoolSession, storage),
       _probe = probe ?? const AndroidKeySecurityLevelProbe();

  final SecureSecretStore _store;
  final KeySecurityLevelProbe _probe;

  Future<KeySecurityLevel> protection() => _store.serial(() async {
    try {
      if (await _store.read() == null) return KeySecurityLevel.notSaved;
      final level = await _probe.levelFor(_store.purpose, create: false);
      return level == KeySecurityLevel.notSaved
          ? KeySecurityLevel.unverified
          : level;
    } on Object {
      return KeySecurityLevel.unavailable;
    }
  });

  Future<bool> save(String account, String token) async {
    if (account.trim().isEmpty || token.isEmpty) return false;
    return _store.serial(() async {
      try {
        await _store.write(account, token);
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
        final envelope = await _store.read();
        return envelope?.account == account ? envelope?.value : null;
      } on Object {
        await _store.discardInvalid();
        return null;
      }
    });
  }

  Future<void> clear() => _store.serial(_store.clear);
}
