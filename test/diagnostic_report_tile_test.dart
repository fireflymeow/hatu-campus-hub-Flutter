import 'dart:async';
import 'dart:convert';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hatucampushub/app/ui_localizations.dart';
import 'package:hatucampushub/data/ai/ai_harness_approval.dart';
import 'package:hatucampushub/data/ai/ai_models.dart';
import 'package:hatucampushub/data/app/app_state.dart';
import 'package:hatucampushub/data/diagnostics/diagnostic_event_log.dart';
import 'package:hatucampushub/data/diagnostics/diagnostic_report_builder.dart';
import 'package:hatucampushub/data/plugins/plugin_manager.dart';
import 'package:hatucampushub/data/reminder/reminder_models.dart';
import 'package:hatucampushub/l10n/l10n.dart';
import 'package:hatucampushub/ui/page/page_scaffold.dart';
import 'package:hatucampushub/views/settings/diagnostic_report_tile.dart';
import 'package:hatucampushub/views/settings/settings_list.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:prism_ui/prism_ui.dart';
import 'package:share_plus/share_plus.dart';

final _l10n = lookupAppLocalizations(const Locale('zh'));

PackageInfo _packageInfo() => PackageInfo(
  appName: '湖应通',
  packageName: 'com.fireflyneko.hatucampushub',
  version: '0.1.0',
  buildNumber: '1',
);

DiagnosticReportBuilder _builder({
  Future<PackageInfo> Function()? packageInfoLoader,
}) {
  return DiagnosticReportBuilder(
    packageInfoLoader: packageInfoLoader ?? () async => _packageInfo(),
    deviceDiagnosticsLoader: () async => {
      'manufacturer': 'Google',
      'model': 'Pixel 8',
      'release': '15',
      'sdkInt': 35,
    },
    installedPluginsLoader: () async => const InstalledPluginsState.empty(),
    appStateLoader: () async => const AppState(),
    aiSettingsLoader: () async => const AiSettingsState(),
    aiHarnessPermissionLoader: () async => AiHarnessPermission.autoReview,
    reminderDiagnosticsLoader: () async => const ReminderDiagnostics(),
    eventLog: DiagnosticEventLog(),
    operatingSystem: 'android',
    clock: () => DateTime.utc(2026, 1, 2, 3, 4, 5),
  );
}

class _ShareRecorder {
  var calls = 0;
  ShareParams? params;

  Future<ShareResult> share(ShareParams params) async {
    calls += 1;
    this.params = params;
    return const ShareResult('', ShareResultStatus.success);
  }
}

Future<void> _pumpTile(
  WidgetTester tester, {
  required DiagnosticReportBuilder builder,
  DiagnosticShareHandler? shareHandler,
}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(390, 844);
  addTearDown(() {
    tester.view.resetDevicePixelRatio();
    tester.view.resetPhysicalSize();
  });
  await tester.pumpWidget(
    ProviderScope(
      overrides: [diagnosticReportBuilderProvider.overrideWithValue(builder)],
      child: PrismApp(
        locale: const Locale('zh'),
        supportedLocales: AppLocalizations.supportedLocales,
        localizationsDelegates: const [
          AppLocalizations.delegate,
          AppUiLocalizations.delegate,
        ],
        builder: (context, child) => ViewScope(
          size: MediaQuery.sizeOf(context),
          isMobile: true,
          child: BannerHost(stacked: false, topInset: 0, child: child!),
        ),
        onGenerateRoute: (route) => HomeRoute(
          settings: route,
          builder: (_) => PageScaffold(
            title: 'Diagnostics',
            body: SettingsList(
              children: [
                generateSection(
                  items: [DiagnosticReportTile(shareHandler: shareHandler)],
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> _openConfirmDialog(WidgetTester tester) async {
  await tester.tap(find.text(_l10n.settingsDiagnosticReportTitle));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('渲染诊断报告入口', (tester) async {
    await _pumpTile(tester, builder: _builder());

    expect(find.text(_l10n.settingsDiagnosticReportTitle), findsOneWidget);
  });

  testWidgets('点击后展示隐私确认框，取消后不生成也不分享', (tester) async {
    final sharePlatform = _ShareRecorder();
    var buildCalls = 0;
    final builder = _builder(
      packageInfoLoader: () async {
        buildCalls += 1;
        return _packageInfo();
      },
    );
    await _pumpTile(
      tester,
      builder: builder,
      shareHandler: sharePlatform.share,
    );

    await _openConfirmDialog(tester);

    expect(
      find.text(_l10n.settingsDiagnosticReportConfirmTitle),
      findsOneWidget,
    );
    expect(
      find.text(_l10n.settingsDiagnosticReportConfirmBody),
      findsOneWidget,
    );

    await tester.tap(find.text(_l10n.uiCancel));
    await tester.pumpAndSettle();

    expect(find.text(_l10n.settingsDiagnosticReportConfirmTitle), findsNothing);
    expect(buildCalls, 0);
    expect(sharePlatform.calls, 0);
  });

  testWidgets('确认后以内存 JSON 文件调用系统分享', (tester) async {
    final sharePlatform = _ShareRecorder();
    await _pumpTile(
      tester,
      builder: _builder(),
      shareHandler: sharePlatform.share,
    );

    await _openConfirmDialog(tester);
    await tester.tap(find.text(_l10n.settingsDiagnosticReportExport));
    await tester.pumpAndSettle();

    expect(sharePlatform.calls, 1);
    final params = sharePlatform.params;
    expect(params, isNotNull);
    expect(params!.fileNameOverrides, ['hatu-diagnostic-report.json']);
    expect(params.files, hasLength(1));
    final file = params.files!.single;
    expect(file.mimeType, 'application/json');
    final bytes = await file.readAsBytes();
    final decoded = jsonDecode(utf8.decode(bytes));
    expect(decoded['kind'], 'hatu_diagnostic_report');
    expect(decoded['schemaVersion'], 1);
  });

  testWidgets('导出中防重复点击，只生成并分享一次', (tester) async {
    final sharePlatform = _ShareRecorder();
    final gate = Completer<PackageInfo>();
    var buildCalls = 0;
    final builder = _builder(
      packageInfoLoader: () {
        buildCalls += 1;
        return gate.future;
      },
    );
    await _pumpTile(
      tester,
      builder: builder,
      shareHandler: sharePlatform.share,
    );

    await _openConfirmDialog(tester);
    await tester.tap(find.text(_l10n.settingsDiagnosticReportExport));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(buildCalls, 1);
    expect(find.byType(ActivityIndicator), findsOneWidget);

    await tester.tap(find.text(_l10n.settingsDiagnosticReportTitle));
    await tester.pump();
    expect(buildCalls, 1);
    expect(sharePlatform.calls, 0);

    gate.complete(_packageInfo());
    await tester.pump();
    await tester.pump();
    await tester.pumpAndSettle();
    expect(buildCalls, 1);
    expect(sharePlatform.calls, 1);
  });

  testWidgets('生成异常时只展示通用错误 Toast，不透出原始异常', (tester) async {
    final sharePlatform = _ShareRecorder();
    final builder = _builder(
      packageInfoLoader: () async =>
          throw StateError('raw sensitive failure abc123'),
    );
    await _pumpTile(
      tester,
      builder: builder,
      shareHandler: sharePlatform.share,
    );

    await _openConfirmDialog(tester);
    await tester.tap(find.text(_l10n.settingsDiagnosticReportExport));
    await tester.pumpAndSettle();

    expect(sharePlatform.calls, 0);
    expect(find.text(_l10n.settingsDiagnosticReportFailed), findsOneWidget);
    expect(find.textContaining('raw sensitive failure'), findsNothing);
    expect(find.textContaining('abc123'), findsNothing);

    await tester.pump(const Duration(milliseconds: 3300));
    await tester.pump(const Duration(milliseconds: 300));
  });
}
