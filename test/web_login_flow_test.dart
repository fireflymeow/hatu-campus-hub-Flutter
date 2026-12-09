import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hatucampushub/app/app.dart';
import 'package:hatucampushub/app/appearance_preferences.dart';
import 'package:hatucampushub/data/app/app_controller.dart';
import 'package:hatucampushub/data/app/app_providers.dart';
import 'package:hatucampushub/data/app/app_state.dart';
import 'package:hatucampushub/data/app/app_store.dart';
import 'package:hatucampushub/data/login/school_origin.dart';
import 'package:hatucampushub/data/login/web_login_ua_store.dart';
import 'package:hatucampushub/l10n/l10n.dart';
import 'package:hatucampushub/views/login/web_login_view.dart';
import 'package:prism_ui/prism_ui.dart';

final _l10n = lookupAppLocalizations(const Locale('zh'));

void main() {
  testWidgets('网页会话启用导入，完整凭据才显示确认', (tester) async {
    final (app, browser) = await _pumpApp(tester, open: true);
    final view = browser.views.single;
    final import = find.widgetWithText(FilledButton, _l10n.loginImportAction);

    view.finishLoading(webLoginDefaultUrl);
    await _settle(tester);
    expect(tester.widget<FilledButton>(import).onPressed, isNull);

    view.controller.hasSession = true;
    await _settle(tester);
    expect(tester.widget<FilledButton>(import).onPressed, isNotNull);
    await tester.tap(import);
    await _settle(tester);
    expect(find.text(_l10n.loginErrorMissingCredentials), findsOneWidget);
    expect(find.text(_l10n.loginImportTitle), findsNothing);

    view.controller.scan = '{"a":"20260001","p":"test-password"}';
    await tester.tap(import);
    await _settle(tester);
    expect(find.text(_l10n.loginImportTitle), findsOneWidget);
    expect(app.imported, isEmpty);
    await tester.tap(find.text(_l10n.uiCancel));
    await _settle(tester);
    expect(app.imported, isEmpty);

    await tester.tap(import);
    await _settle(tester);
    await tester.tap(find.widgetWithText(TextButton, _l10n.loginImportAction));
    await _settle(tester);
    expect(app.imported, [('20260001', 'test-password')]);
    expect(find.byType(WebLoginView), findsNothing);
    expect(find.text(_l10n.coreSaveCredentialsTitle), findsOneWidget);
    expect(find.text(_l10n.coreSaveCredentialsDebugBody), findsOneWidget);
    expect(find.text(_l10n.coreSaveCredentialsBody), findsNothing);
    expect(view.controller.stopCalls, 1);
    expect(view.disposed, isTrue);
  });

  testWidgets('标题栏右侧四合一颗粒依次为网址、用浏览器打开、刷新和浏览器标识，正文不再保留旧工具条', (tester) async {
    final (_, browser) = await _pumpApp(tester, open: true);
    final view = browser.views.single;
    view.finishLoading(webLoginDefaultUrl);
    await _settle(tester);

    final group = find.byType(TonalButtonGroup);
    expect(group, findsOneWidget);
    final buttons = tester
        .widgetList<IconButton>(
          find.descendant(of: group, matching: find.byType(IconButton)),
        )
        .toList();
    expect(buttons.map((button) => button.tooltip), [
      _l10n.loginAddress,
      _l10n.webViewOpenInBrowser,
      _l10n.loginReload,
      _l10n.loginUaTitle,
    ]);
    // 旧正文工具条的地址输入框、标识文字按钮与溢出菜单都不再出现。
    expect(find.byType(EditableText), findsNothing);
    expect(find.text(_l10n.loginUaTitle), findsNothing);
    expect(find.byTooltip(_l10n.uiShowMore), findsNothing);

    // 网址图标预填当前地址，确认后按 HTTPS 补全导航。
    await tester.tap(find.byTooltip(_l10n.loginAddress));
    await _settle(tester);
    final field = find.descendant(
      of: find.byType(AlertDialog),
      matching: find.byType(EditableText),
    );
    expect(
      tester.widget<EditableText>(field).controller.text,
      webLoginDefaultUrl,
    );
    await tester.enterText(field, 'example.org/course');
    await tester.tap(find.text(_l10n.loginAddressGo));
    await _settle(tester);
    expect(view.controller.url.toString(), 'https://example.org/course');
    expect(find.byType(AlertDialog), findsNothing);

    // 刷新按钮重新加载当前网页。
    await tester.tap(find.byTooltip(_l10n.loginReload));
    await _settle(tester);
    expect(view.controller.reloads, 1);

    // 浏览器标识仍是原有选单，自定义项进入输入弹窗。
    await tester.tap(find.byTooltip(_l10n.loginUaTitle));
    await _settle(tester);
    expect(find.byType(PopupMenu), findsOneWidget);
    await tester.tap(find.text(_l10n.loginUaCustom));
    await _settle(tester);
    final custom = find.descendant(
      of: find.byType(AlertDialog),
      matching: find.byType(EditableText),
    );
    await tester.enterText(custom, 'test-custom-agent');
    await tester.tap(find.text(_l10n.loginUaDone));
    await _settle(tester);
    expect(view.controller.settings?.userAgent, 'test-custom-agent');
    expect(tester.takeException(), isNull);
  });

  for (final width in [390.0, 840.0]) {
    testWidgets('重复打开只压栈一次，关闭清理网页登录（$width）', (tester) async {
      final (app, browser) = await _pumpApp(tester, width: width, open: true);
      final view = browser.views.single;
      view.controller
        ..hasSession = true
        ..scan = '{"a":"20260001","p":"discard-this"}';
      view.finishLoading(webLoginDefaultUrl);
      app.setWebLoginOpen(true);
      app.setWebLoginOpen(true);
      await _settle(tester);
      expect(browser.views, hasLength(1));

      final import = find.widgetWithText(FilledButton, _l10n.loginImportAction);
      await tester.tap(import);
      await _settle(tester);
      expect(find.text(_l10n.loginImportTitle), findsOneWidget);

      app.setWebLoginOpen(false);
      await _settle(tester);
      expect(find.text(_l10n.loginImportTitle), findsNothing);
      expect(find.byType(WebLoginView), findsNothing);
      expect(view.controller.stopCalls, 1);
      expect(view.disposed, isTrue);
      final scans = view.controller.scanCalls;
      await tester.pump(const Duration(seconds: 2));
      expect(view.controller.scanCalls, scans);
      expect(app.imported, isEmpty);

      app.setWebLoginOpen(true);
      await _settle(tester);
      final reopened = browser.views.last;
      reopened.controller.hasSession = true;
      reopened.finishLoading(webLoginDefaultUrl);
      await _settle(tester);
      await tester.tap(import);
      await _settle(tester);
      expect(find.text(_l10n.loginImportTitle), findsNothing);

      await tester.binding.handlePopRoute();
      await _settle(tester);
      expect(app.state.webLoginOpen, isFalse);
      expect(find.byType(WebLoginView), findsNothing);
      expect(reopened.controller.stopCalls, 1);
    });
  }

  testWidgets('地址补 HTTPS、禁止非 HTTPS，外站不扫描', (tester) async {
    final (_, browser) = await _pumpApp(tester, open: true);
    final view = browser.views.single;
    expect(view.params.initialUrlRequest?.url.toString(), webLoginDefaultUrl);
    expect(view.params.initialUrlRequest?.method, 'GET');
    final settings = view.params.initialSettings!;
    expect(settings.allowFileAccess, isFalse);
    expect(settings.allowContentAccess, isFalse);
    expect(settings.javaScriptBridgeEnabled, isFalse);
    expect(settings.useShouldInterceptRequest, isFalse);
    expect(view.params.shouldInterceptRequest, isNull);
    expect(
      settings.mixedContentMode,
      MixedContentMode.MIXED_CONTENT_NEVER_ALLOW,
    );
    expect(find.byType(FloatingHeader), findsNothing);
    expect(browser.debugging, isFalse);

    await _go(tester, 'example.org/path');
    expect(view.controller.url.toString(), 'https://example.org/path');
    view.finishLoading('https://example.org/path');
    await _settle(tester);
    expect(view.controller.scanCalls, 0);

    await _go(tester, 'http://example.org');
    expect(view.controller.url.toString(), 'https://example.org/path');
    expect(find.text(_l10n.loginErrorHttpsOnly), findsOneWidget);
    await tester.tap(find.text(_l10n.uiCancel));
    await _settle(tester);
    for (final target in [
      'http://example.org',
      'file:///foo',
      'content://foo',
    ]) {
      final request = URLRequest(url: WebUri(target));
      final policy = await view.params.shouldOverrideUrlLoading!(
        view.publicController,
        NavigationAction(request: request, isForMainFrame: true),
      );
      expect(policy, NavigationActionPolicy.CANCEL);
    }
    await _settle(tester);
    expect(find.text(_l10n.loginErrorBlockedRedirect), findsOneWidget);
    final trust = await view.params.onReceivedServerTrustAuthRequest!(
      view.publicController,
      ServerTrustChallenge(
        protectionSpace: URLProtectionSpace(host: 'example.org'),
      ),
    );
    expect(trust?.action, ServerTrustAuthResponseAction.CANCEL);
    await _settle(tester);
    expect(find.text(_l10n.loginErrorCertificate), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('浏览器标识持久化，实际 UA 变化才刷新', (tester) async {
    final store = _PreferenceStore();
    final (app, browser) = await _pumpApp(tester, open: true, store: store);
    final view = browser.views.single;
    final ua = WebLoginUserAgentStore(store);

    Future<void> select(String option) async {
      await tester.tap(find.byTooltip(_l10n.loginUaTitle));
      await _settle(tester);
      await tester.tap(find.text(option));
      await _settle(tester);
    }

    expect(
      view.params.initialSettings?.userAgent,
      WebLoginUserAgent.dingTalk.value,
    );
    await select(_l10n.loginUaDingtalk);
    expect(view.controller.reloads, 0);
    await select(_l10n.loginUaSystemDefault);
    expect((await ua.read()).preset, WebLoginUserAgent.system);
    expect(view.controller.settings?.userAgent, 'test-system-agent');
    expect(view.controller.settings?.allowFileAccess, isFalse);
    expect(view.controller.reloads, 1);
    await select(_l10n.loginUaDingtalk);
    expect((await ua.read()).preset, WebLoginUserAgent.dingTalk);
    expect(
      view.controller.settings?.userAgent,
      WebLoginUserAgent.dingTalk.value,
    );
    expect(view.controller.reloads, 2);

    await select(_l10n.loginUaCustom);
    final input = find.descendant(
      of: find.byType(AlertDialog),
      matching: find.byType(EditableText),
    );
    await tester.enterText(input, 'test-custom-agent');
    await tester.tap(find.text(_l10n.loginUaDone));
    await _settle(tester);
    expect((await ua.read()).custom, 'test-custom-agent');
    expect(view.controller.reloads, 3);
    app.setWebLoginOpen(false);
    await _settle(tester);
    app.setWebLoginOpen(true);
    await _settle(tester);
    expect(
      browser.views.last.params.initialSettings?.userAgent,
      'test-custom-agent',
    );
  });

  testWidgets('键盘缩小网页视口并收起导入区', (tester) async {
    final (_, browser) = await _pumpApp(tester, open: true);
    final viewport = find.byKey(browser.views.single.viewport);
    final normalHeight = tester.getSize(viewport).height;
    tester.view.viewInsets = const FakeViewPadding(bottom: 320);
    await _settle(tester);
    expect(tester.getSize(viewport).height, lessThan(normalHeight));
    expect(find.text(_l10n.loginImportAction), findsNothing);
    expect(tester.takeException(), isNull);
  });

  for (final failSettings in [true, false]) {
    testWidgets('浏览器标识应用或重载失败后勾选与落盘一致（$failSettings）', (tester) async {
      final store = _PreferenceStore();
      final (_, browser) = await _pumpApp(tester, open: true, store: store);
      browser.views.single.controller
        ..failSettings = failSettings
        ..failReload = !failSettings;
      await tester.tap(find.byTooltip(_l10n.loginUaTitle));
      await _settle(tester);
      await tester.tap(find.text(_l10n.loginUaSystemDefault));
      await _settle(tester);

      expect(find.text(_l10n.loginErrorUaPreference), findsOneWidget);
      final expected = failSettings
          ? WebLoginUserAgent.dingTalk
          : WebLoginUserAgent.system;
      expect((await WebLoginUserAgentStore(store).read()).preset, expected);
      await tester.tap(find.byTooltip(_l10n.loginUaTitle));
      await _settle(tester);
      final menu = tester.widget<PopupMenu>(find.byType(PopupMenu));
      expect(
        menu.items.where((item) => item.checked == true).single.label,
        failSettings ? _l10n.loginUaDingtalk : _l10n.loginUaSystemDefault,
      );
    });
  }

  for (final choice in [true, false, null]) {
    testWidgets('保存凭据询问分支（$choice）', (tester) async {
      final (app, _) = await _pumpApp(tester, prompt: true);
      expect(find.text(_l10n.coreSaveCredentialsTitle), findsOneWidget);
      app.emit(app.state.copyWith(syncing: true));
      await _settle(tester);
      expect(find.text(_l10n.coreSaveCredentialsTitle), findsOneWidget);
      switch (choice) {
        case true:
          await tester.tap(find.text(_l10n.coreActionSave));
        case false:
          await tester.tap(find.text(_l10n.coreActionDontSave));
        case null:
          await tester.binding.handlePopRoute();
      }
      await _settle(tester);
      expect(app.saved, choice == null ? isEmpty : [choice]);
      expect(app.dismissCalls, choice == null ? 1 : 0);
      expect(find.text(_l10n.coreSaveCredentialsTitle), findsNothing);
    });
  }

  for (final issue in [AppIssue.passwordSaveFailed, AppIssue.storageFailed]) {
    testWidgets('保存失败说明（$issue）', (tester) async {
      final (app, _) = await _pumpApp(tester, prompt: true, issue: issue);
      await tester.tap(find.text(_l10n.coreActionSave));
      await _settle(tester);
      expect(app.saved, [true]);
      expect(app.state.authenticated, isTrue);
      expect(
        find.text(
          issue == AppIssue.passwordSaveFailed
              ? _l10n.appCredentialsSaveFailed
              : _l10n.loginErrorSessionSave,
        ),
        findsOneWidget,
      );

      await tester.tap(find.text(_l10n.coreActionGotIt));
      await _settle(tester);
      expect(app.dismissCalls, 1);
      expect(app.state.issue, isNull);
      expect(find.text(_l10n.coreActionGotIt), findsNothing);
    });
  }

  testWidgets('不保存时清理失败提示旧登录信息可能仍在', (tester) async {
    final (app, _) = await _pumpApp(
      tester,
      prompt: true,
      issue: AppIssue.storageFailed,
    );
    await tester.tap(find.text(_l10n.coreActionDontSave));
    await _settle(tester);
    expect(app.saved, [false]);
    expect(find.text(_l10n.coreCredentialsNotClearedTitle), findsOneWidget);
    expect(find.text(_l10n.appCredentialsClearFailed), findsOneWidget);
    expect(app.state.authenticated, isTrue);

    await tester.tap(find.text(_l10n.coreActionGotIt));
    await _settle(tester);
    expect(app.dismissCalls, 1);
    expect(app.state.issue, isNull);
    expect(find.text(_l10n.appCredentialsClearFailed), findsNothing);
  });

  testWidgets('网页未就绪时网址与刷新按钮一并禁用，就绪后恢复', (tester) async {
    final (_, browser) = await _pumpApp(tester, open: true, settle: false);
    IconButton button(String tooltip) => tester.widget<IconButton>(
      find.byWidgetPredicate(
        (widget) => widget is IconButton && widget.tooltip == tooltip,
      ),
    );
    expect(button(_l10n.loginAddress).onPressed, isNull);
    expect(button(_l10n.loginReload).onPressed, isNull);

    await _settle(tester);
    expect(browser.views, hasLength(1));
    expect(button(_l10n.loginAddress).onPressed, isNotNull);
    expect(button(_l10n.loginReload).onPressed, isNotNull);
  });

  testWidgets('地址弹窗内的错误提示随输入即时清除', (tester) async {
    final (_, browser) = await _pumpApp(tester, open: true);
    browser.views.single.finishLoading(webLoginDefaultUrl);
    await _settle(tester);

    await tester.tap(find.byTooltip(_l10n.loginAddress));
    await _settle(tester);
    final field = find.descendant(
      of: find.byType(AlertDialog),
      matching: find.byType(EditableText),
    );
    await tester.enterText(field, 'http://example.org/course');
    await tester.tap(find.text(_l10n.loginAddressGo));
    await _settle(tester);
    expect(find.byType(AlertDialog), findsOneWidget);
    expect(find.text(_l10n.loginErrorHttpsOnly), findsOneWidget);

    await tester.enterText(field, 'example.org/course');
    await tester.pump();
    expect(find.text(_l10n.loginErrorHttpsOnly), findsNothing);
  });

  testWidgets('连点网址按钮只打开一个地址弹窗', (tester) async {
    final (_, browser) = await _pumpApp(tester, open: true);
    browser.views.single.finishLoading(webLoginDefaultUrl);
    await _settle(tester);

    await tester.tap(find.byTooltip(_l10n.loginAddress));
    await tester.tap(find.byTooltip(_l10n.loginAddress), warnIfMissed: false);
    await _settle(tester);
    expect(find.byType(AlertDialog), findsOneWidget);
  });
}

Future<(_FakeApp, _FakeBrowser)> _pumpApp(
  WidgetTester tester, {
  double width = 390,
  bool open = false,
  bool prompt = false,
  AppIssue? issue,
  AppStore? store,
  bool settle = true,
}) async {
  tester.view.physicalSize = Size(width, 844);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final previousBrowser = InAppWebViewPlatform.instance;
  final browser = _FakeBrowser();
  InAppWebViewPlatform.instance = browser;
  if (previousBrowser != null) {
    addTearDown(() => InAppWebViewPlatform.instance = previousBrowser);
  }
  final app = _FakeApp(
    state: AppState(
      restoring: false,
      authenticated: prompt,
      account: prompt ? '20260001' : '',
      webLoginOpen: open,
      saveCredentialPrompt: prompt,
    ),
    issue: issue,
  );
  addTearDown(() async {
    await tester.pumpWidget(const SizedBox.shrink());
    await app.events.close();
  });
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        appearancePreferenceProvider.overrideWith(_DefaultAppearance.new),
        appControllerProvider.overrideWith((_) => app),
        appStoreProvider.overrideWith((_) => store ?? _PreferenceStore()),
      ],
      child: const HatuApp(),
    ),
  );
  if (settle) {
    await _settle(tester);
  } else {
    await tester.pump();
  }
  return (app, browser);
}

Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 10; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

/// 通过标题栏的网址胶囊打开地址弹窗并提交。
Future<void> _go(WidgetTester tester, String text) async {
  await tester.tap(find.byTooltip(_l10n.loginAddress));
  await _settle(tester);
  final field = find.descendant(
    of: find.byType(AlertDialog),
    matching: find.byType(EditableText),
  );
  await tester.enterText(field, text);
  await tester.testTextInput.receiveAction(TextInputAction.go);
  await _settle(tester);
}

class _DefaultAppearance extends AppearancePreference {
  @override
  Future<AppearanceSettings> build() async => const AppearanceSettings();
}

class _PreferenceStore implements AppStore {
  final _values = <String, String>{};

  @override
  Future<String?> readDevicePreference(String key) async => _values[key];

  @override
  Future<void> writeDevicePreference(String key, String value) async {
    _values[key] = value;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeApp implements AppController {
  _FakeApp({required this.state, this.issue});

  final events = StreamController<AppState>.broadcast();
  final imported = <(String, String)>[];
  final saved = <bool>[];
  final AppIssue? issue;
  var dismissCalls = 0;

  @override
  AppState state;

  @override
  Stream<AppState> get changes => events.stream;

  void emit(AppState next) {
    state = next;
    events.add(next);
  }

  @override
  void setWebLoginOpen(bool open) => emit(state.copyWith(webLoginOpen: open));

  @override
  Future<void> importFromWeb(String account, String password) async {
    imported.add((account, password));
    emit(
      state.copyWith(
        webLoginOpen: false,
        account: account,
        authenticated: true,
        saveCredentialPrompt: true,
      ),
    );
  }

  @override
  Future<void> resolveSaveCredentials(bool save) async {
    saved.add(save);
    emit(state.copyWith(saveCredentialPrompt: false, issue: issue));
  }

  @override
  void dismissCredentialPrompt() {
    dismissCalls++;
    emit(state.copyWith(saveCredentialPrompt: false, issue: null));
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeBrowser extends InAppWebViewPlatform {
  final views = <_FakeWebView>[];
  bool? debugging;

  @override
  PlatformInAppWebViewController createPlatformInAppWebViewControllerStatic() =>
      _FakeBrowserController(this);

  @override
  PlatformInAppWebViewWidget createPlatformInAppWebViewWidget(
    PlatformInAppWebViewWidgetCreationParams params,
  ) {
    final view = _FakeWebView(params, _FakeBrowserController(this));
    views.add(view);
    return view;
  }
}

class _FakeWebView extends PlatformInAppWebViewWidget {
  _FakeWebView(super.params, this.controller) : super.implementation();

  final _FakeBrowserController controller;
  late final publicController = controllerFromPlatform<InAppWebViewController>(
    controller,
  );
  final viewport = UniqueKey();
  var attached = false;
  var disposed = false;

  @override
  Widget build(BuildContext context) {
    if (!attached) {
      attached = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!disposed) params.onWebViewCreated!(publicController);
      });
    }
    return SizedBox.expand(key: viewport);
  }

  void finishLoading(String url) {
    controller.url = WebUri(url);
    params.onLoadStart!(publicController, controller.url);
    params.onLoadStop!(publicController, controller.url);
  }

  @override
  T controllerFromPlatform<T>(PlatformInAppWebViewController controller) =>
      InAppWebViewController.fromPlatform(platform: controller) as T;

  @override
  void dispose() => disposed = true;
}

class _FakeBrowserController extends PlatformInAppWebViewController {
  _FakeBrowserController(this.browser)
    : super.implementation(
        const PlatformInAppWebViewControllerCreationParams(id: null),
      );

  final _FakeBrowser browser;
  WebUri? url;
  String? scan;
  var hasSession = false;
  var stopCalls = 0;
  var scanCalls = 0;
  var reloads = 0;
  var failSettings = false;
  var failReload = false;
  InAppWebViewSettings? settings;

  @override
  Future<void> setWebContentsDebuggingEnabled(bool enabled) async {
    browser.debugging = enabled;
  }

  @override
  Future<WebUri?> getUrl() async => url;

  @override
  Future<String> getDefaultUserAgent() async => 'test-system-agent';

  @override
  Future<void> setSettings({required InAppWebViewSettings settings}) async {
    if (failSettings) throw PlatformException(code: 'test-settings-failed');
    this.settings = settings;
  }

  @override
  Future<void> reload() async {
    if (failReload) throw PlatformException(code: 'test-reload-failed');
    reloads++;
  }

  @override
  Future<dynamic> evaluateJavascript({
    required String source,
    ContentWorld? contentWorld,
  }) async {
    scanCalls++;
    return source.contains('getElementsByTagName') ? scan : hasSession;
  }

  @override
  Future<void> loadUrl({
    required URLRequest urlRequest,
    @Deprecated('Use allowingReadAccessTo instead')
    Uri? iosAllowingReadAccessTo,
    WebUri? allowingReadAccessTo,
  }) async {
    url = urlRequest.url;
  }

  @override
  Future<void> stopLoading() async => stopCalls++;
}
