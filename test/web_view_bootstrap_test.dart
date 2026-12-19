import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hatucampushub/ui/page/web_view_bootstrap.dart';

class _Platform extends InAppWebViewPlatform {
  int calls = 0;
  Future<void> Function()? configure;

  @override
  PlatformInAppWebViewController createPlatformInAppWebViewControllerStatic() =>
      _Controller(this);
}

class _Controller extends PlatformInAppWebViewController {
  _Controller(this.owner)
    : super.implementation(
        const PlatformInAppWebViewControllerCreationParams(id: null),
      );

  final _Platform owner;

  @override
  Future<void> setWebContentsDebuggingEnabled(bool enabled) {
    expectSync(enabled, isFalse);
    owner.calls++;
    return owner.configure?.call() ?? Future.value();
  }
}

void main() {
  late _Platform platform;
  setUp(() {
    final previous = InAppWebViewPlatform.instance;
    platform = _Platform();
    InAppWebViewPlatform.instance = platform;
    if (previous != null) {
      addTearDown(() => InAppWebViewPlatform.instance = previous);
    }
  });

  Future<BuildContext> mount(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    return tester.element(find.byType(SizedBox));
  }

  testWidgets('首次保留一帧，七个并发调用仅配置一次，热启动不再等帧', (tester) async {
    final context = await mount(tester);
    final gate = Completer<void>();
    platform.configure = () => gate.future;
    final pending = Future.wait(
      List.generate(7, (_) => prepareWebView(context)),
    );
    await tester.idle();
    expect(platform.calls, 0);
    await tester.pump();
    expect(platform.calls, 1);
    gate.complete();
    await pending;
    var finished = false;
    unawaited(prepareWebView(context).then((_) => finished = true));
    await tester.idle();
    expect(finished, isTrue);
    expect(platform.calls, 1);
    expect(
      PlatformInAppWebViewController.debugLoggingSettings.enabled,
      isFalse,
    );
  });

  testWidgets('平台已配置时依旧等待新路由入场完成', (tester) async {
    final context = await mount(tester);
    final setup = prepareWebView(context);
    await tester.idle();
    await tester.pump();
    await setup;
    final navigator = GlobalKey<NavigatorState>();
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: Navigator(
          key: navigator,
          onGenerateRoute: (_) => PageRouteBuilder<void>(
            pageBuilder: (_, _, _) => const SizedBox(),
          ),
        ),
      ),
    );
    final key = GlobalKey();
    var finished = false;
    var taps = 0;
    unawaited(
      navigator.currentState!.push(
        PageRouteBuilder<void>(
          transitionDuration: const Duration(milliseconds: 300),
          pageBuilder: (_, _, _) => GestureDetector(
            key: key,
            behavior: HitTestBehavior.opaque,
            onTap: () {
              if (finished) taps++;
            },
            child: const SizedBox.expand(),
          ),
        ),
      ),
    );
    await tester.pump();
    unawaited(prepareWebView(key.currentContext!).then((_) => finished = true));
    await tester.pump(const Duration(milliseconds: 100));
    expect(finished, isFalse);
    await tester.pump(const Duration(milliseconds: 250));
    expect(finished, isTrue);
    await tester.tap(find.byKey(key));
    expect(taps, 1);
    expect(platform.calls, 1);
  });

  testWidgets('同步和异步配置错误都允许重试', (tester) async {
    final context = await mount(tester);
    for (final synchronous in [true, false]) {
      platform.configure = () {
        if (synchronous) throw StateError('同步失败');
        return Future.error(StateError('异步失败'));
      };
      final failed = expectLater(prepareWebView(context), throwsStateError);
      await tester.idle();
      await tester.pump();
      await failed;
    }
    platform.configure = null;
    final success = prepareWebView(context);
    await tester.idle();
    await tester.pump();
    await success;
    expect(platform.calls, 3);
  });

  testWidgets('卸载中的入口不会启动平台配置', (tester) async {
    final context = await mount(tester);
    final pending = prepareWebView(context);
    await tester.idle();
    await tester.pumpWidget(const SizedBox.shrink(key: ValueKey(1)));
    await pending;
    expect(platform.calls, 0);
  });

  testWidgets('配置期间切换平台，旧完成结果不能覆盖新平台', (tester) async {
    final context = await mount(tester);
    final gate = Completer<void>();
    platform.configure = () => gate.future;
    final pending = prepareWebView(context);
    await tester.idle();
    await tester.pump();
    final replacement = _Platform();
    InAppWebViewPlatform.instance = replacement;
    gate.complete();
    await tester.idle();
    expect(replacement.calls, 0);
    await tester.pump();
    await pending;
    expect(platform.calls, 1);
    expect(replacement.calls, 1);
  });
}
