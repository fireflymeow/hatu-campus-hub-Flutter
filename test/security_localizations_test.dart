import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hatucampushub/data/security/password_protection.dart';
import 'package:hatucampushub/l10n/l10n.dart';
import 'package:hatucampushub/l10n/security_localizations.dart';

void main() {
  final l10n = lookupAppLocalizations(const Locale('zh'));

  test('教务、传智和图书馆仅在 debug 版提示软件加密后备', () {
    expect(l10n.schoolCredentialSaveBody(), l10n.coreSaveCredentialsDebugBody);
    expect(l10n.ityxbCredentialSaveBody(), l10n.coreHomeworkItyxbSaveDebugBody);
    expect(
      l10n.libraryCredentialSaveBody(),
      l10n.libraryPasswordProtectionDebugBody,
    );
    expect(
      l10n.schoolCredentialSaveBody(debugMode: false),
      l10n.coreSaveCredentialsBody,
    );
    expect(
      l10n.ityxbCredentialSaveBody(debugMode: false),
      l10n.coreHomeworkItyxbSaveBody,
    );
    expect(
      l10n.libraryCredentialSaveBody(debugMode: false),
      l10n.libraryPasswordProtectionBody,
    );
    for (final body in [
      l10n.coreSaveCredentialsDebugBody,
      l10n.coreHomeworkItyxbSaveDebugBody,
      l10n.libraryPasswordProtectionDebugBody,
    ]) {
      expect(body, contains('优先使用本机硬件密钥加密'));
      expect(body, contains('设备不支持时，debug 版改用软件加密'));
    }
    expect(l10n.libraryPasswordProtectionBody, contains('软件密钥设备不保存密码'));
  });

  test('密码和会话的保护说明区分硬件、软件与未知状态', () {
    final labels = {
      KeySecurityLevel.strongBox: (
        l10n.corePasswordProtectionStrongbox,
        l10n.coreSessionProtectionStrongbox,
      ),
      KeySecurityLevel.tee: (
        l10n.corePasswordProtectionTee,
        l10n.coreSessionProtectionTee,
      ),
      KeySecurityLevel.legacyHardware: (
        l10n.corePasswordProtectionLegacyHardware,
        l10n.coreSessionProtectionHardwareUnverified,
      ),
      KeySecurityLevel.software: (
        l10n.corePasswordProtectionSoftware,
        l10n.coreSessionProtectionSoftware,
      ),
      KeySecurityLevel.debugSoftware: (
        l10n.coreProtectionDebugSoftware,
        l10n.coreProtectionDebugSoftware,
      ),
      KeySecurityLevel.unverified: (
        l10n.corePasswordProtectionUnavailable,
        l10n.coreSessionProtectionUnverified,
      ),
      KeySecurityLevel.unavailable: (
        l10n.corePasswordProtectionUnavailable,
        l10n.coreSessionProtectionUnavailable,
      ),
      KeySecurityLevel.notSaved: (
        l10n.coreCredentialsNotSavedTitle,
        l10n.coreSessionProtectionNotSaved,
      ),
    };
    for (final level in KeySecurityLevel.values) {
      expect((
        l10n.passwordProtectionLabel(level),
        l10n.sessionProtectionLabel(level),
      ), labels[level]);
    }
    expect(l10n.coreProtectionDebugSoftware, '软件加密（仅 debug 版）');
  });
}
