import 'package:flutter/foundation.dart';

import 'password_protection.dart';
import 'secure_secret_store.dart';

class AndroidKeySecurityLevelProbe implements KeySecurityLevelProbe {
  const AndroidKeySecurityLevelProbe();

  @override
  Future<KeySecurityLevel> levelFor(
    SecretPurpose purpose, {
    required bool create,
  }) async {
    try {
      // 由插件初始化它实际使用的密钥。查询已有密钥时不初始化。
      if (create) await const FlutterSecretStorage().initialize(purpose);
      final level = await secureStorageChannel.invokeMethod<String>(
        'keySecurityLevel',
        purpose.namespace,
      );
      return mapLevel(level, debug: kDebugMode, create: create);
    } on Object {
      return KeySecurityLevel.unavailable;
    }
  }

  @visibleForTesting
  static KeySecurityLevel mapLevel(
    String? level, {
    required bool debug,
    required bool create,
  }) => switch (level) {
    'strongBox' => KeySecurityLevel.strongBox,
    'tee' => KeySecurityLevel.tee,
    'legacyHardware' => KeySecurityLevel.legacyHardware,
    'software' =>
      debug ? KeySecurityLevel.debugSoftware : KeySecurityLevel.software,
    'unknownSecure' || 'unknown' =>
      debug ? KeySecurityLevel.debugSoftware : KeySecurityLevel.unverified,
    'missing' =>
      create ? KeySecurityLevel.unavailable : KeySecurityLevel.notSaved,
    _ => KeySecurityLevel.unavailable,
  };
}
