import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hatucampushub/app/app.dart';
import 'package:hatucampushub/app/app_reminder_guide.dart';
import 'package:hatucampushub/app/appearance_preferences.dart';
import 'package:hatucampushub/data/app/app_controller.dart';
import 'package:hatucampushub/data/app/app_providers.dart';
import 'package:hatucampushub/data/app/app_state.dart';
import 'package:hatucampushub/data/app/app_store.dart';
import 'package:hatucampushub/data/about/github_sponsors.dart';
import 'package:hatucampushub/data/app/automatic_refresh_policy.dart';
import 'package:hatucampushub/data/chaoxing/chaoxing_controller.dart';
import 'package:hatucampushub/data/core/native_bridge.dart';
import 'package:hatucampushub/data/core/student_profile.dart';
import 'package:hatucampushub/data/homework/homework_providers.dart';
import 'package:hatucampushub/data/ityxb/ityxb_controller.dart';
import 'package:hatucampushub/data/profile/local_profile_store.dart';
import 'package:hatucampushub/data/security/password_protection.dart';
import 'package:hatucampushub/data/security/secure_secret_store.dart';
import 'package:hatucampushub/data/schedule/schedule_controller.dart';
import 'package:hatucampushub/data/schedule/schedule_models.dart';
import 'package:hatucampushub/data/schedule/schedule_provider.dart';
import 'package:hatucampushub/data/reminder/reminder_providers.dart';
import 'package:hatucampushub/data/schedule/schedule_store.dart';
import 'package:hatucampushub/data/timetable/timetable_preferences.dart';
import 'package:hatucampushub/l10n/l10n.dart';
import 'package:hatucampushub/ui/icons/icons.dart';
import 'package:hatucampushub/ui/page/page_scaffold.dart';
import 'package:hatucampushub/ui/shell/destination.dart';
import 'package:hatucampushub/ui/shell/homework_badge.dart';
import 'package:hatucampushub/ui/shell/plugin_floating_ball.dart';
import 'package:hatucampushub/views/homework/homework_view.dart';
import 'package:hatucampushub/views/profile_view.dart';
import 'package:hatucampushub/views/schedule/schedule_view.dart';
import 'package:hatucampushub/views/settings/appearance_view.dart';
import 'package:hatucampushub/views/timetable/timetable_view.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:prism_ui/prism_ui.dart';

import 'helpers/official_plugin_suites.dart';

final _l10n = lookupAppLocalizations(const Locale('zh'));

Future<void> _pumpApp(
  WidgetTester tester,
  Size size, {
  _ProfileController? profile,
  AppStore? appearanceStore,
  bool hatuCampus = true,
  bool homework = true,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final controller = profile ?? _ProfileController();
  addTearDown(controller.events.close);
  final schedule = ScheduleController(
    ScheduleOwner.fromAccount(controller.state.account),
    _MemoryScheduleStore(),
    (_, _) async => (tasks: const <ScheduleTask>[], raw: ''),
    current: () => true,
  );
  await schedule.load();
  addTearDown(schedule.dispose);
  final store = appearanceStore ?? _AppearanceStore();
  if (hatuCampus || homework) {
    await seedOfficialSuites(store, hatuCampus: hatuCampus, homework: homework);
  }
  final chaoxing = ChaoxingController(storage: _MemorySecretStorage());
  final ityxb = ItyxbController(storage: _MemorySecretStorage());
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        if (appearanceStore == null)
          appearancePreferenceProvider.overrideWith(_DefaultAppearance.new),
        appStoreProvider.overrideWith((_) => store),
        timetableViewPreferenceProvider.overrideWith(_DefaultTimetableView.new),
        scheduleControllerProvider.overrideWith((_) async => schedule),
        scheduleAiConfiguredProvider.overrideWith((_) async => false),
        appControllerProvider.overrideWith((_) => controller),
        chaoxingControllerProvider.overrideWith((_) => chaoxing),
        ityxbControllerProvider.overrideWith((_) => ityxb),
        reminderPermissionGuideProvider.overrideWith((_) async => false),
        githubSponsorsFetcherProvider.overrideWithValue(
          () async => const AppSponsorsSnapshot(
            updatedAt: '2026-12-07',
            sponsors: <AppSponsor>[],
          ),
        ),
      ],
      child: const HatuApp(),
    ),
  );
  await tester.pump(const Duration(seconds: 1));
}

/// 单独跑一次绘制并读出所画像素的重心，用来确认红点落在哪个图标上。
Future<Offset?> _paintCentroid(
  WidgetTester tester,
  CustomPainter painter,
  Size size,
) async {
  Offset? centroid;
  await tester.runAsync(() async {
    final recorder = ui.PictureRecorder();
    painter.paint(ui.Canvas(recorder), size);
    final picture = recorder.endRecording();
    final image = picture.toImageSync(size.width.round(), size.height.round());
    final data = (await image.toByteData())!;
    picture.dispose();
    image.dispose();
    final width = size.width.round();
    var sumX = 0.0;
    var sumY = 0.0;
    var count = 0;
    for (var y = 0; y < size.height.round(); y++) {
      for (var x = 0; x < width; x++) {
        if (data.getUint8((y * width + x) * 4 + 3) == 0) continue;
        sumX += x;
        sumY += y;
        count++;
      }
    }
    if (count > 0) centroid = Offset(sumX / count, sumY / count);
  });
  return centroid;
}

Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 20; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

Future<void> _openProfile(WidgetTester tester) async {
  tester
      .widget<NavigationDock>(find.byType(NavigationDock))
      .onSelected(AppDestination.profile.index);
  await _settle(tester);
}

class _DefaultAppearance extends AppearancePreference {
  @override
  Future<AppearanceSettings> build() async => const AppearanceSettings();
}

class _DefaultTimetableView extends TimetableViewPreference {
  @override
  Future<TimetableView> build() async => TimetableView.weekGrid;
}

class _MemoryScheduleStore implements ScheduleStore {
  @override
  Future<ScheduleSnapshot> read(ScheduleOwner owner) async =>
      (revision: 0, data: ScheduleData());

  @override
  Future<int> guestContentCount() async => 0;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _MemorySecretStorage implements SecretStorage {
  final values = <SecretPurpose, String>{};

  @override
  Future<String?> read(SecretPurpose purpose) async => values[purpose];

  @override
  Future<void> write(SecretPurpose purpose, String value) async {
    values[purpose] = value;
  }

  @override
  Future<void> delete(SecretPurpose purpose) async {
    values.remove(purpose);
  }
}

class _AppearanceStore implements AppStore {
  final values = <String, String>{};

  String? get stored => values['appearance'];
  set stored(String? value) {
    if (value == null) {
      values.remove('appearance');
    } else {
      values['appearance'] = value;
    }
  }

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
  Future<int> timetableSyncIntervalMinutes() async {
    final raw = values[AppStore.timetableSyncIntervalKey];
    return AutomaticRefreshPolicy.normalizeIntervalMinutes(
      raw == null ? null : int.tryParse(raw),
    );
  }

  @override
  Future<void> setTimetableSyncIntervalMinutes(int minutes) async {
    values[AppStore.timetableSyncIntervalKey] =
        AutomaticRefreshPolicy.normalizeIntervalMinutes(minutes).toString();
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _RetryAppearanceStore implements AppStore {
  final retry = Completer<String?>();
  var reads = 0;

  @override
  Future<String?> readDevicePreference(String key) async {
    if (key != 'appearance') return null;
    if (reads++ == 0) throw StateError('test read failed');
    return retry.future;
  }

  @override
  Future<void> writeDevicePreference(String key, String value) async {}

  @override
  Future<void> deleteDevicePreference(String key) async {}

  @override
  Future<int> timetableSyncIntervalMinutes() async =>
      AutomaticRefreshPolicy.defaultIntervalMinutes;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _ProfileController implements AppController {
  _ProfileController({
    this.state = const AppState(restoring: false),
    this.failLogout = false,
    this.failDisable = false,
  });

  final events = StreamController<AppState>.broadcast();
  final bool failLogout;
  bool failDisable;
  var logoutCalls = 0;
  var forceRefresh = false;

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
  Future<void> logout() async {
    logoutCalls++;
    emit(
      failLogout
          ? state.copyWith(
              authenticated: false,
              requiresLogin: true,
              issue: AppIssue.storageFailed,
            )
          : const AppState(restoring: false),
    );
  }

  @override
  Future<void> refresh({bool force = false}) async {
    forceRefresh = force;
    emit(state.copyWith(syncing: true));
  }

  @override
  Future<void> disableAutoUpdate() async {
    emit(
      failDisable
          ? state.copyWith(issue: AppIssue.storageFailed)
          : state.copyWith(
              credentialsSaved: false,
              sessionSaved: false,
              issue: null,
            ),
    );
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

const _signedIn = AppState(
  restoring: false,
  authenticated: true,
  account: 'B4A-001',
  profile: StudentProfile(
    name: '测试学生',
    department: '测试学院',
    major: '测试专业',
    className: '测试班级',
    enrollmentYear: '2025',
  ),
);

void main() {
  final labels = [
    for (final destination in AppDestination.values) destination.labelOf(_l10n),
  ];

  test('目的地顺序：课表、日程、作业、我的', () {
    expect(labels, ['课表', '日程', '作业', '我的']);
  });

  testWidgets('窄屏用 dock，四个目的地都在', (tester) async {
    await _pumpApp(tester, const Size(390, 844));
    await _settle(tester);

    expect(find.byType(AppReminderGuide), findsOneWidget);
    expect(find.byType(NavigationDock), findsOneWidget);
    final dock = tester.widget<NavigationDock>(find.byType(NavigationDock));
    expect(dock.destinations.map((d) => d.label), labels);
    expect(dock.selectedIndex, 0);
    final icons = find.descendant(
      of: find.byType(NavigationDock),
      matching: find.byType(AnimatedGlyph),
    );
    expect(icons, findsNWidgets(labels.length));
    for (final icon in icons.evaluate()) {
      expect(
        tester.getSize(find.byElementPredicate((e) => e == icon)),
        const Size.square(22),
      );
    }
    expect(find.text(_l10n.timetableEmptyGuest), findsOneWidget);

    final floatingBall = find.descendant(
      of: find.byType(PluginFloatingBallOverlay),
      matching: find.byType(AnimatedPositioned),
    );
    expect(floatingBall, findsOneWidget);
    dock.onSelected(AppDestination.schedule.index);
    await _settle(tester);
    expect(find.text(_l10n.scheduleViewCalendar), findsOneWidget);
    expect(find.text(_l10n.scheduleViewQuadrant), findsOneWidget);
    expect(find.text('即将上线'), findsNothing);
    expect(floatingBall, findsNothing);
    dock.onSelected(AppDestination.timetable.index);
    await _settle(tester);
    expect(floatingBall, findsOneWidget);
  });

  for (final reduced in [false, true]) {
    testWidgets('切换目的地后只有日程图标填充（减少动画 $reduced）', (tester) async {
      tester.binding.platformDispatcher.accessibilityFeaturesTestValue =
          FakeAccessibilityFeatures(disableAnimations: reduced);
      addTearDown(
        tester.binding.platformDispatcher.clearAccessibilityFeaturesTestValue,
      );
      await _pumpApp(tester, const Size(390, 844));
      final dock = find.byType(NavigationDock);
      tester
          .widget<NavigationDock>(dock)
          .onSelected(AppDestination.schedule.index);
      await _settle(tester);
      for (final destination in AppDestination.values) {
        final icons = tester
            .widgetList<GlyphIcon>(
              find.descendant(of: dock, matching: find.byType(GlyphIcon)),
            )
            .where((icon) => icon.glyph == destination.glyph);
        expect(icons, isNotEmpty);
        expect(
          icons.map((icon) => icon.fill),
          everyElement(destination == AppDestination.schedule ? 1.0 : 0.0),
        );
      }
    });
  }

  for (final reduced in [false, true]) {
    testWidgets('切换目的地后的页面位置（减少动画 $reduced）', (tester) async {
      tester.binding.platformDispatcher.accessibilityFeaturesTestValue =
          FakeAccessibilityFeatures(disableAnimations: reduced);
      addTearDown(
        tester.binding.platformDispatcher.clearAccessibilityFeaturesTestValue,
      );
      await _pumpApp(tester, const Size(390, 844));
      tester
          .widget<NavigationDock>(find.byType(NavigationDock))
          .onSelected(AppDestination.profile.index);
      await tester.pump();
      if (reduced) {
        await tester.pump();
      } else {
        await tester.pump(const Duration(milliseconds: 90));
      }

      final profile = find.byType(ProfileView);
      expect(profile, findsOneWidget);
      if (reduced) {
        // 减少动画时直接到位，不保留横向滑动过程。
        expect(tester.getTopLeft(profile).dx, closeTo(0, 0.01));
      } else {
        expect(tester.getTopLeft(profile).dx, greaterThan(0));
      }
      await _settle(tester);
      expect(tester.getTopLeft(profile).dx, closeTo(0, 0.01));
    });
  }

  for (final reduced in [false, true]) {
    testWidgets('插件悬浮球归位动画的时长（减少动画 $reduced）', (tester) async {
      tester.binding.platformDispatcher.accessibilityFeaturesTestValue =
          FakeAccessibilityFeatures(disableAnimations: reduced);
      addTearDown(
        tester.binding.platformDispatcher.clearAccessibilityFeaturesTestValue,
      );
      await _pumpApp(tester, const Size(390, 844));
      final ball = find.descendant(
        of: find.byType(PluginFloatingBallOverlay),
        matching: find.byType(AnimatedPositioned),
      );
      expect(ball, findsOneWidget);
      expect(
        tester.widget<AnimatedPositioned>(ball).duration,
        reduced ? Duration.zero : const Duration(milliseconds: 220),
      );
    });
  }

  for (final animation in TabAnimation.values) {
    testWidgets('窄屏跨页切换只绘制首尾页，位置符合 ${animation.name}', (tester) async {
      final store = _AppearanceStore()
        ..stored = AppearanceSettings(tabAnimation: animation).toStored();
      await _pumpApp(tester, const Size(390, 844), appearanceStore: store);
      final timetable = find.byType(TimetablePage);
      final profile = find.byType(ProfileView);
      expect(profile, findsNothing);
      tester
          .widget<NavigationDock>(find.byType(NavigationDock))
          .onSelected(AppDestination.profile.index);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 90));
      expect(timetable, findsOneWidget);
      expect(profile, findsOneWidget);
      expect(find.text(_l10n.scheduleViewCalendar), findsNothing);
      if (animation == TabAnimation.slide) {
        expect(tester.getTopLeft(timetable).dx, lessThan(0));
        expect(tester.getTopLeft(profile).dx, greaterThan(0));
        final snapshots = tester.widgetList<SnapshotWidget>(
          find.ancestor(of: profile, matching: find.byType(SnapshotWidget)),
        );
        expect(snapshots, isNotEmpty);
        expect(
          snapshots.every((snapshot) => !snapshot.controller.allowSnapshotting),
          isTrue,
        );
      } else {
        expect(tester.getTopLeft(timetable).dx, closeTo(0, 0.01));
        expect(tester.getTopLeft(profile).dx, closeTo(0, 0.01));
        final snapshots = tester.widgetList<SnapshotWidget>(
          find.ancestor(of: profile, matching: find.byType(SnapshotWidget)),
        );
        expect(
          snapshots.any((snapshot) => snapshot.controller.allowSnapshotting),
          isTrue,
        );
      }
      // 叠化到一半后，几乎透明的离场页不再拦截点击。
      await tester.pump(const Duration(milliseconds: 60));
      final snapshotBox = tester.renderObject<RenderBox>(
        find
            .ancestor(of: timetable, matching: find.byType(SnapshotWidget))
            .first,
      );
      final motionBox = snapshotBox.parent! as RenderBox;
      final hit = motionBox.hitTest(
        BoxHitTestResult(),
        position: motionBox.size.center(Offset.zero),
      );
      expect(!hit, animation == TabAnimation.fade);
      await _settle(tester);
      expect(tester.getTopLeft(profile).dx, closeTo(0, 0.01));
    });
  }

  testWidgets('底栏放大镜插入图标副本后红点跟随最新的可见图标', (tester) async {
    final glyph = AppDestination.homework.glyph;
    final lifted = ValueNotifier(false);
    addTearDown(lifted.dispose);
    await tester.pumpWidget(
      PrismApp(
        home: ValueListenableBuilder<bool>(
          valueListenable: lifted,
          builder: (context, raised, _) => SizedBox(
            width: 300,
            height: 200,
            child: HomeworkBadge(
              visible: true,
              glyph: glyph,
              child: Stack(
                children: [
                  // 放大镜抬起时叠层里插入的一份图标副本。
                  if (raised)
                    Positioned(
                      key: const ValueKey('lifted'),
                      left: 180,
                      top: 120,
                      child: AnimatedGlyph(glyph: glyph, filled: true),
                    ),
                  Positioned(
                    key: const ValueKey('resting'),
                    left: 20,
                    top: 120,
                    child: AnimatedGlyph(glyph: glyph, filled: false),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 400));

    final paint = find
        .descendant(
          of: find.byType(HomeworkBadge),
          matching: find.byWidgetPredicate(
            (widget) =>
                widget is CustomPaint && widget.foregroundPainter != null,
          ),
        )
        .first;
    final size = tester.getSize(paint);
    CustomPainter painter() =>
        tester.widget<CustomPaint>(paint).foregroundPainter!;

    final resting = tester.getRect(find.byType(AnimatedGlyph));
    final before = (await _paintCentroid(tester, painter(), size))!;
    expect((before - resting.topRight).distance, lessThan(2));

    lifted.value = true;
    await tester.pump(const Duration(milliseconds: 400));
    final copies = find.byType(AnimatedGlyph);
    expect(copies, findsNWidgets(2));
    final raised = tester.getRect(copies.first);
    final after = (await _paintCentroid(tester, painter(), size))!;
    expect((after - raised.topRight).distance, lessThan(2));
    expect((after - resting.topRight).distance, greaterThan(40));
  });

  testWidgets('窄屏过渡途中转宽屏立即对齐到当前目的地', (tester) async {
    await _pumpApp(tester, const Size(390, 844));
    tester
        .widget<NavigationDock>(find.byType(NavigationDock))
        .onSelected(AppDestination.profile.index);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 60));
    expect(tester.getTopLeft(find.byType(TimetablePage)).dx, lessThan(0));

    tester.view.physicalSize = const Size(1024, 768);
    await tester.pump();
    await tester.pump();
    final pager = tester.getRect(find.byType(PageView));
    expect(tester.getRect(find.byType(ProfileView)).left, pager.left);
    await _settle(tester);
    expect(tester.getRect(find.byType(ProfileView)).left, pager.left);
    expect(tester.takeException(), isNull);
  });

  testWidgets('宽屏用侧栏，四个目的地都在', (tester) async {
    await _pumpApp(tester, const Size(1024, 768));

    final sidebar = tester.widget<NavigationSidebar>(
      find.byType(NavigationSidebar),
    );
    expect(sidebar.destinations.map((d) => d.label), labels);
    expect(sidebar.expanded, isTrue);
  });

  testWidgets('页面内容可滚入顶栏的裁剪模糊区域', (tester) async {
    await _pumpApp(tester, const Size(390, 844));
    final controller = ScrollController();
    addTearDown(controller.dispose);
    const rowKey = ValueKey('scrolling row');
    final context = tester.element(find.byType(TimetablePage));
    unawaited(
      Navigator.of(context).push(
        CardPageRoute<void>(
          builder: (_) => PageScaffold(
            title: _l10n.settingsTitle,
            body: Builder(
              builder: (context) => ListView(
                controller: controller,
                padding: EdgeInsets.only(top: context.contentTopPadding),
                children: const [
                  SizedBox(height: 40, key: rowKey),
                  SizedBox(height: 1200),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    await _settle(tester);
    final page = find.ancestor(
      of: find.byKey(rowKey),
      matching: find.byType(PageScaffold),
    );
    final header = find.descendant(
      of: page,
      matching: find.byType(FloatingHeader),
    );
    final filter = find.descendant(
      of: header,
      matching: find.byType(BackdropFilter),
    );
    expect(
      find.descendant(of: header, matching: find.byType(ShaderMask)),
      findsNothing,
    );
    final clip = find
        .ancestor(of: filter, matching: find.byType(ClipRect))
        .first;
    final clipped = tester.getRect(clip);
    final headerRect = tester.getRect(header);
    final ignorePointer = find
        .ancestor(of: filter, matching: find.byType(IgnorePointer))
        .first;
    final scrim = find.descendant(
      of: ignorePointer,
      matching: find.byType(CustomPaint),
    );
    expect(scrim, findsOneWidget);
    final scrimRect = tester.getRect(scrim);
    // 背景 scrim 覆盖栏高加 overhang，模糊层收在渐变全透明之前以避免硬边缘。
    expect(clipped.top, headerRect.top);
    expect(clipped.height, greaterThan(headerRect.height * 0.6));
    expect(clipped.height, lessThanOrEqualTo(headerRect.height));
    expect(scrimRect.top, headerRect.top);
    expect(scrimRect.height, greaterThan(headerRect.height));
    expect(
      tester.getTopLeft(find.byKey(rowKey)).dy,
      greaterThanOrEqualTo(headerRect.bottom),
    );

    controller.jumpTo(40);
    await tester.pump();
    expect(
      tester.getTopLeft(find.byKey(rowKey)).dy,
      lessThan(headerRect.bottom),
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('我的页仅保留资料横幅与设置入口，不含账号管理与底部页脚', (tester) async {
    await _pumpApp(tester, const Size(390, 844));
    await _openProfile(tester);

    expect(find.text('账号管理'), findsNothing);
    expect(find.text('湖应通 · 校园试用版'), findsNothing);
    expect(find.byTooltip(_l10n.settingsTitle), findsOneWidget);

    await tester.tap(find.byTooltip(_l10n.settingsTitle));
    await _settle(tester);
    expect(find.text(_l10n.settingsSyncTitle), findsNothing);
    for (final title in [
      '账号管理',
      _l10n.settingsAppearanceTitle,
      _l10n.settingsAboutTitle,
    ]) {
      expect(find.text(title), findsOneWidget);
    }
    for (final entry in [
      _l10n.settingsEntryReminders,
      '插件',
      _l10n.settingsEntryAi,
    ]) {
      expect(find.text(entry), findsOneWidget);
    }

    final back = find.byType(AppBarActionButton);
    expect(back, findsOneWidget);
    expect(tester.widget<AppBarActionButton>(back).data.tooltip, _l10n.uiBack);
    await tester.tap(back);
    await _settle(tester);
    expect(find.text(_l10n.settingsSyncTitle), findsNothing);
    expect(find.byTooltip(_l10n.settingsTitle), findsOneWidget);
  });

  testWidgets('访客和过期会话在个人资料页显示登录入口，提交打开网页登录状态', (tester) async {
    final controller = _ProfileController();
    await _pumpApp(tester, const Size(390, 844), profile: controller);
    await _openProfile(tester);

    expect(find.text(LocalProfile.defaultNickname), findsOneWidget);
    expect(find.text(_l10n.profileEditIdentityHint), findsOneWidget);
    await tester.tap(find.text(_l10n.profileEditIdentityHint));
    await _settle(tester);

    expect(
      find.text(_l10n.profileSchoolSectionWithName('湖南应用技术学院')),
      findsOneWidget,
    );
    expect(find.text(_l10n.coreProfileLoggedOut), findsWidgets);
    await tester.tap(find.text(_l10n.coreProfileLogin));
    expect(controller.state.webLoginOpen, isTrue);

    controller.emit(
      _signedIn.copyWith(authenticated: false, requiresLogin: true),
    );
    await _settle(tester);
    expect(find.text(_l10n.appSyncErrorSessionExpired), findsOneWidget);
    expect(find.text(_l10n.coreProfileLogin), findsOneWidget);
    expect(find.text(_signedIn.profile!.name), findsNothing);
  });

  testWidgets('我的页不直接展示教务资料，点横幅进入个人资料页显示完整信息', (tester) async {
    await _pumpApp(
      tester,
      const Size(390, 844),
      profile: _ProfileController(state: _signedIn),
    );
    await _openProfile(tester);
    final profile = _signedIn.profile!;
    expect(find.text(LocalProfile.defaultNickname), findsOneWidget);
    expect(find.text(_l10n.profileEditIdentityHint), findsOneWidget);
    expect(find.text(profile.name), findsNothing);
    expect(find.text(profile.department), findsNothing);

    await tester.tap(find.text(_l10n.profileEditIdentityHint));
    await _settle(tester);
    for (final value in [
      profile.name,
      _signedIn.account,
      profile.department,
      profile.major,
      profile.className,
      profile.enrollmentYear,
      _l10n.coreProfileFieldMissing,
    ]) {
      expect(find.text(value), findsWidgets);
    }
    expect(find.text(_l10n.coreProfileLogin), findsNothing);
  });

  testWidgets('个人资料页显示启动恢复失败并保留登录入口', (tester) async {
    final controller = _ProfileController(
      state: const AppState(restoring: false, issue: AppIssue.restoreFailed),
    );
    await _pumpApp(tester, const Size(390, 844), profile: controller);
    await _openProfile(tester);

    expect(find.byTooltip(_l10n.settingsTitle), findsOneWidget);
    await tester.tap(find.text(_l10n.profileEditIdentityHint));
    await _settle(tester);
    expect(find.text(_l10n.appSyncRestoreFailed), findsOneWidget);
    await tester.tap(find.text(_l10n.coreProfileLogin));
    expect(controller.state.webLoginOpen, isTrue);
  });

  testWidgets('设置的账号管理显示启动恢复失败', (tester) async {
    await _pumpApp(
      tester,
      const Size(390, 844),
      profile: _ProfileController(
        state: const AppState(restoring: false, issue: AppIssue.restoreFailed),
      ),
    );
    await _openProfile(tester);
    await tester.tap(find.byTooltip(_l10n.settingsTitle));
    await _settle(tester);
    await tester.tap(find.text('账号管理'));
    await _settle(tester);

    expect(find.text('账号管理'), findsOneWidget);
    expect(find.text(_l10n.appSyncRestoreFailed), findsOneWidget);
    expect(find.text(_l10n.settingsAccountLogin), findsOneWidget);
  });

  for (final fails in [false, true]) {
    testWidgets('账号管理退出教务登录确认及清理结果（失败 $fails）', (tester) async {
      final controller = _ProfileController(
        state: _signedIn,
        failLogout: fails,
      );
      await _pumpApp(tester, const Size(390, 844), profile: controller);
      await _openProfile(tester);
      await tester.tap(find.byTooltip(_l10n.settingsTitle));
      await _settle(tester);
      await tester.tap(find.text('账号管理'));
      await _settle(tester);

      final logout = find.text('退出教务账号');
      await tester.ensureVisible(logout);
      await tester.tap(logout);
      await _settle(tester);
      expect(
        tester.widget<AlertDialog>(find.byType(AlertDialog)).destructive,
        isTrue,
      );
      await tester.tap(find.text(_l10n.uiCancel));
      await _settle(tester);
      expect(controller.logoutCalls, 0);

      await tester.tap(logout);
      await _settle(tester);
      await tester.tap(find.text(_l10n.coreLogoutConfirm));
      await _settle(tester);
      expect(controller.logoutCalls, 1);
      expect(find.text(_l10n.settingsAccountLogin), findsOneWidget);
      expect(logout, fails ? findsOneWidget : findsNothing);
      await tester.pump(const Duration(seconds: 4));
      await _settle(tester);
    });
  }

  testWidgets('同步设置按上海时间显示、可选择自动更新频率并强制刷新', (tester) async {
    final store = _AppearanceStore();
    final controller = _ProfileController(
      state: _signedIn.copyWith(
        availableWeeks: [1, 2, 3],
        lastSuccessAt: DateTime.utc(2026, 10, 14, 6, 51).millisecondsSinceEpoch,
      ),
    );
    await _pumpApp(
      tester,
      const Size(390, 844),
      profile: controller,
      appearanceStore: store,
    );
    await _openProfile(tester);
    await tester.ensureVisible(find.byTooltip(_l10n.settingsTitle));
    await tester.tap(find.byTooltip(_l10n.settingsTitle));
    await _settle(tester);
    await tester.tap(find.text('账号管理'));
    await _settle(tester);
    await tester.ensureVisible(find.text(_l10n.settingsSchoolSyncTitle));
    await _settle(tester);

    expect(
      find.text(_l10n.settingsSyncCachedWeeksTemplate(0, 3)),
      findsOneWidget,
    );
    expect(
      find.text(_l10n.settingsSyncLastTemplate('10月14日 14:51')),
      findsOneWidget,
    );
    expect(find.text(_l10n.settingsSyncFrequencyTitle), findsOneWidget);
    expect(
      find.text(_l10n.settingsSyncIntervalHoursTemplate(3)),
      findsOneWidget,
    );
    expect(find.text(_l10n.settingsSyncIntervalHoursTemplate(1)), findsNothing);
    await tester.ensureVisible(find.text(_l10n.settingsSyncFrequencyTitle));
    await tester.tap(find.text(_l10n.settingsSyncFrequencyTitle));
    await _settle(tester);
    final everyHour = find.text(_l10n.settingsSyncIntervalHoursTemplate(1));
    expect(everyHour, findsOneWidget);
    await tester.tap(everyHour);
    await _settle(tester);
    expect(await store.timetableSyncIntervalMinutes(), 60);
    expect(
      find.text(_l10n.settingsSyncIntervalHoursTemplate(1)),
      findsOneWidget,
    );

    final syncAction = find.text(_l10n.settingsSyncAction);
    await tester.ensureVisible(syncAction);
    await tester.tap(syncAction);
    await _settle(tester);
    expect(controller.forceRefresh, isTrue);
    expect(find.text(_l10n.settingsSyncRunning), findsOneWidget);
  });

  testWidgets('关闭自动更新失败时保留当前状态，重试成功后移除提示', (tester) async {
    final controller = _ProfileController(
      state: _signedIn.copyWith(sessionSaved: true, credentialsSaved: true),
      failDisable: true,
    );
    await _pumpApp(tester, const Size(390, 844), profile: controller);
    await _openProfile(tester);
    await tester.ensureVisible(find.byTooltip(_l10n.settingsTitle));
    await tester.tap(find.byTooltip(_l10n.settingsTitle));
    await _settle(tester);
    await tester.tap(find.text('账号管理'));
    await _settle(tester);

    expect(find.text(_l10n.settingsAccountSessionSaved), findsOneWidget);
    expect(find.text(_l10n.settingsAccountAutoUpdateOn), findsOneWidget);
    final schoolSwitch = find.byWidgetPredicate(
      (w) => w is Switch && w.semanticLabel == '教务自动登录',
    );
    await tester.ensureVisible(schoolSwitch);
    await tester.tap(schoolSwitch);
    await _settle(tester);
    expect(find.text(_l10n.settingsAccountSessionSaved), findsOneWidget);
    expect(find.text(_l10n.settingsAccountAutoUpdateOn), findsOneWidget);
    expect(find.text(_l10n.accountDisableAutologinFailed), findsWidgets);

    controller.failDisable = false;
    await tester.tap(schoolSwitch);
    await _settle(tester);
    expect(find.text(_l10n.settingsAccountLoggedIn), findsOneWidget);
    expect(find.text(_l10n.settingsAccountSessionTemporary), findsOneWidget);
    expect(find.text(_l10n.settingsAccountAutoUpdateOff), findsOneWidget);
    await tester.pump(const Duration(seconds: 4));
    await _settle(tester);
  });

  testWidgets('关于显示安装包版本、数据来源与隐私说明', (tester) async {
    PackageInfo.setMockInitialValues(
      appName: 'test',
      packageName: 'test',
      version: '9.8.7',
      buildNumber: '1',
      buildSignature: '',
    );
    await _pumpApp(tester, const Size(390, 844));
    await _openProfile(tester);
    await tester.tap(find.byTooltip(_l10n.settingsTitle));
    await _settle(tester);
    await tester.tap(find.text(_l10n.settingsAboutTitle));
    await _settle(tester);

    expect(
      find.text(_l10n.settingsAboutVersionBuild('9.8.7', '1')),
      findsOneWidget,
    );
    expect(find.text(_l10n.settingsAboutSource), findsOneWidget);
    expect(find.text(_l10n.settingsAboutBentoPrivacySummary), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('about-bento-privacy')));
    await _settle(tester);
    expect(find.text(_l10n.settingsAboutPrivacyLocalTitle), findsOneWidget);
    expect(find.text(_l10n.settingsAboutPrivacyRealtimeTitle), findsOneWidget);
  });

  testWidgets('显示与效果切换明暗模式并保存', (tester) async {
    final store = _AppearanceStore();
    await _pumpApp(tester, const Size(390, 844), appearanceStore: store);
    await _openProfile(tester);
    await tester.tap(find.byTooltip(_l10n.settingsTitle));
    await _settle(tester);
    await tester.tap(find.text(_l10n.settingsAppearanceTitle));
    await _settle(tester);

    final dark = find.text(_l10n.settingsAppearanceDark);
    await tester.ensureVisible(dark);
    await tester.tap(dark);
    await _settle(tester);
    expect(AppearanceSettings.fromStored(store.stored).mode, ThemeMode.dark);
    expect(
      tester.widget<PrismApp>(find.byType(PrismApp)).themeMode,
      ThemeMode.dark,
    );
  });

  testWidgets('显示与效果可切换并保存标签页动画与固定底栏', (tester) async {
    final store = _AppearanceStore();
    await _pumpApp(tester, const Size(390, 844), appearanceStore: store);
    await _openProfile(tester);
    await tester.tap(find.byTooltip(_l10n.settingsTitle));
    await _settle(tester);
    await tester.tap(find.text(_l10n.settingsAppearanceTitle));
    await _settle(tester);

    final docked = find.text(_l10n.settingsAppearanceNavBarDocked);
    await tester.scrollUntilVisible(
      docked,
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(docked);
    await _settle(tester);
    expect(
      AppearanceSettings.fromStored(store.stored).navigationBarStyle,
      NavigationBarStyle.docked,
    );

    final fade = find.text(_l10n.settingsAppearanceTabFade);
    await tester.scrollUntilVisible(
      fade,
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(fade);
    await _settle(tester);
    expect(
      AppearanceSettings.fromStored(store.stored).tabAnimation,
      TabAnimation.fade,
    );
  });

  testWidgets('显示与效果读取失败后重试不卸载应用，导航栈保留', (tester) async {
    final store = _RetryAppearanceStore();
    await _pumpApp(
      tester,
      const Size(390, 844),
      appearanceStore: store,
      hatuCampus: false,
      homework: false,
    );
    await _openProfile(tester);
    await tester.tap(find.byTooltip(_l10n.settingsTitle));
    await _settle(tester);
    await tester.tap(find.text(_l10n.settingsAppearanceTitle));
    await _settle(tester);
    expect(find.text(_l10n.settingsAppearanceLoadFailed), findsOneWidget);

    final app = tester.element(find.byType(PrismApp));
    await tester.tap(find.text(_l10n.settingsAppearanceRetry));
    await tester.pump();
    expect(store.reads, 2);
    final reloading = ProviderScope.containerOf(app)
        .read(appearancePreferenceProvider);
    expect(reloading.isLoading, isTrue);
    expect(tester.element(find.byType(PrismApp)), same(app));
    expect(find.byType(AppearanceView), findsOneWidget);

    store.retry.complete(
      const AppearanceSettings(mode: ThemeMode.dark).toStored(),
    );
    await _settle(tester);
    expect(tester.element(find.byType(PrismApp)), same(app));
    expect(find.text(_l10n.settingsAppearanceDark), findsOneWidget);
    expect(
      tester.widget<PrismApp>(find.byType(PrismApp)).themeMode,
      ThemeMode.dark,
    );
    await tester.tap(find.byType(AppBarActionButton));
    await _settle(tester);
    expect(find.text('账号管理'), findsOneWidget);
  });

  testWidgets('显示与效果移除顶部预览卡片、支持自定义色彩调色盘与系统字体选择器', (tester) async {
    final store = _AppearanceStore();
    await _pumpApp(tester, const Size(390, 844), appearanceStore: store);
    await _openProfile(tester);
    await tester.tap(find.byTooltip(_l10n.settingsTitle));
    await _settle(tester);
    await tester.tap(find.text(_l10n.settingsAppearanceTitle));
    await _settle(tester);

    // 顶部模拟手机预览卡已移除
    expect(find.text('今日课表'), findsNothing);

    // 滚动到「主题色彩」并打开自定义颜色弹窗
    final addColor = find.byTooltip('添加自定义颜色');
    await tester.scrollUntilVisible(
      addColor,
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(addColor);
    await _settle(tester);

    expect(find.text('自定义颜色'), findsOneWidget);
    expect(find.text('网格'), findsOneWidget);
    expect(find.text('光谱'), findsOneWidget);
    expect(find.text('滑块'), findsOneWidget);

    // 切换到「滑块」查看色相/饱和度/明度，并通过 Hex 输入框输入自定义色值
    await tester.tap(find.text('滑块'));
    await _settle(tester);
    expect(find.text('色相'), findsOneWidget);
    expect(find.text('饱和度'), findsOneWidget);
    expect(find.text('明度'), findsOneWidget);

    await tester.enterText(find.byType(TextField), '12AB56');
    await _settle(tester);
    await tester.tap(find.byTooltip('确认'));
    await _settle(tester);

    final updated = AppearanceSettings.fromStored(store.stored);
    expect(updated.primaryColorValue, 0xFF12AB56);
    expect(updated.primaryColors, contains(0xFF12AB56));

    // 打开字体选择器，不含「从本地导入字体」且展示「跟随系统默认」
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(nativeBridgeChannel, (call) async {
      if (call.method == 'listSystemFonts') return const <Object>[];
      return null;
    });
    addTearDown(
      () => messenger.setMockMethodCallHandler(nativeBridgeChannel, null),
    );

    final fontRow = find.text(_l10n.settingsAppearanceFontRow);
    await tester.scrollUntilVisible(
      fontRow,
      200,
      scrollable: find
          .descendant(
            of: find.byType(AppearanceView),
            matching: find.byType(Scrollable),
          )
          .first,
    );
    await tester.ensureVisible(fontRow);
    await _settle(tester);
    await tester.tap(fontRow);
    await _settle(tester);

    expect(find.text(_l10n.settingsAppearanceFontRow), findsNWidgets(2));
    expect(find.text('从本地导入字体'), findsNothing);
    expect(find.text(_l10n.settingsAppearanceFontSystemDefault), findsWidgets);
    expect(find.text(_l10n.settingsAppearanceFontEmptyTitle), findsOneWidget);

    // 关闭空态弹窗后，模拟设备返回已安装字体并验证列表与搜索过滤
    await tester.tap(find.byTooltip(_l10n.uiClose));
    await _settle(tester);
    messenger.setMockMethodCallHandler(nativeBridgeChannel, (call) async {
      if (call.method == 'listSystemFonts') {
        return const <Map<String, String>>[
          {'family': 'MiSans', 'path': '/system/fonts/MiSans.ttf'},
          {'family': 'OPPO Sans', 'path': '/system/fonts/OPPOSans.ttf'},
        ];
      }
      return null;
    });
    await tester.tap(fontRow);
    await _settle(tester);

    expect(
      find.text(_l10n.settingsAppearanceFontInstalledHeader),
      findsOneWidget,
    );
    expect(find.text('MiSans'), findsOneWidget);
    expect(find.text('OPPO Sans'), findsOneWidget);
    await tester.enterText(find.byType(SearchField), 'oppo');
    await _settle(tester);
    expect(find.text('MiSans'), findsNothing);
    expect(find.text('OPPO Sans'), findsOneWidget);
  });

  testWidgets('纯空宿主状态下窄屏 Dock 全部 4 个一级目的地均可切换渲染且零异常', (tester) async {
    await _pumpApp(
      tester,
      const Size(390, 844),
      hatuCampus: false,
      homework: false,
    );
    await _settle(tester);

    final dockFinder = find.byType(NavigationDock);
    expect(dockFinder, findsOneWidget);
    expect(find.byType(TimetablePage), findsOneWidget);
    expect(find.text(_l10n.timetableEmptyNoPluginLabel), findsOneWidget);
    expect(tester.takeException(), isNull);

    tester
        .widget<NavigationDock>(dockFinder)
        .onSelected(AppDestination.schedule.index);
    await _settle(tester);
    expect(find.byType(ScheduleView), findsOneWidget);
    expect(find.text(_l10n.scheduleViewCalendar), findsOneWidget);
    expect(tester.takeException(), isNull);

    tester
        .widget<NavigationDock>(dockFinder)
        .onSelected(AppDestination.homework.index);
    await _settle(tester);
    expect(find.byType(HomeworkView), findsOneWidget);
    expect(find.text(_l10n.homeworkEmptyNoPluginLabel), findsOneWidget);
    expect(tester.takeException(), isNull);

    tester
        .widget<NavigationDock>(dockFinder)
        .onSelected(AppDestination.profile.index);
    await _settle(tester);
    expect(find.byType(ProfileView), findsOneWidget);
    expect(find.byTooltip(_l10n.settingsTitle), findsOneWidget);
    expect(find.text(_l10n.featuresEmptyNoPluginLabel), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
