import 'package:flutter/widgets.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hatucampushub/app/ui_localizations.dart';
import 'package:hatucampushub/l10n/l10n.dart';
import 'package:hatucampushub/views/login/ai_schedule_import_web_view.dart';
import 'package:prism_ui/prism_ui.dart';

import 'helpers/official_plugin_suites.dart';

class _Browser extends InAppWebViewPlatform {
  final views = <_View>[];

  @override
  PlatformInAppWebViewController createPlatformInAppWebViewControllerStatic() =>
      _Controller();

  @override
  PlatformInAppWebViewWidget createPlatformInAppWebViewWidget(
    PlatformInAppWebViewWidgetCreationParams params,
  ) {
    final view = _View(params);
    views.add(view);
    return view;
  }
}

class _Controller extends PlatformInAppWebViewController {
  _Controller()
    : super.implementation(
        const PlatformInAppWebViewControllerCreationParams(id: null),
      );

  @override
  Future<void> setWebContentsDebuggingEnabled(bool enabled) async {}
}

class _View extends PlatformInAppWebViewWidget {
  _View(super.params) : super.implementation();

  @override
  Widget build(BuildContext context) => const SizedBox.expand();

  @override
  T controllerFromPlatform<T>(PlatformInAppWebViewController controller) =>
      InAppWebViewController.fromPlatform(platform: controller) as T;

  @override
  void dispose() {}
}

void main() {
  testWidgets('导入页加载状态更新复用当前浏览器，重新打开独立创建', (tester) async {
    final previous = InAppWebViewPlatform.instance;
    final browser = _Browser();
    InAppWebViewPlatform.instance = browser;
    if (previous != null) {
      addTearDown(() => InAppWebViewPlatform.instance = previous);
    }
    for (var i = 1; i <= 2; i++) {
      await tester.pumpWidget(
        ProviderScope(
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
              builder: (_) => AiScheduleImportWebView(
                suite: loadOfficialAiScheduleDemoSuite(),
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.pump();
      expect(browser.views, hasLength(i));
      final view = browser.views.last;
      final controller = view.controllerFromPlatform<InAppWebViewController>(
        _Controller(),
      );
      final url = view.params.initialUrlRequest!.url!;
      view.params.onWebViewCreated!(controller);
      view.params.onLoadStop!(controller, url);
      await tester.pump();
      view.params.onLoadStart!(controller, url);
      await tester.pump();
      expect(browser.views, hasLength(i));
      await tester.pumpWidget(const SizedBox.shrink());
    }
  });
}
