import 'dart:convert';

import '../security/credential_vault.dart';
import '../security/password_protection.dart';
import '../security/secure_secret_store.dart';

class SavedLibraryCredentials {
  const SavedLibraryCredentials(this.user, this.secret, this.protection);
  final String user;
  final String? secret;
  final KeySecurityLevel protection;
  bool get hasSaved => secret != null;
  bool get savingAvailable => protection.canSavePassword;
}

class LibraryCredentialStore {
  LibraryCredentialStore({
    required this.currentOwner,
    SecretStorage storage = const FlutterSecretStorage(),
    KeySecurityLevelProbe? probe,
  }) : owner = currentOwner(),
       _vault = CredentialVault(
         purpose: SecretPurpose.libraryPassword,
         storage: storage,
         probe: probe,
       );

  final String? Function() currentOwner;
  final String? owner;
  final CredentialVault _vault;
  bool get _matches =>
      owner != null && owner!.trim().isNotEmpty && owner == currentOwner();

  // 跨页面串行化写入及换号回滚，避免旧操作擦除新账号刚保存的记录。
  static Future<void> _pending = Future.value();
  Future<T> _serial<T>(Future<T> Function() operation) {
    final result = _pending.then((_) => operation());
    _pending = result.then<void>((_) {}, onError: (Object _, StackTrace _) {});
    return result;
  }

  Future<SavedLibraryCredentials> verifyAndLoad() => _serial(() async {
    const unavailable = SavedLibraryCredentials(
      '',
      null,
      KeySecurityLevel.unavailable,
    );
    if (!_matches) return unavailable;
    final level = await _vault.verifyProtection();
    if (!_matches) return unavailable;
    final value = await _vault.load(owner!);
    if (!_matches) return unavailable;
    if ((value == null ? null : jsonDecode(value)) case [
      final String user,
      final String password,
    ]) {
      return SavedLibraryCredentials(user, password, level);
    }
    return SavedLibraryCredentials('', null, level);
  });

  Future<bool> save(String user, String password) => _serial(() async {
    if (!_matches || user.trim().isEmpty || password.isEmpty) return false;
    // 将元数据与密码一次提交到 owner 绑定的密文，省去独立偏好提交窗口。
    final saved = await _vault.save(owner!, jsonEncode([user, password]));
    if (_matches) return saved;
    await _vault.clear();
    return false;
  });

  Future<void> clear() => _serial(() async {
    if (_matches) await _vault.clear();
  });
}
