import 'package:flutter/foundation.dart';

enum KeySecurityLevel {
  strongBox,
  tee,
  legacyHardware,
  software,
  debugSoftware,
  unverified,
  unavailable,
  notSaved;

  bool get canSavePassword => switch (this) {
    strongBox || tee || legacyHardware => true,
    debugSoftware => kDebugMode,
    _ => false,
  };
}

abstract interface class KeySecurityLevelProbe {
  /// 检查指定存储命名空间实际使用的 Keystore 密钥。
  Future<KeySecurityLevel> levelFor(
    SecretPurpose purpose, {
    required bool create,
  });
}

enum SecretPurpose {
  schoolSession('hatu.school.session'),
  schoolPassword('hatu.school.password'),
  libraryPassword('hatu.library.password'),
  homeworkVault('hatu.homework.vault'),
  aiProviderKeys('hatu.ai.provider_keys');

  const SecretPurpose(this.namespace);

  final String namespace;
}
