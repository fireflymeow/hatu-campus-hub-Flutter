import 'dart:async';
import 'dart:convert';
import 'dart:ui' as ui;

import 'package:dio/dio.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hatucampushub/app/ui_localizations.dart';
import 'package:hatucampushub/data/app/app_providers.dart';
import 'package:hatucampushub/data/app/app_store.dart';
import 'package:hatucampushub/data/chaoxing/chaoxing_controller.dart';
import 'package:hatucampushub/data/chaoxing/chaoxing_parser.dart';
import 'package:hatucampushub/data/chaoxing/chaoxing_repository.dart';
import 'package:hatucampushub/data/chaoxing/chaoxing_web_session.dart';
import 'package:hatucampushub/data/homework/homework_providers.dart';
import 'package:hatucampushub/data/homework/homework_registry.dart';
import 'package:hatucampushub/data/homework/homework_time.dart';
import 'package:hatucampushub/data/homework/plugins/chaoxing_plugin.dart';
import 'package:hatucampushub/data/homework/plugins/ityxb_plugin.dart';
import 'package:hatucampushub/data/ityxb/ityxb_controller.dart';
import 'package:hatucampushub/data/ityxb/ityxb_repository.dart';
import 'package:hatucampushub/data/ityxb/ityxb_web_session.dart';
import 'package:hatucampushub/data/plugins/plugin_manager.dart';
import 'package:hatucampushub/l10n/l10n.dart';
import 'package:hatucampushub/l10n/security_localizations.dart';
import 'package:hatucampushub/ui/page/collapsing_bar_switcher.dart';
import 'package:hatucampushub/ui/page/page_scaffold.dart';
import 'package:hatucampushub/ui/shell/destination.dart';
import 'package:hatucampushub/ui/shell/home_page.dart';
import 'package:hatucampushub/ui/shell/homework_badge.dart';
import 'package:hatucampushub/ui/shell/navigation_state.dart';
import 'package:hatucampushub/views/homework/homework_cover.dart';
import 'package:hatucampushub/views/homework/homework_view.dart';
import 'package:hatucampushub/views/settings/plugins_view.dart';
import 'package:prism_ui/prism_ui.dart';

import 'data/homework/homework_fakes.dart';
import 'helpers/official_plugin_suites.dart';

final _l10n = lookupAppLocalizations(const Locale('zh'));
DateTime _clock() => DateTime.utc(2026, 1, 1);
final _now = schoolWallTime(_clock());
const _cxCourse = (
  courseId: '1',
  classId: '2',
  title: '',
  teacher: '',
  coverUrl: '',
  cpi: '3',
);
const _failedCourse = (
  courseId: '2',
  classId: '4',
  title: '编译原理',
  teacher: '',
  coverUrl: '',
  cpi: '3',
);
const _ityxbCourse = (id: '9', name: '传智课程', archived: true, coverUrl: '');
const _cxUrl = 'https://mooc1.chaoxing.com/example';
const _ityxbCookie = 'ityxb_sss=fixture';

class _Cx extends ChaoxingController {
  _Cx() : super(storage: MemorySecrets(), clock: _clock);

  final refreshed = <HomeworkCourse>[];
  final accepted = <String>[];
  var refreshes = 0;

  @override
  Future<void> refresh({String? replacement}) async => refreshes++;

  void requireLogin() {
    needLogin = true;
    loaded = false;
    courses = const [];
    notifyListeners();
  }

  void markLoading() {
    loading = true;
    notifyListeners();
  }

  void failFirstLoad() {
    loading = false;
    loaded = false;
    error = StateError('fixture failure');
    notifyListeners();
  }

  @override
  Future<void> refreshCourse(HomeworkCourse previous) async {
    refreshed.add(previous);
  }

  @override
  Future<void> Function(String) loginCallback() => (cookie) async {
    accepted.add(cookie);
  };

  void update(List<HomeworkCourse> value) {
    courses = value;
    needLogin = false;
    loaded = true;
    notifyListeners();
  }
}

class _Ityxb extends ItyxbController {
  _Ityxb()
    : super(
        storage: MemorySecrets(),
        clock: _clock,
        repository: ItyxbRepository(
          dio: FixtureAdapter((_) => body('{"resultObject":{"name":"传智用户"}}'))
              .client(),
        ),
      );

  final refreshed = <ItyxbCourseHomework>[];
  final accepted = <String>[];
  final saved = <(String, String)>[];
  var refreshes = 0;

  @override
  Future<void> refresh({String? replacement}) async => refreshes++;

  void update(List<ItyxbCourseHomework> value) {
    courses = value;
    needLogin = false;
    loaded = true;
    notifyListeners();
  }

  void requireLogin() {
    needLogin = true;
    loaded = false;
    courses = const [];
    notifyListeners();
  }

  void markLoading() {
    loading = true;
    notifyListeners();
  }

  void failFirstLoad() {
    loading = false;
    loaded = false;
    error = StateError('fixture failure');
    notifyListeners();
  }

  @override
  Future<void> refreshCourse(ItyxbCourseHomework previous) async {
    refreshed.add(previous);
  }

  @override
  Future<void> Function(String) loginCallback() => (cookie) async {
    accepted.add(cookie);
    needLogin = false;
    loaded = true;
    notifyListeners();
  };

  @override
  Future<bool> saveCredentials(String user, String password) async {
    saved.add((user, password));
    accountNotice = AccountNotice.saveFailed;
    notifyListeners();
    return false;
  }
}

HomeworkCourse _cxSample({bool soon = true}) => (
  course: _cxCourse,
  works: [
    CxTask(
      _cxCourse,
      CxKind.work,
      '远期作业',
      '',
      _cxUrl,
      deadline: _now.add(const Duration(hours: 48)),
    ),
  ],
  exams: [
    CxTask(
      _cxCourse,
      CxKind.exam,
      '',
      '',
      _cxUrl,
      deadline: _now.add(Duration(hours: soon ? 24 : 50)),
    ),
  ],
  failed: false,
);

final _ityxbSample = (
  course: _ityxbCourse,
  tasks: [
    ItyxbTask(_ityxbCourse, {
      'busyworkId': '7',
      'paper_tpl_name': '传智练习',
      'status': 1,
      'end_time': '2026-01-02 08:00:00',
    }),
    ItyxbTask(_ityxbCourse, {
      'busyworkId': '8',
      'paper_tpl_name': '已批改练习',
      'status': 4,
      'score': 95.0,
    }),
    ItyxbTask(_ityxbCourse, {
      'busyworkId': '9',
      'paper_tpl_name': '已截止练习',
      'status': 5,
    }),
  ],
);

class _Covers extends ChaoxingRepository {
  final requests = <String, (CancelToken, Completer<ui.Image?>)>{};

  @override
  Future<ui.Image?> cover(String url, CancelToken token, {int? targetWidth}) {
    final result = Completer<ui.Image?>();
    requests[url] = (token, result);
    return result.future;
  }
}

ui.Image _pixel() {
  final recorder = ui.PictureRecorder();
  Canvas(recorder).drawColor(const Color(0xFF000000), BlendMode.src);
  final picture = recorder.endRecording();
  try {
    return picture.toImageSync(1, 1);
  } finally {
    picture.dispose();
  }
}

class _HomeworkDestination extends CurrentDestination {
  @override
  AppDestination build() => AppDestination.homework;
}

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

class _BrowserPlatform extends InAppWebViewPlatform {
  final cookies = _Cookies();
  final views = <_WebView>[];

  @override
  PlatformInAppWebViewController createPlatformInAppWebViewControllerStatic() =>
      _WebController();

  @override
  PlatformCookieManager createPlatformCookieManager(
    PlatformCookieManagerCreationParams params,
  ) => cookies;

  @override
  PlatformInAppWebViewWidget createPlatformInAppWebViewWidget(
    PlatformInAppWebViewWidgetCreationParams params,
  ) {
    final web = _WebView(params);
    views.add(web);
    return web;
  }
}

class _Cookies extends PlatformCookieManager {
  _Cookies()
    : super.implementation(const PlatformCookieManagerCreationParams());

  final values = <String, List<Cookie>>{};
  final expired = <(String, String, String?, int?, String, bool?)>[];

  /// 模拟原生层拒绝删除的 Cookie 名。
  final refused = <String>{};
  int reads = 0;

  @override
  Future<List<Cookie>> getCookies({
    required WebUri url,
    PlatformInAppWebViewController? iosBelow11WebViewController,
    PlatformInAppWebViewController? webViewController,
  }) async {
    reads++;
    return values[url.host] ?? const [];
  }

  @override
  Future<bool> setCookie({
    required WebUri url,
    required String name,
    required String value,
    String path = '/',
    String? domain,
    int? expiresDate,
    int? maxAge,
    bool? isSecure,
    bool? isHttpOnly,
    HTTPCookieSameSitePolicy? sameSite,
    PlatformInAppWebViewController? iosBelow11WebViewController,
    PlatformInAppWebViewController? webViewController,
  }) async {
    expired.add((url.host, name, domain, maxAge, path, isSecure));
    if (refused.contains(name)) return false;
    values[url.host]?.removeWhere((cookie) => cookie.name == name);
    return true;
  }
}

class _WebView extends PlatformInAppWebViewWidget {
  _WebView(super.params) : super.implementation();

  final controller = _WebController();
  late final publicController = controllerFromPlatform<InAppWebViewController>(
    controller,
  );

  @override
  T controllerFromPlatform<T>(PlatformInAppWebViewController controller) =>
      InAppWebViewController.fromPlatform(platform: controller) as T;

  @override
  Widget build(BuildContext context) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      params.onWebViewCreated!(publicController);
    });
    return const SizedBox.expand();
  }

  void finish(String url) {
    params.onLoadStart?.call(publicController, WebUri(url));
    params.onLoadStop?.call(publicController, WebUri(url));
  }

  @override
  void dispose() {}
}

class _WebController extends PlatformInAppWebViewController {
  _WebController()
    : super.implementation(
        const PlatformInAppWebViewControllerCreationParams(id: null),
      );

  bool hasHistory = false;
  int backCalls = 0;
  int stopCalls = 0;
  int reloadCalls = 0;
  final loadedUrls = <String>[];

  @override
  Future<void> setWebContentsDebuggingEnabled(bool enabled) async {
    expect(enabled, isFalse);
  }

  @override
  Future<bool> canGoBack() async => hasHistory;

  @override
  Future<void> goBack() async {
    backCalls++;
    hasHistory = false;
  }

  @override
  Future<void> reload() async => reloadCalls++;

  @override
  Future<void> loadUrl({
    required URLRequest urlRequest,
    @Deprecated('Use allowingReadAccessTo instead')
    Uri? iosAllowingReadAccessTo,
    WebUri? allowingReadAccessTo,
  }) async {
    loadedUrls.add(urlRequest.url.toString());
  }

  @override
  Future<void> stopLoading() async => stopCalls++;
}

final _browser = _BrowserPlatform();

Future<void> _pump(
  WidgetTester tester,
  _Cx cx,
  _Ityxb ityxb, {
  bool shell = false,
  double width = 390,
  String sourceId = chaoxingPluginId,
  bool settle = true,
  bool seedHomeworkSuite = true,
  InstalledPluginsState? pluginsState,
}) async {
  final previous = InAppWebViewPlatform.instance;
  InAppWebViewPlatform.instance = _browser;
  _browser.views.clear();
  _browser.cookies.values.clear();
  _browser.cookies.expired.clear();
  _browser.cookies.refused.clear();
  _browser.cookies.reads = 0;
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = Size(width, 800);
  addTearDown(() {
    if (previous != null) InAppWebViewPlatform.instance = previous;
    tester.view.resetDevicePixelRatio();
    tester.view.resetPhysicalSize();
  });
  final store = _MemoryStore();
  if (pluginsState != null) {
    store.values[installedPluginsPreferenceKey] = jsonEncode(
      pluginsState.toJson(),
    );
  } else if (seedHomeworkSuite) {
    await seedOfficialSuites(store, hatuCampus: false, homework: true);
  }
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        appStoreProvider.overrideWith((_) => store),
        chaoxingControllerProvider.overrideWith((_) => cx),
        ityxbControllerProvider.overrideWith((_) => ityxb),
        homeworkSelectedSourceIdProvider.overrideWith((_) => sourceId),
        currentDestinationProvider.overrideWith(_HomeworkDestination.new),
      ],
      child: PrismApp(
        locale: const Locale('zh'),
        supportedLocales: AppLocalizations.supportedLocales,
        localizationsDelegates: const [
          AppLocalizations.delegate,
          AppUiLocalizations.delegate,
        ],
        builder: (context, child) => ViewScope(
          size: MediaQuery.sizeOf(context),
          isMobile: width < 600,
          child: child!,
        ),
        onGenerateRoute: (settings) => HomeRoute(
          settings: settings,
          builder: (_) => shell ? const HomePage() : const HomeworkView(),
        ),
      ),
    ),
  );
  if (settle) {
    await tester.pumpAndSettle();
  } else {
    for (var i = 0; i < 12; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }
}

Future<void> _tap(WidgetTester tester, String label) async {
  await tester.tap(find.text(label));
  await tester.pumpAndSettle();
}

Future<void> _drainToast(WidgetTester tester) async {
  await tester.pump(const Duration(seconds: 3));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('封面换图与页面移除会释放图像句柄', (tester) async {
    final covers = _Covers();
    final url = ValueNotifier('https://example.com/first');
    addTearDown(url.dispose);
    await tester.pumpWidget(
      PrismApp(
        home: ValueListenableBuilder(
          valueListenable: url,
          builder: (_, value, _) =>
              HomeworkCover(repository: covers, url: value),
        ),
      ),
    );
    final (firstToken, firstRequest) = covers.requests[url.value]!;
    expect(find.byType(HomeworkCoverPlaceholder), findsOneWidget);
    final first = _pixel();
    firstRequest.complete(first);
    await tester.pumpAndSettle();
    expect(tester.widget<RawImage>(find.byType(RawImage)).image, same(first));
    expect(find.byType(HomeworkCoverPlaceholder), findsNothing);

    url.value = 'https://example.com/second';
    await tester.pumpAndSettle();
    expect(firstToken.isCancelled, isTrue);
    expect(first.debugDisposed, isTrue);
    final (secondToken, secondRequest) = covers.requests[url.value]!;
    await tester.pumpWidget(const SizedBox.shrink());
    final late = _pixel();
    secondRequest.complete(late);
    await tester.pump();
    expect(secondToken.isCancelled, isTrue);
    expect(late.debugDisposed, isTrue);
  });

  testWidgets('两来源保留数据与各自视图，空态与 48 小时边界', (tester) async {
    final cx = _Cx()..update([_cxSample()]);
    final it = _Ityxb()
      ..loaded = true
      ..courses = [_ityxbSample];
    await _pump(tester, cx, it);
    expect(find.text('远期作业'), findsOneWidget);
    await _tap(tester, _l10n.coreHomeworkViewCourse);
    expect(find.text('远期作业'), findsNothing);
    await _tap(tester, _l10n.coreHomeworkViewTodo);
    final urgent = find.text(_l10n.homeworkDueWithinHours('01-02 08:00', 24));
    final normal = find.text(_l10n.homeworkDueAt('01-03 08:00'));
    expect(urgent, findsOneWidget);
    expect(normal, findsOneWidget);
    final context = tester.element(urgent);
    expect(
      tester.widget<Text>(urgent).style!.color,
      context.colorScheme.warning,
    );
    expect(
      tester.widget<Text>(normal).style!.color,
      context.colorScheme.onSurfaceVariant,
    );

    await _tap(tester, _l10n.coreHomeworkViewCourse);
    expect(find.text(_l10n.featureCourseUnnamed), findsOneWidget);
    await _tap(tester, _l10n.homeworkItyxbName);
    expect(find.text('传智练习'), findsOneWidget);
    expect(find.text('已批改练习'), findsNothing);
    await _tap(tester, chaoxingPluginManifest.shortName);
    expect(find.text(_l10n.featureCourseUnnamed), findsOneWidget);
    expect(find.text('远期作业'), findsNothing);
    cx.update([]);
    await tester.pumpAndSettle();
    expect(find.text(_l10n.homeworkNoCourses), findsOneWidget);
    await _tap(tester, _l10n.coreHomeworkViewTodo);
    expect(find.text(_l10n.coreHomeworkNoTodo), findsOneWidget);
  });

  for (final width in [390.0, 700.0, 1024.0]) {
    testWidgets('导航在宽度 $width 绘制并移除作业红点', (tester) async {
      final cx = _Cx()..update([]);
      await _pump(
        tester,
        cx,
        _Ityxb()..loaded = true,
        shell: true,
        width: width,
      );
      final nav = find.byType(width < 600 ? NavigationDock : NavigationSidebar);
      final badge = find.ancestor(
        of: nav,
        matching: find.byType(HomeworkBadge),
      );
      expect(find.bySemanticsLabel(_l10n.homeworkDueSoon), findsNothing);
      expect(tester.widget<HomeworkBadge>(badge).visible, isFalse);
      cx.update([_cxSample()]);
      await tester.pumpAndSettle();
      final color = tester.element(nav).colorScheme.error;
      final paint = find
          .descendant(
            of: badge,
            matching: find.byWidgetPredicate(
              (widget) =>
                  widget is CustomPaint && widget.foregroundPainter != null,
            ),
          )
          .first;
      final painter = tester.widget<CustomPaint>(paint).foregroundPainter!;
      expect(
        (Canvas canvas) => painter.paint(canvas, tester.getSize(paint)),
        paints..circle(color: color),
      );
      expect(find.bySemanticsLabel(_l10n.homeworkDueSoon), findsOneWidget);
      if (width == 700) {
        await tester.tap(find.byTooltip(_l10n.uiShowMore));
        await tester.pumpAndSettle();
        expect(find.byTooltip(_l10n.uiShowLess), findsOneWidget);
        expect(
          (Canvas canvas) => painter.paint(canvas, tester.getSize(paint)),
          paints..circle(color: color),
        );
      }
      cx.update([_cxSample(soon: false)]);
      await tester.pumpAndSettle();
      expect(find.bySemanticsLabel(_l10n.homeworkDueSoon), findsNothing);
      expect(tester.widget<HomeworkBadge>(badge).visible, isFalse);
    });
  }

  testWidgets('超星部分失败、课程任务 sheet 与关闭后只刷新该课', (tester) async {
    final sample = _cxSample();
    final cx = _Cx()
      ..update([
        sample,
        (course: _failedCourse, works: [], exams: [], failed: true),
      ]);
    await _pump(tester, cx, _Ityxb());
    expect(find.text(_l10n.homeworkCxPartialFailure(1)), findsOneWidget);
    await _tap(tester, _l10n.coreHomeworkViewCourse);
    await _tap(tester, _l10n.featureCourseUnnamed);
    expect(find.text(_l10n.homeworkCourseTasks), findsOneWidget);
    await _tap(tester, _l10n.homeworkExam(_l10n.homeworkTaskUnnamed));
    expect(find.text(_l10n.homeworkTaskDetails), findsOneWidget);
    final web = _browser.views.last;
    expect(web.params.initialUrlRequest!.url.toString(), _cxUrl);
    web.controller.hasHistory = true;
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(web.controller.backCalls, 1);
    expect(cx.refreshed, isEmpty);
    await tester.tap(find.byTooltip(_l10n.uiClose).first);
    await tester.pumpAndSettle();
    expect(cx.refreshed, [sample]);
    expect(web.controller.stopCalls, 1);
  });

  testWidgets('超星登录先按域清 Cookie，收到 HttpOnly 登录态后返回', (tester) async {
    final cx = _Cx()..needLogin = true;
    await _pump(tester, cx, _Ityxb());
    _browser.cookies.values['chaoxing.com'] = [
      Cookie(name: '_uid', value: 'old'),
    ];
    await _tap(tester, chaoxingPluginManifest.loginTitle);
    final web = _browser.views.last;
    expect(web.params.initialUrlRequest!.url.toString(), cxLoginUrl);
    expect(web.params.initialSettings!.thirdPartyCookiesEnabled, isTrue);
    expect(web.params.initialSettings!.allowFileAccess, isFalse);
    expect(web.params.initialSettings!.allowContentAccess, isFalse);
    expect(_browser.cookies.expired, [
      ('chaoxing.com', '_uid', null, 0, '/', false),
      ('chaoxing.com', '_uid', '.chaoxing.com', 0, '/', false),
    ]);
    // 登录指引通过底部 Toast 显示，不再常驻底栏。
    expect(find.text(_l10n.homeworkCxLoginHint), findsOneWidget);
    // 超星 SSO 的受信任域 HTTP 跳转与外部 app scheme 均不触发「已阻止非 https 跳转」。
    for (final trustedHttp in [
      'http://passport2.chaoxing.com/fanyalogin',
      'http://sso.xuexi365.com/jump',
      'http://cas.superlib.net/login',
      'http://sso.chaoxing.edu.cn/auth',
    ]) {
      expect(
        await web.params.shouldOverrideUrlLoading!(
          web.publicController,
          NavigationAction(
            request: URLRequest(url: WebUri(trustedHttp)),
            isForMainFrame: true,
          ),
        ),
        NavigationActionPolicy.ALLOW,
        reason: trustedHttp,
      );
    }
    for (final external in [
      'chaoxing://login?from=h5',
      'weixin://dl/business',
      'intent://open#Intent;scheme=chaoxing;end',
    ]) {
      expect(
        await web.params.shouldOverrideUrlLoading!(
          web.publicController,
          NavigationAction(
            request: URLRequest(url: WebUri(external)),
            isForMainFrame: true,
          ),
        ),
        NavigationActionPolicy.CANCEL,
        reason: external,
      );
    }
    expect(
      await web.params.shouldOverrideUrlLoading!(
        web.publicController,
        NavigationAction(
          request: URLRequest(url: WebUri('about:blank')),
          isForMainFrame: true,
        ),
      ),
      NavigationActionPolicy.ALLOW,
    );
    await tester.pump();
    expect(find.text(_l10n.loginErrorBlockedRedirect), findsNothing);
    // 非主框架错误与重定向取消/中止错误会被忽略，不展示错误遮罩。
    web.params.onReceivedError!(
      web.publicController,
      WebResourceRequest(
        url: WebUri('https://passport2.chaoxing.com/sub.js'),
        isForMainFrame: false,
      ),
      WebResourceError(
        type: WebResourceErrorType.HOST_LOOKUP,
        description: 'net::ERR_NAME_NOT_RESOLVED',
      ),
    );
    web.params.onReceivedError!(
      web.publicController,
      WebResourceRequest(
        url: WebUri('https://passport2.chaoxing.com/login'),
        isForMainFrame: true,
      ),
      WebResourceError(
        type: WebResourceErrorType.CANCELLED,
        description: 'net::ERR_ABORTED',
      ),
    );
    web.params.onReceivedError!(
      web.publicController,
      WebResourceRequest(
        url: WebUri('https://passport2.chaoxing.com/login'),
        isForMainFrame: true,
      ),
      WebResourceError(
        type: WebResourceErrorType.UNKNOWN,
        description: 'net::ERR_CACHE_MISS',
      ),
    );
    await tester.pump();
    expect(find.text(_l10n.loginErrorLoadFailed), findsNothing);
    expect(find.text('重新加载'), findsNothing);

    // 真实主框架网络失败时展示错误遮罩与「重新加载」按钮，点击后重新加载初始地址。
    web.params.onReceivedError!(
      web.publicController,
      WebResourceRequest(url: WebUri(cxLoginUrl), isForMainFrame: true),
      WebResourceError(
        type: WebResourceErrorType.HOST_LOOKUP,
        description: 'net::ERR_NAME_NOT_RESOLVED',
      ),
    );
    await tester.pump();
    expect(find.text(_l10n.loginErrorLoadFailed), findsOneWidget);
    expect(find.text('重新加载'), findsOneWidget);
    await tester.tap(find.text('重新加载'));
    await tester.pump();
    expect(web.controller.loadedUrls, [cxLoginUrl]);
    expect(find.text(_l10n.loginErrorLoadFailed), findsNothing);

    // 非受信任域 HTTP 仍被拦截并提示。
    expect(
      await web.params.shouldOverrideUrlLoading!(
        web.publicController,
        NavigationAction(
          request: URLRequest(url: WebUri('http://untrusted.example.com/a')),
          isForMainFrame: true,
        ),
      ),
      NavigationActionPolicy.CANCEL,
    );
    await tester.pump();
    expect(find.text(_l10n.loginErrorBlockedRedirect), findsOneWidget);
    web.finish(cxLoginUrl);
    _browser.cookies.values['chaoxing.com'] = [
      Cookie(name: '_uid', value: 'new', isHttpOnly: true),
      Cookie(name: 'UID', value: 'test', isHttpOnly: true),
    ];
    await tester.pump(const Duration(milliseconds: 700));
    expect(cx.accepted, isEmpty);
    web.finish('https://i.chaoxing.com/');
    await tester.pump(const Duration(milliseconds: 700));
    await tester.pumpAndSettle();
    expect(cx.accepted, ['_uid=new; UID=test']);
    expect(web.controller.stopCalls, 1);
    await _drainToast(tester);
  });

  testWidgets('超星 Cookie 清理失败仍清完其余域并提示加载失败', (tester) async {
    final cx = _Cx()..needLogin = true;
    await _pump(tester, cx, _Ityxb());
    _browser.cookies.refused.add('_uid');
    _browser.cookies.values['chaoxing.com'] = [
      Cookie(name: '_uid', value: 'old'),
      Cookie(name: 'name', value: 'n'),
    ];
    _browser.cookies.values['i.chaoxing.com'] = [
      Cookie(name: 'UID', value: 'x'),
    ];
    await _tap(tester, chaoxingPluginManifest.loginTitle);
    expect(find.text(_l10n.loginErrorLoadFailed), findsOneWidget);
    expect(_browser.cookies.expired, [
      ('chaoxing.com', '_uid', null, 0, '/', false),
      ('chaoxing.com', '_uid', '.chaoxing.com', 0, '/', false),
      ('chaoxing.com', 'name', null, 0, '/', false),
      ('chaoxing.com', 'name', '.chaoxing.com', 0, '/', false),
      ('i.chaoxing.com', 'UID', null, 0, '/', false),
      ('i.chaoxing.com', 'UID', '.chaoxing.com', 0, '/', false),
    ]);
    await _drainToast(tester);
  });

  testWidgets('超星安全前缀 Cookie 按原安全属性过期且 __Host- 不带 domain', (tester) async {
    final cx = _Cx()..needLogin = true;
    await _pump(tester, cx, _Ityxb());
    _browser.cookies.values['chaoxing.com'] = [
      Cookie(name: '__Secure-uuid', value: 's', path: '/fanyalogin'),
      Cookie(name: '__Host-token', value: 'h'),
    ];
    await _tap(tester, chaoxingPluginManifest.loginTitle);
    expect(_browser.cookies.expired, [
      ('chaoxing.com', '__Secure-uuid', null, 0, '/fanyalogin', true),
      (
        'chaoxing.com',
        '__Secure-uuid',
        '.chaoxing.com',
        0,
        '/fanyalogin',
        true,
      ),
      ('chaoxing.com', '__Host-token', null, 0, '/', true),
    ]);
    await _drainToast(tester);
    await tester.tap(find.byTooltip(_l10n.uiClose).first);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 700));
    await tester.pumpAndSettle();
  });

  testWidgets('关闭超星登录页立即停止轮询，不再读 Cookie 或提交', (tester) async {
    final cx = _Cx()..needLogin = true;
    await _pump(tester, cx, _Ityxb());
    await _tap(tester, chaoxingPluginManifest.loginTitle);
    final web = _browser.views.last;
    web.finish(cxLoginUrl);
    await _drainToast(tester);
    final reads = _browser.cookies.reads;
    _browser.cookies.values['i.chaoxing.com'] = [
      Cookie(name: '_uid', value: 'new'),
      Cookie(name: 'UID', value: 'test'),
    ];
    await tester.tap(find.byTooltip(_l10n.uiClose).first);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 700));
    await tester.pumpAndSettle();
    expect(cx.accepted, isEmpty);
    expect(_browser.cookies.reads, reads);
    expect(web.controller.stopCalls, 1);
  });

  testWidgets('有效加载完成立即唤醒超星登录，关闭后不再触发', (tester) async {
    final cx = _Cx()..needLogin = true;
    await _pump(tester, cx, _Ityxb());
    await _tap(tester, chaoxingPluginManifest.loginTitle);
    final web = _browser.views.last;
    final before = _browser.cookies.reads;
    _browser.cookies.values['i.chaoxing.com'] = [
      Cookie(name: '_uid', value: 'new'),
      Cookie(name: 'UID', value: 'test'),
    ];
    web.finish('https://i.chaoxing.com/space');
    await tester.idle();
    expect(_browser.cookies.reads, before + cxHosts.length);
    await tester.pumpAndSettle();
    expect(cx.accepted, ['_uid=new; UID=test']);
    web.finish('https://i.chaoxing.com/space');
    await tester.pump(const Duration(milliseconds: 700));
    expect(_browser.cookies.reads, before + cxHosts.length);
    await _drainToast(tester);
  });

  testWidgets('非 HTTPS 历史不锁死后续 HTTPS 地址', (tester) async {
    final cx = _Cx()..needLogin = true;
    await _pump(tester, cx, _Ityxb());
    await _tap(tester, chaoxingPluginManifest.loginTitle);
    final web = _browser.views.last;
    web.finish(cxLoginUrl);
    void history(String url) => web.params.onUpdateVisitedHistory!(
      web.publicController,
      WebUri(url),
      false,
    );
    history('http://i.chaoxing.com/space');
    _browser.cookies.values['i.chaoxing.com'] = [
      Cookie(name: '_uid', value: 'new'),
      Cookie(name: 'UID', value: 'test'),
    ];
    final before = _browser.cookies.reads;
    history('https://i.chaoxing.com/space');
    await tester.idle();
    expect(_browser.cookies.reads, before + cxHosts.length);
    await tester.pump(const Duration(milliseconds: 700));
    await tester.pumpAndSettle();
    expect(cx.accepted, ['_uid=new; UID=test']);
    await _drainToast(tester);
  });

  for (final save in [true, false]) {
    testWidgets('传智登录完成后询问保存，用户选择 ${save ? '保存' : '不保存'}', (tester) async {
      final it = _Ityxb()..needLogin = true;
      await _pump(tester, _Cx()..loaded = true, it);
      _browser.cookies.values[ItyxbRepository.host] = [
        Cookie(name: 'ityxb_sss', value: 'stale', isHttpOnly: true),
      ];
      await _tap(tester, _l10n.homeworkItyxbName);
      await _tap(tester, _l10n.homeworkItyxbLogin);
      final web = _browser.views.last;
      expect(_browser.cookies.expired, [
        (ItyxbRepository.host, 'ityxb_sss', null, 0, '/', false),
        (ItyxbRepository.host, 'ityxb_sss', '.stu.ityxb.com', 0, '/', false),
      ]);
      expect(
        web.params.initialUrlRequest!.url.toString(),
        ItyxbWebSession.loginUri.toString(),
      );
      await _tap(tester, _l10n.homeworkLoginComplete);
      expect(find.text(_l10n.loginErrorNotLoggedIn), findsOneWidget);
      _browser.cookies.values[ItyxbRepository.host] = [
        Cookie(name: 'ityxb_sss', value: 'fixture', isHttpOnly: true),
      ];
      await _tap(tester, _l10n.homeworkLoginComplete);
      expect(it.accepted, [_ityxbCookie]);
      expect(find.text(_l10n.coreHomeworkItyxbSaveTitle), findsOneWidget);
      expect(find.text(_l10n.ityxbCredentialSaveBody()), findsOneWidget);
      if (save) {
        final fields = find.byType(TextField);
        expect(fields, findsNWidgets(2));
        await tester.enterText(fields.at(0), ' fixture ');
        await tester.enterText(fields.at(1), 'password');
        await tester.pumpAndSettle();
        await _tap(tester, _l10n.coreActionSave);
        expect(it.saved, [('fixture', 'password')]);
        expect(
          find.text(_l10n.homeworkItyxbCredentialSaveFailed),
          findsOneWidget,
        );
        await _tap(tester, _l10n.coreActionGotIt);
        expect(
          find.text(_l10n.homeworkItyxbCredentialSaveFailed),
          findsNothing,
        );
      } else {
        await _tap(tester, _l10n.coreActionDontSave);
        expect(it.saved, isEmpty);
      }
      await _drainToast(tester);
    });
  }

  testWidgets('传智课程与任务状态，作答页限制附件和非安全导航', (tester) async {
    final it = _Ityxb()
      ..loaded = true
      ..canRelogin = true
      ..courses = [_ityxbSample];
    await _pump(tester, _Cx()..loaded = true, it, shell: true, width: 1024);
    await _tap(tester, _l10n.homeworkItyxbName);
    expect(find.text(_l10n.homeworkItyxbCanRelogin), findsOneWidget);
    await _tap(tester, _l10n.coreHomeworkViewCourse);
    expect(find.text(_l10n.homeworkEnded), findsOneWidget);
    await _tap(tester, '传智课程');
    expect(find.text(_l10n.homeworkScored('95')), findsOneWidget);
    expect(find.text(_l10n.homeworkExpiredUnsubmitted), findsOneWidget);
    await _tap(tester, '传智练习');

    final web = _browser.views.last;
    final url = _ityxbSample.tasks.first.webUrl.toString();
    expect(web.params.initialUrlRequest!.url.toString(), url);
    final settings = web.params.initialSettings!;
    expect(
      settings.mixedContentMode,
      MixedContentMode.MIXED_CONTENT_NEVER_ALLOW,
    );
    expect(settings.allowContentAccess, isTrue);
    expect(settings.allowFileAccess, isTrue);
    expect(settings.thirdPartyCookiesEnabled, isTrue);
    expect(settings.useShouldInterceptRequest, isFalse);
    expect(web.params.shouldInterceptRequest, isNull);
    expect(settings.regexToCancelSubFramesLoading, isNot(contains('content')));
    expect(find.byType(FloatingHeader), findsNothing);
    web.finish(url);
    web.controller.hasHistory = true;
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(web.controller.backCalls, 1);
    expect(it.refreshed, isEmpty);
    final file = web.params.onShowFileChooser!;
    final document = ShowFileChooserRequest(
      mode: ShowFileChooserRequestMode.OPEN,
      acceptTypes: ['*/*'],
      isCaptureEnabled: false,
    );
    expect(
      (await file(web.publicController, document))!.handledByClient,
      isFalse,
    );
    web.finish('https://example.com');
    expect(
      (await file(web.publicController, document))!.handledByClient,
      isTrue,
    );
    final blocked = await web.params.shouldOverrideUrlLoading!(
      web.publicController,
      NavigationAction(
        request: URLRequest(url: WebUri('http://example.com')),
        isForMainFrame: true,
      ),
    );
    expect(blocked, NavigationActionPolicy.CANCEL);
    // 主框架上的 content: 导航仍被拦截。
    final contentMainFrame = await web.params.shouldOverrideUrlLoading!(
      web.publicController,
      NavigationAction(
        request: URLRequest(url: WebUri('content://media/external/file/1')),
        isForMainFrame: true,
      ),
    );
    expect(contentMainFrame, NavigationActionPolicy.CANCEL);
    final certificate = await web.params.onReceivedServerTrustAuthRequest!(
      web.publicController,
      ServerTrustChallenge(
        protectionSpace: URLProtectionSpace(host: ItyxbRepository.host),
      ),
    );
    expect(certificate!.action, ServerTrustAuthResponseAction.CANCEL);
    await tester.pumpAndSettle();
    expect(find.text(_l10n.loginErrorCertificate), findsOneWidget);
    await tester.tap(find.byTooltip(_l10n.uiClose).first);
    await tester.pumpAndSettle();
    expect(it.refreshed, [_ityxbSample]);
  });

  testWidgets('全部视图合并两平台未完成作业，按截止时间排序并标注平台与紧迫状态', (tester) async {
    final cx = _Cx()
      ..update([
        (
          course: _cxCourse,
          works: [
            CxTask(
              _cxCourse,
              CxKind.work,
              '超星远期作业',
              '',
              _cxUrl,
              deadline: _now.add(const Duration(hours: 72)),
            ),
          ],
          exams: [
            CxTask(
              _cxCourse,
              CxKind.exam,
              '超星考试',
              '',
              _cxUrl,
              deadline: _now.add(const Duration(hours: 24)),
            ),
          ],
          failed: false,
        ),
      ]);
    final it = _Ityxb()
      ..update([
        (
          course: _ityxbCourse,
          tasks: [
            ItyxbTask(_ityxbCourse, {
              'busyworkId': '1',
              'paper_tpl_name': '传智近期练习',
              'status': 1,
              'end_time': '2026-01-01 20:00:00',
            }),
            ItyxbTask(_ityxbCourse, {
              'busyworkId': '2',
              'paper_tpl_name': '传智过期练习',
              'status': 5,
              'end_time': '2025-12-31 08:00:00',
            }),
            ItyxbTask(_ityxbCourse, {
              'busyworkId': '3',
              'paper_tpl_name': '传智远期练习',
              'status': 1,
              'end_time': '2026-01-05 08:00:00',
            }),
          ],
        ),
      ]);
    await _pump(tester, cx, it, sourceId: homeworkAllSourceId);

    double top(String text) => tester.getTopLeft(find.text(text)).dy;
    final exam = _l10n.homeworkExam('超星考试');
    expect(top('传智过期练习'), lessThan(top('传智近期练习')));
    expect(top('传智近期练习'), lessThan(top(exam)));
    expect(top(exam), lessThan(top('超星远期作业')));
    expect(top('超星远期作业'), lessThan(top('传智远期练习')));

    // 平台标签与课程名同时展示。
    expect(
      find.text(
        _l10n.homeworkPlatformCourseTemplate(_l10n.homeworkItyxbName, '传智课程'),
      ),
      findsNWidgets(3),
    );
    expect(
      find.text(
        _l10n.homeworkPlatformCourseTemplate(
          chaoxingPluginManifest.shortName,
          _l10n.featureCourseUnnamed,
        ),
      ),
      findsNWidgets(2),
    );

    // 48 小时内的截止时间用 warning 语义色，已过期未交明确标注。
    final urgent = find.text(_l10n.homeworkDueWithinHours('01-02 08:00', 24));
    expect(urgent, findsOneWidget);
    expect(
      tester.widget<Text>(urgent).style!.color,
      tester.element(urgent).colorScheme.warning,
    );
    expect(
      find.text(
        _l10n.homeworkDeadlineWithStatus(
          _l10n.homeworkDueWithinHours('01-01 20:00', 12),
          _l10n.homeworkInProgress,
        ),
      ),
      findsOneWidget,
    );
    expect(
      find.text(
        _l10n.homeworkDeadlineWithStatus(
          '12-31 08:00',
          _l10n.homeworkExpiredUnsubmitted,
        ),
      ),
      findsOneWidget,
    );
    expect(find.text(_l10n.homeworkDueAt('01-04 08:00')), findsOneWidget);
    expect(
      find.text(
        _l10n.homeworkDeadlineWithStatus(
          _l10n.homeworkDueAt('01-05 08:00'),
          _l10n.homeworkInProgress,
        ),
      ),
      findsOneWidget,
    );
  });

  testWidgets('全部视图提示未登录平台，双平台未登录给出两个登录入口，空汇总显示空态', (tester) async {
    final cx = _Cx()..update([_cxSample()]);
    final it = _Ityxb()..requireLogin();
    await _pump(tester, cx, it, sourceId: homeworkAllSourceId);

    expect(
      find.text(_l10n.homeworkAllPlatformMissing(_l10n.homeworkItyxbName)),
      findsOneWidget,
    );
    expect(find.text(_l10n.homeworkAllLoginNow), findsOneWidget);
    // 已登录平台照常汇总。
    expect(
      find.text(_l10n.homeworkExam(_l10n.homeworkTaskUnnamed)),
      findsOneWidget,
    );
    expect(find.text('远期作业'), findsOneWidget);

    await _tap(tester, _l10n.homeworkAllLoginNow);
    expect(
      _browser.views.last.params.initialUrlRequest!.url.toString(),
      ItyxbWebSession.loginUri.toString(),
    );
    await _drainToast(tester);
    await tester.tap(find.byTooltip(_l10n.uiClose).first);
    await tester.pumpAndSettle();

    cx.requireLogin();
    await tester.pumpAndSettle();
    expect(find.text(_l10n.homeworkAllNeedLogin), findsOneWidget);
    expect(find.text(chaoxingPluginManifest.loginTitle), findsOneWidget);
    expect(find.text(_l10n.homeworkItyxbLogin), findsOneWidget);
    expect(find.text('远期作业'), findsNothing);

    // 两平台都已登录且没有未完成作业时展示空态。
    cx.update([]);
    it.update([]);
    await tester.pumpAndSettle();
    expect(find.text(_l10n.coreHomeworkNoTodo), findsOneWidget);
    expect(find.text(_l10n.homeworkAllNeedLogin), findsNothing);
  });

  testWidgets('全部视图点行打开对应平台网页并只刷新该课，刷新按钮并发两个已登录平台', (tester) async {
    final cx = _Cx()..update([_cxSample()]);
    final it = _Ityxb()..update([_ityxbSample]);
    await _pump(tester, cx, it, sourceId: homeworkAllSourceId);

    await _tap(tester, '传智练习');
    expect(
      _browser.views.last.params.initialUrlRequest!.url.toString(),
      _ityxbSample.tasks.first.webUrl.toString(),
    );
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(it.refreshed, [_ityxbSample]);
    expect(cx.refreshed, isEmpty);

    await tester.tap(find.byTooltip(_l10n.settingsSyncAction));
    await tester.pumpAndSettle();
    expect(cx.refreshes, 1);
    expect(it.refreshes, 1);

    // 需登录的平台不参与刷新。
    it.requireLogin();
    await tester.pumpAndSettle();
    cx.refreshes = 0;
    it.refreshes = 0;
    await tester.tap(find.byTooltip(_l10n.settingsSyncAction));
    await tester.pumpAndSettle();
    expect(cx.refreshes, 1);
    expect(it.refreshes, 0);
  });

  testWidgets('全部视图任一平台加载中时顶栏转圈并禁用刷新', (tester) async {
    final cx = _Cx()..update([_cxSample()]);
    final it = _Ityxb()..update([_ityxbSample]);
    await _pump(tester, cx, it, sourceId: homeworkAllSourceId);
    expect(
      tester.widget<PageScaffold>(find.byType(PageScaffold).first).isLoading,
      isFalse,
    );

    it.markLoading();
    await tester.pump();
    expect(
      tester.widget<PageScaffold>(find.byType(PageScaffold).first).isLoading,
      isTrue,
    );
    final refresh = find.byWidgetPredicate(
      (widget) =>
          widget is IconButton && widget.tooltip == _l10n.settingsSyncAction,
    );
    expect(tester.widget<IconButton>(refresh).onPressed, isNull);
  });

  testWidgets('作业页采用液态玻璃悬浮分段切换器，随列表滚动收拢入顶栏', (tester) async {
    final courses = [
      for (var i = 0; i < 8; i++)
        (
          course: (
            courseId: '$i',
            classId: '${i + 100}',
            title: '课程 $i',
            teacher: '',
            coverUrl: '',
            cpi: '3',
          ),
          works: [
            CxTask(
              (
                courseId: '$i',
                classId: '${i + 100}',
                title: '课程 $i',
                teacher: '',
                coverUrl: '',
                cpi: '3',
              ),
              CxKind.work,
              '作业 $i',
              '',
              _cxUrl,
              deadline: _now.add(Duration(days: 3 + i)),
            ),
          ],
          exams: const <CxTask>[],
          failed: false,
        ),
    ];
    final cx = _Cx()..update(courses);
    await _pump(
      tester,
      cx,
      _Ityxb()..update([]),
      sourceId: homeworkAllSourceId,
    );

    final scaffold = tester.widget<PageScaffold>(
      find.byType(PageScaffold).first,
    );
    expect(scaffold.headerBuilder, isNull);
    expect(find.byType(CollapsingBarOverlay), findsOneWidget);

    final scrollable = find
        .descendant(
          of: find.byType(HomeworkView),
          matching: find.byType(Scrollable),
        )
        .first;
    final switcher = find.byType(LiquidGlassSegmentedControl<String>);
    expect(switcher, findsOneWidget);
    final beforeRect = tester.getRect(switcher);
    await tester.drag(scrollable, const Offset(0, -120));
    await tester.pumpAndSettle();
    final afterRect = tester.getRect(switcher);
    expect(afterRect.top, lessThan(beforeRect.top));
    expect(afterRect.width, lessThan(beforeRect.width));
  });

  testWidgets('全部视图一侧首载中另一侧已加载时先展示已加载侧', (tester) async {
    final cx = _Cx()..markLoading();
    final it = _Ityxb()..update([_ityxbSample]);
    await _pump(tester, cx, it, sourceId: homeworkAllSourceId, settle: false);

    expect(find.text('传智练习'), findsOneWidget);
    expect(find.byType(NullStatus), findsNothing);
    // 顶栏仍转圈表示另一侧还在加载。
    expect(
      tester.widget<PageScaffold>(find.byType(PageScaffold).first).isLoading,
      isTrue,
    );
  });

  testWidgets('全部视图一侧首载失败另一侧有条目时仍给出警告与重试', (tester) async {
    final cx = _Cx()..failFirstLoad();
    final it = _Ityxb()..update([_ityxbSample]);
    await _pump(tester, cx, it, sourceId: homeworkAllSourceId);

    expect(find.text('传智练习'), findsOneWidget);
    final warning = _l10n.homeworkPlatformSyncFailed(
      chaoxingPluginManifest.shortName,
    );
    expect(find.text(warning), findsOneWidget);
    expect(
      tester.widget<Text>(find.text(warning)).style!.color,
      tester.element(find.text(warning)).colorScheme.warning,
    );

    final retry = find.widgetWithText(TextButton, _l10n.featureRetrySync);
    expect(retry, findsOneWidget);
    await tester.tap(retry);
    await tester.pumpAndSettle();
    expect(cx.refreshes, 1);
  });

  testWidgets('全部视图空态在剩余视口中真正居中而不是贴顶', (tester) async {
    final cx = _Cx()..update([]);
    final it = _Ityxb()..update([]);
    await _pump(tester, cx, it, sourceId: homeworkAllSourceId);

    final tabs = tester.getRect(
      find.byType(LiquidGlassSegmentedControl<String>),
    );
    final content = tester.getRect(
      find.descendant(
        of: find.byType(NullStatus),
        matching: find.byType(SingleChildScrollView),
      ),
    );
    final region = Rect.fromLTRB(
      0,
      tabs.bottom,
      tester.view.physicalSize.width,
      tester.view.physicalSize.height,
    );
    expect(content.center.dy, closeTo(region.center.dy, 20));
    expect(content.top, greaterThan(region.top + 60));
  });

  testWidgets('打开任务期间整表替换后按课程 key 找回新实例再刷新', (tester) async {
    final cx = _Cx()..update([_cxSample()]);
    final it = _Ityxb()..update([_ityxbSample]);
    await _pump(tester, cx, it, sourceId: homeworkAllSourceId);

    await _tap(tester, '远期作业');
    cx.update([_cxSample()]);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();

    expect(cx.refreshed, hasLength(1));
    expect(identical(cx.refreshed.single, cx.courses.single), isTrue);
    expect(it.refreshed, isEmpty);
  });

  testWidgets('纯空宿主未安装任何插件时展示空态引导并可点击管理按钮进入 PluginsView', (tester) async {
    await _pump(tester, _Cx(), _Ityxb(), seedHomeworkSuite: false);

    expect(find.text(_l10n.homeworkEmptyNoPluginLabel), findsOneWidget);
    expect(find.text(_l10n.homeworkEmptyNoPluginDesc), findsOneWidget);

    await tester.tap(
      find.widgetWithText(FilledButton, _l10n.pluginsGoManageAction),
    );
    await tester.pumpAndSettle();

    expect(find.byType(PluginsView), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('长按隐藏单任务后课程计数一致，已隐藏入口可恢复', (tester) async {
    final cx = _Cx()..update([_cxSample()]);
    await _pump(tester, cx, _Ityxb()..loaded = true);

    expect(find.text('远期作业'), findsOneWidget);
    await tester.longPress(find.text('远期作业'));
    await tester.pumpAndSettle();
    expect(find.text(_l10n.homeworkHideTaskAction), findsOneWidget);
    expect(find.text(_l10n.homeworkHideCourseAction), findsOneWidget);

    await _tap(tester, _l10n.homeworkHideTaskAction);
    expect(find.text('远期作业'), findsNothing);
    await _drainToast(tester);

    await _tap(tester, _l10n.coreHomeworkViewCourse);
    expect(find.text(_l10n.coreHomeworkTodoCountTemplate(1)), findsOneWidget);
    await _tap(tester, _l10n.coreHomeworkViewTodo);

    await tester.tap(find.byTooltip(_l10n.uiMore));
    await tester.pumpAndSettle();
    await _tap(tester, _l10n.homeworkHiddenManageAction);
    expect(find.text(_l10n.homeworkHiddenManageTitle), findsOneWidget);
    expect(find.text('远期作业'), findsOneWidget);
    expect(find.text(_l10n.homeworkHiddenBadge), findsOneWidget);

    await _tap(tester, _l10n.homeworkHiddenRestoreAction);
    expect(find.text(_l10n.homeworkHiddenEmpty), findsOneWidget);
    await _drainToast(tester);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('远期作业'), findsOneWidget);
  });

  testWidgets('单任务菜单可隐藏整门课程，待办与课程列表同步过滤', (tester) async {
    final cx = _Cx()..update([_cxSample()]);
    await _pump(tester, cx, _Ityxb()..loaded = true);

    await tester.longPress(find.text('远期作业'));
    await tester.pumpAndSettle();
    await _tap(tester, _l10n.homeworkHideCourseAction);
    await _drainToast(tester);

    expect(find.text(_l10n.coreHomeworkNoTodo), findsOneWidget);
    await _tap(tester, _l10n.coreHomeworkViewCourse);
    expect(find.text(_l10n.homeworkNoCourses), findsOneWidget);

    await tester.tap(find.byTooltip(_l10n.uiMore));
    await tester.pumpAndSettle();
    await _tap(tester, _l10n.homeworkHiddenManageAction);
    expect(find.text(_l10n.featureCourseUnnamed), findsOneWidget);
    expect(
      find.text(
        _l10n.homeworkHiddenCourseMetaTemplate(
          chaoxingPluginManifest.shortName,
          _l10n.featureCourseUnnamed,
        ),
      ),
      findsOneWidget,
    );
  });

  testWidgets('课程卡片长按可隐藏整门课程，恢复后课程重新出现', (tester) async {
    final cx = _Cx()..update([_cxSample()]);
    await _pump(tester, cx, _Ityxb()..loaded = true);

    await _tap(tester, _l10n.coreHomeworkViewCourse);
    await tester.longPress(find.text(_l10n.featureCourseUnnamed));
    await tester.pumpAndSettle();
    await _tap(tester, _l10n.homeworkHideCourseAction);
    await _drainToast(tester);
    expect(find.text(_l10n.homeworkNoCourses), findsOneWidget);

    await tester.tap(find.byTooltip(_l10n.uiMore));
    await tester.pumpAndSettle();
    await _tap(tester, _l10n.homeworkHiddenManageAction);
    await _tap(tester, _l10n.homeworkHiddenRestoreAction);
    await _drainToast(tester);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text(_l10n.featureCourseUnnamed), findsOneWidget);
  });

  testWidgets('无封面平台保留封面槽位，课程任务 sheet 同样保留', (tester) async {
    final it = _Ityxb()..update([_ityxbSample]);
    await _pump(tester, _Cx()..update([]), it, sourceId: ityxbPluginId);

    expect(find.text('传智练习'), findsWidgets);
    expect(find.byType(HomeworkCoverPlaceholder), findsWidgets);
    expect(find.byType(RawImage), findsNothing);

    await _tap(tester, _l10n.coreHomeworkViewCourse);
    expect(find.byType(HomeworkCoverPlaceholder), findsWidgets);
    await _tap(tester, '传智课程');
    expect(find.text(_l10n.homeworkCourseTasks), findsWidgets);
    expect(find.byType(HomeworkCoverPlaceholder), findsWidgets);
    expect(find.byType(RawImage), findsNothing);
  });
}
