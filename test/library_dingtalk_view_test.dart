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
import 'package:hatucampushub/data/dingtalk/dingtalk_launcher.dart';
import 'package:hatucampushub/data/dingtalk/dingtalk_provider.dart';
import 'package:hatucampushub/data/library/library_browser_store.dart';
import 'package:hatucampushub/data/library/library_databases.dart';
import 'package:hatucampushub/data/library/library_providers.dart';
import 'package:hatucampushub/data/library/library_qr_export.dart';
import 'package:hatucampushub/data/library/library_web_policy.dart';
import 'package:hatucampushub/data/library/library_wechat_entry.dart';
import 'package:hatucampushub/data/security/password_protection.dart';
import 'package:hatucampushub/data/security/secure_secret_store.dart';
import 'package:hatucampushub/data/timetable/timetable_preferences.dart';
import 'package:hatucampushub/l10n/l10n.dart';
import 'package:hatucampushub/ui/icons/icons.dart';
import 'package:hatucampushub/ui/shell/navigation_state.dart';
import 'package:hatucampushub/views/library/database_web_view.dart';
import 'package:hatucampushub/views/library/library_about_view.dart';
import 'package:hatucampushub/views/library/library_databases_view.dart';
import 'package:hatucampushub/views/library/library_image_viewer.dart';
import 'package:hatucampushub/views/library/library_seat_view.dart';
import 'package:hatucampushub/views/library/library_web_view.dart';
import 'package:prism_ui/prism_ui.dart';

import 'helpers/official_plugin_suites.dart';

final _l10n = lookupAppLocalizations(const Locale('zh'));

const _librarySectionTitle = '图书馆';
const _libraryAboutTitle = '图书馆简介';
const _libraryDatabasesTitle = '电子资源';
const _dingtalkSectionTitle = '钉钉校园服务';
const _dingtalkNightTitle = '晚归打卡';
const _dingtalkAffairsTitle = '学工主页';

const _libraryLoginUrl = 'https://mfindhatu.libsp.cn/#/login';

class _MemoryStore implements AppStore {
  final values = <String, String>{};

  @override
  Future<String?> readDevicePreference(String key) async => values[key];

  @override
  Future<void> writeDevicePreference(String key, String value) async {
    values[key] = value;
  }

  @override
  Future<void> deleteDevicePreference(String key) async {
    values.remove(key);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _DefaultAppearance extends AppearancePreference {
  @override
  Future<AppearanceSettings> build() async => const AppearanceSettings();
}

class _DefaultTimetableView extends TimetableViewPreference {
  @override
  Future<TimetableView> build() async => TimetableView.weekGrid;
}

class _FakeAppController implements AppController {
  _FakeAppController({required this.state});

  final events = StreamController<AppState>.broadcast();

  @override
  AppState state;

  @override
  Stream<AppState> get changes => events.stream;

  void emit(AppState next) {
    state = next;
    events.add(next);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeCleaner implements LibraryBrowserOriginCleaner {
  var markUsedCalls = 0;
  var clearOriginCalls = 0;
  var clearIfUsedCalls = 0;
  var _used = false;

  @override
  void markUsed() {
    markUsedCalls++;
    _used = true;
  }

  @override
  Future<void> clearLibraryOrigin() async {
    clearOriginCalls++;
    _used = false;
  }

  @override
  Future<void> clearIfUsed() async {
    clearIfUsedCalls++;
    if (_used) {
      await clearLibraryOrigin();
    }
  }
}

class _MemorySecretStorage implements SecretStorage {
  final values = <SecretPurpose, String>{};
  var failWrite = false;
  var failDelete = false;
  Completer<void>? readGate;
  Completer<void>? writeGate;

  @override
  Future<String?> read(SecretPurpose purpose) async {
    if (readGate != null) {
      await readGate!.future;
    }
    return values[purpose];
  }

  @override
  Future<void> write(SecretPurpose purpose, String value) async {
    if (writeGate != null) {
      await writeGate!.future;
    }
    if (failWrite) throw StateError('write failed');
    values[purpose] = value;
  }

  @override
  Future<void> delete(SecretPurpose purpose) async {
    if (failDelete) throw StateError('delete failed');
    values.remove(purpose);
  }
}

class _FakeKeyProbe implements KeySecurityLevelProbe {
  _FakeKeyProbe([this.level = KeySecurityLevel.tee]);

  KeySecurityLevel level;
  Completer<void>? gate;

  @override
  Future<KeySecurityLevel> levelFor(
    SecretPurpose purpose, {
    required bool create,
  }) async {
    if (gate != null) {
      await gate!.future;
    }
    return level;
  }
}

class _FakeBrowser extends InAppWebViewPlatform {
  final views = <_FakeWebView>[];
  bool? debugging;

  @override
  PlatformInAppWebViewController createPlatformInAppWebViewControllerStatic() =>
      _FakeWebViewController(this);

  @override
  PlatformInAppWebViewWidget createPlatformInAppWebViewWidget(
    PlatformInAppWebViewWidgetCreationParams params,
  ) {
    final view = _FakeWebView(params, _FakeWebViewController(this));
    views.add(view);
    return view;
  }
}

class _FakeWebView extends PlatformInAppWebViewWidget {
  _FakeWebView(super.params, this.controller) : super.implementation();

  final _FakeWebViewController controller;
  late final publicController = controllerFromPlatform<InAppWebViewController>(
    controller,
  );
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
    return const SizedBox.expand();
  }

  void finishLoading(String url) {
    controller.url = WebUri(url);
    params.onLoadStart?.call(publicController, controller.url);
    params.onLoadStop?.call(publicController, controller.url);
  }

  void updateHistory(String url) {
    controller.url = WebUri(url);
    params.onUpdateVisitedHistory?.call(
      publicController,
      controller.url,
      false,
    );
  }

  @override
  T controllerFromPlatform<T>(PlatformInAppWebViewController controller) =>
      InAppWebViewController.fromPlatform(platform: controller) as T;

  @override
  void dispose() => disposed = true;
}

class _FakeWebViewController extends PlatformInAppWebViewController {
  _FakeWebViewController(this.browser)
    : super.implementation(
        const PlatformInAppWebViewControllerCreationParams(id: null),
      );

  final _FakeBrowser browser;
  WebUri? url;
  var canGoBackValue = false;
  var goBackCalls = 0;
  var clearHistoryCalls = 0;
  var stopCalls = 0;
  final loadedUrls = <String>[];
  final evaluatedScripts = <String>[];
  Object? evaluateResult = 'filled';

  @override
  Future<void> setWebContentsDebuggingEnabled(bool enabled) async {
    browser.debugging = enabled;
  }

  @override
  Future<WebUri?> getUrl() async => url;

  @override
  Future<bool> canGoBack() async => canGoBackValue;

  @override
  Future<void> goBack() async {
    goBackCalls++;
    canGoBackValue = false;
  }

  @override
  Future<void> clearHistory() async {
    clearHistoryCalls++;
  }

  @override
  Future<void> loadUrl({
    required URLRequest urlRequest,
    @Deprecated('Use allowingReadAccessTo instead')
    Uri? iosAllowingReadAccessTo,
    WebUri? allowingReadAccessTo,
  }) async {
    url = urlRequest.url;
    loadedUrls.add(urlRequest.url.toString());
  }

  @override
  Future<dynamic> evaluateJavascript({
    required String source,
    ContentWorld? contentWorld,
  }) async {
    evaluatedScripts.add(source);
    return evaluateResult;
  }

  @override
  Future<void> stopLoading() async {
    stopCalls++;
  }
}

Future<void> _settle(WidgetTester tester, {int ticks = 10}) async {
  for (var i = 0; i < ticks; i++) {
    await tester.pump(const Duration(milliseconds: 80));
  }
}

Future<
  ({
    _FakeAppController app,
    _FakeBrowser browser,
    _FakeCleaner cleaner,
    _MemorySecretStorage storage,
    _FakeKeyProbe probe,
  })
>
_pumpFeaturesApp(
  WidgetTester tester, {
  AppState? state,
  DingTalkLauncher? dingTalkLauncher,
  Future<bool> Function(String url)? externalOpener,
  Future<LibraryQrSaveResult> Function()? qrSaver,
  Future<bool> Function()? weChatOpener,
  KeySecurityLevel probeLevel = KeySecurityLevel.tee,
  Size size = const Size(390, 844),
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);

  final previousBrowser = InAppWebViewPlatform.instance;
  final browser = _FakeBrowser();
  InAppWebViewPlatform.instance = browser;
  if (previousBrowser != null) {
    addTearDown(() => InAppWebViewPlatform.instance = previousBrowser);
  }

  final app = _FakeAppController(
    state:
        state ??
        const AppState(
          restoring: false,
          authenticated: true,
          account: '20260001',
        ),
  );
  final store = _MemoryStore();
  await seedOfficialSuites(store, hatuCampus: true, homework: false);
  final cleaner = _FakeCleaner();
  final storage = _MemorySecretStorage();
  final probe = _FakeKeyProbe(probeLevel);

  addTearDown(() async {
    await tester.pumpWidget(const SizedBox.shrink());
    await app.events.close();
  });

  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        appearancePreferenceProvider.overrideWith(_DefaultAppearance.new),
        timetableViewPreferenceProvider.overrideWith(_DefaultTimetableView.new),
        appControllerProvider.overrideWith((_) => app),
        appStoreProvider.overrideWith((_) => store),
        libraryBrowserCleanerProvider.overrideWithValue(cleaner),
        librarySecretStorageProvider.overrideWithValue(storage),
        libraryKeySecurityProbeProvider.overrideWithValue(probe),
        if (dingTalkLauncher != null)
          dingTalkLauncherProvider.overrideWithValue(dingTalkLauncher),
        if (externalOpener != null)
          libraryExternalUrlOpenerProvider.overrideWithValue(externalOpener),
        if (qrSaver != null) libraryQrSaveProvider.overrideWithValue(qrSaver),
        if (weChatOpener != null)
          libraryWeChatOpenerProvider.overrideWithValue(weChatOpener),
      ],
      child: const HatuApp(),
    ),
  );
  await _settle(tester);

  ProviderScope.containerOf(tester.element(find.byType(HatuApp)))
      .read(profileFeatureRequestProvider.notifier)
      .open();
  await _settle(tester);

  return (
    app: app,
    browser: browser,
    cleaner: cleaner,
    storage: storage,
    probe: probe,
  );
}

Future<void> _tapFeature(WidgetTester tester, String label) async {
  final target = find.text(label);
  await Scrollable.ensureVisible(tester.element(target), alignment: 0.5);
  await _settle(tester);
  await tester.tap(target.hitTestable());
}

void main() {
  testWidgets('功能页展示图书馆四入口与钉钉两入口，访客模式可进入图书馆四页并返回', (tester) async {
    await _pumpFeaturesApp(
      tester,
      state: const AppState(restoring: false, authenticated: false),
    );

    expect(find.text(_librarySectionTitle), findsOneWidget);
    expect(find.text(_l10n.featureEntryLibraryPersonal), findsOneWidget);
    expect(find.text(_l10n.featureEntryLibrarySeats), findsOneWidget);
    expect(find.text(_libraryAboutTitle), findsOneWidget);
    expect(find.text(_libraryDatabasesTitle), findsOneWidget);

    final featuresScrollable = find.descendant(
      of: find.byKey(const PageStorageKey('profile-scroll')),
      matching: find.byType(Scrollable),
    );
    await tester.scrollUntilVisible(
      find.text(_dingtalkAffairsTitle),
      200,
      scrollable: featuresScrollable,
    );
    expect(find.text(_dingtalkSectionTitle), findsOneWidget);
    expect(find.text(_dingtalkNightTitle), findsOneWidget);
    expect(find.text(_dingtalkAffairsTitle), findsOneWidget);
    expect(find.text('心理健康'), findsNothing);
    expect(find.textContaining('点名'), findsNothing);
    expect(find.textContaining('小程序'), findsNothing);

    await tester.drag(featuresScrollable, const Offset(0, 400));
    await _settle(tester);

    for (final (label, pageType) in [
      (_l10n.featureEntryLibraryPersonal, LibraryWebView),
      (_l10n.featureEntryLibrarySeats, LibrarySeatView),
      (_libraryAboutTitle, LibraryAboutView),
      (_libraryDatabasesTitle, LibraryDatabasesView),
    ]) {
      await _tapFeature(tester, label);
      await _settle(tester);
      expect(find.byType(pageType), findsOneWidget);

      await tester.tap(
        find.byWidgetPredicate(
          (widget) =>
              widget is AppBarActionButton &&
              widget.data.tooltip == _l10n.uiBack,
        ),
      );
      await _settle(tester);
      expect(find.text(_librarySectionTitle), findsOneWidget);
    }
  });

  testWidgets('钉钉两入口支持浮窗成功提示、800ms 节流、前台恢复重置及失败弹窗复制原网址', (tester) async {
    var now = 0;
    var shouldFail = false;
    final sentUris = <String>[];
    String? copiedText;

    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'Clipboard.setData') {
        copiedText =
            (call.arguments as Map<Object?, Object?>)['text'] as String?;
      }
      return null;
    });
    addTearDown(
      () => messenger.setMockMethodCallHandler(SystemChannels.platform, null),
    );

    final launcher = DingTalkLauncher(
      now: () => now,
      launch: (uri) async {
        if (shouldFail) {
          throw PlatformException(code: 'ActivityNotFound');
        }
        sentUris.add(uri);
      },
    );

    await _pumpFeaturesApp(tester, dingTalkLauncher: launcher);
    final featuresScrollable = find.descendant(
      of: find.byKey(const PageStorageKey('profile-scroll')),
      matching: find.byType(Scrollable),
    );
    await tester.scrollUntilVisible(
      find.text(_dingtalkAffairsTitle),
      200,
      scrollable: featuresScrollable,
    );
    await Scrollable.ensureVisible(
      tester.element(find.text(_dingtalkNightTitle)),
      alignment: 0.4,
    );
    await _settle(tester);

    // 首次点击发起请求，通过底部 Toast 提示「已发起钉钉打开请求」。
    await tester.tap(find.text(_dingtalkNightTitle));
    await _settle(tester);
    expect(sentUris, [DingTalkService.nightCheckIn.intentUri]);
    expect(find.text(_l10n.dingtalkOpenRequested), findsOneWidget);

    // 800ms 内重复点击其他钉钉入口被节流抑制。
    now = 500;
    await tester.tap(find.text(_dingtalkAffairsTitle));
    await _settle(tester);
    expect(sentUris, hasLength(1));

    // 前台恢复调用 onResume 后立即解除节流。
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await _settle(tester);
    await tester.pump(const Duration(milliseconds: 500));
    await tester.tap(find.text(_dingtalkAffairsTitle));
    await _settle(tester);
    expect(sentUris, [
      DingTalkService.nightCheckIn.intentUri,
      DingTalkService.studentAffairs.intentUri,
    ]);

    // 超过 800ms 后模拟失败：弹出说明窗展示原 HTTPS 地址，严禁商店/下载引导。
    now = 1400;
    shouldFail = true;
    await tester.tap(find.text(_dingtalkAffairsTitle));
    await _settle(tester);
    expect(find.text(_l10n.dingtalkOpenFailedTitle), findsOneWidget);
    expect(find.text(_l10n.dingtalkOpenFailedHint), findsOneWidget);
    expect(find.text(_l10n.dingtalkOpenFailed), findsOneWidget);
    expect(find.text(_l10n.dingtalkOriginalUrlLabel), findsOneWidget);
    expect(find.text(DingTalkService.studentAffairs.url), findsOneWidget);
    // 失败只提示与复制，不引导商店、下载或浏览器。
    expect(find.text('去应用商店'), findsNothing);
    expect(find.textContaining('浏览器'), findsNothing);
    expect(find.textContaining('应用商店'), findsNothing);

    // 点关闭不复制。
    await tester.tap(find.text(_l10n.uiClose));
    await _settle(tester);
    expect(find.text(_l10n.dingtalkOpenFailedTitle), findsNothing);
    expect(copiedText, isNull);

    // 失败后门控自动重置，再次点击立刻弹失败窗并点「复制网址」。
    await tester.tap(find.text(_dingtalkNightTitle));
    await _settle(tester);
    expect(find.text(DingTalkService.nightCheckIn.url), findsOneWidget);
    await tester.tap(find.text(_l10n.dingtalkCopyUrl));
    await _settle(tester);
    expect(copiedText, DingTalkService.nightCheckIn.url);
    expect(find.text(_l10n.dingtalkUrlCopied), findsOneWidget);
    await tester.pump(const Duration(seconds: 3));
    await _settle(tester);
  });

  testWidgets('个人图书馆覆盖安全策略、填充弹窗、离页关闭填充、返回键退网页与离页清理本馆源', (tester) async {
    final externalOpened = <String>[];
    var externalSucceeds = true;

    final env = await _pumpFeaturesApp(
      tester,
      externalOpener: (url) async {
        externalOpened.add(url);
        return externalSucceeds;
      },
    );

    await tester.tap(find.text(_l10n.featureEntryLibraryPersonal));
    await _settle(tester);

    expect(env.cleaner.markUsedCalls, 1);
    expect(env.browser.debugging, isFalse);
    // WebView 挂载后不再在平台视图上方叠加居中加载卡片。
    expect(find.text(_l10n.libraryLoading), findsNothing);
    final view = env.browser.views.single;
    expect(view.params.initialUrlRequest?.url.toString(), libraryHome);
    expect(view.params.initialUrlRequest?.method, 'GET');
    final settings = view.params.initialSettings!;
    expect(settings.javaScriptBridgeEnabled, isFalse);
    expect(settings.thirdPartyCookiesEnabled, isFalse);
    expect(settings.allowFileAccess, isFalse);
    expect(settings.allowContentAccess, isFalse);
    expect(
      settings.regexToCancelSubFramesLoading,
      librarySubFrameCancelPattern,
    );
    expect(
      settings.mixedContentMode,
      MixedContentMode.MIXED_CONTENT_NEVER_ALLOW,
    );

    Finder autofillButton() => find.byWidgetPredicate(
      (widget) =>
          widget is AppBarActionButton &&
          widget.data.tooltip == _l10n.featureLibraryAutofill,
    );

    // 在本馆首页不能触发填充。
    view.finishLoading(libraryHome);
    await _settle(tester);
    expect(
      tester.widget<AppBarActionButton>(autofillButton()).data.onPressed,
      isNull,
    );

    // 外站 HTTPS 主框架交系统打开；失败给提示；HTTP/file/content 阻止。
    final externalPolicy = await view.params.shouldOverrideUrlLoading!(
      view.publicController,
      NavigationAction(
        request: URLRequest(url: WebUri('https://example.org/book')),
        isForMainFrame: true,
      ),
    );
    expect(externalPolicy, NavigationActionPolicy.CANCEL);
    expect(externalOpened, ['https://example.org/book']);

    externalSucceeds = false;
    await view.params.shouldOverrideUrlLoading!(
      view.publicController,
      NavigationAction(
        request: URLRequest(url: WebUri('https://example.org/fail')),
        isForMainFrame: true,
      ),
    );
    await _settle(tester);
    expect(find.text(_l10n.libraryErrorExternalBrowser), findsOneWidget);

    for (final blocked in [
      'http://mfindhatu.libsp.cn/#/login',
      'file:///etc/hosts',
      'content://media/external/images/1',
    ]) {
      final nav = await view.params.shouldOverrideUrlLoading!(
        view.publicController,
        NavigationAction(
          request: URLRequest(url: WebUri(blocked)),
          isForMainFrame: true,
        ),
      );
      expect(nav, NavigationActionPolicy.CANCEL);
    }
    expect(view.params.initialSettings?.useShouldInterceptRequest, isFalse);
    expect(view.params.shouldInterceptRequest, isNull);
    expect(find.byType(FloatingHeader), findsNothing);
    await _settle(tester);
    expect(find.text(_l10n.libraryErrorBlockedNavigation), findsOneWidget);

    // 进入精确安全登录页，启用填充按钮。
    view.updateHistory(_libraryLoginUrl);
    await _settle(tester);
    expect(
      tester.widget<AppBarActionButton>(autofillButton()).data.onPressed,
      isNotNull,
    );

    // 打开填充弹窗：确认清晰说明文案、查看默认登录说明并返回；查看密码保护说明并启用保存。
    await tester.tap(autofillButton());
    await _settle(tester);
    expect(find.text(_l10n.libraryAutofillDialogTitle), findsOneWidget);
    expect(
      find.text(
        _l10n.libraryAutofillInlineLabel + _l10n.libraryAutofillInlineBody,
      ),
      findsOneWidget,
    );
    expect(
      find.text(
        _l10n.libraryDefaultPasswordInlineLabel +
            _l10n.libraryDefaultPasswordInlineBody,
      ),
      findsOneWidget,
    );

    await tester.tap(find.text(_l10n.libraryDefaultLoginTitle));
    await _settle(tester);
    expect(find.text(_l10n.libraryDefaultLoginCredentials), findsOneWidget);
    expect(find.text(_l10n.libraryDefaultLoginNote), findsOneWidget);
    expect(find.textContaining('若从未修改过'), findsNothing);
    await tester.tap(find.text(_l10n.libraryDefaultLoginBack));
    await _settle(tester);

    final fields = find.descendant(
      of: find.byType(AlertDialog),
      matching: find.byType(EditableText),
    );
    await tester.enterText(fields.at(0), '20260001');
    await tester.enterText(fields.at(1), 'lib-secret');
    await _settle(tester);

    // 开启记住密码弹出保护说明，debug 测试下显示调试文案且不重复自动填充说明。
    await tester.tap(find.byType(Switch));
    await _settle(tester);
    expect(find.text(_l10n.libraryPasswordProtectionTitle), findsOneWidget);
    expect(find.text(_l10n.libraryPasswordProtectionDebugBody), findsOneWidget);
    expect(find.textContaining('自动为你填充'), findsNothing);
    await tester.tap(find.text(_l10n.libraryPasswordProtectionConfirm));
    await _settle(tester);

    // 模拟保存失败：弹窗保持打开并在弹窗内提示错误。
    env.storage.failWrite = true;
    await tester.tap(find.text(_l10n.libraryAutofillSubmit));
    await _settle(tester);
    expect(find.text(_l10n.libraryAutofillSaveFailed), findsOneWidget);
    expect(find.text(_l10n.libraryAutofillDialogTitle), findsOneWidget);
    expect(view.controller.evaluatedScripts, isEmpty);

    // 恢复存储后提交：保存凭据、注入填充脚本、关闭弹窗并提示已填入。
    env.storage.failWrite = false;
    await tester.tap(find.text(_l10n.libraryAutofillSubmit));
    await _settle(tester);
    expect(find.text(_l10n.libraryAutofillDialogTitle), findsNothing);
    expect(find.text(_l10n.libraryAutofillFilled), findsOneWidget);
    expect(view.controller.evaluatedScripts, hasLength(1));
    expect(view.controller.evaluatedScripts.single, contains('20260001'));
    expect(view.controller.evaluatedScripts.single, contains('lib-secret'));
    expect(
      env.storage.values.containsKey(SecretPurpose.libraryPassword),
      isTrue,
    );

    // 再次打开弹窗，可删除已保存账密；随后离开登录页，立即关闭弹窗并说明原因。
    await tester.tap(autofillButton());
    await _settle(tester);
    expect(find.text(_l10n.libraryAutofillClearSaved), findsOneWidget);
    await tester.tap(find.text(_l10n.libraryAutofillClearSaved));
    await _settle(tester);
    expect(
      env.storage.values.containsKey(SecretPurpose.libraryPassword),
      isFalse,
    );
    expect(find.text(_l10n.libraryAutofillClearSavedDone), findsOneWidget);

    view.updateHistory(libraryHome);
    await _settle(tester);
    expect(find.text(_l10n.libraryAutofillDialogTitle), findsNothing);
    expect(find.text(_l10n.libraryAutofillPageLeftReenter), findsOneWidget);
    expect(
      tester.widget<AppBarActionButton>(autofillButton()).data.onPressed,
      isNull,
    );

    // 模拟加载凭据期间离开登录页，同样自动关闭弹窗。
    view.updateHistory(_libraryLoginUrl);
    await _settle(tester);
    final probeGate = Completer<void>();
    env.probe.gate = probeGate;
    await tester.tap(autofillButton());
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 120));
    expect(find.text(_l10n.libraryAutofillDialogTitle), findsOneWidget);

    view.updateHistory(libraryHome);
    probeGate.complete();
    env.probe.gate = null;
    await _settle(tester);
    expect(find.text(_l10n.libraryAutofillDialogTitle), findsNothing);
    expect(find.text(_l10n.libraryAutofillPageLeftReenter), findsOneWidget);

    // 证书错误停止加载、撤销填充资格并展示错误提示。
    view.updateHistory(_libraryLoginUrl);
    await _settle(tester);
    final trust = await view.params.onReceivedServerTrustAuthRequest!(
      view.publicController,
      ServerTrustChallenge(
        protectionSpace: URLProtectionSpace(host: libraryHost),
      ),
    );
    expect(trust?.action, ServerTrustAuthResponseAction.CANCEL);
    await _settle(tester);
    expect(find.text(_l10n.libraryErrorCertificate), findsOneWidget);
    expect(view.controller.stopCalls, greaterThanOrEqualTo(1));
    expect(
      tester.widget<AppBarActionButton>(autofillButton()).data.onPressed,
      isNull,
    );

    // 网页可后退时返回键优先退网页，再按一次才退出页面并清理本馆源。
    view.controller.canGoBackValue = true;
    view.finishLoading(libraryHome);
    await _settle(tester);

    final backButton = find.byWidgetPredicate(
      (widget) =>
          widget is AppBarActionButton && widget.data.tooltip == _l10n.uiBack,
    );
    await tester.tap(backButton);
    await _settle(tester);
    expect(view.controller.goBackCalls, 1);
    expect(find.byType(LibraryWebView), findsOneWidget);

    await tester.tap(backButton);
    await _settle(tester);
    expect(find.byType(LibraryWebView), findsNothing);
    expect(env.cleaner.clearOriginCalls, 1);
    expect(view.disposed, isTrue);
  });

  testWidgets('换号时个人图书馆先停载、换空白页、清历史，再按源清理本馆', (tester) async {
    final env = await _pumpFeaturesApp(
      tester,
      state: const AppState(restoring: false, authenticated: false),
    );

    await tester.tap(find.text(_l10n.featureEntryLibraryPersonal));
    await _settle(tester);
    final view = env.browser.views.single;
    view.finishLoading(libraryHome);
    await _settle(tester);
    expect(view.controller.stopCalls, 0);
    expect(view.controller.loadedUrls, isNot(contains('about:blank')));
    expect(env.cleaner.clearOriginCalls, 0);

    // 访客 → 登录：任何所有者变化都要换掉旧会话。
    env.app.emit(
      const AppState(
        restoring: false,
        authenticated: true,
        account: '20260002',
      ),
    );
    await _settle(tester);
    expect(view.controller.stopCalls, 1);
    expect(view.controller.loadedUrls.last, 'about:blank');
    expect(view.controller.clearHistoryCalls, 1);
    expect(env.cleaner.clearOriginCalls, 1);
    expect(find.byType(LibraryWebView), findsOneWidget);

    // 同一账号的普通状态变化不重做清理。
    env.app.emit(
      const AppState(
        restoring: false,
        authenticated: true,
        account: '20260002',
      ),
    );
    await _settle(tester);
    expect(view.controller.stopCalls, 1);
    expect(env.cleaner.clearOriginCalls, 1);

    // 换到另一个账号：再来一遍。
    view.finishLoading(libraryHome);
    await _settle(tester);
    env.app.emit(
      const AppState(
        restoring: false,
        authenticated: true,
        account: '20260003',
      ),
    );
    await _settle(tester);
    expect(view.controller.stopCalls, 2);
    expect(view.controller.loadedUrls.last, 'about:blank');
    expect(view.controller.clearHistoryCalls, 2);
    expect(env.cleaner.clearOriginCalls, 2);
  });

  testWidgets('个人图书馆与数据库网页的系统返回键总是实时查询网页历史', (tester) async {
    final env = await _pumpFeaturesApp(tester);

    await tester.tap(find.text(_l10n.featureEntryLibraryPersonal));
    await _settle(tester);
    final libraryView = env.browser.views.single;

    // 页面还没报过任何历史状态：返回键仍要实时查询，不能直接关页。
    libraryView.controller.canGoBackValue = true;
    await tester.binding.handlePopRoute();
    await _settle(tester);
    expect(libraryView.controller.goBackCalls, 1);
    expect(find.byType(LibraryWebView), findsOneWidget);

    libraryView.controller.canGoBackValue = false;
    await tester.binding.handlePopRoute();
    await _settle(tester);
    expect(find.byType(LibraryWebView), findsNothing);

    // 数据库网页同样先退网页，再退页。
    await _tapFeature(tester, _libraryDatabasesTitle);
    await _settle(tester);
    await tester.scrollUntilVisible(
      find.text(_l10n.libraryHbnAgricultureName),
      200,
    );
    await tester.tap(find.text(_l10n.libraryHbnAgricultureName));
    await _settle(tester);
    final databaseView = env.browser.views.last;

    databaseView.controller.canGoBackValue = true;
    await tester.binding.handlePopRoute();
    await _settle(tester);
    expect(databaseView.controller.goBackCalls, 1);
    expect(find.byType(DatabaseWebView), findsOneWidget);

    databaseView.controller.canGoBackValue = false;
    await tester.binding.handlePopRoute();
    await _settle(tester);
    expect(find.byType(DatabaseWebView), findsNothing);
  });

  testWidgets('座位预约覆盖放大二维码、复制昵称、保存三态、微信打开失败与步骤展开收起', (tester) async {
    var saveResult = LibraryQrSaveResult.saved;
    var weChatOpened = false;
    String? copiedText;

    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'Clipboard.setData') {
        copiedText =
            (call.arguments as Map<Object?, Object?>)['text'] as String?;
      }
      return null;
    });
    addTearDown(
      () => messenger.setMockMethodCallHandler(SystemChannels.platform, null),
    );

    await _pumpFeaturesApp(
      tester,
      qrSaver: () async => saveResult,
      weChatOpener: () async => weChatOpened,
    );

    await tester.tap(find.text(_l10n.featureEntryLibrarySeats));
    await _settle(tester);

    expect(find.text(_l10n.librarySeatQrTitle), findsOneWidget);
    final qrImages = tester
        .widgetList<Image>(find.byType(Image))
        .map((w) => w.image)
        .whereType<AssetImage>()
        .map((a) => a.assetName);
    expect(qrImages, contains(libraryQrAsset));

    // 点击二维码打开全屏查看器并轻点关闭。
    await tester.tap(find.byType(Image).first);
    await _settle(tester);
    expect(find.byType(LibraryImageViewer), findsOneWidget);
    expect(find.text(_l10n.librarySeatQrViewerTitle), findsOneWidget);
    await tester.tap(
      find.byWidgetPredicate(
        (widget) =>
            widget is AppBarActionButton &&
            widget.data.tooltip == _l10n.libraryImageClose,
      ),
    );
    await _settle(tester);
    expect(find.byType(LibraryImageViewer), findsNothing);

    // 复制公众号昵称。
    await tester.tap(find.text(_l10n.librarySeatCopyNickname));
    await _settle(tester);
    expect(copiedText, libraryNickname);
    expect(
      find.text(_l10n.librarySeatNicknameCopiedTemplate(libraryNickname)),
      findsOneWidget,
    );

    // 保存二维码：成功 / 权限拒绝 / 失败。
    await tester.tap(find.text(_l10n.librarySeatSaveQr));
    await _settle(tester);
    expect(find.text(_l10n.librarySeatSaveSuccess), findsOneWidget);

    saveResult = LibraryQrSaveResult.permissionDenied;
    await tester.tap(find.text(_l10n.librarySeatSaveQr));
    await _settle(tester);
    expect(find.text(_l10n.librarySeatSavePermissionDenied), findsOneWidget);

    saveResult = LibraryQrSaveResult.failed;
    await tester.tap(find.text(_l10n.librarySeatSaveQr));
    await _settle(tester);
    expect(find.text(_l10n.librarySeatSaveFailed), findsOneWidget);

    // 打开微信失败提示，并自动复制公众号昵称；成功后清掉旧失败提示并弹出消息浮窗。
    copiedText = null;
    await tester.tap(find.text(_l10n.librarySeatOpenWeChat));
    await _settle(tester);
    expect(copiedText, libraryNickname);
    expect(find.text(_l10n.librarySeatOpenWeChatFailed), findsOneWidget);

    copiedText = null;
    weChatOpened = true;
    await tester.tap(find.text(_l10n.librarySeatOpenWeChat));
    await _settle(tester);
    expect(copiedText, libraryNickname);
    expect(find.text(_l10n.librarySeatOpenWeChatFailed), findsNothing);
    expect(find.text('已复制「$libraryNickname」，正在打开微信'), findsOneWidget);

    // 预约步骤默认收起且图标与标题垂直居中对齐，点击展开再点击收起。
    expect(find.text(_l10n.librarySeatHowToBody), findsNothing);
    await tester.scrollUntilVisible(
      find.text(_l10n.librarySeatHowToTitle),
      200,
    );
    final guideItem = find.ancestor(
      of: find.text(_l10n.librarySeatHowToTitle),
      matching: find.byType(DecorationListItem),
    );
    expect(
      tester.widget<DecorationListItem>(guideItem).alignment,
      ListRowAlignment.center,
    );
    final collapsedTitleCenter = tester
        .getCenter(find.text(_l10n.librarySeatHowToTitle))
        .dy;
    final collapsedIcons = find.descendant(
      of: guideItem,
      matching: find.byType(GlyphIcon),
    );
    expect(collapsedIcons, findsNWidgets(2));
    expect(
      tester.getCenter(collapsedIcons.at(0)).dy,
      closeTo(collapsedTitleCenter, 1.5),
    );
    expect(
      tester.getCenter(collapsedIcons.at(1)).dy,
      closeTo(collapsedTitleCenter, 1.5),
    );

    await tester.tap(find.text(_l10n.librarySeatHowToTitle));
    await _settle(tester);
    expect(find.text(_l10n.librarySeatHowToBody), findsOneWidget);
    expect(
      tester.widget<DecorationListItem>(guideItem).alignment,
      ListRowAlignment.top,
    );

    await tester.tap(find.text(_l10n.librarySeatHowToTitle));
    await _settle(tester);
    expect(find.text(_l10n.librarySeatHowToBody), findsNothing);
    expect(
      tester.widget<DecorationListItem>(guideItem).alignment,
      ListRowAlignment.center,
    );
    await tester.pump(const Duration(seconds: 3));
    await _settle(tester);
  });

  testWidgets('关于图书馆展示三张本地图，图片查看器支持缩放显示、轻点与返回手势关闭并返回原位置', (tester) async {
    await _pumpFeaturesApp(tester);

    await tester.tap(find.text(_libraryAboutTitle));
    await _settle(tester);

    expect(find.text(_l10n.libraryAboutIntroduction), findsOneWidget);

    await tester.scrollUntilVisible(
      find.text(_l10n.libraryAboutOpeningHours),
      300,
    );
    await _settle(tester);
    expect(find.text(_l10n.libraryAboutOpeningHours), findsOneWidget);

    final scrollable = tester.state<ScrollableState>(
      find.descendant(
        of: find.byType(LibraryAboutView),
        matching: find.byType(Scrollable),
      ),
    );
    final offsetBeforeOpen = scrollable.position.pixels;
    expect(offsetBeforeOpen, greaterThan(0));

    // 点击「开放时间」卡片打开图片查看器。
    await tester.tap(
      find.byWidgetPredicate(
        (widget) =>
            widget is Semantics &&
            widget.properties.label == _l10n.libraryAboutOpeningHours,
      ),
    );
    await _settle(tester);

    expect(find.byType(LibraryImageViewer), findsOneWidget);
    expect(find.text(_l10n.libraryImageScalePercent(100)), findsOneWidget);
    expect(find.text(_l10n.libraryImageHint), findsOneWidget);

    // 通过 InteractiveViewer 的 TransformationController 验证缩放比例与重置按钮。
    final viewer = tester.widget<InteractiveViewer>(
      find.byType(InteractiveViewer),
    );
    viewer.transformationController!.value = Matrix4.diagonal3Values(2, 2, 1);
    await _settle(tester);
    expect(find.text(_l10n.libraryImageScalePercent(200)), findsOneWidget);

    await tester.tap(
      find.byWidgetPredicate(
        (widget) =>
            widget is AppBarActionButton &&
            widget.data.tooltip == _l10n.uiReset,
      ),
    );
    await _settle(tester);
    expect(find.text(_l10n.libraryImageScalePercent(100)), findsOneWidget);

    // 轻点图片关闭并返回原滚动位置。
    await tester.tapAt(const Offset(195, 422));
    await _settle(tester);
    expect(find.byType(LibraryImageViewer), findsNothing);
    expect(scrollable.position.pixels, closeTo(offsetBeforeOpen, 1.0));

    // 再次打开并通过返回手势关闭。
    await tester.tap(
      find.byWidgetPredicate(
        (widget) =>
            widget is Semantics &&
            widget.properties.label == _l10n.libraryAboutOpeningHours,
      ),
    );
    await _settle(tester);
    expect(find.byType(LibraryImageViewer), findsOneWidget);

    await tester.binding.handlePopRoute();
    await _settle(tester);
    expect(find.byType(LibraryImageViewer), findsNothing);
    expect(scrollable.position.pixels, closeTo(offsetBeforeOpen, 1.0));
  });

  testWidgets('图书馆数据库展示 11 入口与使用说明，数据库网页覆盖机构账号地址、协议拦截与网页后退', (tester) async {
    final externalOpened = <String>[];
    var externalSucceeds = true;

    final env = await _pumpFeaturesApp(
      tester,
      externalOpener: (url) async {
        externalOpened.add(url);
        return externalSucceeds;
      },
    );

    await _tapFeature(tester, _libraryDatabasesTitle);
    await _settle(tester);

    // 顶栏移除使用说明按钮，且列表页不常驻展示数据库引导文案。
    expect(
      find.byWidgetPredicate(
        (widget) =>
            widget is AppBarActionButton &&
            widget.data.tooltip == _l10n.libraryDatabasesGuideTitle,
      ),
      findsNothing,
    );
    expect(find.text('点开即在应用内访问。环球农业与环球财经已内置学校机构账号。'), findsNothing);
    expect(find.text(_l10n.libraryDatabaseBuiltinAccountToast), findsNothing);
    final allDatabases = libraryDatabases(_l10n);
    expect(allDatabases, hasLength(11));

    // 验证所有 11 个数据库入口都出现在分组列表中。
    for (final db in allDatabases) {
      await tester.scrollUntilVisible(find.text(db.name), 200);
      expect(find.text(db.name), findsOneWidget);
    }

    // 点「全球学术快报」进入 5 步使用说明，不弹 Toast。
    await tester.tap(find.text(_l10n.libraryCnkiExpressName));
    await _settle(tester);
    expect(find.byType(LibraryDatabaseGuideView), findsOneWidget);
    expect(find.text(_l10n.libraryDatabaseBuiltinAccountToast), findsNothing);
    expect(find.text('点开即在应用内访问。环球农业与环球财经已内置学校机构账号。'), findsNothing);
    expect(find.text(_l10n.libraryDatabasesGuideStep1Title), findsOneWidget);
    expect(find.text(_l10n.libraryDatabasesGuideStep5Title), findsOneWidget);
    expect(find.text(_l10n.libraryDatabasesGuideFallback), findsOneWidget);

    await tester.binding.handlePopRoute();
    await _settle(tester);

    // 回到顶部：点击普通数据库（中国知网）不弹 Toast。
    await tester.drag(find.byType(ListView), const Offset(0, 1200));
    await _settle(tester);
    await tester.tap(find.text(_l10n.libraryCnkiName));
    await _settle(tester);
    expect(find.byType(DatabaseWebView), findsOneWidget);
    expect(find.text(_l10n.libraryDatabaseBuiltinAccountToast), findsNothing);
    await tester.binding.handlePopRoute();
    await _settle(tester);

    // 点击「环球财经数据平台」弹内置机构账号 Toast。
    await tester.tap(find.text(_l10n.libraryHbnFinanceName));
    await _settle(tester);
    expect(find.byType(DatabaseWebView), findsOneWidget);
    expect(find.text(_l10n.libraryDatabaseBuiltinAccountToast), findsOneWidget);
    await tester.pump(const Duration(seconds: 3));
    await _settle(tester);
    await tester.binding.handlePopRoute();
    await _settle(tester);

    // 打开 HBN 环球农业大数据平台，验证内置机构账号 Toast、URL 与网页安全策略。
    await tester.tap(find.text(_l10n.libraryHbnAgricultureName));
    await _settle(tester);

    expect(find.byType(DatabaseWebView), findsOneWidget);
    expect(find.text(_l10n.libraryDatabaseBuiltinAccountToast), findsOneWidget);
    final view = env.browser.views.last;
    expect(
      view.params.initialUrlRequest?.url.toString(),
      'https://ag.harborn.cn/login?loginName=hnyyjsxy&loginPwd=hnyyjsxy',
    );
    expect(view.params.initialUrlRequest?.method, 'GET');
    expect(view.params.initialSettings!.thirdPartyCookiesEnabled, isFalse);
    expect(
      view.params.initialSettings!.mixedContentMode,
      MixedContentMode.MIXED_CONTENT_NEVER_ALLOW,
    );
    expect(
      PlatformInAppWebViewController.debugLoggingSettings.enabled,
      isFalse,
    );

    view.finishLoading(
      'https://ag.harborn.cn/login?loginName=hnyyjsxy&loginPwd=hnyyjsxy',
    );
    await _settle(tester);

    // HTTPS 允许；明文 HTTP 主框架交系统打开；失败显示无法打开该链接。
    expect(
      await view.params.shouldOverrideUrlLoading!(
        view.publicController,
        NavigationAction(
          request: URLRequest(url: WebUri('https://ag.harborn.cn/home')),
          isForMainFrame: true,
        ),
      ),
      NavigationActionPolicy.ALLOW,
    );

    expect(
      await view.params.shouldOverrideUrlLoading!(
        view.publicController,
        NavigationAction(
          request: URLRequest(url: WebUri('http://plain.example.edu/doc')),
          isForMainFrame: true,
        ),
      ),
      NavigationActionPolicy.CANCEL,
    );
    expect(externalOpened, ['http://plain.example.edu/doc']);

    externalSucceeds = false;
    await view.params.shouldOverrideUrlLoading!(
      view.publicController,
      NavigationAction(
        request: URLRequest(url: WebUri('http://plain.example.edu/fail')),
        isForMainFrame: true,
      ),
    );
    await _settle(tester);
    expect(find.text(_l10n.libraryDatabaseOpenLinkFailed), findsOneWidget);

    // HTTP 子框架、file、content 全部阻止。
    for (final blocked in [
      ('http://sub.example.edu/frame', false),
      ('file:///etc/passwd', true),
      ('content://com.example/item', true),
    ]) {
      expect(
        await view.params.shouldOverrideUrlLoading!(
          view.publicController,
          NavigationAction(
            request: URLRequest(url: WebUri(blocked.$1)),
            isForMainFrame: blocked.$2,
          ),
        ),
        NavigationActionPolicy.CANCEL,
      );
    }
    expect(view.params.initialSettings?.useShouldInterceptRequest, isFalse);
    expect(view.params.shouldInterceptRequest, isNull);
    expect(find.byType(FloatingHeader), findsNothing);
    await _settle(tester);
    expect(
      find.text(_l10n.libraryDatabaseErrorBlockedNavigation),
      findsOneWidget,
    );

    // 证书错误停止加载并取消。
    final trust = await view.params.onReceivedServerTrustAuthRequest!(
      view.publicController,
      ServerTrustChallenge(
        protectionSpace: URLProtectionSpace(host: 'ag.harborn.cn'),
      ),
    );
    expect(trust?.action, ServerTrustAuthResponseAction.CANCEL);
    await _settle(tester);
    expect(find.text(_l10n.libraryDatabaseErrorCertificate), findsOneWidget);
    expect(view.controller.stopCalls, greaterThanOrEqualTo(1));

    // 返回键先退网页再退页。
    view.controller.canGoBackValue = true;
    view.finishLoading('https://ag.harborn.cn/home');
    await _settle(tester);
    final backButton = find.byWidgetPredicate(
      (widget) =>
          widget is AppBarActionButton && widget.data.tooltip == _l10n.uiBack,
    );
    await tester.tap(backButton);
    await _settle(tester);
    expect(view.controller.goBackCalls, 1);
    expect(find.byType(DatabaseWebView), findsOneWidget);

    await tester.tap(backButton);
    await _settle(tester);
    expect(find.byType(DatabaseWebView), findsNothing);
    expect(view.disposed, isTrue);
    await tester.pump(const Duration(seconds: 3));
    await _settle(tester);
  });
}
