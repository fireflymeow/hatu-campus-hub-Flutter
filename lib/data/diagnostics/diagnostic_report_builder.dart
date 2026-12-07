import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:package_info_plus/package_info_plus.dart';

import '../ai/ai_harness_approval.dart';
import '../ai/ai_models.dart';
import '../ai/ai_providers.dart';
import '../app/app_providers.dart';
import '../app/app_state.dart';
import '../core/native_bridge.dart';
import '../plugins/plugin_manager.dart';
import '../reminder/reminder_models.dart';
import '../reminder/reminder_providers.dart';
import 'diagnostic_event_log.dart';
import 'diagnostic_redactor.dart';

typedef DiagnosticPackageInfoLoader = Future<PackageInfo> Function();
typedef DeviceDiagnosticsLoader = Future<Map<String, Object?>> Function();
typedef InstalledPluginsLoader = Future<InstalledPluginsState> Function();
typedef AppStateLoader = Future<AppState> Function();
typedef AiSettingsLoader = Future<AiSettingsState> Function();
typedef AiHarnessPermissionLoader = Future<AiHarnessPermission> Function();
typedef ReminderDiagnosticsLoader = Future<ReminderDiagnostics> Function();

final diagnosticReportBuilderProvider = Provider<DiagnosticReportBuilder>((
  ref,
) {
  return DiagnosticReportBuilder(
    packageInfoLoader: () => PackageInfo.fromPlatform(),
    deviceDiagnosticsLoader: NativeBridge.getDeviceDiagnostics,
    installedPluginsLoader: () => ref.read(installedPluginsProvider.future),
    appStateLoader: () => ref.read(appStateProvider.future),
    aiSettingsLoader: () => ref.read(aiSettingsProvider.future),
    aiHarnessPermissionLoader: () =>
        ref.read(aiHarnessPermissionProvider.future),
    reminderDiagnosticsLoader: () =>
        ref.read(reminderDiagnosticsProvider.future),
    eventLog: ref.watch(diagnosticEventLogProvider),
  );
});

/// 白名单诊断报告组装器。所有字段在出口前再次经过 fail-closed 敏感载荷校验。
class DiagnosticReportBuilder {
  DiagnosticReportBuilder({
    required this.packageInfoLoader,
    required this.deviceDiagnosticsLoader,
    required this.installedPluginsLoader,
    required this.appStateLoader,
    required this.aiSettingsLoader,
    required this.aiHarnessPermissionLoader,
    required this.reminderDiagnosticsLoader,
    required this.eventLog,
    String? operatingSystem,
    DateTime Function()? clock,
  }) : _operatingSystem = operatingSystem ?? Platform.operatingSystem,
       _clock = clock ?? DateTime.now;

  final DiagnosticPackageInfoLoader packageInfoLoader;
  final DeviceDiagnosticsLoader deviceDiagnosticsLoader;
  final InstalledPluginsLoader installedPluginsLoader;
  final AppStateLoader appStateLoader;
  final AiSettingsLoader aiSettingsLoader;
  final AiHarnessPermissionLoader aiHarnessPermissionLoader;
  final ReminderDiagnosticsLoader reminderDiagnosticsLoader;
  final DiagnosticEventLog eventLog;
  final String _operatingSystem;
  final DateTime Function() _clock;

  Future<Map<String, Object?>> build() async {
    final packageInfo = await packageInfoLoader();
    final deviceDiagnostics = await deviceDiagnosticsLoader();
    final plugins = await installedPluginsLoader();
    final appState = await appStateLoader();
    final aiSettings = await aiSettingsLoader();
    final aiHarnessPermission = await aiHarnessPermissionLoader();
    final reminderDiagnostics = await reminderDiagnosticsLoader();

    final report = <String, Object?>{
      'schemaVersion': 1,
      'kind': 'hatu_diagnostic_report',
      'generatedAt': _clock().toUtc().toIso8601String(),
      'app': {
        'version': packageInfo.version,
        'buildNumber': packageInfo.buildNumber,
        'packageName': packageInfo.packageName,
      },
      'device': _deviceSection(deviceDiagnostics),
      'plugins': _pluginsSection(plugins),
      'status': {
        'account': {
          'hasAccount': appState.account.trim().isNotEmpty,
          'authenticated': appState.authenticated,
          'restoring': appState.restoring,
          'syncing': appState.syncing,
          'requiresLogin': appState.requiresLogin,
          'sessionSaved': appState.sessionSaved,
          'credentialsSaved': appState.credentialsSaved,
          'borrowSubmissionPending': appState.borrowSubmissionPending,
        },
        'ai': {
          'configured': aiSettings.isConfigured,
          'providerCount': aiSettings.providers.length,
          'shareScheduleModel': aiSettings.shareScheduleModel,
          'scheduleConfigured':
              aiSettings.scheduleProvider != null &&
              aiSettings.scheduleModel != null,
          'embeddingEnabled': aiSettings.embedding.enabled,
          'harnessPermission': aiHarnessPermission.name,
        },
        'reminders': {
          'notificationsAllowed': reminderDiagnostics.notificationsAllowed,
          'channelEnabled': reminderDiagnostics.channelEnabled,
          'scheduleChannelEnabled': reminderDiagnostics.scheduleChannelEnabled,
          'exactAlarmsAllowed': reminderDiagnostics.exactAlarmsAllowed,
          'promotionSupported': reminderDiagnostics.promotionSupported,
          'promotionAllowed': reminderDiagnostics.promotionAllowed,
          'actuallyPromoted': reminderDiagnostics.actuallyPromoted,
          'missingTimeCount': reminderDiagnostics.missingTimeCount,
          if (reminderDiagnostics.dataIssue != null)
            'dataIssue': reminderDiagnostics.dataIssue!.name,
        },
      },
      'recentEvents': [for (final event in eventLog.events) event.toJson()],
    };
    assertNoSensitivePayload(report);
    return report;
  }

  Future<Uint8List> buildJsonBytes() async {
    final report = await build();
    final encoded = const JsonEncoder.withIndent('  ').convert(report);
    return Uint8List.fromList(utf8.encode(encoded));
  }

  Map<String, Object?> _deviceSection(Map<String, Object?> raw) {
    final result = <String, Object?>{'operatingSystem': _operatingSystem};
    for (final key in const ['manufacturer', 'brand', 'model', 'release']) {
      final value = raw[key];
      if (value is String && value.trim().isNotEmpty) {
        result[key] = value.trim();
      }
    }
    final sdkInt = raw['sdkInt'];
    if (sdkInt is int) {
      result['sdkInt'] = sdkInt;
    } else if (sdkInt is num) {
      result['sdkInt'] = sdkInt.toInt();
    }
    final rawAbis = raw['supportedAbis'];
    if (rawAbis is List) {
      result['supportedAbis'] = List<String>.unmodifiable([
        for (final abi in rawAbis)
          if (abi is String && abi.trim().isNotEmpty) abi.trim(),
      ]);
    }
    return result;
  }

  Map<String, Object?> _pluginsSection(InstalledPluginsState state) {
    return {
      'installedSuiteCount': state.suites.length,
      'activeTimetableSuiteId': state.activeTimetableSuiteId,
      'suites': [
        for (final suite in state.suites)
          {
            'id': suite.id,
            'version': suite.version,
            'enabled': state.isSuiteEnabled(suite.id),
          },
      ],
    };
  }
}
