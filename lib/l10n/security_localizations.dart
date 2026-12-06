import 'package:flutter/foundation.dart';
import 'package:hatucampushub/data/security/password_protection.dart';
import 'package:hatucampushub/l10n/l10n.dart';

extension SecurityLocalizations on AppLocalizations {
  String schoolCredentialSaveBody({bool debugMode = kDebugMode}) =>
      debugMode ? coreSaveCredentialsDebugBody : coreSaveCredentialsBody;

  String ityxbCredentialSaveBody({bool debugMode = kDebugMode}) =>
      debugMode ? coreHomeworkItyxbSaveDebugBody : coreHomeworkItyxbSaveBody;

  String libraryCredentialSaveBody({bool debugMode = kDebugMode}) => debugMode
      ? libraryPasswordProtectionDebugBody
      : libraryPasswordProtectionBody;

  String passwordProtectionLabel(KeySecurityLevel level) => switch (level) {
    KeySecurityLevel.strongBox => corePasswordProtectionStrongbox,
    KeySecurityLevel.tee => corePasswordProtectionTee,
    KeySecurityLevel.legacyHardware => corePasswordProtectionLegacyHardware,
    KeySecurityLevel.software => corePasswordProtectionSoftware,
    KeySecurityLevel.debugSoftware => coreProtectionDebugSoftware,
    KeySecurityLevel.unverified ||
    KeySecurityLevel.unavailable => corePasswordProtectionUnavailable,
    KeySecurityLevel.notSaved => coreCredentialsNotSavedTitle,
  };

  String sessionProtectionLabel(KeySecurityLevel level) => switch (level) {
    KeySecurityLevel.strongBox => coreSessionProtectionStrongbox,
    KeySecurityLevel.tee => coreSessionProtectionTee,
    KeySecurityLevel.legacyHardware => coreSessionProtectionHardwareUnverified,
    KeySecurityLevel.software => coreSessionProtectionSoftware,
    KeySecurityLevel.debugSoftware => coreProtectionDebugSoftware,
    KeySecurityLevel.unverified => coreSessionProtectionUnverified,
    KeySecurityLevel.unavailable => coreSessionProtectionUnavailable,
    KeySecurityLevel.notSaved => coreSessionProtectionNotSaved,
  };
}
