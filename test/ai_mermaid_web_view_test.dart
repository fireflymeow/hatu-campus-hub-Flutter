import 'dart:convert';

import 'package:flutter/widgets.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hatucampushub/app/ui_localizations.dart';
import 'package:hatucampushub/l10n/l10n.dart';
import 'package:hatucampushub/views/ai/ai_mermaid_view.dart';
import 'package:prism_ui/prism_ui.dart';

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

  final scripts = <String>[];
  bool fail = false;

  @override
  Future<dynamic> evaluateJavascript({
    required String source,
    ContentWorld? contentWorld,
  }) async {
    scripts.add(source);
    if (fail) throw StateError('模拟渲染失败');
    return null;
  }

  @override
  Future<void> stopLoading() async {}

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
  testWidgets('图示完成加载与切换内容复用浏览器，失败重试独立创建', (tester) async {
    final previous = InAppWebViewPlatform.instance;
    final browser = _Browser();
    InAppWebViewPlatform.instance = browser;
    if (previous != null) {
      addTearDown(() => InAppWebViewPlatform.instance = previous);
    }
    final source = ValueNotifier('graph TD; A-->B');
    addTearDown(source.dispose);
    await tester.pumpWidget(
      PrismApp(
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
          builder: (_) => ValueListenableBuilder<String>(
            valueListenable: source,
            builder: (_, value, _) =>
                AiMermaidView(source: value, fullScreen: true),
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump();
    final view = browser.views.single;
    final platform = _Controller();
    final controller = view.controllerFromPlatform<InAppWebViewController>(
      platform,
    );
    final url = view.params.initialUrlRequest!.url!;
    expect(url.scheme, 'file');
    expect(view.params.initialSettings!.blockNetworkLoads, isTrue);
    expect(view.params.initialSettings!.javaScriptBridgeEnabled, isFalse);
    view.params.onWebViewCreated!(controller);
    view.params.onLoadStop!(controller, url);
    await tester.pump();
    expect(browser.views, hasLength(1));
    source.value = 'graph TD; C-->D';
    await tester.pump();
    expect(
      platform.scripts.last,
      contains(base64.encode(utf8.encode(source.value))),
    );
    expect(browser.views, hasLength(1));
    platform.fail = true;
    source.value = 'graph TD; E-->F';
    await tester.pump();
    await tester.pumpAndSettle();
    final retry = lookupAppLocalizations(const Locale('zh')).aiHubRetry;
    await tester.tap(find.text(retry));
    await tester.pump();
    expect(browser.views, hasLength(2));
    expect(browser.views.last, isNot(same(view)));
    await tester.pumpWidget(const SizedBox.shrink());
  });
}
