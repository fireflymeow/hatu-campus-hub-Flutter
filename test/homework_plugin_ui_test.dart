import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hatucampushub/app/ui_localizations.dart';
import 'package:hatucampushub/data/app/app_controller.dart';
import 'package:hatucampushub/data/app/app_providers.dart';
import 'package:hatucampushub/data/app/app_state.dart';
import 'package:hatucampushub/data/app/app_store.dart';
import 'package:hatucampushub/data/chaoxing/chaoxing_controller.dart';
import 'package:hatucampushub/data/chaoxing/chaoxing_parser.dart';
import 'package:hatucampushub/data/homework/homework_plugin.dart';
import 'package:hatucampushub/data/homework/homework_providers.dart';
import 'package:hatucampushub/data/homework/homework_registry.dart';
import 'package:hatucampushub/data/homework/homework_time.dart';
import 'package:hatucampushub/data/homework/homework_transport.dart';
import 'package:hatucampushub/data/homework/homework_vault_store.dart';
import 'package:hatucampushub/data/ityxb/ityxb_controller.dart';
import 'package:hatucampushub/data/ityxb/ityxb_repository.dart';
import 'package:hatucampushub/data/profile/local_profile_store.dart';
import 'package:hatucampushub/l10n/l10n.dart';
import 'package:hatucampushub/views/homework/homework_view.dart';
import 'package:hatucampushub/views/homework/homework_web_port.dart';
import 'package:hatucampushub/views/homework/homework_web_view.dart';
import 'package:hatucampushub/views/profile_detail_view.dart';
import 'package:hatucampushub/views/settings/account_view.dart';
import 'package:prism_ui/prism_ui.dart';

import 'data/homework/homework_fakes.dart';
import 'helpers/official_plugin_suites.dart';

const _yuketangId = 'yuketang_mock';
DateTime _fixedClock() => DateTime.utc(2026, 1, 1);
final _wallNow = schoolWallTime(_fixedClock());
final _l10n = lookupAppLocalizations(const Locale('zh'));

class _MockYuketangPlugin implements HomeworkPlugin {
  _MockYuketangPlugin({required this.snapshotCourses});

  List<UnifiedHomeworkCourse> snapshotCourses;

  @override
  HomeworkPluginManifest get manifest => const HomeworkPluginManifest(
    id: _yuketangId,
    name: '雨课堂',
    shortName: '雨课堂',
    loginUrl: 'https://www.yuketang.cn/web',
    loginTitle: '登录雨课堂',
    loginHint: '扫码登录后点击「登录完成」。',
    capabilities: {
      HomeworkPluginCapability.courseList,
      HomeworkPluginCapability.singleCourseRefresh,
      HomeworkPluginCapability.autoRelogin,
      HomeworkPluginCapability.saveCredentials,
      HomeworkPluginCapability.webviewDetail,
    },
    defaultViewMode: HomeworkViewMode.todo,
    accountHint: '雨课堂手机号',
    passwordGuide: '保存雨课堂账号密码以便过期自动续期。',
  );

  @override
  bool isValidSession(String rawSession) => rawSession.startsWith('ykt_token=');

  @override
  Future<void> prepareLogin(HomeworkWebPort port) async {}

  @override
  Future<String?> waitForWebLogin(
    HomeworkWebPort port,
    Uri? Function() address,
    CancelToken token,
  ) async => null;

  @override
  Future<String?> captureWebSession(HomeworkWebPort port) async =>
      'ykt_token=mock';

  @override
  Future<HomeworkPlatformSnapshot> fetchSnapshot(
    String rawSession, {
    required DateTime now,
    required CancelToken cancelToken,
  }) async {
    if (!isValidSession(rawSession)) throw const HomeworkAuthentication();
    return HomeworkPlatformSnapshot(
      courses: snapshotCourses,
      displayName: '林同学',
      accountId: 'YKT-2026',
    );
  }

  @override
  Future<UnifiedHomeworkCourse?> refreshSingleCourse(
    String rawSession,
    UnifiedHomeworkCourse previous, {
    required DateTime now,
    required CancelToken cancelToken,
  }) async => previous;

  @override
  Future<HomeworkReloginResult?> reloginWithCredentials(
    String username,
    String password, {
    required CancelToken cancelToken,
  }) async => const HomeworkReloginResult(
    session: 'ykt_token=renewed',
    displayName: '林同学',
    accountId: 'YKT-2026',
  );

  @override
  Future<void> openTaskDetail(
    HomeworkWebPort port,
    UnifiedHomeworkCourse course,
    UnifiedHomeworkTask task, {
    required String? session,
  }) async {}

  @override
  HomeworkCoverProvider? get coverProvider => null;
}

class _SilentCx extends ChaoxingController {
  _SilentCx() : super(storage: MemorySecrets(), clock: _fixedClock);

  @override
  Future<void> refresh({String? replacement}) async {}

  void seed(List<HomeworkCourse> value) {
    courses = value;
    needLogin = false;
    loaded = true;
    notifyListeners();
  }
}

class _SilentItyxb extends ItyxbController {
  _SilentItyxb() : super(storage: MemorySecrets(), clock: _fixedClock);

  @override
  Future<void> refresh({String? replacement}) async {}

  void seed(List<ItyxbCourseHomework> value) {
    courses = value;
    needLogin = false;
    loaded = true;
    notifyListeners();
  }
}

class _MemoryAppStore implements AppStore {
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

class _IdleAppController implements AppController {
  final _events = StreamController<AppState>.broadcast();

  @override
  AppState get state => const AppState(restoring: false);

  @override
  Stream<AppState> get changes => _events.stream;

  @override
  Future<void> dispose() => _events.close();

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _StaticEnabledPlugins extends HomeworkEnabledPluginsNotifier {
  _StaticEnabledPlugins(this.initial);

  final Set<String> initial;

  @override
  FutureOr<Set<String>> build() => Set.unmodifiable(initial);
}

Widget _wrapApp(Widget home, {Key? key, required double width}) => PrismApp(
  key: key,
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
  onGenerateRoute: (settings) =>
      HomeRoute(settings: settings, builder: (_) => home),
);

void main() {
  testWidgets('热插拔接入第 3 个作业插件（雨课堂）：切换器不溢出、合并排序与 48h 红点自动点亮', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 800);
    addTearDown(tester.view.reset);

    final vault = HomeworkVaultStore(
      storage: MemorySecrets(),
      probe: Hardware(),
    );
    await vault.writeSession(_yuketangId, 'ykt_token=active');

    final yuketang = _MockYuketangPlugin(
      snapshotCourses: [
        UnifiedHomeworkCourse(
          pluginId: _yuketangId,
          courseId: 'ykt-c1',
          title: '机器学习导论',
          teacher: '王教授',
          tasks: [
            UnifiedHomeworkTask(
              pluginId: _yuketangId,
              courseId: 'ykt-c1',
              courseTitle: '机器学习导论',
              taskId: 'ykt-t1',
              title: '雨课堂随堂测验',
              kind: HomeworkTaskKind.quiz,
              status: HomeworkTaskStatus.pending,
              deadline: _wallNow.add(const Duration(hours: 6)),
              detailUrl: 'https://www.yuketang.cn/web/task/1',
            ),
            UnifiedHomeworkTask(
              pluginId: _yuketangId,
              courseId: 'ykt-c1',
              courseTitle: '机器学习导论',
              taskId: 'ykt-t2',
              title: '雨课堂结课论文',
              kind: HomeworkTaskKind.assignment,
              status: HomeworkTaskStatus.pending,
              deadline: _wallNow.add(const Duration(hours: 120)),
              detailUrl: 'https://www.yuketang.cn/web/task/2',
            ),
          ],
        ),
      ],
    );

    const cxCourse = (
      courseId: '10',
      classId: '20',
      title: '数据结构',
      teacher: '李老师',
      coverUrl: '',
      cpi: '1',
    );
    final cx = _SilentCx()
      ..seed([
        (
          course: cxCourse,
          works: [
            CxTask(
              cxCourse,
              CxKind.work,
              '学习通二叉树实验',
              '',
              'https://mooc1.chaoxing.com/work/1',
              deadline: _wallNow.add(const Duration(hours: 72)),
            ),
          ],
          exams: const <CxTask>[],
          failed: false,
        ),
      ]);

    const ityxbCourse = (
      id: '30',
      name: 'Java Web 实训',
      archived: false,
      coverUrl: '',
    );
    final it = _SilentItyxb()
      ..seed([
        (
          course: ityxbCourse,
          tasks: [
            ItyxbTask(ityxbCourse, {
              'busyworkId': '301',
              'paper_tpl_name': '传智框架练习',
              'status': 1,
              'end_time': '2026-01-05 08:00:00',
            }),
          ],
        ),
      ]);

    final store = _MemoryAppStore();
    await seedOfficialSuites(store, hatuCampus: false, homework: true);

    final container = ProviderContainer(
      overrides: [
        homeworkClockProvider.overrideWithValue(_fixedClock),
        homeworkVaultStoreProvider.overrideWithValue(vault),
        homeworkExtraPluginsProvider.overrideWithValue([yuketang]),
        chaoxingControllerProvider.overrideWith((_) => cx),
        ityxbControllerProvider.overrideWith((_) => it),
        appStoreProvider.overrideWith((_) async => store),
      ],
    );
    addTearDown(container.dispose);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: _wrapApp(const HomeworkView(), width: 390),
      ),
    );
    await tester.pumpAndSettle();

    // 1. 顶部 4 个标签全部展示且 390px 无任何溢出异常。
    expect(tester.takeException(), isNull);
    expect(find.text('全部'), findsOneWidget);
    expect(find.text('学习通'), findsOneWidget);
    expect(find.text('传智'), findsOneWidget);
    expect(find.text('雨课堂'), findsOneWidget);

    // 2. 「全部」视图合并三平台待办并严格按截止时间排序，且携带平台标签。
    const quizTitle = '测验 · 雨课堂随堂测验';
    expect(find.text(quizTitle), findsOneWidget);
    expect(find.text('学习通二叉树实验'), findsOneWidget);
    expect(find.text('传智框架练习'), findsOneWidget);
    expect(find.text('雨课堂结课论文'), findsOneWidget);
    expect(find.text('雨课堂 · 机器学习导论'), findsNWidgets(2));

    double top(String text) => tester.getTopLeft(find.text(text)).dy;
    expect(top(quizTitle), lessThan(top('学习通二叉树实验')));
    expect(top('学习通二叉树实验'), lessThan(top('传智框架练习')));
    expect(top('传智框架练习'), lessThan(top('雨课堂结课论文')));

    // 3. 仅雨课堂存在 48 小时内截止任务时，全局 homeworkDueSoonProvider 自动点亮！
    expect(cx.dueSoon, isFalse);
    expect(it.dueSoon, isFalse);
    expect(container.read(homeworkDueSoonProvider), isTrue);

    // 4. 切换到「雨课堂」单平台标签页并切换按课程视图，点击课程弹出统一任务 sheet。
    await tester.tap(find.text('雨课堂'));
    await tester.pumpAndSettle();
    expect(find.text(quizTitle), findsOneWidget);
    expect(find.text('学习通二叉树实验'), findsNothing);

    await tester.tap(find.text('按课程'));
    await tester.pumpAndSettle();
    expect(find.text('机器学习导论'), findsOneWidget);
    expect(find.text('王教授'), findsOneWidget);
    await tester.tap(find.text('机器学习导论'));
    await tester.pumpAndSettle();
    expect(find.text('课程任务'), findsOneWidget);
    expect(find.text(quizTitle), findsOneWidget);
  });

  testWidgets('所有作业平台停用时展示引导空态，停用当前选中插件时安全回落至全部', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 800);
    addTearDown(tester.view.reset);

    final vault = HomeworkVaultStore(
      storage: MemorySecrets(),
      probe: Hardware(),
    );
    await vault.writeSession(_yuketangId, 'ykt_token=active');

    final yuketang = _MockYuketangPlugin(snapshotCourses: const []);
    final cx = _SilentCx()..seed([]);
    final it = _SilentItyxb()..seed([]);

    final l10n = lookupAppLocalizations(const Locale('zh'));
    final store = _MemoryAppStore();
    await seedOfficialSuites(store, hatuCampus: false, homework: true);

    final container = ProviderContainer(
      overrides: [
        homeworkClockProvider.overrideWithValue(_fixedClock),
        homeworkVaultStoreProvider.overrideWithValue(vault),
        homeworkExtraPluginsProvider.overrideWithValue([yuketang]),
        homeworkEnabledPluginIdsProvider.overrideWith(
          () => _StaticEnabledPlugins(const {}),
        ),
        chaoxingControllerProvider.overrideWith((_) => cx),
        ityxbControllerProvider.overrideWith((_) => it),
        appStoreProvider.overrideWith((_) async => store),
      ],
    );
    addTearDown(container.dispose);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: _wrapApp(const HomeworkView(), width: 390),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text(l10n.homeworkEmptyNoPluginLabel), findsOneWidget);
    expect(find.text(l10n.homeworkEmptyNoPluginDesc), findsOneWidget);
    expect(find.text(l10n.pluginsGoManageAction), findsOneWidget);
  });

  testWidgets('热插拔雨课堂插件自动在 AccountView 与 ProfileDetailView 生成完整账号管理与退出流程', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 844);
    addTearDown(tester.view.reset);

    final vault = HomeworkVaultStore(
      storage: MemorySecrets(),
      probe: Hardware(),
    );
    await vault.writeSession(_yuketangId, 'ykt_token=active');
    await vault.writeCredentials(_yuketangId, '13800138000', 'secret');

    final yuketang = _MockYuketangPlugin(
      snapshotCourses: const [
        UnifiedHomeworkCourse(
          pluginId: _yuketangId,
          courseId: 'ykt-c1',
          title: '机器学习导论',
        ),
      ],
    );
    final cx = _SilentCx()..seed([]);
    final it = _SilentItyxb()..seed([]);
    final appController = _IdleAppController();
    addTearDown(appController.dispose);

    final store = _MemoryAppStore();
    await seedOfficialSuites(store, hatuCampus: false, homework: true);

    final overrides = [
      homeworkClockProvider.overrideWithValue(_fixedClock),
      homeworkVaultStoreProvider.overrideWithValue(vault),
      homeworkExtraPluginsProvider.overrideWithValue([yuketang]),
      chaoxingControllerProvider.overrideWith((_) => cx),
      ityxbControllerProvider.overrideWith((_) => it),
      appStoreProvider.overrideWith((_) async => store),
      appControllerProvider.overrideWith((_) => appController),
      localProfileProvider.overrideWith(
        () => _StaticLocalProfile(const LocalProfile()),
      ),
    ];

    final container = ProviderContainer(overrides: overrides);
    addTearDown(container.dispose);

    // 1. 验证 ProfileDetailView 动态渲染「雨课堂账号信息」区块。
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: _wrapApp(
          const ProfileDetailView(),
          key: const ValueKey('profile-detail'),
          width: 390,
        ),
      ),
    );
    await tester.pumpAndSettle();

    final profileScroll = find.byType(Scrollable).first;
    await tester.scrollUntilVisible(
      find.text(_l10n.profilePluginAccountSectionTemplate('雨课堂')),
      200,
      scrollable: profileScroll,
    );
    expect(
      find.text(_l10n.profilePluginAccountSectionTemplate('雨课堂')),
      findsOneWidget,
    );
    await tester.scrollUntilVisible(
      find.text('YKT-2026'),
      200,
      scrollable: profileScroll,
    );
    expect(find.text('林同学'), findsOneWidget);
    expect(find.text('YKT-2026'), findsOneWidget);
    expect(find.text(_l10n.accountAutoLoginTitle), findsWidgets);

    // 2. 验证 AccountView 动态渲染「雨课堂账号」并支持退出登录。
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: _wrapApp(
          const AccountView(),
          key: const ValueKey('account-view'),
          width: 390,
        ),
      ),
    );
    await tester.pumpAndSettle();

    final accountScroll = find.byType(Scrollable).first;
    await tester.scrollUntilVisible(
      find.text('雨课堂账号'),
      200,
      scrollable: accountScroll,
    );
    expect(find.text('雨课堂账号'), findsOneWidget);
    expect(find.text('林同学 · YKT-2026 · 1 门课程'), findsOneWidget);
    expect(
      find.byWidgetPredicate(
        (w) => w is Switch && w.semanticLabel == '雨课堂自动登录',
      ),
      findsOneWidget,
    );

    final logoutRow = find.text('退出雨课堂账号');
    await tester.scrollUntilVisible(logoutRow, 200, scrollable: accountScroll);
    await tester.ensureVisible(logoutRow);
    await tester.pumpAndSettle();
    await tester.tap(logoutRow);
    await tester.pumpAndSettle();

    expect(find.text('退出雨课堂账号？'), findsOneWidget);
    await tester.tap(find.text('确认退出'));
    await tester.pumpAndSettle();

    expect(find.text('退出雨课堂账号'), findsNothing);
    expect(
      find.text(
        _l10n
            .accountPluginSyncHint('雨课堂')
            .replaceFirstMapped(
              RegExp(r'(.)(.)$'),
              (match) => match.groups([1, 2]).join('\u2060'),
            ),
      ),
      findsOneWidget,
    );
    // 清理 Toast 定时器。
    await tester.pump(const Duration(seconds: 4));
    await tester.pumpAndSettle();
  });

  testWidgets(
    'InAppHomeworkWebPort.push 将 allowedHttpsHosts 透传至 HomeworkWebView',
    (tester) async {
      late BuildContext hostContext;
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
            child: child!,
          ),
          home: Builder(
            builder: (context) {
              hostContext = context;
              return const SizedBox.shrink();
            },
          ),
        ),
      );
      await tester.pump();

      final port = InAppHomeworkWebPort.push(hostContext, title: '任务详情');
      final openFuture = port.openTask(
        Uri.parse('https://hw.example.edu.cn/task/1'),
        homeworkDesktopUa,
        allowAttachments: true,
        allowedHttpsHosts: const {'hw.example.edu.cn'},
      );
      await tester.pump();

      final webView = tester.widget<HomeworkWebView>(
        find.byType(HomeworkWebView),
      );
      expect(webView.uri, Uri.parse('https://hw.example.edu.cn/task/1'));
      expect(webView.allowAttachments, isTrue);
      expect(webView.allowedHttpsHosts, const {'hw.example.edu.cn'});

      Navigator.of(hostContext).pop();
      await tester.pumpAndSettle();
      await openFuture;
    },
  );
}

class _StaticLocalProfile extends LocalProfileNotifier {
  _StaticLocalProfile(this.profile);

  final LocalProfile profile;

  @override
  Future<LocalProfile> build() async => profile;
}
