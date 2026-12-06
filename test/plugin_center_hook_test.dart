import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hatucampushub/app/ui_localizations.dart';
import 'package:hatucampushub/data/app/app_providers.dart';
import 'package:hatucampushub/data/app/app_store.dart';
import 'package:hatucampushub/data/plugins/plugin_manager.dart';
import 'package:hatucampushub/data/plugins/plugin_package.dart';
import 'package:hatucampushub/l10n/l10n.dart';
import 'package:hatucampushub/views/settings/plugins_view.dart';
import 'package:prism_ui/prism_ui.dart';

class _Store implements AppStore {
  final values = <String, String>{};
  @override
  Future<String?> readDevicePreference(String key) async => values[key];
  @override
  Future<void> writeDevicePreference(String key, String value) async {
    values[key] = value;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

HatuPluginSuite _hook(String id, String target) => HatuPluginSuite.fromMap({
  'schemaVersion': 2,
  'id': id,
  'category': 'feature',
  'name': '插件$id',
  'version': '1.0.0',
  'author': '测试',
  'description': '测试',
  'contributes': {
    'hooks': [
      {
        'target': target,
        'appearance': {'label': id},
      },
    ],
  },
});

void main() {
  testWidgets('功能分类列出纯 Hook 插件，取消或过期的确认不替换接管方，缺少目标时禁止提交', (tester) async {
    const host = 'host:schedule:add';
    const missing = 'plugin:owner:node:missing';
    final store = _Store();
    final container = ProviderContainer(
      overrides: [appStoreProvider.overrideWith((_) async => store)],
    );
    addTearDown(container.dispose);
    final manager = container.read(installedPluginsProvider.notifier);
    await manager.install(_hook('owner', host));
    await manager.setSuiteEnabled('owner', true);
    await manager.install(_hook('replacement', host));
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
          home: const PluginsView(initialTab: PluginCenterTab.features),
        ),
      ),
    );
    await tester.pumpAndSettle();
    Future<void> toggle(String id) async {
      final control = find.byWidgetPredicate(
        (w) => w is Switch && w.semanticLabel == '插件$id',
      );
      await tester.ensureVisible(control);
      await tester.tap(control);
      await tester.pumpAndSettle();
    }

    Future<void> decide(String label) async {
      await tester.tap(find.text(label));
      await tester.pumpAndSettle();
    }

    String? owner() => container
        .read(installedPluginsProvider)
        .requireValue
        .hookFor(host, HookChannel.appearance)
        ?.suite
        .id;
    await toggle('replacement');
    expect(
      find.descendant(
        of: find.byType(AlertDialog),
        matching: find.text('插件owner'),
      ),
      findsOneWidget,
    );
    await decide('取消');
    expect(owner(), 'owner');
    await toggle('replacement');
    await manager.install(_hook('orphan', missing));
    await decide('确定');
    expect(owner(), 'owner');
    await toggle('replacement');
    await decide('确定');
    expect(owner(), 'replacement');
    await toggle('orphan');
    expect(find.text(missing), findsOneWidget);
    expect(find.text('确定'), findsNothing);
    await decide('取消');
    expect(
      container
          .read(installedPluginsProvider)
          .requireValue
          .isSuiteEnabled('orphan'),
      isFalse,
    );
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpWidget(const SizedBox.shrink());
  });
}
