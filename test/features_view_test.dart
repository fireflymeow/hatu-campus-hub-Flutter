import 'dart:async';
import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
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
import 'package:hatucampushub/data/core/feature_cache.dart';
import 'package:hatucampushub/data/core/feature_response.dart';
import 'package:hatucampushub/data/core/response_meta.dart';
import 'package:hatucampushub/data/core/school_errors.dart';
import 'package:hatucampushub/data/plugins/plugin_manager.dart';
import 'package:hatucampushub/data/plugins/plugin_package.dart';
import 'package:hatucampushub/data/timetable/timetable_preferences.dart';
import 'package:hatucampushub/data/notice/notices.dart';
import 'package:hatucampushub/data/schedule/schedule_controller.dart';
import 'package:hatucampushub/data/schedule/schedule_models.dart';
import 'package:hatucampushub/data/schedule/schedule_provider.dart';
import 'package:hatucampushub/data/schedule/schedule_store.dart';
import 'package:hatucampushub/l10n/l10n.dart';
import 'package:hatucampushub/ui/icons/icons.dart';
import 'package:hatucampushub/ui/page/collapsing_bar_switcher.dart';
import 'package:hatucampushub/ui/page/page_scaffold.dart';
import 'package:hatucampushub/ui/shell/destination.dart';
import 'package:hatucampushub/ui/shell/navigation_state.dart';
import 'package:hatucampushub/views/features/features_view.dart';
import 'package:hatucampushub/views/features/notice_view.dart';
import 'package:hatucampushub/views/features/templates/plugin_feature_templates.dart';
import 'package:hatucampushub/views/settings/plugins_view.dart';
import 'package:prism_ui/prism_ui.dart';

import 'helpers/official_plugin_suites.dart';

final _l10n = lookupAppLocalizations(const Locale('zh'));

const _librarySectionTitle = '图书馆';
const _libraryAboutTitle = '图书馆简介';
const _libraryDatabasesTitle = '电子资源';
const _dingtalkSectionTitle = '钉钉校园服务';
const _dingtalkNightTitle = '晚归打卡';
const _dingtalkAffairsTitle = '学工主页';

// 2026-10-14 14:51 Asia/Shanghai
final _sampleTimestamp = DateTime.utc(
  2026,
  10,
  14,
  6,
  51,
).millisecondsSinceEpoch;

class _DefaultAppearance extends AppearancePreference {
  @override
  Future<AppearanceSettings> build() async => const AppearanceSettings();
}

class _ReadOnlyStore extends _MemoryStore {
  @override
  Future<void> writeDevicePreference(String key, String value) async {
    throw StateError('device preference is read-only');
  }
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

class _DefaultTimetableView extends TimetableViewPreference {
  @override
  Future<TimetableView> build() async => TimetableView.weekGrid;
}

class _MemoryScheduleStore implements ScheduleStore {
  _MemoryScheduleStore([ScheduleData? initial])
    : data = initial ?? ScheduleData();

  ScheduleData data;
  var writes = 0;

  @override
  Future<ScheduleSnapshot> read(ScheduleOwner owner) async =>
      (revision: writes, data: data);

  @override
  Future<int?> reminderRevision(ScheduleOwner owner) async => writes;

  @override
  Future<void> clear(ScheduleOwner owner) async {
    data = ScheduleData();
  }

  @override
  Future<int> save(
    ScheduleOwner owner,
    int revision,
    ScheduleData next,
    bool Function() current,
  ) async {
    writes += 1;
    data = next;
    return writes;
  }

  @override
  Future<int> guestContentCount() async => 0;

  @override
  Future<ScheduleSnapshot> mergeGuestIntoAccount(
    String account, {
    required bool discardOnly,
    required bool Function() current,
  }) async => (revision: writes, data: data);
}

typedef _FeatureHandler = Future<FeatureResponse> Function(
  String path,
  Map<String, String> params,
  CancelToken? cancelToken,
);

typedef _CacheHandler = Future<FeatureResponse?> Function(
  String path,
  Map<String, String> params,
);

class _FakeFeatureAppController implements AppController {
  _FakeFeatureAppController({
    required this.state,
    this.onRequest,
    this.onCache,
  });

  final events = StreamController<AppState>.broadcast();
  final requests = <(String path, Map<String, String> params)>[];
  _FeatureHandler? onRequest;
  _CacheHandler? onCache;

  var _generation = 0;
  var _transitioning = false;

  @override
  AppState state;

  @override
  Stream<AppState> get changes => events.stream;

  @override
  int get featureGeneration => _generation;

  @override
  bool get accountTransitioning => _transitioning;

  void emit(AppState next) {
    state = next;
    events.add(next);
  }

  void beginAccountSwitch() {
    _generation++;
    _transitioning = true;
    emit(state.copyWith(syncing: true));
  }

  void completeAccountSwitch(String nextAccount) {
    _transitioning = false;
    emit(
      state.copyWith(
        account: nextAccount,
        authenticated: nextAccount.isNotEmpty,
        requiresLogin: false,
        syncing: false,
      ),
    );
  }

  @override
  void setWebLoginOpen(bool open) => emit(state.copyWith(webLoginOpen: open));

  @override
  Future<FeatureResponse?> cachedFeature(
    String path,
    Map<String, String> params, {
    required ValidateFeature validate,
  }) async {
    final saved = await onCache?.call(path, params);
    if (saved != null) {
      validate(saved.body);
    }
    return saved;
  }

  @override
  Future<FeatureResponse> requestFeature(
    String path,
    Map<String, String> params, {
    required ValidateFeature validate,
    CancelToken? cancelToken,
    bool allowFallback = true,
  }) async {
    requests.add((path, Map<String, String>.from(params)));
    final handler = onRequest;
    if (handler == null) {
      throw const SchoolAuthenticationException();
    }
    final response = await handler(path, params, cancelToken);
    validate(response.body);
    return response;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

Future<_FakeFeatureAppController> _pumpFeatures(
  WidgetTester tester, {
  AppState? state,
  _FeatureHandler? onRequest,
  _CacheHandler? onCache,
  Size size = const Size(390, 844),
  double textScale = 1.0,
  AppStore? store,
  bool storedAppearance = false,
  DingTalkLauncher? dingTalkLauncher,
  AppDestination destination = AppDestination.profile,
  bool hatuCampus = true,
  Map<String, SuiteToggleConfig> suiteToggles = const {},
  InstalledPluginsState? pluginsState,
  ScheduleController? schedule,
  bool aiConfigured = false,
  DateTime Function()? noticeClock,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  tester.platformDispatcher.textScaleFactorTestValue = textScale;
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

  final resolvedStore = store ?? _MemoryStore();
  if (resolvedStore is _MemoryStore) {
    if (pluginsState != null) {
      resolvedStore.values[installedPluginsPreferenceKey] = jsonEncode(
        pluginsState.toJson(),
      );
    } else if (hatuCampus) {
      resolvedStore.values[installedPluginsPreferenceKey] =
          encodeOfficialSuitesState(
            hatuCampus: true,
            homework: false,
            toggles: suiteToggles,
          );
    }
  } else if (pluginsState != null) {
    await resolvedStore.writeDevicePreference(
      installedPluginsPreferenceKey,
      jsonEncode(pluginsState.toJson()),
    );
  } else if (hatuCampus) {
    await seedOfficialSuites(
      resolvedStore,
      hatuCampus: true,
      homework: false,
      toggles: suiteToggles,
    );
  }

  final controller = _FakeFeatureAppController(
    state:
        state ??
        const AppState(
          restoring: false,
          authenticated: true,
          account: '20260001',
        ),
    onRequest: onRequest,
    onCache: onCache,
  );
  addTearDown(() async {
    await tester.pumpWidget(const SizedBox.shrink());
    await controller.events.close();
  });

  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        if (!storedAppearance)
          appearancePreferenceProvider.overrideWith(_DefaultAppearance.new),
        timetableViewPreferenceProvider.overrideWith(_DefaultTimetableView.new),
        appControllerProvider.overrideWith((_) => controller),
        appStoreProvider.overrideWith((_) async => resolvedStore),
        if (dingTalkLauncher != null)
          dingTalkLauncherProvider.overrideWithValue(dingTalkLauncher),
        if (schedule != null)
          scheduleControllerProvider.overrideWith((_) async {
            if (!schedule.loaded) {
              await schedule.load();
            }
            return schedule;
          }),
        scheduleAiConfiguredProvider.overrideWith((_) async => aiConfigured),
        if (noticeClock != null)
          noticeNowProvider.overrideWithValue(noticeClock),
      ],
      child: const HatuApp(),
    ),
  );
  await _settle(tester);

  if (destination == AppDestination.profile) {
    ProviderScope.containerOf(tester.element(find.byType(HatuApp)))
        .read(profileFeatureRequestProvider.notifier)
        .open();
    await _settle(tester);
  }
  return controller;
}

Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 12; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

Future<void> _openBarSearch(WidgetTester tester) async {
  await tester.tap(
    find.byWidgetPredicate(
      (widget) =>
          widget is AppBarActionButton && widget.data.tooltip == _l10n.uiSearch,
    ),
  );
  await _settle(tester);
}

Future<void> _closeBarSearch(WidgetTester tester) async {
  await tester.tap(
    find.byWidgetPredicate(
      (widget) =>
          widget is AppBarActionButton && widget.data.tooltip == _l10n.uiCancel,
    ),
  );
  await _settle(tester);
}

FeatureResponse _semestersJson([List<(String, String)> terms = const []]) =>
    FeatureResponse({
      'code': 1,
      'data': [
        for (final (id, name) in terms)
          {'semesterId': id, 'semesterName': name},
      ],
    });

FeatureResponse _gradesJson({
  required List<Map<String, Object?>> courses,
  String? gpa = '3.85',
  ResponseMeta meta = const ResponseMeta(),
}) => FeatureResponse({
  'code': 1,
  'data': [
    {'pjxfjd': gpa, 'achievement': courses},
  ],
}, meta: meta);

FeatureResponse _noticesJson(
  List<Map<String, Object?>> rows, {
  ResponseMeta meta = const ResponseMeta(),
}) => FeatureResponse({'code': 1, 'data': rows}, meta: meta);

FeatureResponse _planJson(
  List<Map<String, Object?>> rows, {
  ResponseMeta meta = const ResponseMeta(),
}) => FeatureResponse({'code': 1, 'data': rows}, meta: meta);

void main() {
  for (final width in [320.0, 390.0, 600.0]) {
    for (final scale in [1.0, 1.5]) {
      testWidgets('功能卡片在 $width 宽度与 $scale 字号下居中且按内容增高', (tester) async {
        await _pumpFeatures(tester, size: Size(width, 900), textScale: scale);
        await tester.tap(find.byTooltip(_l10n.featureLayoutCardAction));
        await _settle(tester);
        final title = find.text(_l10n.featureEntryGrades);
        await Scrollable.ensureVisible(tester.element(title), alignment: 0.5);
        await _settle(tester);
        final card = find
            .ancestor(of: title, matching: find.byType(Card))
            .first;
        final icon = find
            .descendant(of: card, matching: find.byType(GlyphIcon))
            .first;
        final bounds = tester.getRect(card);
        final iconBounds = tester.getRect(icon);
        final titleBounds = tester.getRect(title);
        expect(
          bounds.height,
          greaterThanOrEqualTo(bounds.width.clamp(80.0, 104.0)),
        );
        expect(iconBounds.top - bounds.top, greaterThanOrEqualTo(12));
        expect(bounds.bottom - titleBounds.bottom, greaterThanOrEqualTo(12));
        expect(
          iconBounds.top - bounds.top,
          closeTo(bounds.bottom - titleBounds.bottom, 0.5),
        );
        expect(
          titleBounds.top - iconBounds.bottom,
          greaterThanOrEqualTo(infoSectionContentGap),
        );
        expect(titleBounds.center.dx, closeTo(bounds.center.dx, 0.5));
        expect(
          tester.renderObject<RenderParagraph>(title).didExceedMaxLines,
          isFalse,
        );
        expect(tester.takeException(), isNull);
      });
    }
  }

  testWidgets('我的页顶栏胶囊和功能区快捷定位可重复触发', (tester) async {
    await _pumpFeatures(tester);
    final scroll = find.descendant(
      of: find.byKey(const PageStorageKey('profile-scroll')),
      matching: find.byType(Scrollable),
    );
    final position = tester.state<ScrollableState>(scroll).position;
    final firstFeature = find.text(_l10n.featureEntryGrades);
    expect(find.text('功能'), findsNothing);
    final capsule = find.ancestor(
      of: find.byTooltip(_l10n.settingsTitle),
      matching: find.byType(TonalButtonGroup),
    );
    expect(capsule, findsOneWidget);
    expect(
      find.descendant(
        of: capsule,
        matching: find.byTooltip(_l10n.featureLayoutCardAction),
      ),
      findsOneWidget,
    );
    final anchoredOffset = position.pixels;
    expect(anchoredOffset, greaterThan(0));
    expect(firstFeature.hitTestable(), findsOneWidget);

    position.jumpTo(position.minScrollExtent);
    await _settle(tester);
    expect(position.pixels, lessThan(anchoredOffset));
    ProviderScope.containerOf(tester.element(find.byType(HatuApp)))
        .read(profileFeatureRequestProvider.notifier)
        .open();
    await _settle(tester);

    expect(position.pixels, closeTo(anchoredOffset, 0.01));
    expect(firstFeature.hitTestable(), findsOneWidget);
    expect(
      find.byTooltip(_l10n.featureLayoutCardAction).hitTestable(),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('功能首页展示教务、图书馆与钉钉分组且不含点名与小程序，教务五入口可压栈并正常返回', (tester) async {
    await _pumpFeatures(
      tester,
      onRequest: (path, params, _) async {
        return switch (path) {
          '/semesterList' => _semestersJson(),
          '/student/termGPA' => _gradesJson(courses: const []),
          '/noticeList' => _noticesJson(const []),
          '/student/executionPlan' => _planJson(const []),
          '/nodeLIst' => FeatureResponse(const {
            'code': 1,
            'studentCanBorrow': '1',
            'data': [
              {'nodeName': '1'},
            ],
          }),
          '/campusList' => FeatureResponse(const {'code': 1, 'data': []}),
          '/tchBuildingList' => FeatureResponse(const {'code': 1, 'data': []}),
          '/getGgjxzlDate' => FeatureResponse(const {'code': 1, 'data': []}),
          '/getzzdzdb' => FeatureResponse(const {'code': 1, 'data': []}),
          '/student/getIdleClassroom' => FeatureResponse(const {
            'code': 1,
            'data': [],
          }),
          '/student/myBorrowingClassrooms' => FeatureResponse(const {
            'code': 1,
            'data': [],
          }),
          _ => throw UnsupportedError(path),
        };
      },
    );

    expect(find.text('教务服务'), findsOneWidget);
    expect(find.text(_l10n.featureEntryGrades), findsOneWidget);
    expect(find.text(_l10n.featureEntryNotices), findsNothing);
    expect(find.text(_l10n.featureEntryPlan), findsOneWidget);
    expect(find.text(_l10n.featureEntryClassrooms), findsOneWidget);
    expect(find.text(_l10n.featureTabMyBorrowings), findsNothing);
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

    // 严禁点名与小程序入口。
    expect(find.textContaining('点名'), findsNothing);
    expect(find.textContaining('点到'), findsNothing);
    expect(find.textContaining('小程序'), findsNothing);

    await tester.drag(featuresScrollable, const Offset(0, 600));
    await _settle(tester);

    for (final entry in [
      (_l10n.featureEntryGrades, _l10n.gradesEmpty),
      (_l10n.featureEntryPlan, _l10n.executionEmpty),
    ]) {
      await tester.tap(find.text(entry.$1));
      await _settle(tester);
      expect(find.text(entry.$2), findsOneWidget);

      await tester.tap(
        find.byWidgetPredicate(
          (widget) =>
              widget is AppBarActionButton &&
              widget.data.tooltip == _l10n.uiBack,
        ),
      );
      await _settle(tester);
      expect(find.text('教务服务'), findsOneWidget);
    }

    // 空闲教室与我的借用合并后，通过底部 Tab 栏切换。
    await tester.tap(find.text(_l10n.featureEntryClassrooms));
    await _settle(tester);
    expect(find.text(_l10n.classroomAppliedTotalTemplate(0)), findsNothing);
    expect(
      find.textContaining(_l10n.classroomAppliedTotalTemplate(0)),
      findsOneWidget,
    );
    await tester.tap(find.text(_l10n.featureTabMyBorrowings));
    await _settle(tester);
    expect(find.text(_l10n.borrowRecordsEmpty), findsOneWidget);

    await tester.tap(
      find.byWidgetPredicate(
        (widget) =>
            widget is AppBarActionButton && widget.data.tooltip == _l10n.uiBack,
      ),
    );
    await _settle(tester);
    expect(find.text('教务服务'), findsOneWidget);
  });

  testWidgets('成绩页支持锚定菜单筛选、本地搜索、按学期分组与单科详情浮层', (tester) async {
    final controller = await _pumpFeatures(
      tester,
      onRequest: (path, params, _) async {
        if (path == '/semesterList') {
          return _semestersJson([
            ('2025-2026-2', '2025-2026-2'),
            ('2025-2026-1', '2025-2026-1'),
          ]);
        }
        if (path == '/student/termGPA') {
          if (params['semester'] == '2025-2026-1' && params['type'] == '0') {
            return _gradesJson(
              gpa: '3.60',
              courses: [
                {
                  'cj0708id': 'g-first',
                  'courseName': '大学英语',
                  'kcbh': 'ENG101',
                  'fraction': '良好',
                  'credit': '2.0',
                  'curSemesterName': '',
                  'curriculumAttributes': '必修',
                  'courseNature': '',
                  'examinationNature': '正常考试',
                },
              ],
            );
          }
          if (params['semester'] == '2025-2026-1') {
            return _gradesJson(
              gpa: '3.70',
              courses: [
                {
                  'cj0708id': 'g-term1',
                  'courseName': '高等数学',
                  'kcbh': 'MATH101',
                  'fraction': '88',
                  'credit': '4.0',
                  'curSemesterName': '2025-2026-1',
                  'curriculumAttributes': '必修',
                  'courseNature': '公共基础课',
                  'examinationNature': '正常考试',
                },
              ],
            );
          }
          return _gradesJson(
            gpa: '3.85',
            courses: [
              {
                'cj0708id': 'g-1',
                'courseName': '高等数学',
                'kcbh': 'MATH101',
                'fraction': '88',
                'credit': '4.0',
                'curSemesterName': '2025-2026-1',
                'curriculumAttributes': '必修',
                'courseNature': '公共基础课',
                'examinationNature': '正常考试',
              },
              {
                'cj0708id': 'g-2',
                'courseName': '数据结构',
                'kcbh': 'CS201',
                'fraction': '95',
                'credit': '3.5',
                'curSemesterName': '2025-2026-2',
                'curriculumAttributes': '必修',
                'courseNature': '',
                'examinationNature': '正常考试',
              },
            ],
          );
        }
        throw UnsupportedError(path);
      },
    );

    await tester.tap(find.text(_l10n.featureEntryGrades));
    await _settle(tester);

    expect(find.text(_l10n.gradesAverageGpa), findsOneWidget);
    for (final value in ['3.85', '88', '95']) {
      final number = find.text(value);
      expect(
        tester.widget<Text>(number).style?.color,
        tester.element(number).colorScheme.primary,
      );
    }
    // 成绩条数显示在 GPA 卡片内部（位于「学校平均成绩绩点」下方）。
    final gpaCard = find.ancestor(
      of: find.text(_l10n.gradesAverageGpa),
      matching: find.byType(Card),
    );
    expect(
      find.descendant(
        of: gpaCard,
        matching: find.textContaining(
          _l10n.featureSourceTimeTemplate(_l10n.coreHeaderSourceSyncShort, ''),
        ),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: gpaCard,
        matching: find.text(_l10n.gradesCountTemplate(2, 2)),
      ),
      findsOneWidget,
    );
    expect(find.byType(SearchField), findsNothing);
    expect(find.text('2025-2026-2'), findsOneWidget);
    expect(find.text('2025-2026-1'), findsOneWidget);
    expect(find.text('数据结构'), findsOneWidget);
    expect(find.text('高等数学'), findsOneWidget);

    // 标题栏右侧搜索胶囊展开后本地搜索，不触发网络请求。
    final callsBeforeSearch = controller.requests.length;
    await _openBarSearch(tester);
    await tester.enterText(find.byType(SearchField), 'cs201');
    await _settle(tester);
    expect(controller.requests.length, callsBeforeSearch);
    expect(find.text('数据结构'), findsOneWidget);
    expect(find.text('高等数学'), findsNothing);
    expect(find.text(_l10n.gradesCountTemplate(1, 2)), findsOneWidget);

    // 搜索无结果展示 NullStatus。
    await tester.enterText(find.byType(SearchField), '不存在的课程');
    await _settle(tester);
    expect(find.text(_l10n.gradesSearchEmpty), findsOneWidget);

    // 关闭标题栏搜索后点课程弹出单科详情 sheet，含全部 8 个字段及缺项兜底。
    await _closeBarSearch(tester);
    await tester.tap(find.text('数据结构'));
    await _settle(tester);

    final sheet = find.byWidgetPredicate(
      (widget) =>
          widget is PageScaffold && widget.title == _l10n.gradesDetailTitle,
    );
    expect(sheet, findsOneWidget);
    for (final label in [
      _l10n.gradesFieldCourseName,
      _l10n.featureFieldCourseCode,
      'CS201',
      _l10n.gradesFieldScore,
      _l10n.featureFieldCredit,
      _l10n.gradesFieldSemester,
      _l10n.featureFieldAttribute,
      _l10n.gradesFieldNature,
      _l10n.gradesFieldExamination,
      _l10n.featureFieldNotProvided,
    ]) {
      expect(
        find.descendant(of: sheet, matching: find.text(label)),
        findsOneWidget,
      );
    }

    await tester.binding.handlePopRoute();
    await _settle(tester);

    // 通过锚定菜单切换学期。
    await tester.tap(find.text(_l10n.gradesFilterSemester));
    await _settle(tester);
    expect(find.byType(PopupMenu), findsOneWidget);
    await tester.tap(
      find.descendant(
        of: find.byType(PopupMenu),
        matching: find.text('2025-2026-1'),
      ),
    );
    await _settle(tester);
    expect(find.text('3.70'), findsOneWidget);
    expect(find.text('数据结构'), findsNothing);
    expect(find.text('高等数学'), findsOneWidget);

    // 通过锚定菜单切换成绩口径到「首次」，验证无记录所属学期提示。
    await tester.tap(find.text(_l10n.gradesFilterMode));
    await _settle(tester);
    expect(find.byType(PopupMenu), findsOneWidget);
    await tester.tap(
      find.descendant(
        of: find.byType(PopupMenu),
        matching: find.text(_l10n.gradesModeFirst),
      ),
    );
    await _settle(tester);
    expect(find.text('3.60'), findsOneWidget);
    expect(find.text('大学英语'), findsOneWidget);
    expect(find.text('良好'), findsOneWidget);
    expect(
      find.text(_l10n.gradesSemesterMissingInRange('2025-2026-1')),
      findsOneWidget,
    );
  });

  testWidgets('成绩页刷新失败保留上次结果，认证失效引导重新登录', (tester) async {
    var failNetwork = false;
    var failAuth = false;
    final firstLoad = Completer<FeatureResponse>();
    final controller = await _pumpFeatures(
      tester,
      onRequest: (path, params, _) async {
        if (path == '/semesterList') {
          throw const SchoolNetworkException();
        }
        if (failAuth) {
          throw const SchoolAuthenticationException();
        }
        if (failNetwork) {
          throw const SchoolNetworkException();
        }
        return firstLoad.future;
      },
    );

    await tester.tap(find.text(_l10n.featureEntryGrades));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.byType(ActivityIndicator), findsWidgets);

    firstLoad.complete(
      _gradesJson(
        gpa: '3.40',
        courses: [
          {
            'cj0708id': 'g-old',
            'courseName': '旧成绩课程',
            'fraction': '82',
            'credit': '3',
            'curSemesterName': '2025-2026-1',
          },
        ],
      ),
    );
    await _settle(tester);

    expect(find.text('旧成绩课程'), findsOneWidget);
    expect(find.text(_l10n.featureSemesterLoadFailed), findsOneWidget);

    // 刷新失败后保留旧成绩并显示错误条。
    failNetwork = true;
    await tester.tap(
      find.byWidgetPredicate(
        (widget) =>
            widget is AppBarActionButton &&
            widget.data.tooltip == _l10n.featureSyncGrades,
      ),
    );
    await _settle(tester);
    expect(find.text('旧成绩课程'), findsOneWidget);
    expect(find.text(_l10n.gradeReadFailed), findsOneWidget);
    expect(find.text(_l10n.featureFailedKeepPrevious), findsOneWidget);

    // 认证失效后保留旧成绩并提供重新登录，点击打开网页登录。
    failNetwork = false;
    failAuth = true;
    await tester.tap(find.text(_l10n.featureRetrySync));
    await _settle(tester);
    expect(find.text('旧成绩课程'), findsOneWidget);
    expect(find.text(_l10n.schoolErrorSessionExpired), findsOneWidget);
    await tester.tap(find.text(_l10n.coreActionRelogin));
    expect(controller.state.webLoginOpen, isTrue);
  });

  testWidgets('站内通知页切换未读已读、按稳定 ID 防串位展开、缺正文提示与失败保留旧通知', (tester) async {
    var insertedTopNotice = false;
    var failRefresh = false;
    var failAuth = false;
    final controller = await _pumpFeatures(
      tester,
      destination: AppDestination.timetable,
      onRequest: (path, params, _) async {
        if (path != '/noticeList') {
          throw UnsupportedError(path);
        }
        if (failAuth) {
          throw const SchoolAuthenticationException();
        }
        if (params['msgType'] == '2') {
          return _noticesJson(const []);
        }
        if (failRefresh) {
          return _noticesJson(
            [
              {
                'msgId': '99',
                'msgTitle': '新置顶通知',
                'msgTime': '2026-10-15',
                'msgDes': '<p>新置顶正文</p>',
              },
              {
                'msgId': '42',
                'msgTitle': '选课通知',
                'msgTime': '2026-10-14',
                'msgDes': '<p>第一条正文</p><script>evil()</script>',
              },
            ],
            meta: ResponseMeta(cachedAt: _sampleTimestamp, refreshFailed: true),
          );
        }
        if (!insertedTopNotice) {
          return _noticesJson([
            {
              'msgId': '42',
              'msgTitle': '选课通知',
              'msgTime': '2026-10-14',
              'msgDes': '<p>第一条正文</p><script>evil()</script>',
            },
            {
              'msgId': '43',
              'msgTitle': '无正文通知',
              'msgTime': '2026-10-13',
              'msgDes': '   ',
            },
          ]);
        }
        // 刷新后头部插入新通知，原 id=42 后移到索引 1，展开态应跟随 id=42 不串位。
        return _noticesJson([
          {
            'msgId': '99',
            'msgTitle': '新置顶通知',
            'msgTime': '2026-10-15',
            'msgDes': '<p>新置顶正文</p>',
          },
          {
            'msgId': '42',
            'msgTitle': '选课通知',
            'msgTime': '2026-10-14',
            'msgDes': '<p>第一条正文</p><script>evil()</script>',
          },
        ]);
      },
    );

    await tester.tap(find.byTooltip(_l10n.featureEntryNotices));
    await _settle(tester);

    expect(find.text('选课通知'), findsOneWidget);
    expect(find.text('无正文通知'), findsOneWidget);
    expect(find.text('第一条正文'), findsNothing);

    // 展开 id=42 通知与空正文通知。
    await tester.tap(find.text('选课通知'));
    await _settle(tester);
    expect(find.text('第一条正文'), findsOneWidget);

    await tester.tap(find.text('无正文通知'));
    await _settle(tester);
    expect(find.text(_l10n.noticeEmptyBody), findsOneWidget);

    // 刷新后新通知插入顶部，展开态仍停留在 id=42 而非顶部新通知。
    insertedTopNotice = true;
    await tester.tap(
      find.byWidgetPredicate(
        (widget) =>
            widget is AppBarActionButton &&
            widget.data.tooltip == _l10n.featureSyncNotices,
      ),
    );
    await _settle(tester);
    expect(find.text('新置顶通知'), findsOneWidget);
    expect(find.text('新置顶正文'), findsNothing);
    expect(find.text('第一条正文'), findsOneWidget);

    // 刷新失败回退缓存保留旧通知并显示缓存时间与提示。
    failRefresh = true;
    await tester.tap(
      find.byWidgetPredicate(
        (widget) =>
            widget is AppBarActionButton &&
            widget.data.tooltip == _l10n.featureSyncNotices,
      ),
    );
    await _settle(tester);
    expect(find.text('选课通知'), findsOneWidget);
    expect(find.text(_l10n.noticeReadFailed), findsOneWidget);
    expect(find.text(_l10n.noticeFailedKeepPrevious), findsOneWidget);
    expect(
      find.text(
        _l10n.featureSourceTimeTemplate(
          _l10n.coreHeaderSourceCache,
          '10月14日 14:51',
        ),
      ),
      findsWidgets,
    );

    // 切换到已读通知空态。
    failRefresh = false;
    await tester.tap(find.text(_l10n.noticeTabRead));
    await _settle(tester);
    expect(find.text(_l10n.noticeEmptyRead), findsOneWidget);

    await tester.tap(find.text(_l10n.noticeTabUnread));
    await _settle(tester);
    expect(find.text('选课通知'), findsOneWidget);
    expect(find.text('第一条正文'), findsNothing);
    await tester.tap(find.text(_l10n.noticeTabRead));
    await _settle(tester);

    // 认证失效引导重新登录。
    failAuth = true;
    await tester.tap(find.text(_l10n.noticeTabUnread));
    await _settle(tester);
    expect(find.text(_l10n.schoolErrorSessionExpired), findsOneWidget);
    await tester.tap(find.text(_l10n.coreActionRelogin));
    expect(controller.state.webLoginOpen, isTrue);
  });

  testWidgets('执行计划页区分方案列表失败与内容加载、支持方案切换、搜索、八字段展示与失败保留', (tester) async {
    var failSemesters = true;
    var failRefresh = false;
    Completer<FeatureResponse>? secondPlanGate;

    await _pumpFeatures(
      tester,
      onRequest: (path, params, _) async {
        if (path == '/semesterList') {
          if (failSemesters) {
            throw const SchoolNetworkException();
          }
          return _semestersJson([('1', '2025-2026-1'), ('2', '2025-2026-2')]);
        }
        if (path == '/student/executionPlan') {
          if (failRefresh) {
            throw const SchoolNetworkException();
          }
          if (params['semester'] == '2025-2026-2') {
            return secondPlanGate!.future;
          }
          return _planJson([
            {
              'COURSENAME': '操作系统',
              'COURSECODE': 'CS301',
              'CREDIT': '4.0',
              'TOTALHOURS': '64',
              'COURSEATTRIBUTE': '必修',
              'EVALUATIONMODE': '考试',
              'WHETHERTOTEST': '是',
              'COURSEUNITS': '信息工程学院',
            },
            {
              'COURSENAME': '概率论',
              'COURSECODE': 'MATH202',
              'CREDIT': '3.0',
              'TOTALHOURS': '48',
              'COURSEATTRIBUTE': '必修',
              'EVALUATIONMODE': '考查',
              'WHETHERTOTEST': '否',
              'COURSEUNITS': '',
            },
          ]);
        }
        throw UnsupportedError(path);
      },
    );

    await tester.tap(find.text(_l10n.featureEntryPlan));
    await _settle(tester);

    // 方案列表失败提示与正常加载出的课程内容互不遮挡，课程卡片内文字左对齐。
    expect(find.text(_l10n.executionPlanListFailed), findsOneWidget);
    expect(find.text('操作系统'), findsOneWidget);
    final courseCard = find.ancestor(
      of: find.text('操作系统'),
      matching: find.byType(Card),
    );
    expect(
      tester.getTopLeft(find.text('操作系统')).dx -
          tester.getTopLeft(courseCard).dx,
      lessThanOrEqualTo(24),
    );
    expect(
      find.text(
        _l10n.executionFieldPairTemplate(_l10n.featureFieldCourseCode, 'CS301'),
      ),
      findsOneWidget,
    );
    expect(
      find.text(
        _l10n.executionFieldPairTemplate(_l10n.featureFieldCredit, '4.0'),
      ),
      findsOneWidget,
    );
    expect(
      find.text(
        _l10n.executionFieldPairTemplate(_l10n.executionFieldHours, '64'),
      ),
      findsOneWidget,
    );
    expect(
      find.text(
        _l10n.executionFieldPairTemplate(_l10n.featureFieldAttribute, '必修'),
      ),
      findsWidgets,
    );
    expect(
      find.text(
        _l10n.executionFieldPairTemplate(_l10n.executionFieldEvaluation, '考试'),
      ),
      findsOneWidget,
    );
    expect(
      find.text(
        _l10n.executionFieldPairTemplate(_l10n.executionFieldExamination, '是'),
      ),
      findsOneWidget,
    );
    expect(
      find.text(
        _l10n.executionFieldPairTemplate(
          _l10n.executionFieldDepartment,
          '信息工程学院',
        ),
      ),
      findsOneWidget,
    );
    // 空白开课单位回落破折号。
    expect(
      find.text(
        _l10n.executionFieldPairTemplate(
          _l10n.executionFieldDepartment,
          _l10n.featureFieldDash,
        ),
      ),
      findsOneWidget,
    );

    // 标题栏右侧搜索胶囊本地搜索课程编号与无匹配提示。
    expect(find.byType(SearchField), findsNothing);
    await _openBarSearch(tester);
    await tester.enterText(find.byType(SearchField), 'math202');
    await _settle(tester);
    expect(find.text('概率论'), findsOneWidget);
    expect(find.text('操作系统'), findsNothing);
    await tester.enterText(find.byType(SearchField), '无匹配');
    await _settle(tester);
    expect(find.text(_l10n.executionSearchEmpty), findsOneWidget);
    await _closeBarSearch(tester);

    // 刷新获取方案列表后，通过锚定菜单切换方案并验证当前方案加载状态。
    failSemesters = false;
    await tester.tap(
      find.byWidgetPredicate(
        (widget) =>
            widget is AppBarActionButton &&
            widget.data.tooltip == _l10n.featureSyncPlan,
      ),
    );
    await _settle(tester);
    expect(find.text(_l10n.executionPlanListFailed), findsNothing);

    secondPlanGate = Completer<FeatureResponse>();
    await tester.tap(find.text(_l10n.executionPlanSelector));
    await _settle(tester);
    expect(find.byType(PopupMenu), findsOneWidget);
    await tester.tap(
      find.descendant(
        of: find.byType(PopupMenu),
        matching: find.text('2025-2026-2'),
      ),
    );
    await _settle(tester);

    expect(find.text(_l10n.executionContentLoading), findsOneWidget);
    expect(find.byType(ActivityIndicator), findsWidgets);

    secondPlanGate.complete(
      _planJson([
        {'COURSENAME': '计算机网络', 'COURSECODE': 'CS401'},
      ]),
    );
    await _settle(tester);
    expect(find.text('计算机网络'), findsOneWidget);
    expect(find.text('操作系统'), findsNothing);

    // 刷新失败保留上次结果。
    failRefresh = true;
    await tester.tap(
      find.byWidgetPredicate(
        (widget) =>
            widget is AppBarActionButton &&
            widget.data.tooltip == _l10n.featureSyncPlan,
      ),
    );
    await _settle(tester);
    expect(find.text('计算机网络'), findsOneWidget);
    expect(find.text(_l10n.schoolErrorNetwork), findsOneWidget);
    expect(find.text(_l10n.featureFailedKeepPrevious), findsOneWidget);
  });

  testWidgets('换号自动重建并重置搜索与通知展开态，过渡期不误发请求，大字号无溢出', (tester) async {
    late _FakeFeatureAppController controller;
    controller = await _pumpFeatures(
      tester,
      textScale: 1.5,
      onRequest: (path, params, _) async {
        final account = controller.state.account;
        return switch (path) {
          '/semesterList' => _semestersJson([('t1', '2026-2027-1')]),
          '/student/termGPA' => _gradesJson(
            gpa: account == 'accountA' ? '3.10' : '3.95',
            courses: [
              {
                'cj0708id': '$account-c1',
                'courseName': account == 'accountA' ? '甲账号课程' : '乙账号课程',
                'kcbh': 'CODE1',
                'fraction': '90',
                'credit': '3',
                'curSemesterName': '2026-2027-1',
              },
            ],
          ),
          '/noticeList' => _noticesJson([
            {
              'msgId': 'same-id',
              'msgTitle': account == 'accountA' ? '甲通知' : '乙通知',
              'msgDes': account == 'accountA' ? '<p>甲正文</p>' : '<p>乙正文</p>',
            },
          ]),
          '/student/executionPlan' => _planJson([
            {
              'COURSENAME': account == 'accountA' ? '甲方案课程' : '乙方案课程',
              'COURSECODE': 'PLAN1',
            },
          ]),
          _ => throw UnsupportedError(path),
        };
      },
      state: const AppState(
        restoring: false,
        authenticated: true,
        account: 'accountA',
      ),
    );

    // 1. 成绩页搜索状态在换号后清空，且过渡期不发请求。
    await tester.tap(find.text(_l10n.featureEntryGrades));
    await _settle(tester);
    expect(find.text('甲账号课程'), findsOneWidget);
    await _openBarSearch(tester);
    await tester.enterText(find.byType(SearchField), '甲账号');
    await _settle(tester);
    expect(find.text('甲账号课程'), findsOneWidget);

    controller.requests.clear();
    controller.beginAccountSwitch();
    await _settle(tester);
    expect(controller.requests, isEmpty);
    expect(find.byType(ActivityIndicator), findsWidgets);

    controller.completeAccountSwitch('accountB');
    await _settle(tester);
    expect(find.text('乙账号课程'), findsOneWidget);
    expect(find.text('甲账号课程'), findsNothing);
    expect(tester.takeException(), isNull);

    // 返回功能页并切回课表顶栏入口，验证通知页展开态在换号后清空。
    await tester.tap(
      find.byWidgetPredicate(
        (widget) =>
            widget is AppBarActionButton && widget.data.tooltip == _l10n.uiBack,
      ),
    );
    await _settle(tester);
    tester
        .widget<NavigationDock>(find.byType(NavigationDock))
        .onSelected(AppDestination.timetable.index);
    await _settle(tester);

    await tester.tap(find.byTooltip(_l10n.featureEntryNotices));
    await _settle(tester);
    expect(find.text('乙通知'), findsOneWidget);
    await tester.tap(find.text('乙通知'));
    await _settle(tester);
    expect(find.text('乙正文'), findsOneWidget);

    controller.beginAccountSwitch();
    await _settle(tester);
    controller.completeAccountSwitch('accountA');
    await _settle(tester);
    expect(find.text('甲通知'), findsOneWidget);
    expect(find.text('甲正文'), findsNothing);
    expect(tester.takeException(), isNull);

    // 返回课表并切回功能页，验证执行计划搜索态在换号后清空。
    await tester.tap(
      find.byWidgetPredicate(
        (widget) =>
            widget is AppBarActionButton && widget.data.tooltip == _l10n.uiBack,
      ),
    );
    await _settle(tester);
    ProviderScope.containerOf(tester.element(find.byType(HatuApp)))
        .read(profileFeatureRequestProvider.notifier)
        .open();
    await _settle(tester);

    await tester.tap(find.text(_l10n.featureEntryPlan));
    await _settle(tester);
    expect(find.text('甲方案课程'), findsOneWidget);
    await _openBarSearch(tester);
    await tester.enterText(find.byType(SearchField), '甲方案');
    await _settle(tester);
    expect(find.text('甲方案课程'), findsOneWidget);

    controller.beginAccountSwitch();
    await _settle(tester);
    controller.completeAccountSwitch('accountB');
    await _settle(tester);
    expect(find.text('乙方案课程'), findsOneWidget);
    expect(find.text('甲方案课程'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('功能页可切换为每行四张的卡片视图，分组齐备、点击跳转与钉钉入口保留', (tester) async {
    final launched = <String>[];
    await _pumpFeatures(
      tester,
      dingTalkLauncher: DingTalkLauncher(
        launch: (uri) async => launched.add(uri),
      ),
      onRequest: (path, params, _) async => switch (path) {
        '/semesterList' => _semestersJson(),
        '/student/termGPA' => _gradesJson(courses: const []),
        _ => throw UnsupportedError(path),
      },
    );
    expect(find.byTooltip(_l10n.featureLayoutCardAction), findsOneWidget);
    expect(find.byType(DecorationListItem), findsWidgets);

    await tester.tap(find.byTooltip(_l10n.featureLayoutCardAction));
    await _settle(tester);
    expect(find.byTooltip(_l10n.featureLayoutListAction), findsOneWidget);
    expect(
      find.descendant(
        of: find.byType(FeaturesView),
        matching: find.byType(DecorationListItem),
      ),
      findsNothing,
    );
    expect(find.byType(Card), findsWidgets);

    // 每行四项左对齐：教务分组三张卡片同一行等宽、左对齐。
    final firstRow = [
      _l10n.featureEntryGrades,
      _l10n.featureEntryPlan,
      _l10n.featureEntryClassrooms,
    ];
    final tops = [
      for (final title in firstRow) tester.getTopLeft(find.text(title)),
    ];
    final widths = [
      for (final title in firstRow) tester.getSize(find.text(title)).width,
    ];
    expect(tops.map((offset) => offset.dy).toSet(), hasLength(1));
    for (var index = 1; index < tops.length; index++) {
      expect(tops[index].dx, greaterThan(tops[index - 1].dx));
      expect(widths[index], closeTo(widths[index - 1], 12));
    }

    await tester.tap(find.text(_l10n.featureEntryGrades));
    await _settle(tester);
    expect(find.text(_l10n.gradesEmpty), findsOneWidget);
    await tester.tap(
      find.byWidgetPredicate(
        (widget) =>
            widget is AppBarActionButton && widget.data.tooltip == _l10n.uiBack,
      ),
    );
    await _settle(tester);
    expect(find.text('教务服务'), findsOneWidget);

    final scrollable = find
        .descendant(
          of: find.byKey(const PageStorageKey('profile-scroll')),
          matching: find.byType(Scrollable),
        )
        .first;
    await tester.scrollUntilVisible(
      find.bySemanticsLabel(
        _l10n.featureOpenInDingtalkTemplate(_dingtalkAffairsTitle),
      ),
      200,
      scrollable: scrollable,
    );
    expect(find.text(_dingtalkSectionTitle), findsOneWidget);
    await tester.tap(find.text(_dingtalkNightTitle));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));
    expect(launched, [DingTalkService.nightCheckIn.intentUri]);
    expect(find.text(_l10n.dingtalkOpenRequested), findsOneWidget);
    await tester.pump(const Duration(seconds: 3));
    await tester.pump(const Duration(milliseconds: 300));
  });

  testWidgets('卡片视图在待确认借用时显示 warning 角标且不撑破布局', (tester) async {
    await _pumpFeatures(
      tester,
      state: const AppState(
        restoring: false,
        authenticated: true,
        account: '20260001',
        borrowSubmissionPending: true,
      ),
    );
    await tester.tap(find.byTooltip(_l10n.featureLayoutCardAction));
    await _settle(tester);

    expect(
      find.bySemanticsLabel(_l10n.featureBorrowPendingBadge),
      findsOneWidget,
    );
    expect(find.text(_l10n.featureBorrowPendingTitle), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('卡片与列表视图的选择写入设备偏好并在重启后恢复', (tester) async {
    final store = _MemoryStore();
    await _pumpFeatures(tester, store: store, storedAppearance: true);
    expect(find.byTooltip(_l10n.featureLayoutCardAction), findsOneWidget);

    await tester.tap(find.byTooltip(_l10n.featureLayoutCardAction));
    await _settle(tester);
    expect(find.byTooltip(_l10n.featureLayoutListAction), findsOneWidget);
    expect(store.values['appearance'], contains('"featureLayoutMode":"card"'));

    await tester.pumpWidget(const SizedBox.shrink());
    await _pumpFeatures(tester, store: store, storedAppearance: true);
    expect(find.byTooltip(_l10n.featureLayoutListAction), findsOneWidget);

    await tester.tap(find.byTooltip(_l10n.featureLayoutListAction));
    await _settle(tester);
    expect(find.byTooltip(_l10n.featureLayoutCardAction), findsOneWidget);
    expect(store.values['appearance'], contains('"featureLayoutMode":"list"'));
  });

  testWidgets('360 px 与 1.3 倍字号下卡片视图零溢出', (tester) async {
    await _pumpFeatures(tester, size: const Size(360, 800), textScale: 1.3);
    await tester.tap(find.byTooltip(_l10n.featureLayoutCardAction));
    await _settle(tester);
    expect(tester.takeException(), isNull);

    final scrollable = find
        .descendant(
          of: find.byKey(const PageStorageKey('profile-scroll')),
          matching: find.byType(Scrollable),
        )
        .first;
    await tester.drag(scrollable, const Offset(0, -1400));
    await _settle(tester);
    expect(tester.takeException(), isNull);
  });

  testWidgets('钉钉入口只有一层按钮语义，可直接用无障碍动作打开', (tester) async {
    final launched = <String>[];
    final handle = tester.ensureSemantics();
    await _pumpFeatures(
      tester,
      dingTalkLauncher: DingTalkLauncher(
        launch: (uri) async => launched.add(uri),
      ),
    );

    void expectSingleLayer(String title) {
      final label = _l10n.featureOpenInDingtalkTemplate(title);
      final node = tester.getSemantics(find.bySemanticsLabel(label));
      final data = node.getSemanticsData();
      expect(data.flagsCollection.isButton, isTrue);
      expect(data.hasAction(SemanticsAction.tap), isTrue);
      var children = 0;
      node.visitChildren((child) {
        children++;
        return false;
      });
      expect(children, 0);
    }

    expectSingleLayer(_dingtalkNightTitle);

    await tester.tap(find.byTooltip(_l10n.featureLayoutCardAction));
    await _settle(tester);
    expectSingleLayer(_dingtalkNightTitle);

    final node = tester.getSemantics(
      find.bySemanticsLabel(
        _l10n.featureOpenInDingtalkTemplate(_dingtalkNightTitle),
      ),
    );
    node.owner!.performAction(node.id, SemanticsAction.tap);
    await _settle(tester);
    expect(launched, [DingTalkService.nightCheckIn.intentUri]);
    await tester.pump(const Duration(seconds: 3));
    await tester.pump(const Duration(milliseconds: 300));
    handle.dispose();
  });

  testWidgets('320 px 与 1.5 倍字号下卡片标题三行完整可读且零溢出', (tester) async {
    await _pumpFeatures(tester, size: const Size(320, 800), textScale: 1.5);
    await tester.tap(find.byTooltip(_l10n.featureLayoutCardAction));
    await _settle(tester);

    final scrollable = find
        .descendant(
          of: find.byKey(const PageStorageKey('profile-scroll')),
          matching: find.byType(Scrollable),
        )
        .first;
    for (final title in [
      _l10n.featureEntryLibraryPersonal,
      _libraryAboutTitle,
      _libraryDatabasesTitle,
    ]) {
      await tester.scrollUntilVisible(
        find.text(title),
        200,
        scrollable: scrollable,
      );
      await _settle(tester);
      final paragraph = tester.renderObject<RenderParagraph>(find.text(title));
      expect(paragraph.didExceedMaxLines, isFalse, reason: title);
    }
    expect(tester.takeException(), isNull);
  });

  testWidgets('视图模式偏好写入失败时轻提示并保持原视图', (tester) async {
    await _pumpFeatures(
      tester,
      store: _ReadOnlyStore(),
      storedAppearance: true,
    );
    expect(find.byTooltip(_l10n.featureLayoutCardAction), findsOneWidget);

    await tester.tap(find.byTooltip(_l10n.featureLayoutCardAction));
    await _settle(tester);

    final scrollable = find
        .descendant(
          of: find.byKey(const PageStorageKey('profile-scroll')),
          matching: find.byType(Scrollable),
        )
        .first;
    await tester.scrollUntilVisible(
      find.text(_l10n.profileLayoutSaveFailed),
      200,
      scrollable: scrollable,
    );
    expect(find.text(_l10n.profileLayoutSaveFailed), findsOneWidget);
    expect(find.byTooltip(_l10n.featureLayoutCardAction), findsOneWidget);
    expect(find.byType(DecorationListItem), findsWidgets);
    await tester.pump(const Duration(seconds: 4));
  });

  testWidgets('通知空态与错态在剩余视口中垂直居中而不是贴顶', (tester) async {
    var failAuth = false;
    await _pumpFeatures(
      tester,
      destination: AppDestination.timetable,
      onRequest: (path, params, _) async {
        if (path != '/noticeList') throw UnsupportedError(path);
        if (failAuth) throw const SchoolAuthenticationException();
        return _noticesJson(const []);
      },
    );
    await tester.tap(find.byTooltip(_l10n.featureEntryNotices));
    await _settle(tester);
    expect(find.text(_l10n.noticeEmptyUnread), findsOneWidget);

    void expectCentered(String label) {
      final tabs = tester.getRect(
        find.byType(LiquidGlassSegmentedControl<NoticeCategory>),
      );
      final content = tester.getRect(
        find.descendant(
          of: find.byType(NullStatus),
          matching: find.byType(SingleChildScrollView),
        ),
      );
      final region = Rect.fromLTRB(0, tabs.bottom, 390, 844);
      expect(content.center.dy, closeTo(region.center.dy, 20), reason: label);
      expect(content.top, greaterThan(region.top + 60), reason: label);
    }

    expectCentered(_l10n.noticeEmptyUnread);

    failAuth = true;
    await tester.tap(
      find.byWidgetPredicate(
        (widget) =>
            widget is AppBarActionButton &&
            widget.data.tooltip == _l10n.featureSyncNotices,
      ),
    );
    await _settle(tester);
    expect(find.text(_l10n.schoolErrorSessionExpired), findsOneWidget);
    expectCentered(_l10n.schoolErrorSessionExpired);
    expect(tester.takeException(), isNull);
  });

  testWidgets('纯空宿主未安装插件时显示空态引导、隐藏顶栏布局切换按钮并可前往插件管理', (tester) async {
    await _pumpFeatures(tester, hatuCampus: false);

    expect(find.text(_l10n.featuresEmptyNoPluginLabel), findsOneWidget);
    expect(find.text(_l10n.featuresEmptyNoPluginDesc), findsOneWidget);
    expect(find.byTooltip(_l10n.featureLayoutCardAction), findsNothing);
    expect(find.byTooltip(_l10n.featureLayoutListAction), findsNothing);

    await tester.tap(
      find.widgetWithText(FilledButton, _l10n.pluginsGoManageAction),
    );
    await _settle(tester);

    expect(find.byType(PluginsView), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('安装 hatu_campus_suite 并关闭 hatu.plan 节点后隐藏执行计划并保留成绩与教室查询', (
    tester,
  ) async {
    final hatuSuite = loadOfficialHatuCampusSuite();
    await _pumpFeatures(
      tester,
      suiteToggles: {
        hatuSuite.id: SuiteToggleConfig(
          disabledFeatureNodeIds: const {'hatu.plan'},
        ),
      },
    );

    expect(find.text('教务服务'), findsOneWidget);
    expect(find.text(_l10n.featureEntryGrades), findsOneWidget);
    expect(find.text(_l10n.featureEntryClassrooms), findsOneWidget);
    expect(find.text(_l10n.featureEntryPlan), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('自定义插件挂载四类通用模板节点并支持导航、筛选与外链确认弹窗', (tester) async {
    final parsed = HatuPluginSuite.parseJson(
      jsonEncode({
        'schemaVersion': 2,
        'id': 'test.custom.templates',
        'category': 'feature',
        'name': '通用模板演示插件',
        'author': '测试工程',
        'version': '1.0.0',
        'description':
            '验证 queryList、filterAction、guidePage 与 externalLink 模板节点',
        'allowedHosts': ['portal.example.edu.cn'],
        'contributes': {
          'featureSections': [
            {
              'id': 'custom_templates',
              'title': '通用服务模板',
              'order': 10,
              'nodes': [
                {
                  'id': 'tpl.guide',
                  'title': '校历作息指南',
                  'glyph': 'calendar',
                  'template': 'guidePage',
                  'config': {
                    'summary': '2026 学年作息时间汇总',
                    'blocks': [
                      {
                        'title': '上午节次',
                        'items': [
                          {'title': '第 1-2 节', 'subtitle': '08:00-09:40'},
                        ],
                      },
                    ],
                  },
                },
                {
                  'id': 'tpl.query',
                  'title': '部门通讯录',
                  'glyph': 'phone',
                  'template': 'queryList',
                  'config': {
                    'searchable': true,
                    'items': [
                      {
                        'title': '教务处办公室',
                        'subtitle': '行政楼 201',
                        'value': '0736-5550101',
                      },
                      {
                        'title': '学生资助中心',
                        'subtitle': '行政楼 105',
                        'value': '0736-5550102',
                      },
                    ],
                  },
                },
                {
                  'id': 'tpl.filter',
                  'title': '报修与事务清单',
                  'glyph': 'dashboard',
                  'template': 'filterAction',
                  'config': {
                    'filters': ['网络', '水电'],
                    'items': [
                      {
                        'title': '宿舍校园网报修',
                        'subtitle': '信息中心值班室',
                        'value': '10086',
                        'category': '网络',
                      },
                      {
                        'title': '教学楼水电报修',
                        'subtitle': '后勤维修科',
                        'value': '10010',
                        'category': '水电',
                      },
                    ],
                  },
                },
                {
                  'id': 'tpl.external',
                  'title': '校园统一门户',
                  'glyph': 'external',
                  'template': 'externalLink',
                  'config': {'fallbackUrl': 'https://portal.example.edu.cn'},
                },
              ],
            },
          ],
        },
      }),
    );
    expect(parsed.error, isNull);
    final customSuite = parsed.suite!;

    await _pumpFeatures(
      tester,
      hatuCampus: false,
      pluginsState: InstalledPluginsState(suites: [customSuite]),
    );

    expect(find.text('通用服务模板'), findsOneWidget);
    expect(find.text('校历作息指南'), findsOneWidget);
    expect(find.text('部门通讯录'), findsOneWidget);
    expect(find.text('报修与事务清单'), findsOneWidget);
    expect(find.text('校园统一门户'), findsOneWidget);

    Finder backButton() => find.byWidgetPredicate(
      (w) => w is AppBarActionButton && w.data.tooltip == _l10n.uiBack,
    );

    // 1. guidePage 模板页
    await tester.tap(find.text('校历作息指南'));
    await _settle(tester);
    expect(find.byType(PluginGuidePage), findsOneWidget);
    expect(find.text('2026 学年作息时间汇总'), findsOneWidget);
    expect(find.text('第 1-2 节'), findsOneWidget);
    await tester.tap(backButton());
    await _settle(tester);

    // 2. queryList 模板页
    await tester.tap(find.text('部门通讯录'));
    await _settle(tester);
    expect(find.byType(PluginQueryListPage), findsOneWidget);
    expect(find.text('教务处办公室'), findsOneWidget);
    expect(find.text('0736-5550101'), findsOneWidget);
    await tester.tap(backButton());
    await _settle(tester);

    // 3. filterAction 模板页及分类筛选
    await tester.tap(find.text('报修与事务清单'));
    await _settle(tester);
    expect(find.byType(PluginFilterFormPage), findsOneWidget);
    expect(find.text('宿舍校园网报修'), findsOneWidget);
    expect(find.text('教学楼水电报修'), findsOneWidget);
    await tester.tap(find.text('网络'));
    await _settle(tester);
    expect(find.text('宿舍校园网报修'), findsOneWidget);
    expect(find.text('教学楼水电报修'), findsNothing);
    await tester.tap(backButton());
    await _settle(tester);

    // 4. externalLink 弹出外部链接确认弹窗
    await tester.tap(find.text('校园统一门户'));
    await _settle(tester);
    expect(find.byType(AlertDialog), findsOneWidget);
    expect(find.text(_l10n.pluginNodeExternalOpenFailedTitle), findsOneWidget);
    expect(find.text('https://portal.example.edu.cn'), findsOneWidget);
    expect(find.text(_l10n.pluginNodeExternalCopyFallback), findsOneWidget);
    await tester.tap(find.text(_l10n.uiClose));
    await _settle(tester);
    expect(find.byType(AlertDialog), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('站内通知展开后零 AI Key 直接显示加入日程，按正文线索预填草稿并支持无日期回退待定', (tester) async {
    final scheduleStore = _MemoryScheduleStore();
    final schedule = ScheduleController(
      AccountScheduleOwner('20260001'),
      scheduleStore,
      (_, _, {List<String> courseNames = const []}) async =>
          (tasks: <ScheduleTask>[], raw: ''),
      current: () => true,
    );
    addTearDown(schedule.dispose);

    var currentNow = DateTime.utc(2026, 10, 14, 2, 0);
    DateTime fixedNow() => currentNow;

    await _pumpFeatures(
      tester,
      destination: AppDestination.timetable,
      schedule: schedule,
      aiConfigured: false,
      noticeClock: fixedNow,
      onRequest: (path, params, _) async {
        if (path != '/noticeList') {
          throw UnsupportedError(path);
        }
        if (params['msgType'] == '2') {
          return _noticesJson(const []);
        }
        return _noticesJson([
          {
            'msgId': '101',
            'msgTitle': '关于2026年高等数学期中考试的通知',
            'msgTime': '2026-10-14',
            'msgDes': '<p>请各位同学于2026年10月18日14:30前携带学生证到一教参加考试。</p>',
          },
          {
            'msgId': '102',
            'msgTitle': '校园网络维护公告',
            'msgTime': '2026-10-14',
            'msgDes': '<p>本周末机房例行巡检，详情请关注后续通知。</p>',
          },
        ]);
      },
    );

    await tester.tap(find.byTooltip(_l10n.featureEntryNotices));
    await _settle(tester);

    // 1. 有日期线索与考试关键词的通知：零 AI Key 也直接显示「加入日程」。
    await tester.tap(find.text('关于2026年高等数学期中考试的通知'));
    await _settle(tester);
    expect(find.text(_l10n.noticeAddToScheduleAction), findsOneWidget);

    await tester.tap(find.text(_l10n.noticeAddToScheduleAction));
    await _settle(tester);

    expect(find.text(_l10n.scheduleAddAction), findsOneWidget);
    final firstTitleField = tester.widget<TextField>(find.byType(TextField));
    expect(firstTitleField.controller?.text, '关于2026年高等数学期中考试的通知');
    expect(
      tester
          .widget<Chip>(
            find.byWidgetPredicate(
              (w) => w is Chip && w.label == _l10n.scheduleDateUnscheduled,
            ),
          )
          .selected,
      isFalse,
    );

    await tester.tap(find.text(_l10n.coreActionSave));
    await _settle(tester);

    expect(schedule.data.tasks, hasLength(1));
    final firstTask = schedule.data.tasks.single;
    expect(firstTask.title, '关于2026年高等数学期中考试的通知');
    expect(
      firstTask.when,
      ScheduleOnDay(DateTime.utc(2026, 10, 18), time: '14:30'),
    );
    expect(firstTask.category, '考试');
    expect(firstTask.note, '请各位同学于2026年10月18日14:30前携带学生证到一教参加考试。');
    expect(find.text(_l10n.scheduleAddedToast), findsOneWidget);
    await tester.pump(const Duration(seconds: 4));
    await _settle(tester);

    // 2. 收起第一条并展开无日期线索通知：默认日期回退为待定（ScheduleUnscheduled）。
    currentNow = currentNow.add(const Duration(minutes: 1));
    await tester.tap(find.text('关于2026年高等数学期中考试的通知'));
    await _settle(tester);
    await tester.tap(find.text('校园网络维护公告'));
    await _settle(tester);
    await tester.tap(find.text(_l10n.noticeAddToScheduleAction));
    await _settle(tester);

    final secondTitleField = tester.widget<TextField>(find.byType(TextField));
    expect(secondTitleField.controller?.text, '校园网络维护公告');
    expect(
      tester
          .widget<Chip>(
            find.byWidgetPredicate(
              (w) => w is Chip && w.label == _l10n.scheduleDateUnscheduled,
            ),
          )
          .selected,
      isTrue,
    );

    await tester.tap(find.text(_l10n.coreActionSave));
    await _settle(tester);

    expect(schedule.data.tasks, hasLength(2));
    expect(schedule.data.tasks.last.title, '校园网络维护公告');
    expect(schedule.data.tasks.last.when, const ScheduleUnscheduled());
    await tester.pump(const Duration(seconds: 4));
    await _settle(tester);
    expect(tester.takeException(), isNull);
  });
}
