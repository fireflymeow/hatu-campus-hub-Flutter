import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hatucampushub/app/ui_localizations.dart';
import 'package:hatucampushub/data/ai/ai_assistant_controller.dart';
import 'package:hatucampushub/data/plugins/extension_executor.dart';
import 'package:hatucampushub/data/plugins/plugin_manager.dart';
import 'package:hatucampushub/data/plugins/plugin_package.dart';
import 'package:hatucampushub/l10n/l10n.dart';
import 'package:hatucampushub/views/features/templates/plugin_feature_templates.dart';
import 'package:prism_ui/prism_ui.dart';

const _source = 'host:schedule:add';
const _page = 'plugin:owner:node:page';

class _Installed extends InstalledPluginsNotifier {
  _Installed(this.snapshot);
  final InstalledPluginsState snapshot;
  @override
  Future<InstalledPluginsState> build() async => snapshot;
  void replace(InstalledPluginsState next) => state = AsyncData(next);
}

HatuPluginSuite _suite(
  String id,
  Map<String, Object?> contributions, {
  List<String> permissions = const [],
}) => HatuPluginSuite.fromMap({
  'schemaVersion': 2,
  'id': id,
  'name': id,
  'category': 'feature',
  'description': '测试',
  'author': '测试',
  'version': '1.0.0',
  if (permissions.isNotEmpty) 'permissions': permissions,
  'contributes': contributions,
});

Future<(_Installed, BuildContext, WidgetRef)> _mount(
  WidgetTester tester,
  String target,
) async {
  final owner = _suite('owner', {
    'featureSections': [
      {
        'id': 'group',
        'title': '测试',
        'nodes': [
          {
            'id': 'page',
            'title': '指南',
            'openHook': true,
            'template': 'guidePage',
          },
        ],
      },
    ],
  });
  final hook = _suite(
    'redirect',
    {
      'hooks': [
        {
          'target': _source,
          'click': {'action': 'quickJump', 'target': target},
        },
      ],
    },
    permissions: const ['navigation:jump'],
  );
  final installed = _Installed(
    InstalledPluginsState(
      suites: [owner, hook],
      toggles: {'redirect': SuiteToggleConfig()},
    ),
  );
  late WidgetRef ref;
  late BuildContext context;
  final container = ProviderContainer(
    overrides: [installedPluginsProvider.overrideWith(() => installed)],
  );
  addTearDown(container.dispose);
  await container.read(installedPluginsProvider.future);
  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: container,
      child: PrismApp(
        locale: const Locale('zh'),
        supportedLocales: AppLocalizations.supportedLocales,
        localizationsDelegates: const [
          AppLocalizations.delegate,
          AppUiLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
        ],
        builder: (context, child) => ViewScope(
          size: MediaQuery.sizeOf(context),
          isMobile: true,
          child: child!,
        ),
        home: Consumer(
          builder: (ctx, widgetRef, _) {
            ref = widgetRef;
            context = ctx;
            return const Text('入口');
          },
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return (installed, context, ref);
}

void main() {
  testWidgets('循环接管保留当前入口和启用状态', (tester) async {
    final (_, context, ref) = await _mount(tester, _source);
    var failed = false;
    var original = false;
    await PluginExtensionExecutor.openTarget(
      context,
      ref,
      _source,
      onFailure: () => failed = true,
      openOriginal: () async {
        original = true;
      },
    );
    await tester.pump();
    expect(failed, isTrue);
    expect(original, isFalse);
    expect(
      find.text(context.l10n.pluginHookFailed('redirect')),
      findsOneWidget,
    );
    expect(
      ref
          .read(installedPluginsProvider)
          .requireValue
          .isSuiteEnabled('redirect'),
      isTrue,
    );
    await tester.pump(const Duration(seconds: 4));
    await tester.pumpAndSettle();
  });

  testWidgets('悬浮球经同一目标执行点击 Hook', (tester) async {
    final (installed, context, ref) = await _mount(tester, _page);
    final previous = PluginExtensionExecutor.defaultFeatureOpener;
    addTearDown(() => PluginExtensionExecutor.defaultFeatureOpener = previous);
    ResolvedFeatureNode? opened;
    PluginExtensionExecutor.defaultFeatureOpener = (_, _, node, _) async {
      opened = node;
    };
    await PluginExtensionExecutor.execute(
      context,
      ref,
      ActiveExtensionItem(
        suite: installed.snapshot.findById('owner')!,
        spec: const FeatureExtensionPluginSpec(
          id: 'test.ext.jump',
          mount: ExtensionMountPoint.floatingBall,
          label: '打开',
          action: ExtensionActionType.quickJump,
          target: _source,
        ),
      ),
    );
    expect(opened?.suiteId, 'owner');
    expect(opened?.node.id, 'page');
  });

  testWidgets('不支持教室预填的替换页显示待填写字段', (tester) async {
    final (_, context, ref) = await _mount(tester, _page);
    final previous = PluginExtensionExecutor.defaultFeatureOpener;
    addTearDown(() => PluginExtensionExecutor.defaultFeatureOpener = previous);
    PluginExtensionExecutor.defaultFeatureOpener = openHookFeatureNode;
    final field = context.l10n.classroomStartPeriod;
    unawaited(
      PluginExtensionExecutor.openTarget(
        context,
        ref,
        _source,
        classroom: const AiClassroomPrefill(startPeriod: 2),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byType(PluginGuidePage), findsOneWidget);
    expect(find.textContaining(field), findsOneWidget);
    expect(ref.read(aiClassroomPrefillProvider), isNull);
    await tester.pump(const Duration(seconds: 4));
    await tester.pumpAndSettle();
  });

  testWidgets('替换页只随页面提供方关闭', (tester) async {
    final (installed, context, ref) = await _mount(tester, _page);
    final previous = PluginExtensionExecutor.defaultFeatureOpener;
    addTearDown(() => PluginExtensionExecutor.defaultFeatureOpener = previous);
    PluginExtensionExecutor.defaultFeatureOpener = openHookFeatureNode;
    unawaited(PluginExtensionExecutor.openTarget(context, ref, _source));
    await tester.pumpAndSettle();
    expect(find.byType(PluginGuidePage), findsOneWidget);
    installed.replace(
      InstalledPluginsState(suites: [installed.snapshot.findById('owner')!]),
    );
    await tester.pumpAndSettle();
    expect(find.byType(PluginGuidePage), findsOneWidget);
    installed.replace(const InstalledPluginsState.empty());
    await tester.pumpAndSettle();
    expect(find.byType(PluginGuidePage), findsNothing);
    expect(find.text('入口'), findsOneWidget);
  });
}
