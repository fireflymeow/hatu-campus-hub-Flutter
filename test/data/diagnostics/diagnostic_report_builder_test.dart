import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:hatucampushub/data/ai/ai_harness_approval.dart';
import 'package:hatucampushub/data/ai/ai_models.dart';
import 'package:hatucampushub/data/app/app_state.dart';
import 'package:hatucampushub/data/diagnostics/diagnostic_event_log.dart';
import 'package:hatucampushub/data/diagnostics/diagnostic_redactor.dart';
import 'package:hatucampushub/data/diagnostics/diagnostic_report_builder.dart';
import 'package:hatucampushub/data/plugins/plugin_manager.dart';
import 'package:hatucampushub/data/reminder/reminder_models.dart';
import 'package:package_info_plus/package_info_plus.dart';

import '../../helpers/official_plugin_suites.dart';

PackageInfo _packageInfo() => PackageInfo(
  appName: '湖应通',
  packageName: 'com.fireflyneko.hatucampushub',
  version: '0.1.0',
  buildNumber: '1',
);

DiagnosticReportBuilder _builder({
  required InstalledPluginsState pluginsState,
  required DiagnosticEventLog eventLog,
  AppState appState = const AppState(),
  AiSettingsState aiSettings = const AiSettingsState(),
  DeviceDiagnosticsLoader? deviceDiagnosticsLoader,
}) {
  return DiagnosticReportBuilder(
    packageInfoLoader: () async => _packageInfo(),
    deviceDiagnosticsLoader:
        deviceDiagnosticsLoader ??
        () async => {
          'manufacturer': 'Google',
          'brand': 'google',
          'model': 'Pixel 8',
          'release': '15',
          'sdkInt': 35,
          'supportedAbis': ['arm64-v8a'],
        },
    installedPluginsLoader: () async => pluginsState,
    appStateLoader: () async => appState,
    aiSettingsLoader: () async => aiSettings,
    aiHarnessPermissionLoader: () async => AiHarnessPermission.autoReview,
    reminderDiagnosticsLoader: () async => const ReminderDiagnostics(
      notificationsAllowed: true,
      channelEnabled: true,
      exactAlarmsAllowed: true,
    ),
    eventLog: eventLog,
    operatingSystem: 'android',
    clock: () => DateTime.utc(2026, 1, 2, 3, 4, 5),
  );
}

void main() {
  test('构建白名单诊断报告并剔除账号、AI 地址、插件 URL 与敏感事件内容', () async {
    final pluginsState = buildOfficialSuitesState();
    final eventLog = DiagnosticEventLog(clock: () => DateTime.utc(2026));
    eventLog.record(
      category: 'network',
      code: 'sync_failed',
      context: {
        'type': 'Bearer abc123 13812345678',
        'statusCode': 503,
        'message': '学号 2023123456 高等数学 sk-test-secret-ai-key',
      },
    );
    const provider = AiProviderConfig(
      id: 'provider-a',
      name: '张三的 AI',
      baseUrl: 'https://user:pass@ai.example.com/v1',
      models: [
        AiModelConfig(
          id: 'model-a',
          displayName: '高等数学助手',
          providerId: 'provider-a',
        ),
      ],
    );
    final builder = _builder(
      pluginsState: pluginsState,
      eventLog: eventLog,
      appState: const AppState(
        account: '2023123456',
        authenticated: true,
        restoring: false,
        sessionSaved: true,
      ),
      aiSettings: const AiSettingsState(
        providers: [provider],
        activeProviderId: 'provider-a',
        activeModelId: 'model-a',
      ),
    );

    final report = await builder.build();
    final encoded = jsonEncode(report);

    expect(report['schemaVersion'], 1);
    expect(report['kind'], 'hatu_diagnostic_report');
    expect(report['generatedAt'], '2026-01-02T03:04:05.000Z');
    expect((report['app'] as Map)['version'], '0.1.0');
    expect((report['device'] as Map)['operatingSystem'], 'android');
    expect((report['device'] as Map)['sdkInt'], 35);

    final plugins = report['plugins'] as Map;
    expect(plugins['installedSuiteCount'], pluginsState.suites.length);
    expect(
      plugins['activeTimetableSuiteId'],
      pluginsState.activeTimetableSuiteId,
    );
    final suite = (plugins['suites'] as List).first as Map;
    expect(suite.keys, unorderedEquals(['id', 'version', 'enabled']));

    final status = report['status'] as Map;
    expect((status['account'] as Map)['hasAccount'], isTrue);
    expect((status['ai'] as Map)['configured'], isTrue);
    expect((status['ai'] as Map)['providerCount'], 1);
    expect((status['reminders'] as Map)['notificationsAllowed'], isTrue);

    expect(encoded, isNot(contains('2023123456')));
    expect(encoded, isNot(contains('13812345678')));
    expect(encoded, isNot(contains('abc123')));
    expect(encoded, isNot(contains('张三')));
    expect(encoded, isNot(contains('高等数学')));
    expect(encoded, isNot(contains('sk-test-secret-ai-key')));
    expect(encoded, isNot(contains('user:pass')));
    expect(encoded, isNot(contains('ai.example.com')));
    expect(encoded, isNot(contains('http://')));
    expect(encoded, isNot(contains('https://')));
    expect(encoded, contains('<redacted>'));
  });

  test('buildJsonBytes 输出可解析的规范 JSON', () async {
    final builder = _builder(
      pluginsState: const InstalledPluginsState.empty(),
      eventLog: DiagnosticEventLog(),
    );

    final bytes = await builder.buildJsonBytes();
    final decoded = jsonDecode(utf8.decode(bytes));

    expect(decoded, isA<Map<String, Object?>>());
    expect(decoded['kind'], 'hatu_diagnostic_report');
    expect(decoded['recentEvents'], isEmpty);
  });

  test('出口前 fail-closed：白名单源意外带入敏感内容时拒绝导出', () async {
    final builder = _builder(
      pluginsState: const InstalledPluginsState.empty(),
      eventLog: DiagnosticEventLog(),
      deviceDiagnosticsLoader: () async => {
        'manufacturer': '13812345678',
        'sdkInt': 35,
      },
    );

    await expectLater(
      builder.build(),
      throwsA(isA<DiagnosticRedactionException>()),
    );
  });
}
