import 'dart:async';

import 'package:dio/dio.dart';
import 'package:drift/native.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hatucampushub/app/app.dart';
import 'package:hatucampushub/app/appearance_preferences.dart';
import 'package:hatucampushub/data/app/app_controller.dart';
import 'package:hatucampushub/data/app/app_providers.dart';
import 'package:hatucampushub/data/app/app_state.dart';
import 'package:hatucampushub/data/app/app_store.dart';
import 'package:hatucampushub/data/borrow/borrow_protocol.dart';
import 'package:hatucampushub/data/classroom/classroom_provider.dart';
import 'package:hatucampushub/data/classroom/classroom_repository.dart';
import 'package:hatucampushub/data/core/feature_cache.dart';
import 'package:hatucampushub/data/core/feature_response.dart';
import 'package:hatucampushub/data/core/response_meta.dart';
import 'package:hatucampushub/data/core/school_cache_database.dart';
import 'package:hatucampushub/data/core/school_errors.dart';
import 'package:hatucampushub/data/core/week_date.dart';
import 'package:hatucampushub/data/timetable/timetable_preferences.dart';
import 'package:hatucampushub/l10n/l10n.dart';
import 'package:hatucampushub/ui/page/page_scaffold.dart';
import 'package:hatucampushub/ui/shell/navigation_state.dart';
import 'package:hatucampushub/views/features/borrow_application_view.dart';
import 'package:hatucampushub/views/features/borrow_records_view.dart';
import 'package:hatucampushub/views/features/classroom_query_view.dart';
import 'package:prism_ui/prism_ui.dart';

import 'helpers/official_plugin_suites.dart';

final _l10n = lookupAppLocalizations(const Locale('zh'));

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

class _DefaultTimetableView extends TimetableViewPreference {
  @override
  Future<TimetableView> build() async => TimetableView.weekGrid;
}

typedef _FeatureHandler = Future<FeatureResponse> Function(
  String path,
  Map<String, String> params,
  CancelToken? cancelToken,
);

typedef _BorrowSubmitHandler = Future<FeatureResponse> Function(
  Map<String, String> payload,
  CancelToken? cancelToken,
);

class _FakeClassroomAppController implements AppController {
  _FakeClassroomAppController({
    required this.state,
    required this.onRequest,
    this.onSubmitBorrow,
  });

  final events = StreamController<AppState>.broadcast();
  final requests = <(String path, Map<String, String> params)>[];
  final submitPayloads = <Map<String, String>>[];
  _FeatureHandler onRequest;
  _BorrowSubmitHandler? onSubmitBorrow;

  final int _generation = 1;
  final bool _transitioning = false;
  var authFailureNotes = 0;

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

  @override
  void setWebLoginOpen(bool open) => emit(state.copyWith(webLoginOpen: open));

  @override
  void setBorrowSubmissionPending(bool pending) =>
      emit(state.copyWith(borrowSubmissionPending: pending));

  @override
  Future<void> noteBorrowAuthenticationFailure() async {
    authFailureNotes++;
    emit(state.copyWith(authenticated: false, requiresLogin: true));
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
    final response = await onRequest(path, params, cancelToken);
    validate(response.body);
    return response;
  }

  @override
  Future<FeatureResponse> submitBorrow(
    Map<String, String> payload, {
    CancelToken? cancelToken,
  }) async {
    submitPayloads.add(Map<String, String>.from(payload));
    final handler = onSubmitBorrow;
    if (handler != null) {
      return handler(payload, cancelToken);
    }
    return FeatureResponse(const {'code': '1'});
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Harness {
  _Harness({
    required this.controller,
    required this.store,
    required this.database,
  });

  final _FakeClassroomAppController controller;
  final AppStore store;
  final SchoolCacheDatabase database;
}

Future<void> _settle(WidgetTester tester, [int steps = 12]) async {
  for (var i = 0; i < steps; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

Future<_Harness> _pumpApp(
  WidgetTester tester, {
  AppState? state,
  required _FeatureHandler onRequest,
  _BorrowSubmitHandler? onSubmitBorrow,
  Future<void> Function(AppStore store)? prepareStore,
  Size size = const Size(390, 844),
  double textScale = 1.0,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  tester.platformDispatcher.textScaleFactorTestValue = textScale;
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

  final database = SchoolCacheDatabase(NativeDatabase.memory());
  final store = AppStore(database);
  await seedOfficialSuites(store, hatuCampus: true, homework: false);
  await prepareStore?.call(store);

  final controller = _FakeClassroomAppController(
    state:
        state ??
        const AppState(
          restoring: false,
          authenticated: true,
          account: '20260001',
        ),
    onRequest: onRequest,
    onSubmitBorrow: onSubmitBorrow,
  );
  addTearDown(() async {
    await tester.pumpWidget(const SizedBox.shrink());
    await controller.events.close();
    await database.close();
  });

  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        appearancePreferenceProvider.overrideWith(_DefaultAppearance.new),
        timetableViewPreferenceProvider.overrideWith(_DefaultTimetableView.new),
        appControllerProvider.overrideWith((_) => controller),
        appStoreProvider.overrideWith((_) => store),
        academicStoreProvider.overrideWith((_) => store),
      ],
      child: const HatuApp(),
    ),
  );
  await _settle(tester);

  ProviderScope.containerOf(tester.element(find.byType(HatuApp)))
      .read(profileFeatureRequestProvider.notifier)
      .open();
  await _settle(tester);

  return _Harness(controller: controller, store: store, database: database);
}

FeatureResponse _defaultClassroomResponse(
  String path,
  Map<String, String> params, {
  WeekDate? endDate,
  List<Map<String, Object?>>? rooms,
  List<Map<String, Object?>>? records,
  List<Map<String, Object?>>? reviewers,
  bool studentCanBorrow = true,
  ResponseMeta recordsMeta = const ResponseMeta(),
}) {
  final limit = (endDate ?? WeekDate.today().addDays(14)).date;
  return switch (path) {
    ClassroomRepository.nodesPath => FeatureResponse({
      'code': 1,
      'studentCanBorrow': studentCanBorrow ? '1' : '0',
      'data': [
        for (final node in [1, 2, 3, 4, 5, 6, 7, 8, 9, 10])
          {'nodeName': '$node'},
      ],
    }),
    ClassroomRepository.campusesPath => FeatureResponse(const {
      'code': 1,
      'data': [
        {'campusId': 'c1', 'campusName': '东校区'},
        {'campusId': 'c2', 'campusName': '西校区'},
      ],
    }),
    ClassroomRepository.buildingsPath => FeatureResponse({
      'code': 1,
      'data': params['xqid'] == 'c2'
          ? const [
              {'buildingId': 'b2', 'buildingName': '西二教学楼'},
            ]
          : const [
              {'buildingId': 'b1', 'buildingName': '东一教学楼'},
            ],
    }),
    ClassroomRepository.datesPath => FeatureResponse({
      'code': 1,
      'data': [
        {'endDate': limit},
      ],
    }),
    ClassroomRepository.typesPath => FeatureResponse(const {
      'code': 1,
      'data': [
        {'dm': 't1', 'dmmc': '普通教室'},
        {'dm': 't2', 'dmmc': '多媒体教室'},
      ],
    }),
    ClassroomRepository.idlePath => FeatureResponse({
      'code': 1,
      'data': [
        {
          'teachingBuildingName': '东一教学楼',
          'classroomList':
              rooms ??
              const [
                {
                  'classroomId': 'room-101',
                  'classroomname': '101室',
                  'classroomnumber': 'D101',
                  'seatnumber': '60',
                  'testseatnumber': '30',
                  'xqmc': '东校区',
                },
                {
                  'classroomId': '',
                  'classroomname': '102室',
                  'classroomnumber': 'D102',
                  'seatnumber': '40',
                  'testseatnumber': '20',
                  'xqmc': '东校区',
                },
              ],
        },
      ],
    }),
    BorrowProtocol.reviewersPath => FeatureResponse({
      'code': 1,
      'data':
          reviewers ??
          const [
            {'userid': 'rev-1', 'userrealname': '张老师'},
            {'userid': 'rev-2', 'userrealname': '李老师'},
          ],
    }),
    ClassroomRepository.borrowRecordsPath => FeatureResponse({
      'code': 1,
      'data':
          records ??
          const [
            {
              'courseName': '算法协会例会',
              'weekly': '6',
              'dayweek': '三',
              'node': '3-4',
              'campus': '东校区',
              'tchBuilding': '东一教学楼',
              'jsmc': '101室',
              'classroomCapacity': '60',
              'state': '待审核',
              'remarks': '社团内部讨论',
              'phone': '13800138000',
            },
            {
              'courseName': '英语角活动',
              'weekly': '7',
              'dayweek': '五',
              'node': '7-8',
              'campus': '西校区',
              'tchBuilding': '西二教学楼',
              'jsmc': '202室',
              'classroomCapacity': '80',
              'state': '审核通过',
              'remarks': '口语练习',
              'phone': '13900139000',
            },
            {
              'courseName': '班会',
              'weekly': '8',
              'dayweek': '一',
              'node': '1-2',
              'campus': '东校区',
              'tchBuilding': '东一教学楼',
              'jsmc': '',
              'classroomCapacity': '',
              'state': '',
              'remarks': '',
              'phone': '',
            },
          ],
    }, meta: recordsMeta),
    _ => throw UnsupportedError(path),
  };
}

Finder _verticalScrollView() => find
    .byWidgetPredicate(
      (widget) =>
          widget is ScrollView && widget.scrollDirection == Axis.vertical,
    )
    .last;

Finder _verticalScrollable() => find
    .descendant(of: _verticalScrollView(), matching: find.byType(Scrollable))
    .first;

Future<void> _scrollTo(WidgetTester tester, Finder finder) async {
  final scrollable = _verticalScrollable();
  final position = tester.state<ScrollableState>(scrollable).position;
  if (finder.evaluate().isEmpty) {
    position.jumpTo(position.minScrollExtent);
    await tester.pump();
    for (var i = 0; i < 12 && finder.evaluate().isEmpty; i++) {
      final next = (position.pixels + 300).clamp(
        position.minScrollExtent,
        position.maxScrollExtent,
      );
      if (next == position.pixels) {
        break;
      }
      position.jumpTo(next);
      await tester.pump();
    }
  }
  expect(finder, findsWidgets);
  final dy = tester.getCenter(finder).dy;
  if (dy < 120 || dy > 720) {
    final target = (position.pixels + (dy - 420)).clamp(
      position.minScrollExtent,
      position.maxScrollExtent,
    );
    position.jumpTo(target);
    await tester.pump();
  }
}

Future<void> _tapScrollable(WidgetTester tester, Finder finder) async {
  await _scrollTo(tester, finder);
  await tester.tap(finder);
}

/// 大字号小屏下目标常未构建；先拖出来再滚动到可见处点击。
Future<void> _tapAfterScroll(WidgetTester tester, Finder finder) async {
  for (var i = 0; i < 12 && finder.evaluate().isEmpty; i++) {
    await tester.drag(_verticalScrollView(), const Offset(0, -300));
    await tester.pump();
  }
  expect(finder, findsWidgets);
  await tester.ensureVisible(finder.first);
  await tester.pump();
  await tester.tap(finder.first);
}

void main() {
  testWidgets('功能页在存在未确认借用锁时醒目提示并可直达我的借用', (tester) async {
    await _pumpApp(
      tester,
      state: const AppState(
        restoring: false,
        authenticated: true,
        account: '20260001',
        borrowSubmissionPending: true,
      ),
      onRequest: (path, params, _) async =>
          _defaultClassroomResponse(path, params),
    );

    expect(find.text(_l10n.featureBorrowPendingTitle), findsOneWidget);
    expect(find.text(_l10n.borrowPending), findsOneWidget);
    expect(find.text(_l10n.featureBorrowPendingBadge), findsOneWidget);

    await tester.tap(find.text(_l10n.borrowViewMyRecords));
    await _settle(tester);

    expect(find.byType(ClassroomQueryView), findsOneWidget);
    expect(find.byType(BorrowRecordsTabBody), findsOneWidget);
    expect(find.text('算法协会例会'), findsOneWidget);
  });

  testWidgets('空闲教室页支持底部Tab合并、去重卡片、标题栏搜索、更多筛选降级重试、详情与确认借用节次', (tester) async {
    var failTypes = true;
    var failWestBuilding = true;
    final harness = await _pumpApp(
      tester,
      onRequest: (path, params, _) async {
        if (path == ClassroomRepository.typesPath && failTypes) {
          throw const SchoolNetworkException();
        }
        if (path == ClassroomRepository.buildingsPath &&
            params['xqid'] == 'c2' &&
            failWestBuilding) {
          throw Exception('西校区楼栋接口维护');
        }
        return _defaultClassroomResponse(path, params);
      },
    );

    await tester.tap(find.text(_l10n.featureEntryClassrooms));
    await _settle(tester);

    // 顶部操作区已删去「我的借用」按钮且无内联搜索框。
    expect(
      find.byWidgetPredicate(
        (widget) =>
            widget is AppBarActionButton &&
            widget.data.tooltip == _l10n.featureTabMyBorrowings,
      ),
      findsNothing,
    );
    expect(find.byType(SearchField), findsNothing);
    // 底部 Tab 栏展示空闲教室与我的借用。
    expect(find.text(_l10n.featureTabMyBorrowings), findsOneWidget);

    // 首次自动查询完成，展示单行结果栏与精简去重教室卡片；点信息图标弹出 Toast 声明。
    expect(find.textContaining('共 2 间空闲教室 · 实时 '), findsOneWidget);
    expect(find.text('101室'), findsOneWidget);
    expect(find.text('东校区 · 东一教学楼 · 60 座 · 编号：D101'), findsOneWidget);
    expect(find.text('102室'), findsOneWidget);
    expect(find.text('查看教室详情'), findsNothing);
    expect(find.text(_l10n.classroomMissingRoomIdHint), findsOneWidget);

    await tester.tap(find.byTooltip(_l10n.classroomAvailabilityNotice));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.text(_l10n.classroomAvailabilityNotice), findsOneWidget);

    // 缺有效教室 ID 的房间禁用「借用」按钮。
    final borrowButtons = tester
        .widgetList<FilledButton>(
          find.widgetWithText(FilledButton, _l10n.classroomActionBorrow),
        )
        .toList();
    expect(borrowButtons, hasLength(2));
    expect(borrowButtons[0].onPressed, isNotNull);
    expect(borrowButtons[1].onPressed, isNull);

    // 打开「更多筛选」验证教室类型失败降级、其他筛选可用、类型重试与教学楼失败重试。
    await tester.tap(find.bySemanticsLabel(_l10n.classroomMoreFilters));
    await _settle(tester);
    final moreSheet = find.byWidgetPredicate(
      (widget) =>
          widget is PageScaffold && widget.title == _l10n.classroomMoreFilters,
    );
    expect(moreSheet, findsOneWidget);
    expect(
      find.descendant(
        of: moreSheet,
        matching: find.text(_l10n.classroomRoomTypeLoadFailed),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: moreSheet,
        matching: find.text(_l10n.classroomRoomTypeRetry),
      ),
      findsOneWidget,
    );

    // 类型加载失败时仍可切换校区，触发西校区教学楼加载失败并可重试。
    await tester.tap(
      find.descendant(
        of: moreSheet,
        matching: find.text(_l10n.classroomCampusLabel),
      ),
    );
    await _settle(tester);
    await tester.tap(
      find.descendant(of: find.byType(PopupMenu), matching: find.text('西校区')),
    );
    await _settle(tester);
    expect(
      find.descendant(of: moreSheet, matching: find.text('西校区楼栋接口维护')),
      findsOneWidget,
    );

    failWestBuilding = false;
    await tester.tap(
      find.descendant(
        of: moreSheet,
        matching: find.text(_l10n.classroomReloadBuildings),
      ),
    );
    await _settle(tester);
    expect(find.text('西校区楼栋接口维护'), findsNothing);

    // 重试读取教室类型成功后，失败提示消失。
    failTypes = false;
    await tester.tap(
      find.descendant(
        of: moreSheet,
        matching: find.text(_l10n.classroomRoomTypeRetry),
      ),
    );
    await _settle(tester);
    expect(find.text(_l10n.classroomRoomTypeLoadFailed), findsNothing);

    // 关闭更多筛选，切回全部校区以便后续快捷查询。
    await tester.tap(
      find.descendant(
        of: moreSheet,
        matching: find.text(_l10n.classroomCampusLabel),
      ),
    );
    await _settle(tester);
    await tester.tap(
      find.descendant(
        of: find.byType(PopupMenu),
        matching: find.text(_l10n.classroomAllChoice),
      ),
    );
    await _settle(tester);
    await tester.binding.handlePopRoute();
    await _settle(tester);

    // 标题栏胶囊搜索不触发网络请求。
    final requestCountBeforeSearch = harness.controller.requests.length;
    await _openBarSearch(tester);
    await tester.enterText(find.byType(SearchField), 'D101');
    await _settle(tester);
    expect(harness.controller.requests.length, requestCountBeforeSearch);
    expect(find.text('101室'), findsOneWidget);
    expect(find.text('102室'), findsNothing);

    // 关闭搜索后直接点教室卡片查看教室详情 sheet。
    await _closeBarSearch(tester);
    await _tapScrollable(tester, find.text('101室'));
    await _settle(tester);

    final detailSheet = find.byWidgetPredicate(
      (widget) =>
          widget is PageScaffold && widget.title == _l10n.classroomDetailTitle,
    );
    expect(detailSheet, findsOneWidget);
    for (final expected in [
      _l10n.classroomFieldCampus,
      _l10n.classroomFieldBuilding,
      _l10n.classroomFieldName,
      _l10n.classroomFieldNumber,
      _l10n.classroomFieldSeats,
      _l10n.classroomFieldExamSeats,
      _l10n.classroomFieldAppliedScope,
      _l10n.classroomFieldSource,
      _l10n.classroomFieldDataTime,
      'D101',
      '60',
      '30',
      _l10n.classroomSourceRealtime,
      _l10n.classroomAvailabilityNotice,
    ]) {
      expect(
        find.descendant(of: detailSheet, matching: find.text(expected)),
        findsWidgets,
      );
    }
    await tester.binding.handlePopRoute();
    await _settle(tester);

    // 点击快捷时段「上午」立即应用并发起查询（nodeId=M，不发 jslx）。
    await _tapScrollable(tester, find.text(_l10n.classroomQuickMorning));
    await _settle(tester);
    final lastIdleCall = harness.controller.requests.lastWhere(
      (entry) => entry.$1 == ClassroomRepository.idlePath,
    );
    expect(lastIdleCall.$2['nodeId'], 'M');
    expect(lastIdleCall.$2.containsKey('jslx'), isFalse);
    expect(find.text(_l10n.classroomDraftModifiedHint), findsNothing);

    // 快捷查询结果点「借用」应先弹出「确认借用节次」sheet，确认具体起止节次后才进入借用申请页。
    await _tapScrollable(tester, find.text(_l10n.classroomActionBorrow).first);
    await _settle(tester);
    final confirmSheet = find.byWidgetPredicate(
      (widget) =>
          widget is PageScaffold &&
          widget.title == _l10n.classroomConfirmPeriodsTitle,
    );
    expect(confirmSheet, findsOneWidget);
    expect(find.text(_l10n.classroomConfirmPeriodsNotice), findsOneWidget);

    // 选择第 02 节到第 03 节，点击「确认节次」进入借用申请页。
    await tester.tap(
      find.descendant(of: confirmSheet, matching: find.text('02')).first,
    );
    await _settle(tester);
    await tester.tap(
      find.descendant(of: confirmSheet, matching: find.text('03')).last,
    );
    await _settle(tester);
    await tester.tap(find.text(_l10n.classroomConfirmPeriodsAction));
    await _settle(tester);

    expect(find.byType(BorrowApplicationView), findsOneWidget);
    expect(
      find.text(
        _l10n.borrowSummaryDatePeriodsTemplate(WeekDate.today().date, 2, 3),
      ),
      findsOneWidget,
    );
  });

  testWidgets('空闲教室页离开时调用 setPageActive(false) 取消在途查询', (tester) async {
    final secondQueryGate = Completer<FeatureResponse>();
    CancelToken? cancelledToken;
    var idleCalls = 0;

    await _pumpApp(
      tester,
      onRequest: (path, params, cancelToken) async {
        if (path == ClassroomRepository.idlePath) {
          idleCalls++;
          if (idleCalls == 2) {
            cancelledToken = cancelToken;
            return secondQueryGate.future;
          }
        }
        return _defaultClassroomResponse(path, params);
      },
    );

    await tester.tap(find.text(_l10n.featureEntryClassrooms));
    await _settle(tester);
    expect(idleCalls, 1);

    await _tapScrollable(tester, find.text(_l10n.classroomQuickAfternoon));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    expect(idleCalls, 2);
    expect(cancelledToken, isNotNull);
    expect(cancelledToken!.isCancelled, isFalse);

    // 返回功能页，应立刻触发 setPageActive(false) 并取消在途请求。
    await tester.tap(
      find.byWidgetPredicate(
        (widget) =>
            widget is AppBarActionButton && widget.data.tooltip == _l10n.uiBack,
      ),
    );
    await _settle(tester);
    expect(cancelledToken!.isCancelled, isTrue);
  });

  testWidgets('借用申请页支持两步核对禁重入与 accepted / rejected / authRejected 分支', (
    tester,
  ) async {
    final submitGate = Completer<FeatureResponse>();
    var mode = 'accept';
    final harness = await _pumpApp(
      tester,
      onRequest: (path, params, _) async =>
          _defaultClassroomResponse(path, params),
      onSubmitBorrow: (payload, _) {
        if (mode == 'accept') {
          return submitGate.future;
        }
        if (mode == 'reject') {
          throw const BorrowRejectedException(reason: '该时段教室已被预约');
        }
        throw const BorrowRejectedException(authentication: true);
      },
    );

    // 进入空闲教室 -> 直接精确查询结果点「借用」进入借用申请页。
    await tester.tap(find.text(_l10n.featureEntryClassrooms));
    await _settle(tester);
    await _tapScrollable(tester, find.text(_l10n.classroomActionBorrow).first);
    await _settle(tester);

    expect(find.byType(BorrowApplicationView), findsOneWidget);
    expect(find.text('张老师'), findsOneWidget);
    expect(find.text('李老师'), findsOneWidget);
    expect(find.text(_l10n.borrowReviewersSelectedTemplate(2)), findsOneWidget);

    // 校验拦截非法手机号。
    final fields = find.byType(TextField);
    await tester.enterText(fields.at(0), '12345');
    await tester.enterText(fields.at(1), '社团宣讲');
    await _settle(tester);
    await _tapScrollable(tester, find.text(_l10n.borrowActionReview));
    await _settle(tester);
    expect(find.text(_l10n.borrowInvalidPhone), findsOneWidget);
    expect(find.byType(AlertDialog), findsNothing);

    // 填入合法字段并验证 rejected（带学校原因）。
    mode = 'reject';
    await tester.enterText(fields.at(0), '13800138000');
    await tester.enterText(fields.at(1), '社团宣讲');
    await tester.enterText(fields.at(2), '25');
    await _settle(tester);

    await _tapScrollable(tester, find.text(_l10n.borrowActionReview));
    await _settle(tester);
    expect(find.byType(AlertDialog), findsOneWidget);
    expect(find.text(_l10n.borrowConfirmTitle), findsOneWidget);
    expect(find.text('13800138000'), findsWidgets);
    expect(find.text('社团宣讲'), findsWidgets);
    expect(find.text('25'), findsWidgets);
    expect(find.text(_l10n.borrowConfirmTypeNonTeaching), findsOneWidget);
    expect(find.text(_l10n.borrowConfirmMultimediaNo), findsOneWidget);
    expect(find.text('张老师、李老师'), findsOneWidget);

    await tester.tap(find.text(_l10n.borrowConfirmSubmit));
    await _settle(tester);
    expect(find.text(_l10n.borrowRejectedTitle), findsOneWidget);
    expect(find.text('该时段教室已被预约'), findsOneWidget);
    expect(harness.controller.state.borrowSubmissionPending, isFalse);

    // 验证 authenticationRejected：提示会话失效并提供重新登录。
    mode = 'auth';
    await _tapScrollable(tester, find.text(_l10n.borrowActionReview));
    await _settle(tester);
    await tester.tap(find.text(_l10n.borrowConfirmSubmit));
    await _settle(tester);
    expect(find.text(_l10n.schoolErrorSessionExpired), findsOneWidget);
    expect(harness.controller.authFailureNotes, 1);
    await _tapScrollable(tester, find.text(_l10n.coreActionRelogin));
    expect(harness.controller.state.webLoginOpen, isTrue);

    // 模拟重新登录恢复会话后验证 accepted + 确认弹窗禁重入。
    harness.controller.emit(
      harness.controller.state.copyWith(
        authenticated: true,
        requiresLogin: false,
        webLoginOpen: false,
      ),
    );
    await _settle(tester);

    mode = 'accept';
    final submitsBefore = harness.controller.submitPayloads.length;
    await _tapScrollable(tester, find.text(_l10n.borrowActionReview));
    await _settle(tester);

    // 连续点击两次「确认并提交申请」，只能发出一次写请求。
    await tester.tap(find.text(_l10n.borrowConfirmSubmit));
    await tester.pump();
    await tester.tap(
      find.descendant(
        of: find.byType(AlertDialog),
        matching: find.widgetWithText(TextButton, _l10n.borrowSubmitting),
      ),
      warnIfMissed: false,
    );
    await tester.pump(const Duration(milliseconds: 50));
    expect(harness.controller.submitPayloads.length, submitsBefore + 1);

    submitGate.complete(FeatureResponse(const {'code': '1'}));
    await _settle(tester);

    expect(find.byType(AlertDialog), findsNothing);
    expect(find.text(_l10n.borrowOutcomeAccepted), findsOneWidget);
    expect(harness.controller.state.borrowSubmissionPending, isFalse);
    // 成功后「核对申请」置灰禁止重复提交，提供直达「我的借用」。
    final reviewFinder = find.widgetWithText(
      FilledButton,
      _l10n.borrowActionReview,
    );
    await _scrollTo(tester, reviewFinder);
    final reviewButton = tester.widget<FilledButton>(reviewFinder);
    expect(reviewButton.onPressed, isNull);
    await tester.drag(_verticalScrollView(), const Offset(0, 600));
    await _settle(tester);
    await _tapScrollable(tester, find.text(_l10n.borrowViewMyRecords));
    await _settle(tester);
    expect(find.byType(BorrowRecordsView), findsOneWidget);
  });

  testWidgets('借用申请页严守 D03：unconfirmed 建锁不重试，且须人工两步 confirmUnlock 后才允许重提', (
    tester,
  ) async {
    var shouldFailUnknown = true;
    final harness = await _pumpApp(
      tester,
      onRequest: (path, params, _) async =>
          _defaultClassroomResponse(path, params),
      onSubmitBorrow: (payload, _) async {
        if (shouldFailUnknown) {
          throw const BorrowSubmissionUnknownException();
        }
        return FeatureResponse(const {'code': '1'});
      },
    );

    await tester.tap(find.text(_l10n.featureEntryClassrooms));
    await _settle(tester);
    await _tapScrollable(tester, find.text(_l10n.classroomActionBorrow).first);
    await _settle(tester);

    final fields = find.byType(TextField);
    await tester.enterText(fields.at(0), '13800138000');
    await tester.enterText(fields.at(1), '模型比赛答辩');
    await _settle(tester);

    await _tapScrollable(tester, find.text(_l10n.borrowActionReview));
    await _settle(tester);
    await tester.tap(find.text(_l10n.borrowConfirmSubmit));
    await _settle(tester);

    // 严格单次发送、绝不自动重试；落盘锁与 AppState 均锁定；禁用「核对申请」。
    expect(harness.controller.submitPayloads, hasLength(1));
    expect(harness.controller.state.borrowSubmissionPending, isTrue);
    expect(await harness.store.borrows.pending('20260001'), isTrue);
    expect(find.text(_l10n.borrowPending), findsOneWidget);
    expect(find.text(_l10n.borrowSubmissionUnknown), findsOneWidget);
    final reviewFinder = find.widgetWithText(
      FilledButton,
      _l10n.borrowActionReview,
    );
    await _scrollTo(tester, reviewFinder);
    expect(tester.widget<FilledButton>(reviewFinder).onPressed, isNull);

    // 第一步解锁（armUnlock）：仍保持持久化锁，仍禁止提交，文案变为「确认无重复后重新提交」。
    await tester.drag(_verticalScrollView(), const Offset(0, 600));
    await _settle(tester);
    await _tapScrollable(tester, find.text(_l10n.borrowAllowResubmit));
    await _settle(tester);
    expect(await harness.store.borrows.pending('20260001'), isTrue);
    expect(find.text(_l10n.borrowConfirmUnlock), findsOneWidget);
    await _scrollTo(tester, reviewFinder);
    expect(tester.widget<FilledButton>(reviewFinder).onPressed, isNull);

    // 第二步确认解锁（confirmUnlock）：清锁并恢复提交能力。
    await tester.drag(_verticalScrollView(), const Offset(0, 600));
    await _settle(tester);
    await _tapScrollable(tester, find.text(_l10n.borrowConfirmUnlock));
    await _settle(tester);
    expect(await harness.store.borrows.pending('20260001'), isFalse);
    expect(harness.controller.state.borrowSubmissionPending, isFalse);
    expect(find.text(_l10n.borrowUnlockSucceeded), findsOneWidget);
    await _scrollTo(tester, reviewFinder);
    expect(tester.widget<FilledButton>(reviewFinder).onPressed, isNotNull);

    // 解锁后可以再次核对并提交成功。
    shouldFailUnknown = false;
    await _tapScrollable(tester, find.text(_l10n.borrowActionReview));
    await _settle(tester);
    await tester.tap(find.text(_l10n.borrowConfirmSubmit));
    await _settle(tester);
    expect(harness.controller.submitPayloads, hasLength(2));
    expect(find.text(_l10n.borrowOutcomeAccepted), findsOneWidget);
  });

  testWidgets('我的借用页支持审核状态锚定菜单筛选、本地搜索、详情浮层、失败保留旧结果与大字号无溢出', (tester) async {
    var staleFallback = false;
    final harness = await _pumpApp(
      tester,
      textScale: 1.5,
      onRequest: (path, params, _) async {
        if (path == ClassroomRepository.borrowRecordsPath && staleFallback) {
          return _defaultClassroomResponse(
            path,
            params,
            recordsMeta: ResponseMeta(
              cachedAt: _sampleTimestamp,
              refreshFailed: true,
            ),
          );
        }
        return _defaultClassroomResponse(path, params);
      },
    );

    await tester.tap(find.text(_l10n.featureEntryClassrooms));
    await _settle(tester);
    await tester.tap(find.text(_l10n.featureTabMyBorrowings));
    await _settle(tester);

    expect(find.byType(SearchField), findsNothing);
    expect(find.text('算法协会例会'), findsOneWidget);
    expect(find.text('英语角活动'), findsOneWidget);
    expect(find.text('班会'), findsOneWidget);
    expect(find.text(_l10n.borrowRecordsCountTemplate(3, 3)), findsOneWidget);

    // 锚定菜单按「审核通过」筛选。
    await tester.tap(find.text(_l10n.borrowRecordsStatusFilter));
    await _settle(tester);
    expect(find.byType(PopupMenu), findsOneWidget);
    await tester.tap(
      find.descendant(of: find.byType(PopupMenu), matching: find.text('审核通过')),
    );
    await _settle(tester);
    expect(find.text('英语角活动'), findsOneWidget);
    expect(find.text('算法协会例会'), findsNothing);
    expect(find.text(_l10n.borrowRecordsCountTemplate(1, 3)), findsOneWidget);

    // 锚定菜单筛选缺状态记录。
    await tester.tap(find.text(_l10n.borrowRecordsStatusFilter));
    await _settle(tester);
    await tester.tap(
      find.descendant(
        of: find.byType(PopupMenu),
        matching: find.text(_l10n.borrowRecordsStatusMissing),
      ),
    );
    await _settle(tester);
    expect(find.text('班会'), findsOneWidget);
    expect(find.text('英语角活动'), findsNothing);

    // 标题栏胶囊搜索无匹配时显示「清除筛选」按钮，点击恢复全部。
    final requestsBeforeSearch = harness.controller.requests.length;
    await _openBarSearch(tester);
    await tester.enterText(find.byType(SearchField), '不存在的关键字');
    await _settle(tester);
    expect(harness.controller.requests.length, requestsBeforeSearch);
    expect(find.text(_l10n.borrowRecordsSearchEmpty), findsOneWidget);

    await _tapScrollable(tester, find.text(_l10n.borrowRecordsClearFilters));
    await _settle(tester);
    expect(find.text(_l10n.borrowRecordsCountTemplate(3, 3)), findsOneWidget);

    // 按备注搜索并点击查看借用详情 sheet。
    await _openBarSearch(tester);
    await tester.enterText(find.byType(SearchField), '社团内部');
    await _settle(tester);
    expect(find.text('算法协会例会'), findsOneWidget);
    expect(find.text('英语角活动'), findsNothing);

    await tester.tap(find.text('算法协会例会'));
    await _settle(tester);
    final detailSheet = find.byWidgetPredicate(
      (widget) =>
          widget is PageScaffold &&
          widget.title == _l10n.borrowRecordsDetailTitle,
    );
    expect(detailSheet, findsOneWidget);
    for (final expected in [
      _l10n.borrowFieldReason,
      _l10n.borrowRecordsStatusFilter,
      _l10n.borrowRecordsFieldWeek,
      _l10n.borrowRecordsFieldDay,
      _l10n.borrowRecordsFieldNode,
      _l10n.classroomFieldCampus,
      _l10n.classroomFieldBuilding,
      _l10n.borrowRecordsFieldRoom,
      _l10n.borrowRecordsFieldCapacity,
      _l10n.borrowRecordsFieldRemarks,
      _l10n.borrowFieldPhone,
      '社团内部讨论',
      '13800138000',
    ]) {
      expect(
        find.descendant(of: detailSheet, matching: find.text(expected)),
        findsWidgets,
      );
    }
    await tester.binding.handlePopRoute();
    await _settle(tester);
    await _closeBarSearch(tester);

    // 刷新失败回退缓存时保留上次记录并展示错误卡与缓存时间。
    staleFallback = true;
    await tester.tap(
      find.byWidgetPredicate(
        (widget) =>
            widget is AppBarActionButton &&
            widget.data.tooltip == _l10n.borrowRecordsSyncAction,
      ),
    );
    await _settle(tester);
    expect(find.text('算法协会例会'), findsOneWidget);
    expect(find.text(_l10n.classroomRecordsStale), findsOneWidget);
    expect(find.text(_l10n.featureFailedKeepPrevious), findsOneWidget);
    expect(find.textContaining('2026/10/14 14:51'), findsWidgets);
    expect(tester.takeException(), isNull);
  });

  testWidgets('空闲教室页日期选择浮层可选择明天并应用，起始截止节次可选且可重拉失败审批人', (tester) async {
    var failReviewersOnce = true;
    final harness = await _pumpApp(
      tester,
      onRequest: (path, params, _) async {
        if (path == BorrowProtocol.reviewersPath && failReviewersOnce) {
          throw const SchoolNetworkException();
        }
        return _defaultClassroomResponse(path, params);
      },
    );

    await tester.tap(find.text(_l10n.featureEntryClassrooms));
    await _settle(tester);

    // 打开日期选择浮层，选择「明天」并点击「使用此日期」。
    final tomorrow = WeekDate.today().addDays(1);
    await tester.tap(
      find.bySemanticsLabel(RegExp('^${_l10n.classroomDateLabel}')),
    );
    await _settle(tester);
    expect(find.text(_l10n.classroomDateSelectTitle), findsOneWidget);
    await tester.tap(find.text(_l10n.classroomDateTomorrow));
    await _settle(tester);
    await tester.tap(find.text(_l10n.classroomDateConfirm));
    await _settle(tester);

    expect(
      find.bySemanticsLabel('${_l10n.classroomDateLabel} ${tomorrow.date}'),
      findsOneWidget,
    );
    expect(find.text(_l10n.classroomDraftModifiedHint), findsOneWidget);

    // 点查询后验证发出明天日期。
    await _tapScrollable(tester, find.text(_l10n.classroomQueryAction));
    await _settle(tester);
    final lastIdle = harness.controller.requests.lastWhere(
      (entry) => entry.$1 == ClassroomRepository.idlePath,
    );
    expect(lastIdle.$2['date'], tomorrow.date);

    // 进入借用申请页：审批人首次失败，点击重新同步后恢复并默认全选。
    await _tapScrollable(tester, find.text(_l10n.classroomActionBorrow).first);
    await _settle(tester);
    expect(find.text(_l10n.schoolErrorNetwork), findsOneWidget);

    failReviewersOnce = false;
    await _tapScrollable(tester, find.text(_l10n.featureRetrySync));
    await _settle(tester);
    expect(find.text('张老师'), findsOneWidget);
    expect(find.text('李老师'), findsOneWidget);
    expect(find.text(_l10n.borrowReviewersSelectedTemplate(2)), findsOneWidget);
  });

  testWidgets('借用申请页启动即检出已有持久化未确认锁，解锁前禁止提交', (tester) async {
    await _pumpApp(
      tester,
      state: const AppState(
        restoring: false,
        authenticated: true,
        account: '20260001',
        borrowSubmissionPending: true,
      ),
      prepareStore: (store) async {
        await store.borrows.begin(
          '20260001',
          _sampleTimestamp,
          isCurrent: () => true,
        );
      },
      onRequest: (path, params, _) async =>
          _defaultClassroomResponse(path, params),
    );

    await tester.tap(find.text(_l10n.featureEntryClassrooms));
    await _settle(tester);
    await _tapScrollable(tester, find.text(_l10n.classroomActionBorrow).first);
    await _settle(tester);

    expect(find.text(_l10n.borrowPending), findsOneWidget);
    expect(find.text(_l10n.borrowAllowResubmit), findsOneWidget);
    final reviewFinder = find.widgetWithText(
      FilledButton,
      _l10n.borrowActionReview,
    );
    await _scrollTo(tester, reviewFinder);
    expect(tester.widget<FilledButton>(reviewFinder).onPressed, isNull);
  });

  testWidgets('我的借用按语义上色审核状态，自带单位的周次不重复拼接', (tester) async {
    await _pumpApp(
      tester,
      onRequest: (path, params, _) async => _defaultClassroomResponse(
        path,
        params,
        records: const [
          {
            'courseName': '算法协会例会',
            'weekly': '第6周',
            'dayweek': '星期三',
            'node': '第3-4节',
            'campus': '东校区',
            'tchBuilding': '东一教学楼',
            'jsmc': '101室',
            'classroomCapacity': '60',
            'state': '待审核',
            'remarks': '',
            'phone': '',
          },
          {
            'courseName': '英语角活动',
            'weekly': '7',
            'dayweek': '周五',
            'node': '7-8',
            'campus': '东校区',
            'tchBuilding': '东一教学楼',
            'jsmc': '102室',
            'classroomCapacity': '40',
            'state': '审核通过',
            'remarks': '',
            'phone': '',
          },
          {
            'courseName': '辩论赛',
            'weekly': '8',
            'dayweek': '一',
            'node': '1-2',
            'campus': '东校区',
            'tchBuilding': '东一教学楼',
            'jsmc': '103室',
            'classroomCapacity': '30',
            'state': '未通过',
            'remarks': '',
            'phone': '',
          },
          {
            'courseName': '已归档活动',
            'weekly': '9',
            'dayweek': '二',
            'node': '5-6',
            'campus': '东校区',
            'tchBuilding': '东一教学楼',
            'jsmc': '104室',
            'classroomCapacity': '20',
            'state': '已归档',
            'remarks': '',
            'phone': '',
          },
        ],
      ),
    );

    await tester.tap(find.text(_l10n.featureEntryClassrooms));
    await _settle(tester);
    await tester.tap(find.text(_l10n.featureTabMyBorrowings));
    await _settle(tester);

    expect(
      find.text(_l10n.borrowRecordsScheduleTemplate('6', '三', '3-4')),
      findsOneWidget,
    );
    expect(
      find.text(_l10n.borrowRecordsScheduleTemplate('7', '五', '7-8')),
      findsOneWidget,
    );

    final scheme = tester.element(find.text('待审核')).colorScheme;
    final expected = <String, Color>{
      '待审核': scheme.warning,
      '审核通过': scheme.success,
      '未通过': scheme.error,
      '已归档': scheme.onSurfaceVariant,
    };
    for (final entry in expected.entries) {
      final finder = find.text(entry.key);
      expect(finder, findsOneWidget);
      expect(tester.widget<Text>(finder).style?.color, entry.value);
    }
  });

  testWidgets('借用申请页换号清空表单、关闭核对弹窗并丢弃过期结果', (tester) async {
    final submitGate = Completer<FeatureResponse>();
    final harness = await _pumpApp(
      tester,
      onRequest: (path, params, _) async =>
          _defaultClassroomResponse(path, params),
      onSubmitBorrow: (payload, _) => submitGate.future,
    );

    await tester.tap(find.text(_l10n.featureEntryClassrooms));
    await _settle(tester);
    await _tapScrollable(tester, find.text(_l10n.classroomActionBorrow).first);
    await _settle(tester);
    expect(find.byType(BorrowApplicationView), findsOneWidget);

    final fields = find.byType(TextField);
    await tester.enterText(fields.at(0), '13800138000');
    await tester.enterText(fields.at(1), '社团宣讲');
    await tester.enterText(fields.at(2), '25');
    await _settle(tester);
    await _tapScrollable(tester, find.text('李老师'));
    await _settle(tester);
    expect(find.text(_l10n.borrowReviewersSelectedTemplate(1)), findsOneWidget);

    await _tapScrollable(tester, find.text(_l10n.borrowActionReview));
    await _settle(tester);
    expect(find.byType(AlertDialog), findsOneWidget);

    // 核对弹窗开着时换号：弹窗立即关闭，表单与审批人回到新账号的初始状态。
    harness.controller.emit(
      harness.controller.state.copyWith(account: '20260002'),
    );
    await _settle(tester);
    expect(find.byType(AlertDialog), findsNothing);
    expect(find.text(_l10n.borrowConfirmTitle), findsNothing);
    for (var index = 0; index < 3; index++) {
      expect(
        tester
            .widget<TextField>(find.byType(TextField).at(index))
            .controller!
            .text,
        isEmpty,
      );
    }
    expect(find.text(_l10n.borrowReviewersSelectedTemplate(2)), findsOneWidget);
    expect(harness.controller.submitPayloads, isEmpty);

    // 新账号可以重新填写；提交在途时再换号，弹窗与晚到结果都丢弃。
    await tester.enterText(find.byType(TextField).at(0), '13900139000');
    await tester.enterText(find.byType(TextField).at(1), '新账号申请');
    await _settle(tester);
    await _tapScrollable(tester, find.text(_l10n.borrowActionReview));
    await _settle(tester);
    await tester.tap(find.text(_l10n.borrowConfirmSubmit));
    await _settle(tester);
    expect(harness.controller.submitPayloads, hasLength(1));

    harness.controller.emit(
      harness.controller.state.copyWith(account: '20260003'),
    );
    await _settle(tester);
    submitGate.complete(FeatureResponse(const {'code': '1'}));
    await _settle(tester);
    expect(find.byType(AlertDialog), findsNothing);
    expect(find.text(_l10n.borrowOutcomeAccepted), findsNothing);
    expect(find.text(_l10n.borrowRejectedTitle), findsNothing);
    expect(find.text(_l10n.borrowSubmissionUnknown), findsNothing);
    await _scrollTo(
      tester,
      find.text(_l10n.borrowReviewersSelectedTemplate(2)),
    );
    expect(find.text(_l10n.borrowReviewersSelectedTemplate(2)), findsOneWidget);
  });

  testWidgets('核对弹窗同帧连点「确认并提交」只发出一次写请求', (tester) async {
    final submitGate = Completer<FeatureResponse>();
    final harness = await _pumpApp(
      tester,
      onRequest: (path, params, _) async =>
          _defaultClassroomResponse(path, params),
      onSubmitBorrow: (payload, _) => submitGate.future,
    );

    await tester.tap(find.text(_l10n.featureEntryClassrooms));
    await _settle(tester);
    await _tapScrollable(tester, find.text(_l10n.classroomActionBorrow).first);
    await _settle(tester);
    final fields = find.byType(TextField);
    await tester.enterText(fields.at(0), '13800138000');
    await tester.enterText(fields.at(1), '同帧连点验证');
    await _settle(tester);
    await _tapScrollable(tester, find.text(_l10n.borrowActionReview));
    await _settle(tester);

    // 不 pump 第二下：按钮文案未变，靠 _started 同步闸拦住。
    await tester.tap(find.text(_l10n.borrowConfirmSubmit));
    await tester.tap(find.text(_l10n.borrowConfirmSubmit));
    await _settle(tester);
    expect(harness.controller.submitPayloads, hasLength(1));

    submitGate.complete(FeatureResponse(const {'code': '1'}));
    await _settle(tester);
    expect(find.text(_l10n.borrowOutcomeAccepted), findsOneWidget);
  });

  testWidgets('1.5 倍字号下核对弹窗可滚动且提交按钮可用', (tester) async {
    await _pumpApp(
      tester,
      textScale: 1.5,
      size: const Size(390, 620),
      onRequest: (path, params, _) async =>
          _defaultClassroomResponse(path, params),
    );

    await tester.ensureVisible(find.text(_l10n.featureEntryClassrooms));
    await tester.pumpAndSettle();
    await tester.tap(find.text(_l10n.featureEntryClassrooms));
    await _settle(tester);
    // 放大字号后教室列表本身也不能溢出（日期行需收窄）。
    expect(tester.takeException(), isNull);

    await _tapAfterScroll(tester, find.text(_l10n.classroomActionBorrow));
    await _settle(tester);
    expect(find.byType(BorrowApplicationView), findsOneWidget);

    await _tapAfterScroll(tester, find.text(_l10n.borrowFieldPhone));
    final fields = find.byType(TextField);
    await tester.enterText(fields.at(0), '13800138000');
    await tester.enterText(fields.at(1), '大字体验证');
    await _settle(tester);
    await _tapAfterScroll(tester, find.text(_l10n.borrowActionReview));
    await _settle(tester);

    expect(find.byType(AlertDialog), findsOneWidget);
    expect(tester.takeException(), isNull);
    final scrollable = find.descendant(
      of: find.byType(AlertDialog),
      matching: find.byType(Scrollable),
    );
    expect(scrollable, findsOneWidget);
    final position = tester.state<ScrollableState>(scrollable).position;
    expect(position.maxScrollExtent, greaterThan(0));
    position.jumpTo(position.maxScrollExtent);
    await tester.pump();
    expect(tester.takeException(), isNull);

    await tester.tap(find.text(_l10n.borrowConfirmSubmit));
    await _settle(tester);
    expect(find.text(_l10n.borrowOutcomeAccepted), findsOneWidget);
  });

  testWidgets('已应用日期在过去时禁用借用入口', (tester) async {
    final harness = await _pumpApp(
      tester,
      onRequest: (path, params, _) async =>
          _defaultClassroomResponse(path, params),
    );

    await tester.tap(find.text(_l10n.featureEntryClassrooms));
    await _settle(tester);

    final past = WeekDate.today().addDays(-3);
    final container = ProviderScope.containerOf(
      tester.element(find.byType(ClassroomQueryView)),
    );
    final controller = await container.read(
      classroomQueryControllerProvider.future,
    );
    controller.selectDate(past);
    await _settle(tester);
    await _tapScrollable(tester, find.text(_l10n.classroomQueryAction));
    await _settle(tester);

    final lastIdle = harness.controller.requests.lastWhere(
      (entry) => entry.$1 == ClassroomRepository.idlePath,
    );
    expect(lastIdle.$2['date'], past.date);
    final borrowButtons = tester
        .widgetList<FilledButton>(
          find.widgetWithText(FilledButton, _l10n.classroomActionBorrow),
        )
        .toList();
    expect(borrowButtons, hasLength(2));
    for (final button in borrowButtons) {
      expect(button.onPressed, isNull);
    }
  });

  for (final reduced in [false, true]) {
    testWidgets('空闲教室底部胶囊滑动统一 250ms + easeOutCubic（减少动画 $reduced）', (
      tester,
    ) async {
      tester.platformDispatcher.accessibilityFeaturesTestValue =
          FakeAccessibilityFeatures(disableAnimations: reduced);
      addTearDown(
        tester.platformDispatcher.clearAccessibilityFeaturesTestValue,
      );
      await _pumpApp(
        tester,
        onRequest: (path, params, _) async =>
            _defaultClassroomResponse(path, params),
      );

      await tester.tap(find.text(_l10n.featureEntryClassrooms));
      await _settle(tester);

      final expected = reduced
          ? Duration.zero
          : const Duration(milliseconds: 250);
      void expectUnifiedSlide() {
        final slide = find.byType(TweenAnimationBuilder<Rect?>);
        expect(slide, findsOneWidget);
        final animated = tester.widget<TweenAnimationBuilder<Rect?>>(slide);
        expect(animated.duration, expected);
        expect(animated.curve, Curves.easeOutCubic);
      }

      expectUnifiedSlide();

      // 底栏所在的 `PageScaffold` 带 `_tab` 键，切 Tab 会重建整棵子树；底栏靠稳定键
      // 保留元素，这里只锁定统一时长口径，跨 Tab 的位置保留与中间帧由下一条用例覆盖。
      await tester.tap(find.text(_l10n.featureTabMyBorrowings));
      await _settle(tester);

      expectUnifiedSlide();
      expect(find.byType(BorrowRecordsTabBody), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  for (final reduced in [false, true]) {
    testWidgets('空闲教室底栏胶囊跨 Tab 保留位置并播放中间帧（减少动画 $reduced）', (tester) async {
      tester.platformDispatcher.accessibilityFeaturesTestValue =
          FakeAccessibilityFeatures(disableAnimations: reduced);
      addTearDown(
        tester.platformDispatcher.clearAccessibilityFeaturesTestValue,
      );
      await _pumpApp(
        tester,
        onRequest: (path, params, _) async =>
            _defaultClassroomResponse(path, params),
      );

      await tester.tap(find.text(_l10n.featureEntryClassrooms));
      await _settle(tester);

      Finder indicator() => find.descendant(
        of: find.byType(TweenAnimationBuilder<Rect?>),
        matching: find.byType(DecoratedBox),
      );
      double centerX() => tester.getCenter(indicator()).dx;

      final startX = centerX();
      await tester.tap(find.text(_l10n.featureTabMyBorrowings));
      await tester.pump();
      final firstFrameX = centerX();
      await tester.pump(const Duration(milliseconds: 100));
      final midX = centerX();
      await tester.pump(const Duration(milliseconds: 200));
      final settledX = centerX();

      expect(settledX, greaterThan(startX + 1));
      if (reduced) {
        // 减少动画：切 Tab 当帧即落到目标分段。
        expect(firstFrameX, closeTo(settledX, 0.5));
        expect(midX, closeTo(settledX, 0.5));
      } else {
        // 正常模式：首帧仍在旧位置，中途位于两端之间，250ms 后落到终点。
        expect(firstFrameX, closeTo(startX, 0.5));
        expect(midX, greaterThan(startX + 1));
        expect(midX, lessThan(settledX - 1));
      }

      await _settle(tester);
      expect(find.byType(BorrowRecordsTabBody), findsOneWidget);
      expect(centerX(), closeTo(settledX, 0.5));
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('空闲教室卡片去重学校与校区前缀，并支持节次浮层选择', (tester) async {
    final harness = await _pumpApp(
      tester,
      onRequest: (path, params, _) async {
        if (path == ClassroomRepository.idlePath) {
          return FeatureResponse(const {
            'code': 1,
            'data': [
              {
                'teachingBuildingName': '湖南应用技术学院西校区-西校区21A栋教学楼',
                'classroomList': [
                  {
                    'classroomId': 'room-401',
                    'classroomname': '西21A栋401',
                    'classroomnumber': '2121401',
                    'seatnumber': '50',
                    'testseatnumber': '25',
                    'xqmc': '湖南应用技术学院西校区',
                  },
                ],
              },
            ],
          });
        }
        return _defaultClassroomResponse(path, params);
      },
    );

    await tester.tap(find.text(_l10n.featureEntryClassrooms));
    await _settle(tester);

    expect(find.text('西21A栋401'), findsOneWidget);
    expect(find.text('西校区 · 21A栋教学楼 · 50 座 · 编号：2121401'), findsOneWidget);

    // 点节次胶囊弹出节次选择浮层，选择 03 到 04 节后查询。
    await tester.tap(find.text('第 1–1 节'));
    await _settle(tester);
    final periodSheet = find.byWidgetPredicate(
      (widget) =>
          widget is PageScaffold && widget.title == _l10n.classroomDraftSection,
    );
    expect(periodSheet, findsOneWidget);
    await tester.tap(
      find.descendant(of: periodSheet, matching: find.text('03')).first,
    );
    await _settle(tester);
    await tester.tap(
      find.descendant(of: periodSheet, matching: find.text('04')).last,
    );
    await _settle(tester);
    await tester.tap(find.text(_l10n.actionConfirm));
    await _settle(tester);
    expect(find.text('第 3–4 节'), findsOneWidget);
    expect(find.text(_l10n.classroomDraftModifiedHint), findsOneWidget);

    await tester.tap(find.text(_l10n.classroomQueryAction));
    await _settle(tester);
    final lastIdle = harness.controller.requests.lastWhere(
      (entry) => entry.$1 == ClassroomRepository.idlePath,
    );
    expect(lastIdle.$2['nodeId'], '34');
  });
}
