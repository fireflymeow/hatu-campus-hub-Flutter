import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:drift/native.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hatucampushub/app/app.dart';
import 'package:hatucampushub/app/appearance_preferences.dart';
import 'package:hatucampushub/data/ai/ai_assistant_controller.dart';
import 'package:hatucampushub/data/ai/ai_assistant_models.dart';
import 'package:hatucampushub/data/ai/ai_assistant_store.dart';
import 'package:hatucampushub/data/ai/ai_client.dart';
import 'package:hatucampushub/data/ai/ai_conversation_models.dart';
import 'package:hatucampushub/data/ai/ai_models.dart';
import 'package:hatucampushub/data/ai/ai_providers.dart';
import 'package:hatucampushub/data/ai/ai_today_pulse_provider.dart';
import 'package:hatucampushub/data/app/app_controller.dart';
import 'package:hatucampushub/data/app/app_providers.dart';
import 'package:hatucampushub/data/app/app_state.dart';
import 'package:hatucampushub/data/app/app_store.dart';
import 'package:hatucampushub/data/chaoxing/chaoxing_controller.dart';
import 'package:hatucampushub/data/core/course.dart';
import 'package:hatucampushub/data/core/feature_cache.dart';
import 'package:hatucampushub/data/core/feature_response.dart';
import 'package:hatucampushub/data/core/native_bridge.dart';
import 'package:hatucampushub/data/core/response_meta.dart';
import 'package:hatucampushub/data/core/school_cache_database.dart';
import 'package:hatucampushub/data/core/student_profile.dart';
import 'package:hatucampushub/data/core/week_date.dart';
import 'package:hatucampushub/data/core/week_timetable.dart';
import 'package:hatucampushub/data/homework/homework_providers.dart';
import 'package:hatucampushub/data/ityxb/ityxb_controller.dart';
import 'package:hatucampushub/data/notice/notice_provider.dart';
import 'package:hatucampushub/data/reminder/reminder_controller.dart';
import 'package:hatucampushub/data/reminder/reminder_identity.dart';
import 'package:hatucampushub/data/reminder/reminder_providers.dart';
import 'package:hatucampushub/data/schedule/schedule_controller.dart';
import 'package:hatucampushub/data/schedule/schedule_models.dart';
import 'package:hatucampushub/data/schedule/schedule_provider.dart';
import 'package:hatucampushub/data/timetable/timetable_preferences.dart';
import 'package:hatucampushub/l10n/l10n.dart';
import 'package:hatucampushub/ui/icons/icons.dart';
import 'package:hatucampushub/ui/shell/destination.dart';
import 'package:hatucampushub/ui/shell/homework_badge.dart';
import 'package:hatucampushub/ui/shell/navigation_state.dart';
import 'package:hatucampushub/views/ai/ai_chat_timeline.dart';
import 'package:hatucampushub/views/ai/ai_document_tile.dart';
import 'package:hatucampushub/views/ai/ai_minus_one_dashboard.dart';
import 'package:hatucampushub/views/ai/ai_persona_avatar.dart';
import 'package:hatucampushub/views/features/classroom_query_view.dart';
import 'package:hatucampushub/views/schedule/schedule_ai_import_view.dart';
import 'package:hatucampushub/views/settings/ai_settings_view.dart';
import 'package:prism_ui/prism_ui.dart' as prism;

import 'data/homework/homework_fakes.dart';
import 'helpers/official_plugin_suites.dart';

class _TestAppController implements AppController {
  _TestAppController(this._state);

  final AppState _state;
  final _changes = StreamController<AppState>.broadcast();

  @override
  AppState get state => _state;

  @override
  Stream<AppState> get changes => _changes.stream;

  @override
  int get featureGeneration => 0;

  @override
  bool get accountTransitioning => false;

  @override
  ReminderController? get reminders => null;

  @override
  Future<FeatureResponse?> cachedFeature(
    String path,
    Map<String, String> params, {
    required ValidateFeature validate,
  }) async => null;

  @override
  Future<FeatureResponse> requestFeature(
    String path,
    Map<String, String> params, {
    required ValidateFeature validate,
    CancelToken? cancelToken,
    bool allowFallback = true,
  }) async {
    return FeatureResponse(
      const {'data': []},
      meta: const ResponseMeta(
        cachedAt: 0,
        authenticationFailed: false,
        refreshFailed: false,
      ),
    );
  }

  Future<void> close() => _changes.close();

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _TestTimetableView extends TimetableViewPreference {
  @override
  Future<TimetableView> build() async => TimetableView.weekGrid;
}

class _TestUnreadNoticeNotifier extends NoticeUnreadBadgeNotifier {
  @override
  NoticeUnreadBadgeState build() =>
      const NoticeUnreadBadgeState(unseenCount: 3);
}

ResponseBody _sseTextResponse(String text) {
  final sse = [
    'data: {"choices":[{"delta":{"content":${jsonEncode(text)}},"finish_reason":"stop"}]}\n\n',
    'data: [DONE]\n\n',
  ].join();
  return ResponseBody(
    Stream<Uint8List>.value(Uint8List.fromList(utf8.encode(sse))),
    200,
    headers: const {
      Headers.contentTypeHeader: ['text/event-stream; charset=utf-8'],
    },
  );
}

List<String> _collectSemanticsLabels(WidgetTester tester) {
  final root = tester
      .renderObject(find.byType(HatuApp))
      .owner
      ?.semanticsOwner
      ?.rootSemanticsNode;
  final labels = <String>[];
  void visit(SemanticsNode node) {
    if (!node.isMergedIntoParent && !node.isInvisible) {
      final label = node.label.trim();
      if (label.isNotEmpty) {
        labels.add(label);
      }
    }
    node.visitChildren((child) {
      visit(child);
      return true;
    });
  }

  if (root != null) {
    visit(root);
  }
  return labels;
}

Future<void> _settle(WidgetTester tester, [int steps = 10]) async {
  for (var i = 0; i < steps; i++) {
    await tester.pump(const Duration(milliseconds: 60));
  }
}

/// 半屏为简报态，对话需从简报进入全屏对话页。
Future<void> _openChat(WidgetTester tester) async {
  final orb = find.byKey(const ValueKey('ai_standalone_orb_button'));
  final l10n = tester.element(orb).l10n;
  await tester.tap(orb);
  await _settle(tester, 8);
  await tester.tap(find.byTooltip(l10n.aiHubExpandFullscreenTooltip));
  await _settle(tester);
  await tester.tap(find.text(l10n.aiHubChatViewLabel));
  await _settle(tester);
}

Future<void> _drainToasts(WidgetTester tester) async {
  await tester.pump(const Duration(seconds: 4));
  await _settle(tester, 4);
}

Future<
  ({
    AppStore store,
    SchoolCacheDatabase db,
    MemorySecrets secrets,
    AiAssistantStore aiStore,
    ScheduleController scheduleController,
    List<RequestOptions> aiRequests,
  })
>
_mountHatuApp(
  WidgetTester tester, {
  required Size size,
  NavigationBarStyle navStyle = NavigationBarStyle.floating,
  AiChatSession? seededSession,
  Future<void> Function(AppStore store, AiAssistantStore aiStore)? beforeMount,
  String Function(RequestOptions request)? aiResponseBuilder,
  ResponseBody? streamingResponse,
  bool configureAi = true,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);

  final db = SchoolCacheDatabase(NativeDatabase.memory());
  final store = AppStore(db);
  final secrets = MemorySecrets();
  final aiStore = AiAssistantStore(store);

  await store.writeDevicePreference(
    'appearance',
    AppearanceSettings(navigationBarStyle: navStyle).toStored(),
  );
  if (seededSession != null) {
    await aiStore.saveSession(seededSession);
  }
  if (beforeMount != null) {
    await beforeMount(store, aiStore);
  }

  final now = DateTime(2026, 11, 27, 9, 15);
  final today = WeekDate.today(now);
  final aiRequests = <RequestOptions>[];
  final adapter = FixtureAdapter((request) {
    aiRequests.add(request);
    if (streamingResponse != null) return streamingResponse;
    final reply = aiResponseBuilder?.call(request) ?? '收到，明天上午第一节是软件体系结构。';
    return _sseTextResponse(reply);
  });

  final appState = AppState(
    authenticated: true,
    restoring: false,
    account: 'stu_ui_01',
    semesterId: '2026-2027-1',
    currentWeek: 8,
    selectedWeek: 8,
    availableWeeks: const [8],
    profile: const StudentProfile(
      name: '陈同学',
      account: 'stu_ui_01',
      department: '信息学院',
    ),
    timetables: {
      8: WeekTimetable(
        semesterId: '2026-2027-1',
        week: 8,
        currentWeek: 8,
        maxWeek: 20,
        dates: [today],
        periods: const [1, 2, 3, 4],
        courses: [
          Course(
            id: 'ui_c1',
            courseId: 'CS401',
            name: '软件体系结构',
            teacher: '陈老师',
            location: '1-203',
            dayOfWeek: today.dayOfWeek,
            periods: const [1, 2],
            startTime: '08:30',
            endTime: '10:05',
            teachingWeeks: '1-16',
            weekNumbers: const [8],
          ),
        ],
        syncedAt: 0,
      ),
    },
  );

  final appController = _TestAppController(appState);
  final scheduleController = ScheduleController(
    ScheduleOwner.fromAccount(appState.account),
    store.schedules,
    (_, _) async => (tasks: const <ScheduleTask>[], raw: ''),
    current: () => true,
  );
  await scheduleController.load();

  final chaoxing = ChaoxingController(storage: MemorySecrets());
  final ityxb = ItyxbController(storage: MemorySecrets());

  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        appStoreProvider.overrideWith((_) async => store),
        appControllerProvider.overrideWith((_) async => appController),
        timetableViewPreferenceProvider.overrideWith(_TestTimetableView.new),
        scheduleControllerProvider.overrideWith(
          (_) async => scheduleController,
        ),
        scheduleAiConfiguredProvider.overrideWith((_) async => true),
        chaoxingControllerProvider.overrideWith((_) => chaoxing),
        ityxbControllerProvider.overrideWith((_) => ityxb),
        reminderPermissionGuideProvider.overrideWith((_) async => false),
        aiSecretStorageProvider.overrideWithValue(secrets),
        aiAssistantStoreProvider.overrideWith((_) async => aiStore),
        aiAssistantClockProvider.overrideWithValue(() => now),
        aiPulseClockProvider.overrideWithValue(() => now),
        aiClientProvider.overrideWithValue(AiClient(adapter: adapter)),
        noticeUnreadBadgeProvider.overrideWith(_TestUnreadNoticeNotifier.new),
      ],
      child: const HatuApp(),
    ),
  );
  addTearDown(() async {
    scheduleController.dispose();
    await appController.close();
    await db.close();
  });

  await _settle(tester, 14);

  final orbFinder = find.byKey(const ValueKey('ai_standalone_orb_button'));
  final container = ProviderScope.containerOf(tester.element(orbFinder));
  await container.read(aiAssistantControllerProvider.future);
  if (configureAi) {
    await container
        .read(aiSettingsProvider.notifier)
        .saveProviderWithModels(
          const AiProviderConfig(
            id: 'ui_provider',
            name: 'UI Mock Provider',
            protocol: AiProtocol.chatCompletions,
            baseUrl: 'https://ai.example.test/v1',
            models: [
              AiModelConfig(
                id: 'ui-model',
                displayName: 'DeepSeek R1 Preview',
                providerId: 'ui_provider',
              ),
            ],
          ),
          'ui-test-key',
        );
  }
  await _settle(tester, 6);

  return (
    store: store,
    db: db,
    secrets: secrets,
    aiStore: aiStore,
    scheduleController: scheduleController,
    aiRequests: aiRequests,
  );
}

void main() {
  final l10n = lookupAppLocalizations(const Locale('zh'));

  testWidgets('从历史对话新建会话并保留原会话', (tester) async {
    final previous = AiChatSession(
      id: 'previous-chat',
      title: '之前的对话',
      personaId: AiPersona.defaultPersonaId,
      createdAt: 1,
      updatedAt: 1,
      messages: [
        AiChatTurnMessage(
          id: 'previous-message',
          role: AiConversationRole.user,
          text: '之前的消息',
          createdAt: 1,
        ),
      ],
    );
    final env = await _mountHatuApp(
      tester,
      size: const Size(390, 844),
      seededSession: previous,
    );
    final orb = find.byKey(const ValueKey('ai_standalone_orb_button'));
    final container = ProviderScope.containerOf(tester.element(orb));
    AiAssistantState current() =>
        container.read(aiAssistantControllerProvider).requireValue;
    await tester.tap(orb);
    await _settle(tester);

    expect(current().currentSession.id, previous.id);
    await tester.tap(find.byKey(const ValueKey('ai_sessions_button')));
    await _settle(tester);
    expect(container.read(aiOverlayControllerProvider).isFullScreen, isTrue);
    expect(find.text(l10n.aiHubSessionsSheetTitle), findsOneWidget);
    await tester.tap(find.byTooltip(l10n.aiHubNewChatTooltip).last);
    await _settle(tester);
    expect(current().currentSession.id, isNot(previous.id));
    expect(current().messages, isEmpty);
    expect(find.byType(AiChatTimeline), findsOneWidget);
    expect(await env.aiStore.readSession(previous.id), previous);
    expect(tester.takeException(), isNull);
  });

  testWidgets('窄屏输入区切换模型和思考强度，下一条消息使用更新后的强度', (tester) async {
    final env = await _mountHatuApp(tester, size: const Size(320, 768));
    final orb = find.byKey(const ValueKey('ai_standalone_orb_button'));
    final container = ProviderScope.containerOf(tester.element(orb));
    final settings = container.read(aiSettingsProvider.notifier);
    final initial = container.read(aiSettingsProvider).requireValue;
    final provider = initial.activeProvider!;
    await settings.upsertModel(
      provider.id,
      initial.activeModel!.copyWith(reasoningEffort: AiReasoningEffort.medium),
    );
    await settings.upsertModel(
      provider.id,
      AiModelConfig(
        id: 'plain-model',
        displayName: 'Plain Model',
        providerId: provider.id,
      ),
    );
    await _openChat(tester);

    final input = find.byType(prism.TextField).last;
    final plus = find.byTooltip(l10n.aiComposerOptions);
    final persona = await container
        .read(aiAssistantControllerProvider.notifier)
        .saveCustomPersona(
          name: '验收人格',
          tagline: '',
          greeting: '',
          systemPrompt: '你是课程复习助手。',
          selectAfterSave: false,
        );
    await _settle(tester);
    expect(
      find.text(l10n.aiHubInputPlaceholder(AiPersona.defaultPersona.name)),
      findsOneWidget,
    );
    expect(
      tester.getBottomLeft(input).dy,
      lessThanOrEqualTo(tester.getTopLeft(plus).dy),
    );
    expect(find.byTooltip(l10n.aiHubSwitchToVoiceTooltip), findsOneWidget);

    Future<void> openMenu() async {
      await tester.tap(plus);
      await tester.pump();
      final popup = find.byType(prism.PopupMenu);
      expect(popup, findsOneWidget);
      expect(tester.getSize(popup).height, lessThan(260));
      await _settle(tester);
    }

    await openMenu();
    final labels = [
      l10n.aiComposerUploadFile,
      l10n.aiComposerUploadImage,
      l10n.aiComposerSubmenu(l10n.aiComposerModels),
      l10n.aiComposerSubmenu(l10n.aiComposerPersonas),
    ];
    final menu = tester.widget<prism.PopupMenu>(find.byType(prism.PopupMenu));
    expect(menu.items.map((item) => item.label), labels);
    expect(
      tester.getBottomLeft(find.text(labels.last)).dy,
      lessThan(tester.getTopLeft(input).dy),
    );
    await tester.tap(
      find.text(l10n.aiComposerSubmenu(l10n.aiComposerPersonas)),
    );
    await _settle(tester);
    await tester.tap(find.text(persona.name).hitTestable());
    await _settle(tester);
    expect(
      container
          .read(aiAssistantControllerProvider)
          .requireValue
          .selectedPersonaId,
      persona.id,
    );
    await _settle(tester);
    expect(
      tester.widget<prism.TextField>(input).decoration?.hintText,
      l10n.aiHubInputPlaceholder(persona.name),
    );

    void expectMenuAboveInput() {
      expect(
        tester.getBottomLeft(find.byType(prism.PopupMenu)).dy,
        lessThanOrEqualTo(tester.getTopLeft(input).dy),
      );
    }

    Future<void> openModels() async {
      await openMenu();
      await tester.tap(
        find.text(l10n.aiComposerSubmenu(l10n.aiComposerModels)),
      );
      await _settle(tester);
      expectMenuAboveInput();
    }

    await openModels();
    expect(
      tester
          .widget<prism.PopupMenu>(find.byType(prism.PopupMenu))
          .items
          .last
          .label,
      l10n.aiHubOpenAiSettings,
    );
    expect(find.text(provider.name), findsOneWidget);
    expect(find.text(l10n.aiHubReasoningEffortTooltip), findsOneWidget);
    await tester.ensureVisible(find.text(l10n.aiHubReasoningHigh));
    await tester.tap(find.text(l10n.aiHubReasoningHigh).hitTestable());
    await _settle(tester);
    expect(
      container
          .read(aiSettingsProvider)
          .requireValue
          .activeModel!
          .reasoningEffort,
      AiReasoningEffort.high,
    );

    await openModels();
    await tester.ensureVisible(find.text('Plain Model'));
    await tester.tap(find.text('Plain Model').hitTestable());
    await _settle(tester);
    expect(
      container.read(aiSettingsProvider).requireValue.activeModelId,
      'plain-model',
    );
    await openModels();
    expect(find.text(l10n.aiHubReasoningEffortTooltip), findsNothing);
    await tester.ensureVisible(find.text('DeepSeek R1 Preview'));
    await tester.tap(find.text('DeepSeek R1 Preview').hitTestable());
    await _settle(tester);

    await tester.enterText(input, '你好');
    await _settle(tester);
    await tester.tap(find.byTooltip(l10n.aiHubSendTooltip));
    await _settle(tester);
    expect(
      env.aiRequests.single.data,
      containsPair('reasoning_effort', 'high'),
    );
    await _drainToasts(tester);
    expect(tester.takeException(), isNull);
  });

  group('三形态 AI 独立入口与外壳兼容验证', () {
    for (final spec in [
      (
        name: '窄屏悬浮底栏 (390x844)',
        size: const Size(390, 844),
        style: NavigationBarStyle.floating,
      ),
      (
        name: '窄屏贴底栏 (390x844)',
        size: const Size(390, 844),
        style: NavigationBarStyle.docked,
      ),
      (
        name: '宽屏侧边栏 (1024x768)',
        size: const Size(1024, 768),
        style: NavigationBarStyle.floating,
      ),
    ]) {
      testWidgets('${spec.name} 展示 AI 悬浮球且 4 项导航与 HomeworkBadge 零溢出', (
        tester,
      ) async {
        await _mountHatuApp(tester, size: spec.size, navStyle: spec.style);

        expect(
          find.byKey(const ValueKey('ai_standalone_orb_button')),
          findsOneWidget,
        );
        expect(find.byType(HomeworkBadge), findsWidgets);

        for (final destination in AppDestination.values) {
          final label = destination.labelOf(l10n);
          final tab = find.text(label);
          expect(tab, findsWidgets);
          await tester.tap(tab.first);
          await _settle(tester, 4);
        }

        expect(
          find.byKey(const ValueKey('ai_standalone_orb_button')),
          findsOneWidget,
        );
        expect(tester.takeException(), isNull);
      });
    }

    testWidgets('贴底栏安全区对齐不落入手势条且全屏遮罩阻断底层语义', (tester) async {
      final semantics = tester.ensureSemantics();
      try {
        tester.view.padding = const FakeViewPadding(top: 48, bottom: 34);
        addTearDown(tester.view.resetPadding);

        await _mountHatuApp(
          tester,
          size: const Size(390, 844),
          navStyle: NavigationBarStyle.docked,
        );

        final orbFinder = find.byKey(
          const ValueKey('ai_standalone_orb_button'),
        );
        final orbSize = tester.getSize(orbFinder);
        expect(orbSize.width, lessThanOrEqualTo(56));
        expect(orbSize.height, lessThanOrEqualTo(56));

        // 固定底栏左侧 AI 圆钮语义节点不得合并膨胀覆盖整条底栏。
        final orbSemantics = tester.getSemantics(orbFinder);
        expect(orbSemantics.rect.width, lessThanOrEqualTo(60));
        expect(orbSemantics.rect.height, lessThanOrEqualTo(60));

        final scheduleLabel = AppDestination.schedule.labelOf(l10n);
        final profileLabel = AppDestination.profile.labelOf(l10n);

        // 右侧 NavigationBar 4 项文字不得受状态栏 top padding 下推进入底部 34dp 手势区。
        expect(
          tester.getBottomLeft(find.text(scheduleLabel)).dy,
          lessThanOrEqualTo(844 - 34),
        );
        expect(
          tester.getBottomLeft(find.text(profileLabel)).dy,
          lessThanOrEqualTo(844 - 34),
        );

        expect(_collectSemanticsLabels(tester).contains(scheduleLabel), isTrue);
        expect(
          _collectSemanticsLabels(tester)
              .any((l) => l.contains(l10n.aiHubEntrySemantic)),
          isTrue,
        );

        // 打开半屏并展开为全屏负一屏后，底层课表与导航栏语义须被完全阻断。
        await tester.tap(orbFinder);
        await _settle(tester, 8);
        await tester.tap(
          find.byKey(const ValueKey('ai_expand_fullscreen_button')),
        );
        await _settle(tester, 12);

        final openLabels = _collectSemanticsLabels(tester);
        expect(openLabels.contains(scheduleLabel), isFalse);
        expect(openLabels.contains(profileLabel), isFalse);
        expect(
          openLabels.any((l) => l.contains(l10n.aiHubEntrySemantic)),
          isFalse,
        );
        expect(tester.takeException(), isNull);
      } finally {
        semantics.dispose();
      }
    });
  });

  group('严格两段式渐进交互', () {
    testWidgets('320 宽度下顶栏按钮顺序与横坐标保持一致', (tester) async {
      await _mountHatuApp(tester, size: const Size(320, 768));
      final segments = find.byType(prism.SegmentedControl<AiOverlayTab>);
      final expand = find.byTooltip(l10n.aiHubExpandFullscreenTooltip);
      final collapse = find.byTooltip(l10n.aiHubCollapseHalfTooltip);
      List<Rect> buttonRects(Finder resize) => [
        find.byKey(const ValueKey('ai_new_chat_button')),
        find.byKey(const ValueKey('ai_sessions_button')),
        resize,
        find.byKey(const ValueKey('ai_overlay_close_button')),
      ].map(tester.getRect).toList();

      await tester.tap(find.byKey(const ValueKey('ai_standalone_orb_button')));
      await _settle(tester);
      expect(segments, findsNothing);
      final half = buttonRects(expand);
      final title = tester.widget<Text>(find.text(l10n.aiHubTitle));
      expect(title.overflow, TextOverflow.ellipsis);
      expect(
        half.first.left,
        greaterThan(tester.getRect(find.text(l10n.aiHubTitle)).left),
      );
      expect(half.last.right, lessThanOrEqualTo(320));
      for (var i = 1; i < half.length; i++) {
        expect(half[i].left, greaterThanOrEqualTo(half[i - 1].right));
      }

      await tester.tap(expand);
      await _settle(tester);
      expect(segments, findsOneWidget);
      expect(tester.getCenter(segments).dx, closeTo(160, 0.01));
      final pulse = find.text(l10n.aiHubPulseTitle);
      final capabilities = find.text(l10n.aiHubSectionCapabilities);
      expect(
        tester.getTopLeft(pulse).dy,
        lessThan(tester.getTopLeft(capabilities).dy),
      );
      expect(
        tester.getRect(find.text(l10n.aiHubPulseZeroTokenBadge)).right,
        lessThan(320),
      );
      final full = buttonRects(collapse);
      expect(tester.getTopLeft(segments).dy, greaterThan(full.first.bottom));
      for (var i = 0; i < full.length; i++) {
        expect(full[i].left, closeTo(half[i].left, 0.01));
        expect(full[i].size, half[i].size);
      }

      await tester.tap(collapse);
      await _settle(tester);
      expect(segments, findsNothing);
      expect(buttonRects(expand), half);
      expect(tester.takeException(), isNull);
    });

    testWidgets('关闭 -> 半屏对话态（无负一屏）-> 全屏负一屏态 -> 收回半屏态', (tester) async {
      await _mountHatuApp(tester, size: const Size(390, 844));

      // Stage 0: overlay closed.
      expect(
        find.byKey(const ValueKey('ai_expand_fullscreen_button')),
        findsNothing,
      );
      expect(find.byType(AiMinusOneDashboard), findsNothing);

      // Stage 1: tap orb -> half-screen chat overlay (strictly NO dashboard).
      await tester.tap(find.byKey(const ValueKey('ai_standalone_orb_button')));
      final expand = find.byKey(const ValueKey('ai_expand_fullscreen_button'));
      await tester.pump();
      expect(tester.getTopLeft(expand).dy, greaterThanOrEqualTo(844));
      await tester.pump(const Duration(milliseconds: 80));
      final enteringY = tester.getTopLeft(expand).dy;
      expect(enteringY, lessThan(844));
      await _settle(tester);
      expect(enteringY, greaterThan(tester.getTopLeft(expand).dy + 32));

      expect(
        find.byKey(const ValueKey('ai_expand_fullscreen_button')),
        findsOneWidget,
      );
      expect(find.byType(AiMinusOneDashboard), findsNothing);
      expect(
        find.byKey(const ValueKey('ai_composer_plus_menu')),
        findsOneWidget,
      );
      expect(find.byKey(const ValueKey('ai_new_chat_button')), findsOneWidget);

      // Stage 2: tap expand -> full-screen minus-one dashboard.
      await tester.tap(
        find.byKey(const ValueKey('ai_expand_fullscreen_button')),
      );
      await _settle(tester, 12);

      expect(find.byType(AiMinusOneDashboard), findsOneWidget);
      expect(find.text(l10n.aiHubPulseTitle), findsOneWidget);
      expect(find.text(l10n.aiHubSectionCapabilities), findsOneWidget);
      expect(find.text(l10n.aiHubPulseZeroTokenBadge), findsWidgets);

      expect(
        find.byKey(const ValueKey('ai_expand_fullscreen_button')),
        findsNothing,
      );
      expect(
        find.byKey(const ValueKey('ai_collapse_half_button')),
        findsOneWidget,
      );

      // Stage 3: tap collapse -> back to half-screen.
      await tester.tap(find.byKey(const ValueKey('ai_collapse_half_button')));
      await _settle(tester, 12);

      expect(find.byType(AiMinusOneDashboard), findsNothing);
      expect(
        find.byKey(const ValueKey('ai_expand_fullscreen_button')),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    });
  });

  group('负一屏内容与顺序', () {
    Future<void> openDashboard(WidgetTester tester) async {
      await tester.tap(find.byKey(const ValueKey('ai_standalone_orb_button')));
      await _settle(tester);
      await tester.tap(
        find.byKey(const ValueKey('ai_expand_fullscreen_button')),
      );
      await _settle(tester, 12);
      expect(find.byType(AiMinusOneDashboard), findsOneWidget);
    }

    testWidgets('未配置时按问候、提醒卡、校园动态、专项能力排序', (tester) async {
      await _mountHatuApp(
        tester,
        size: const Size(390, 844),
        configureAi: false,
      );
      await openDashboard(tester);

      final greeting = find.text(l10n.aiHubGreetingMorning('陈同学'));
      final reminder = find.text(l10n.aiHubNoModelTitle);
      final pulse = find.text(l10n.aiHubPulseTitle);
      final capabilities = find.text(l10n.aiHubSectionCapabilities);
      expect(greeting, findsOneWidget);
      expect(reminder, findsOneWidget);
      expect(find.text(l10n.aiHubNoModelActionHint), findsOneWidget);
      expect(
        tester.getTopLeft(greeting).dy,
        lessThan(tester.getTopLeft(reminder).dy),
      );
      expect(
        tester.getTopLeft(reminder).dy,
        lessThan(tester.getTopLeft(pulse).dy),
      );
      expect(
        tester.getTopLeft(pulse).dy,
        lessThan(tester.getTopLeft(capabilities).dy),
      );
      expect(tester.takeException(), isNull);
    });

    testWidgets('未配置提醒卡整卡进入 AI 设置', (tester) async {
      await _mountHatuApp(
        tester,
        size: const Size(390, 844),
        configureAi: false,
      );
      await openDashboard(tester);

      await tester.tap(find.text(l10n.aiHubNoModelTitle));
      await _settle(tester, 16);
      expect(find.byType(AiSettingsView), findsOneWidget);
    });

    testWidgets('已配置时不展示未配置提醒卡', (tester) async {
      await _mountHatuApp(tester, size: const Size(390, 844));
      await openDashboard(tester);

      expect(find.text(l10n.aiHubNoModelTitle), findsNothing);
      expect(find.text(l10n.aiHubNoModelActionHint), findsNothing);
      expect(find.text(l10n.aiHubPulseTitle), findsOneWidget);
      expect(find.text(l10n.aiHubSectionCapabilities), findsOneWidget);
    });

    testWidgets('专项入口的识图导日程直达导入页', (tester) async {
      await _mountHatuApp(tester, size: const Size(390, 844));
      await openDashboard(tester);

      final entry = find.text(l10n.aiHubCapScheduleImportTitle);
      await tester.ensureVisible(entry);
      await _settle(tester, 4);
      await tester.tap(entry);
      await _settle(tester, 16);
      expect(find.byType(ScheduleAiImportView), findsOneWidget);
      expect(find.byType(AiMinusOneDashboard), findsNothing);
    });
  });

  testWidgets('全屏对话连续返回两次，经半屏弹簧退场', (tester) async {
    await _mountHatuApp(tester, size: const Size(390, 844));
    final orb = find.byKey(const ValueKey('ai_standalone_orb_button'));
    await tester.tap(orb);
    await _settle(tester);

    final container = ProviderScope.containerOf(tester.element(orb));
    final controller = container.read(aiOverlayControllerProvider.notifier);
    controller.expandToFullScreen(tab: AiOverlayTab.chat);
    await _settle(tester);

    await tester.binding.handlePopRoute();
    await tester.pump();
    expect(container.read(aiOverlayControllerProvider).isHalfScreen, isTrue);

    final expand = find.byKey(const ValueKey('ai_expand_fullscreen_button'));
    final startY = tester.getTopLeft(expand).dy;
    await tester.binding.handlePopRoute();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 80));

    expect(container.read(aiOverlayControllerProvider).isOpen, isFalse);
    expect(tester.getTopLeft(expand).dy, greaterThan(startY + 32));

    await _settle(tester);
    expect(expand, findsNothing);
    expect(orb.hitTestable(), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  group('人设记忆弹窗、语音切换识别与服务/插件卡片交互', () {
    testWidgets('人设切换、记忆增删与清空确认弹窗按钮顺序及零溢出验证', (tester) async {
      await _mountHatuApp(tester, size: const Size(390, 844));
      final container = ProviderScope.containerOf(
        tester.element(find.byKey(const ValueKey('ai_standalone_orb_button'))),
      );
      final coach = await container
          .read(aiAssistantControllerProvider.notifier)
          .saveCustomPersona(
            name: '测试督学',
            tagline: '复习规划',
            greeting: '开始复习吧',
            systemPrompt: '# 督学\n协助复习',
            selectAfterSave: false,
          );

      await tester.tap(find.byKey(const ValueKey('ai_standalone_orb_button')));
      await _settle(tester, 8);

      await tester.tap(find.byTooltip(l10n.aiComposerOptions));
      await _settle(tester);
      await tester.tap(
        find.text(l10n.aiComposerSubmenu(l10n.aiComposerPersonas)),
      );
      await _settle(tester);
      final managePersonas = find.text(l10n.aiHubPersonaMemoryTooltip);
      await tester.ensureVisible(managePersonas);
      await tester.tap(managePersonas.hitTestable());
      await _settle(tester, 20);

      // 不存在底部重复「新建人设」主按钮。
      expect(find.byKey(const ValueKey('ai_persona_add_button')), findsNothing);

      // 切换到独立创建的助手。
      final coachPersonaName = coach.name;
      expect(find.text(coachPersonaName), findsOneWidget);
      await tester.tap(find.text(coachPersonaName));
      await _settle(tester, 4);

      // Switch to Memory tab and add a memory via the top-right app bar action.
      await tester.tap(find.text(l10n.aiHubSheetMemoryTab));
      await _settle(tester, 6);

      await tester.tap(find.byTooltip(l10n.aiHubMemoryAddButton));
      await _settle(tester, 4);

      expect(find.text(l10n.aiHubMemoryCategoryLife), findsWidgets);
      expect(find.text(l10n.aiHubMemoryCategoryOther), findsNothing);

      await tester.enterText(find.byType(prism.TextField).last, '周五下午不去图书馆');
      await _settle(tester, 2);
      await tester.tap(find.byKey(const ValueKey('ai_memory_form_save_true')));
      await _settle(tester, 14);

      final added = container
          .read(aiAssistantControllerProvider)
          .requireValue
          .memories
          .single;
      expect(added.content, '周五下午不去图书馆');
      expect(added.category, AiMemoryCategory.profile);
      expect(added.isCore, isTrue);

      // Verify clear-all confirmation AlertDialog button order: [Cancel, Confirm].
      await tester.tap(find.byTooltip(l10n.aiHubMemoryClearAllButton));
      await _settle(tester, 6);

      final dialog = tester.widget<prism.AlertDialog>(
        find.byType(prism.AlertDialog),
      );
      expect(dialog.destructive, isTrue);
      final actions = dialog.actions!;
      expect(actions.length, 2);
      expect(
        find.descendant(
          of: find.byWidget(actions[0]),
          matching: find.text(l10n.aiHubCancelAction),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byWidget(actions[1]),
          matching: find.text(l10n.aiHubConfirmAction),
        ),
        findsOneWidget,
      );

      // Cancel dialog first, then delete individual memory.
      await tester.tap(find.text(l10n.aiHubCancelAction));
      await _settle(tester, 4);

      final memId = added.id;
      final menuKey = ValueKey('ai_memory_menu_$memId');
      final sheetList = find.byType(ListView).last;
      for (var attempt = 0; attempt < 6; attempt++) {
        if (find.byKey(menuKey).evaluate().isNotEmpty) break;
        await tester.drag(sheetList, const Offset(0, -260));
        await _settle(tester, 4);
      }
      expect(find.byKey(menuKey), findsOneWidget);
      await container
          .read(aiAssistantControllerProvider.notifier)
          .deleteMemory(memId);
      await _settle(tester, 8);

      final forgotten = container
          .read(aiAssistantControllerProvider)
          .requireValue
          .memories
          .single;
      expect(forgotten.isForgotten, isTrue);
      expect(forgotten.content, isEmpty);
      expect(find.text('周五下午不去图书馆'), findsNothing);
      await _drainToasts(tester);
      expect(tester.takeException(), isNull);
    });

    testWidgets('输入栏麦克风切换 ChatGPT 语音录入态、实时听写预览、确认填入与取消', (tester) async {
      final speechController = StreamController<AiSpeechEvent>.broadcast();
      var startCalled = 0;
      var stopCalled = 0;
      var cancelCalled = 0;

      NativeBridge.requestMicrophonePermissionOverride = () async => true;
      NativeBridge.startSpeechRecognitionOverride = (String locale) async {
        startCalled += 1;
        return true;
      };
      NativeBridge.stopSpeechRecognitionOverride = () async {
        stopCalled += 1;
      };
      NativeBridge.cancelSpeechRecognitionOverride = () async {
        cancelCalled += 1;
      };
      NativeBridge.speechEventsOverride = speechController.stream;
      addTearDown(() async {
        NativeBridge.resetTestOverrides();
        await speechController.close();
      });

      final env = await _mountHatuApp(tester, size: const Size(390, 844));

      await _openChat(tester);

      // 打开加号菜单确认正常可用
      final plus = find.byTooltip(l10n.aiComposerOptions);
      final plusCenter = tester.getCenter(plus);
      await tester.tap(plus);
      await _settle(tester);
      expect(
        find.text(l10n.aiComposerSubmenu(l10n.aiComposerModels)),
        findsOneWidget,
      );
      await tester.tapAt(plusCenter);
      await _settle(tester);

      // 点击麦克风进入 ChatGPT 风格录入态，实时听写并确认填入输入框
      await tester.tap(
        find.byKey(const ValueKey('ai_composer_mode_false_true')),
      );
      await _settle(tester, 4);
      expect(
        find.byKey(const ValueKey('ai_voice_recording_bar')),
        findsOneWidget,
      );
      expect(startCalled, 1);

      speechController.add(const AiSpeechEvent.partial('明天上午有什么课'));
      await _settle(tester, 3);
      expect(find.text('明天上午有什么课'), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('ai_voice_confirm_true')));
      await _settle(tester, 4);
      expect(stopCalled, 1);
      expect(
        find.byKey(const ValueKey('ai_voice_recording_bar')),
        findsNothing,
      );
      // 识别结果已填入输入框，点击发送后真正发出请求
      expect(find.text('明天上午有什么课'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('ai_composer_action_send')));
      await _settle(tester, 8);
      expect(env.aiRequests, isNotEmpty);

      final stop = find.byKey(const ValueKey('ai_composer_action_stop'));
      if (stop.evaluate().isNotEmpty) {
        await tester.tap(stop);
        await _settle(tester);
      }

      // 再次点击麦克风后点击取消按钮返回键盘态
      await tester.tap(
        find.byKey(const ValueKey('ai_composer_mode_false_true')),
      );
      await _settle(tester, 4);
      expect(
        find.byKey(const ValueKey('ai_voice_recording_bar')),
        findsOneWidget,
      );
      await tester.tap(find.byKey(const ValueKey('ai_voice_cancel_button')));
      await _settle(tester, 4);
      expect(cancelCalled, 1);
      expect(
        find.byKey(const ValueKey('ai_voice_recording_bar')),
        findsNothing,
      );

      // 无 partial 文本时点击确认进入 awaitingFinal（禁用按钮防 debug 断言），随后收到 finalResult 填入输入框
      await tester.tap(
        find.byKey(const ValueKey('ai_composer_mode_false_true')),
      );
      await _settle(tester, 4);
      await tester.tap(find.byKey(const ValueKey('ai_voice_confirm_true')));
      await _settle(tester, 2);
      expect(
        find.byKey(const ValueKey('ai_voice_confirm_false')),
        findsOneWidget,
      );
      speechController.add(const AiSpeechEvent.finalResult('等待终态转写结果'));
      await _settle(tester, 4);
      expect(
        find.byKey(const ValueKey('ai_voice_recording_bar')),
        findsNothing,
      );
      expect(find.text('等待终态转写结果'), findsOneWidget);
      await _drainToasts(tester);
      expect(tester.takeException(), isNull);
    });

    for (final target in [
      AiDeepLinkTarget.features,
      AiDeepLinkTarget.classrooms,
    ]) {
      testWidgets('AI 直达 ${target.name} 保留功能区定位或教室预填', (tester) async {
        const cardId = 'feature_deep_link';
        final opensFeatureSection = target == AiDeepLinkTarget.features;
        const prefill = AiClassroomPrefill(
          date: '2026-11-28',
          startPeriod: 2,
          endPeriod: 4,
          buildingKeyword: '图书馆',
        );
        await _mountHatuApp(
          tester,
          size: const Size(390, 844),
          seededSession: AiChatSession(
            id: 'session_feature_deep_link',
            title: '功能导航',
            personaId: AiPersona.defaultPersonaId,
            createdAt: 1000,
            updatedAt: 2000,
            messages: [
              AiChatTurnMessage(
                id: 'assistant_feature_deep_link',
                role: AiConversationRole.assistant,
                text: '点击卡片打开功能。',
                createdAt: 2000,
                cards: [
                  AiDeepLinkCard(
                    cardId: cardId,
                    target: target,
                    title: opensFeatureSection ? '打开功能区' : '查询空闲教室',
                    subtitle: '查看详情',
                    date: prefill.date,
                    startPeriod: prefill.startPeriod,
                    endPeriod: prefill.endPeriod,
                    buildingKeyword: prefill.buildingKeyword,
                  ),
                ],
              ),
            ],
          ),
          beforeMount: (store, _) =>
              seedOfficialSuites(store, hatuCampus: true, homework: false),
        );

        final orb = find.byKey(const ValueKey('ai_standalone_orb_button'));
        final container = ProviderScope.containerOf(tester.element(orb));
        final received = <AiClassroomPrefill?>[];
        final subscription = container.listen(
          aiClassroomPrefillProvider,
          (_, next) => received.add(next),
        );
        addTearDown(subscription.close);
        await tester.tap(orb);
        await _settle(tester, 8);
        await tester.tap(
          find.byKey(const ValueKey('ai_expand_fullscreen_button')),
        );
        await _settle(tester, 10);
        await tester.tap(find.text(l10n.aiHubChatViewLabel));
        await _settle(tester, 8);
        await tester.tap(find.byKey(const ValueKey('card_$cardId')));
        await _settle(tester, 10);

        if (opensFeatureSection) {
          expect(
            container.read(currentDestinationProvider),
            AppDestination.profile,
          );
          expect(
            find.text(l10n.featureEntryGrades).hitTestable(),
            findsOneWidget,
          );
          expect(received, isEmpty);
        } else {
          expect(find.byType(ClassroomQueryView), findsOneWidget);
          expect(received, [prefill, null]);
        }
        expect(tester.takeException(), isNull);
      });
    }

    testWidgets('回复用图标操作并可从中间回复分叉、删空后保留会话', (tester) async {
      final source = AiChatSession(
        id: 'fork_source',
        title: '原始对话',
        personaId: AiPersona.defaultPersonaId,
        createdAt: 1,
        updatedAt: 5,
        messages: [
          for (var index = 0; index < 4; index++)
            AiChatTurnMessage(
              id: 'fork_message_$index',
              role: index.isEven
                  ? AiConversationRole.user
                  : AiConversationRole.assistant,
              text: index == 2 ? List.filled(30, '对话片段').join() : '对话片段 $index',
              createdAt: index + 1,
            ),
        ],
      );
      final env = await _mountHatuApp(
        tester,
        size: const Size(390, 844),
        seededSession: source,
      );
      await _openChat(tester);
      final shortBubble = find.byKey(
        const ValueKey('ai_user_bubble_fork_message_0'),
      );
      final longBubble = find.byKey(
        const ValueKey('ai_user_bubble_fork_message_2'),
      );
      final assistantAvatar = find.descendant(
        of: find.byKey(const ValueKey('msg_fork_message_1')),
        matching: find.byType(AiPersonaAvatar),
      );
      expect(tester.widget<AiPersonaAvatar>(assistantAvatar).size, 22);
      expect(tester.getSize(shortBubble).width, lessThan(150));
      expect(tester.getSize(longBubble).width, greaterThan(220));
      expect(
        tester.getSize(longBubble).height,
        greaterThan(tester.getSize(shortBubble).height),
      );
      final container = ProviderScope.containerOf(
        tester.element(find.byType(AiChatTimeline)),
      );
      final fork = find.byKey(const ValueKey('fork_fork_message_1'));
      expect(tester.widget(fork), isA<prism.IconButton>());
      await tester.tap(fork);
      await _settle(tester);

      final forked = container
          .read(aiAssistantControllerProvider)
          .value!
          .currentSession;
      expect(forked.id, isNot(source.id));
      expect(forked.messages.map((message) => message.id), [
        'fork_message_0',
        'fork_message_1',
      ]);
      expect(
        (await env.aiStore.readSession(source.id))?.messages,
        hasLength(4),
      );
      expect(
        (await env.aiStore.readSession(forked.id))?.messages,
        hasLength(2),
      );
      for (final action in ['copy', 'retry', 'delete', 'fork']) {
        final button = find.byKey(ValueKey('${action}_fork_message_1'));
        expect(tester.widget<prism.IconButton>(button).icon, isA<GlyphIcon>());
        expect(
          (tester.widget<prism.IconButton>(button).icon as GlyphIcon).size,
          15,
        );
        expect(tester.getSize(button).shortestSide, greaterThanOrEqualTo(40));
      }

      await tester.tap(find.byKey(const ValueKey('delete_fork_message_1')));
      await _settle(tester);
      await tester.tap(find.text('删除').last);
      await _drainToasts(tester);
      final empty = container
          .read(aiAssistantControllerProvider)
          .value!
          .currentSession;
      expect(empty.id, forked.id);
      expect(empty.messages, isEmpty);
      expect(await env.aiStore.readSession(forked.id), empty);
      expect(await env.aiStore.readSession(source.id), source);
    });

    testWidgets('删除最后一轮问答支持取消，重开后保留前一轮', (tester) async {
      final source = AiChatSession(
        id: 'turn_delete_source',
        title: '两轮问答',
        personaId: AiPersona.defaultPersonaId,
        createdAt: 1,
        updatedAt: 4,
        messages: [
          AiChatTurnMessage(
            id: 'first_question',
            role: AiConversationRole.user,
            text: '第一问',
            createdAt: 1,
          ),
          AiChatTurnMessage(
            id: 'first_reply',
            role: AiConversationRole.assistant,
            text: '第一答',
            createdAt: 2,
          ),
          AiChatTurnMessage(
            id: 'last_question',
            role: AiConversationRole.user,
            text: '第二问',
            createdAt: 3,
            attachments: const [
              AiImageAttachment(
                id: 'document',
                path: '',
                mimeType: 'text/plain',
                name: 'sample.txt',
                sizeBytes: 36,
                documentText: '提取的文件内容',
              ),
            ],
          ),
          AiChatTurnMessage(
            id: 'last_reply',
            role: AiConversationRole.assistant,
            text: '第二答',
            createdAt: 4,
            cards: [
              const AiDeepLinkCard(
                cardId: 'reply_card',
                target: AiDeepLinkTarget.aiSettings,
                title: '回复预制卡片',
                subtitle: '',
              ),
            ],
          ),
        ],
      );
      final env = await _mountHatuApp(
        tester,
        size: const Size(390, 844),
        seededSession: source,
      );
      await _openChat(tester);
      final delete = find.byKey(const ValueKey('delete_last_reply'));
      await tester.ensureVisible(delete);
      await tester.tap(delete);
      await _settle(tester);
      expect(find.text(l10n.aiHubTurnDeleteTitle), findsOneWidget);
      await tester.tap(find.text(l10n.aiHubCancelAction).last);
      await _settle(tester);
      expect(await env.aiStore.readSession(source.id), source);

      await tester.tap(delete);
      await _settle(tester);
      await tester.tap(find.text(l10n.aiHubDeleteAction).last);
      await _settle(tester);
      final container = ProviderScope.containerOf(
        tester.element(find.byType(AiChatTimeline)),
      );
      final updated = container
          .read(aiAssistantControllerProvider)
          .value!
          .currentSession;
      expect(updated.id, source.id);
      expect(updated.messages, source.messages.take(2).toList());
      expect(find.byKey(const ValueKey('delete_first_reply')), findsOneWidget);

      final reopened = ProviderContainer(
        overrides: [
          aiAssistantStoreProvider.overrideWith((_) async => env.aiStore),
        ],
      );
      addTearDown(reopened.dispose);
      final restored = await reopened.read(
        aiAssistantControllerProvider.future,
      );
      expect(restored.currentSession, updated);
      expect(restored.sessions.single.messageCount, 2);
      final persisted = jsonEncode(restored.currentSession.toJson());
      expect(persisted, isNot(contains('reply_card')));
      expect(persisted, isNot(contains('提取的文件内容')));
    });

    testWidgets('回复按块渲染：思考默认折叠，预制卡片在正文之前', (tester) async {
      final session = AiChatSession(
        id: 'inline_cards',
        title: '行内结果',
        personaId: AiPersona.defaultPersonaId,
        createdAt: 1,
        updatedAt: 3,
        messages: [
          AiChatTurnMessage(
            id: 'inline_answer',
            role: AiConversationRole.assistant,
            text: '先看作业\n\n[[card:homework]]\n\n再看课表\n\n[[card:timetable]]',
            reasoning: '先判断顺序',
            toolNames: ['get_timetable'],
            createdAt: 2,
            cards: const [
              AiDeepLinkCard(
                cardId: 'timetable',
                target: AiDeepLinkTarget.timetable,
                title: '课表入口',
                subtitle: '',
              ),
              AiDeepLinkCard(
                cardId: 'homework',
                target: AiDeepLinkTarget.homework,
                title: '作业入口',
                subtitle: '',
              ),
            ],
          ),
        ],
      );
      await _mountHatuApp(
        tester,
        size: const Size(390, 844),
        seededSession: session,
      );
      await _openChat(tester);

      final thinking = find.text(l10n.aiHubThinkingLabel);
      final timetable = find.text('课表入口');
      final homework = find.text('作业入口');
      final first = find.text('先看作业');
      final second = find.text('再看课表');
      double top(Finder finder) => tester.getTopLeft(finder).dy;
      expect(top(thinking), lessThan(top(timetable)));
      expect(top(timetable), lessThan(top(homework)));
      expect(top(homework), lessThan(top(first)));
      expect(top(first), lessThan(top(second)));
      expect(find.text('先判断顺序'), findsNothing);
      expect(find.textContaining('get_timetable'), findsNothing);
      expect(find.textContaining('[[card:'), findsNothing);

      await tester.tap(find.byKey(const ValueKey('thinking_inline_answer')));
      await _settle(tester, 4);
      expect(find.text('先判断顺序'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('thinking_inline_answer')));
      await _settle(tester, 4);
      expect(find.text('先判断顺序'), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('模型不支持工具时输入区提示文字回答，且无识图入口', (tester) async {
      await _mountHatuApp(tester, size: const Size(390, 844));
      final orb = find.byKey(const ValueKey('ai_standalone_orb_button'));
      final container = ProviderScope.containerOf(tester.element(orb));
      final settings = container.read(aiSettingsProvider.notifier);
      final initial = container.read(aiSettingsProvider).requireValue;
      await _openChat(tester);
      final hint = find.byKey(const ValueKey('ai_composer_tools_unavailable'));
      expect(hint, findsNothing);

      await settings.upsertModel(
        initial.activeProvider!.id,
        initial.activeModel!.copyWith(supportsTools: false),
      );
      await _settle(tester, 4);
      expect(hint, findsOneWidget);
      expect(find.text(l10n.aiButlerToolsUnavailable), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('ai_composer_plus_menu')));
      await _settle(tester, 4);
      final menu = tester.widget<prism.PopupMenu>(find.byType(prism.PopupMenu));
      expect(
        menu.items
            .singleWhere((item) => item.label == l10n.aiComposerUploadFile)
            .onPressed,
        isNotNull,
      );
      expect(
        menu.items
            .singleWhere((item) => item.label == l10n.aiComposerUploadImage)
            .onPressed,
        isNull,
      );
      expect(tester.takeException(), isNull);
    });

    testWidgets('文件卡按 B、KB 和 MB 显示大小', (tester) async {
      const cases = {
        0: '0 B',
        36: '36 B',
        1023: '1023 B',
        1024: '1.0 KB',
        1536: '1.5 KB',
        1024 * 1024 - 1: '1024.0 KB',
        1024 * 1024: '1.0 MB',
        1536 * 1024: '1.5 MB',
      };
      await _mountHatuApp(tester, size: const Size(390, 844));
      final navigator = Navigator.of(
        tester.element(find.byKey(const ValueKey('ai_standalone_orb_button'))),
      );
      unawaited(
        navigator.push<void>(
          PageRouteBuilder<void>(
            pageBuilder: (_, _, _) => Column(
              children: [
                for (final bytes in cases.keys)
                  AiDocumentTile(
                    attachment: AiImageAttachment(
                      id: bytes.toString(),
                      path: '',
                      mimeType: 'text/plain',
                      name: 'test.txt',
                      sizeBytes: bytes,
                      documentText: '',
                    ),
                  ),
              ],
            ),
          ),
        ),
      );
      await _settle(tester);
      for (final label in cases.values) {
        expect(find.text(label), findsOneWidget);
      }
    });

    testWidgets('文件在待发区与发送后的消息中保留卡片及截断提示', (tester) async {
      await _mountHatuApp(tester, size: const Size(390, 844));
      final orb = find.byKey(const ValueKey('ai_standalone_orb_button'));
      final container = ProviderScope.containerOf(tester.element(orb));
      await tester.tap(orb);
      await _settle(tester, 8);
      expect(container.read(aiOverlayControllerProvider).isHalfScreen, isTrue);
      final courseRow = find.text('软件体系结构').hitTestable();
      await tester.tap(courseRow.last);
      await _settle(tester);
      expect(find.text(l10n.timetableDetailTeacher), findsOneWidget);
      expect(find.text('陈老师'), findsOneWidget);
      await tester.binding.handlePopRoute();
      await _settle(tester);
      expect(container.read(aiOverlayControllerProvider).isHalfScreen, isTrue);
      final heading = find.text(l10n.aiHubPulseNextCourseLabel);
      final taskList = find.ancestor(
        of: heading,
        matching: find.byType(ListView),
      );
      final initialHeight = tester.getSize(taskList).height;
      final initialHeadingX = tester.getTopLeft(heading).dx;
      final initialCourseX = tester.getTopLeft(courseRow.last).dx;
      final controller = container.read(aiAssistantControllerProvider.notifier);
      controller.addPendingAttachment(
        const AiImageAttachment(
          id: 'document',
          path: '',
          mimeType: '',
          name: 'scores.xlsx',
          sizeBytes: 36,
          documentText: 'Score',
          documentUnits: 2,
          omittedCharacters: 3,
        ),
      );
      await _settle(tester, 6);
      final fileLabel = find.text('scores.xlsx');
      expect(fileLabel, findsOneWidget);
      final pendingCard = find
          .ancestor(of: fileLabel, matching: find.byType(prism.Card))
          .first;
      expect(tester.getSize(pendingCard).width, 200);
      expect(tester.getSize(pendingCard).height, lessThan(88));
      expect(tester.getSize(taskList).height, lessThan(initialHeight));
      expect(
        tester.getBottomLeft(taskList).dy,
        lessThan(tester.getTopLeft(pendingCard).dy),
      );
      expect(tester.getTopLeft(heading).dx, initialHeadingX);
      expect(tester.getTopLeft(courseRow.last).dx, initialCourseX);
      final metadata = find.text('36 B · ${l10n.aiFileSheets(2)}');
      expect(metadata, findsOneWidget);
      expect(find.text(l10n.aiFileTruncated(3)), findsOneWidget);
      unawaited(controller.sendMessage(''));
      await _settle(tester, 12);
      expect(container.read(aiOverlayControllerProvider).isFullScreen, isTrue);
      expect(
        container.read(aiOverlayControllerProvider).fullTab,
        AiOverlayTab.chat,
      );
      expect(fileLabel, findsOneWidget);
      expect(metadata, findsOneWidget);
      expect(find.text(l10n.aiFileTruncated(3)), findsOneWidget);
      expect(
        container.read(aiAssistantControllerProvider).value?.pendingAttachments,
        isEmpty,
      );
      expect(tester.takeException(), isNull);
    });

    testWidgets('全屏对话切换视图后仍可从历史消息一键回到末尾', (tester) async {
      final session = AiChatSession(
        id: 'scroll_to_latest',
        title: '长对话',
        personaId: AiPersona.defaultPersonaId,
        createdAt: 1,
        updatedAt: 31,
        messages: [
          for (var index = 0; index < 30; index++)
            AiChatTurnMessage(
              id: 'long_$index',
              role: index.isEven
                  ? AiConversationRole.user
                  : AiConversationRole.assistant,
              text: List.filled(index % 5 + 1, '消息 $index').join('\n'),
              createdAt: index + 1,
            ),
        ],
      );
      await _mountHatuApp(
        tester,
        size: const Size(390, 844),
        seededSession: session,
      );
      final scrollable = find
          .descendant(
            of: find.byType(AiChatTimeline),
            matching: find.byType(Scrollable),
          )
          .first;
      final returnButton = find.byKey(
        const ValueKey('ai_chat_return_to_bottom'),
      );

      final composer = find.byKey(
        const ValueKey('ai_floating_composer_surface'),
      );
      final lastMessage = find.byKey(const ValueKey('msg_long_29'));

      void expectLastMessageClear() {
        expect(
          tester.getBottomLeft(lastMessage).dy,
          lessThan(tester.getTopLeft(composer).dy),
        );
      }

      Future<void> verifyReturn() async {
        expect(returnButton, findsOneWidget);
        expect(
          tester.getTopLeft(composer).dy -
              tester.getBottomLeft(returnButton).dy,
          closeTo(10, 0.1),
        );
        await tester.tap(returnButton);
        await _settle(tester);
        final position = tester.state<ScrollableState>(scrollable).position;
        expect(position.extentAfter, lessThanOrEqualTo(1));
        expect(lastMessage, findsOneWidget);
        expectLastMessageClear();
        expect(
          tester.getBottomLeft(scrollable).dy,
          greaterThan(tester.getBottomLeft(composer).dy),
        );
        expect(returnButton, findsNothing);
        final restingTop = tester.getTopLeft(composer).dy;
        tester.view.viewInsets = const FakeViewPadding(bottom: 240);
        await _settle(tester);
        expect(tester.getTopLeft(composer).dy, lessThan(restingTop));
        expectLastMessageClear();
        tester.view.resetViewInsets();
        await _settle(tester);
        expectLastMessageClear();

        final assistant = ProviderScope.containerOf(tester.element(composer))
            .read(aiAssistantControllerProvider.notifier);
        assistant.addPendingAttachment(
          const AiImageAttachment(
            id: 'floating-test',
            path: 'test.png',
            mimeType: 'image/png',
            name: 'test.png',
            sizeBytes: 8,
          ),
        );
        await _settle(tester);
        final attachment = find.byKey(
          const ValueKey('pending_att_floating-test'),
        );
        expect(
          tester.getBottomLeft(lastMessage).dy,
          lessThan(tester.getTopLeft(attachment).dy),
        );
        assistant.removePendingAttachment('floating-test');
        await _settle(tester);

        await tester.drag(scrollable, const Offset(0, 120));
        await _settle(tester);
        expect(returnButton, findsOneWidget);
      }

      await _openChat(tester);
      await verifyReturn();

      await tester.tap(find.text(l10n.aiHubDashboardViewLabel));
      await _settle(tester);
      await tester.tap(find.text(l10n.aiHubChatViewLabel));
      await _settle(tester);
      await verifyReturn();
    });

    testWidgets('流式回复跟随末尾，向上阅读后停留并保留停止前收到的文本', (tester) async {
      final chunks = StreamController<Uint8List>();
      addTearDown(() => unawaited(chunks.close()));
      await _mountHatuApp(
        tester,
        size: const Size(390, 844),
        streamingResponse: ResponseBody(
          chunks.stream,
          200,
          headers: const {
            Headers.contentTypeHeader: ['text/event-stream; charset=utf-8'],
          },
        ),
      );
      await _openChat(tester);
      final timeline = find.byType(AiChatTimeline);
      final container = ProviderScope.containerOf(tester.element(timeline));
      final assistant = container.read(aiAssistantControllerProvider.notifier);
      unawaited(assistant.sendMessage('请展示一段长回复'));
      await _settle(tester);

      void send(String text) {
        chunks.add(
          Uint8List.fromList(
            utf8.encode(
              'data: {"choices":[{"delta":{"content":${jsonEncode(text)}}}]}\n\n',
            ),
          ),
        );
      }

      final scrollable = find
          .descendant(of: timeline, matching: find.byType(Scrollable))
          .first;
      final position = tester.state<ScrollableState>(scrollable).position;
      send(List.filled(20, '用于检查自动滚动的内容。').join('\n\n'));
      await _settle(tester, 75);
      expect(position.extentAfter, lessThanOrEqualTo(1));
      await tester.drag(scrollable, const Offset(0, 170));
      await _settle(tester, 6);
      final readingOffset = position.pixels;
      expect(position.extentAfter, greaterThan(72));
      send('\n\n继续生成内容。');
      await _settle(tester, 4);
      expect(position.pixels, closeTo(readingOffset, 1));

      final visibleLengths = <int>[];
      final listener = container.listen(aiAssistantControllerProvider, (
        _,
        state,
      ) {
        final last = state.value?.messages.lastOrNull;
        if (last != null) visibleLengths.add(last.text.length);
      });
      addTearDown(listener.close);
      for (var i = 0; i < 80; i++) {
        send('片');
      }
      await tester.pump();
      expect(visibleLengths.length, lessThan(80));
      assistant.stopGenerating();
      final stopped = container.read(aiAssistantControllerProvider).value!;
      expect(stopped.isGenerating, isFalse);
      expect(stopped.messages.last.text, endsWith(List.filled(80, '片').join()));
      await _settle(tester);
    });

    testWidgets(
      'AiScheduleCreateProposalCard 确认落库与 AiPluginActionCard 跳转/执行/失效提示',
      (tester) async {
        final demoSuite = loadOfficialAiScheduleDemoSuite();
        const scheduleCardId = 'card_sched_1';
        const pluginOpenCardId = 'card_plugin_open_1';
        const pluginExtCardId = 'card_plugin_ext_1';
        const pluginMissingCardId = 'card_plugin_missing_1';

        final baseMs = DateTime(2026, 11, 27, 9, 0).millisecondsSinceEpoch;
        final seededSession = AiChatSession(
          id: 'session_cards_test',
          title: '卡片交互测试',
          personaId: AiPersona.defaultPersonaId,
          createdAt: baseMs,
          updatedAt: baseMs + 1000,
          messages: [
            AiChatTurnMessage(
              id: 'msg_user_1',
              role: AiConversationRole.user,
              text: '帮我安排日程并给出校历、导出和无效插件卡片',
              createdAt: baseMs + 500,
            ),
            AiChatTurnMessage(
              id: 'msg_assistant_1',
              role: AiConversationRole.assistant,
              text: '以下卡片供你直接操作：',
              createdAt: baseMs + 800,
              cards: [
                AiScheduleCreateProposalCard(
                  cardId: scheduleCardId,
                  scheduleOwnerKey: scheduleReminderOwnerKey(
                    AccountScheduleOwner('stu_ui_01'),
                  ),
                  tasks: const [
                    AiScheduleProposalItem(
                      id: 'prop_item_1',
                      title: 'AI 复习高数',
                      date: '2026-11-29',
                      time: '15:00',
                      note: '重点章节习题',
                    ),
                  ],
                ),
                AiPluginActionCard(
                  cardId: pluginOpenCardId,
                  actionKind: AiPluginActionKind.openFeatureNode,
                  suiteId: demoSuite.id,
                  suiteName: demoSuite.name,
                  targetId: 'demo.guide.calendar',
                  title: '打开校历和作息',
                  subtitle: '查看教学周安排',
                ),
                AiPluginActionCard(
                  cardId: pluginExtCardId,
                  actionKind: AiPluginActionKind.runExtension,
                  suiteId: loadDemoExportSuite().id,
                  suiteName: loadDemoExportSuite().name,
                  targetId: 'demo.ext.timetable_ics',
                  title: '导出课表 ICS',
                  subtitle: '生成标准日历文件',
                ),
                const AiPluginActionCard(
                  cardId: pluginMissingCardId,
                  actionKind: AiPluginActionKind.openFeatureNode,
                  suiteId: 'missing.plugin.suite',
                  suiteName: '已卸载插件',
                  targetId: 'missing.node',
                  title: '不可用插件节点',
                  subtitle: '模拟已禁用或已卸载',
                ),
              ],
            ),
          ],
        );

        final env = await _mountHatuApp(
          tester,
          size: const Size(390, 844),
          seededSession: seededSession,
          beforeMount: (store, _) async {
            await seedOfficialSuites(
              store,
              hatuCampus: false,
              homework: false,
              aiScheduleDemo: true,
            );
          },
        );

        // Open overlay, expand & switch to chat tab for full card interaction.
        await tester.tap(
          find.byKey(const ValueKey('ai_standalone_orb_button')),
        );
        await _settle(tester, 8);
        await tester.tap(
          find.byKey(const ValueKey('ai_expand_fullscreen_button')),
        );
        await _settle(tester, 10);
        await tester.tap(find.text(l10n.aiHubChatViewLabel));
        await _settle(tester, 8);

        final timelineScrollable = find
            .descendant(
              of: find.byType(AiChatTimeline),
              matching: find.byType(Scrollable),
            )
            .first;

        // Before confirming schedule proposal: zero matching schedule in ScheduleController.
        expect(
          env.scheduleController.data.tasks.any(
            (item) => item.title == 'AI 复习高数',
          ),
          isFalse,
        );

        final confirmBtn = find.byKey(
          const ValueKey('confirm_schedule_${scheduleCardId}_true'),
        );
        await tester.scrollUntilVisible(
          confirmBtn,
          120,
          scrollable: timelineScrollable,
        );
        await _settle(tester, 4);
        await tester.tap(confirmBtn);
        await _settle(tester, 8);

        // After confirm: saved into ScheduleController + committed UI state.
        expect(
          env.scheduleController.data.tasks.any(
            (item) => item.title == 'AI 复习高数',
          ),
          isTrue,
        );
        expect(
          find.descendant(
            of: find.byKey(const ValueKey('card_$scheduleCardId')),
            matching: find.text(l10n.aiHubCardScheduleWritten(1)),
          ),
          findsOneWidget,
        );

        // Tap disabled/missing plugin card -> shows unavailable toast without crashing.
        final missingCard = find.byKey(
          const ValueKey('card_$pluginMissingCardId'),
        );
        await tester.scrollUntilVisible(
          missingCard,
          120,
          scrollable: timelineScrollable,
        );
        await _settle(tester, 4);
        await tester.tap(missingCard);
        await _settle(tester, 4);
        expect(find.text(l10n.aiHubPluginUnavailableToast), findsWidgets);
        await _drainToasts(tester);

        // Tap runExtension plugin card -> closes overlay & executes extension cleanly.
        final extCard = find.byKey(const ValueKey('card_$pluginExtCardId'));
        await tester.scrollUntilVisible(
          extCard,
          120,
          scrollable: timelineScrollable,
        );
        await _settle(tester, 4);
        await tester.tap(extCard);
        await _settle(tester, 8);
        await _drainToasts(tester);

        // Reopen overlay & tap openFeatureNode plugin card -> opens demo guidePage.
        await _openChat(tester);
        final openCard = find.byKey(const ValueKey('card_$pluginOpenCardId'));
        await tester.scrollUntilVisible(
          openCard,
          120,
          scrollable: find
              .descendant(
                of: find.byType(AiChatTimeline),
                matching: find.byType(Scrollable),
              )
              .first,
        );
        await _settle(tester, 4);
        await tester.tap(openCard);
        await _settle(tester, 8);

        expect(find.text('校历和作息'), findsWidgets);
        await _drainToasts(tester);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets('用户消息上方图文分层排列：图片网格在文档卡之上，均在文字气泡上方', (tester) async {
      final session = AiChatSession(
        id: 'layered_attachments',
        title: '图文分层',
        personaId: AiPersona.defaultPersonaId,
        createdAt: 1,
        updatedAt: 2,
        messages: [
          AiChatTurnMessage(
            id: 'user_layered',
            role: AiConversationRole.user,
            text: '帮我分析这张图和文档',
            createdAt: 1,
            attachments: const [
              AiImageAttachment(
                id: 'img_1',
                path: 'non_existent_1.png',
                mimeType: 'image/png',
                name: 'pic1.png',
                sizeBytes: 2048,
              ),
              AiImageAttachment(
                id: 'img_2',
                path: 'non_existent_2.png',
                mimeType: 'image/png',
                name: 'pic2.png',
                sizeBytes: 4096,
              ),
              AiImageAttachment(
                id: 'doc_1',
                path: '',
                mimeType: '',
                name: 'report.pdf',
                sizeBytes: 10240,
                documentText: '报告正文',
                documentUnits: 3,
              ),
            ],
          ),
        ],
      );
      await _mountHatuApp(
        tester,
        size: const Size(390, 844),
        seededSession: session,
      );
      await _openChat(tester);

      final images = find.byKey(const ValueKey('user_images_user_layered'));
      final docs = find.byKey(const ValueKey('user_docs_user_layered'));
      final bubble = find.byKey(const ValueKey('ai_user_bubble_user_layered'));
      expect(images, findsOneWidget);
      expect(docs, findsOneWidget);
      expect(bubble, findsOneWidget);
      expect(
        tester.getBottomLeft(images).dy,
        lessThanOrEqualTo(tester.getTopLeft(docs).dy),
      );
      expect(
        tester.getBottomLeft(docs).dy,
        lessThanOrEqualTo(tester.getTopLeft(bubble).dy),
      );
      expect(tester.takeException(), isNull);
    });

    testWidgets('思考耗时、工具完成胶囊展开明细、断流半截内容保留与长按菜单', (tester) async {
      final session = AiChatSession(
        id: 'stream_p0_features',
        title: '流式与长按',
        personaId: AiPersona.defaultPersonaId,
        createdAt: 1,
        updatedAt: 5,
        messages: [
          AiChatTurnMessage(
            id: 'u_1',
            role: AiConversationRole.user,
            text: '帮我查一下课表',
            createdAt: 1,
          ),
          AiChatTurnMessage(
            id: 'a_1',
            role: AiConversationRole.assistant,
            text: '**已查到**明天上午有两节课，不过网络中断了',
            reasoning: '先检查课表工具再整理输出',
            thinkingDurationMs: 2400,
            completedToolNames: const ['get_timetable'],
            isError: true,
            errorMessage: '连接超时',
            createdAt: 2,
          ),
        ],
      );
      await _mountHatuApp(
        tester,
        size: const Size(390, 844),
        seededSession: session,
      );
      await _openChat(tester);

      // 思考耗时标签
      expect(find.text(l10n.aiHubThinkingDurationDone('2.4')), findsOneWidget);

      // 工具完成胶囊点击展开明细
      final toolPill = find.byKey(const ValueKey('tool_completed_a_1'));
      expect(toolPill, findsOneWidget);
      expect(find.text('get_timetable'), findsNothing);
      await tester.tap(toolPill);
      await _settle(tester, 4);
      expect(find.text('get_timetable'), findsOneWidget);

      // 断流错误卡片保留半截正文并提供「继续生成」与「重试」
      expect(find.textContaining('明天上午有两节课'), findsOneWidget);
      expect(find.byKey(const ValueKey('continue_a_1')), findsOneWidget);
      expect(find.byKey(const ValueKey('error_retry_a_1')), findsOneWidget);

      // 长按助手消息头部弹出菜单（复制纯文本 / 复制 Markdown / 重新生成 / 删除）
      await tester.longPress(
        find.byKey(const ValueKey('assistant_menu_anchor_a_1')),
      );
      await _settle(tester, 4);
      expect(find.text(l10n.aiHubCopyPlainText), findsOneWidget);
      expect(find.text(l10n.aiHubCopyMarkdown), findsOneWidget);
      expect(find.text(l10n.aiHubRegenerateAction), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('AiDocumentTile 解析进度条与失败态点击重试回调', (tester) async {
      var retried = 0;
      await _mountHatuApp(tester, size: const Size(390, 844));
      final navigator = Navigator.of(
        tester.element(find.byKey(const ValueKey('ai_standalone_orb_button'))),
      );
      unawaited(
        navigator.push<void>(
          PageRouteBuilder<void>(
            pageBuilder: (_, _, _) => Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const AiDocumentTile(
                  key: ValueKey('doc_uploading'),
                  attachment: AiImageAttachment(
                    id: 'u1',
                    path: '',
                    mimeType: '',
                    name: 'notes.pdf',
                    sizeBytes: 2048,
                    documentText: '',
                  ),
                  uploadProgress: 0.45,
                ),
                AiDocumentTile(
                  key: const ValueKey('doc_failed'),
                  attachment: const AiImageAttachment(
                    id: 'u2',
                    path: '',
                    mimeType: '',
                    name: 'broken.docx',
                    sizeBytes: 4096,
                    documentText: '',
                  ),
                  failed: true,
                  onRetry: () => retried += 1,
                ),
              ],
            ),
          ),
        ),
      );
      await _settle(tester);

      expect(find.text('PDF'), findsOneWidget);
      expect(find.text('2.0 KB · ${l10n.aiFileUploading}'), findsOneWidget);
      expect(
        find.descendant(
          of: find.byKey(const ValueKey('doc_uploading')),
          matching: find.byType(FractionallySizedBox),
        ),
        findsOneWidget,
      );

      expect(find.text('DOC'), findsOneWidget);
      expect(find.text(l10n.aiFileUploadFailed), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('doc_failed')));
      await _settle(tester, 2);
      expect(retried, 1);
      expect(tester.takeException(), isNull);
    });

    testWidgets('文档上传失败态移除、同帧重复重试、切换会话与销毁均正确清理临时文件', (tester) async {
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      final tempDir = (await tester.runAsync(
        () => Directory.systemTemp.createTemp('hatu_ai_doc_lifecycle_'),
      ))!;
      addTearDown(() async {
        messenger.setMockMethodCallHandler(nativeBridgeChannel, null);
        if (tempDir.existsSync()) {
          tempDir.deleteSync(recursive: true);
        }
      });

      var nextPicked = const <Map<String, Object?>>[];
      var pickCalls = 0;
      messenger.setMockMethodCallHandler(nativeBridgeChannel, (call) async {
        if (call.method == 'pickAiFiles') {
          pickCalls += 1;
          return nextPicked;
        }
        return null;
      });

      Future<void> waitUntil(bool Function() condition) async {
        for (var i = 0; i < 60; i++) {
          if (condition()) return;
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 25)),
          );
          await tester.pump(const Duration(milliseconds: 30));
        }
      }

      Future<void> triggerPickFile(File file, String name) async {
        final beforeCalls = pickCalls;
        nextPicked = [
          {'path': file.path, 'name': name, 'sizeBytes': file.lengthSync()},
        ];
        await tester.tap(find.byKey(const ValueKey('ai_composer_plus_menu')));
        await _settle(tester);
        await tester.tap(find.text(l10n.aiComposerUploadFile));
        await _settle(tester);
        expect(pickCalls, beforeCalls + 1);
      }

      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      try {
        await _mountHatuApp(tester, size: const Size(390, 844));
        await _openChat(tester);
        final container = ProviderScope.containerOf(
          tester.element(find.byType(AiChatTimeline)),
        );

        // 1) 失败条目手动移除：立即删除临时文件并移除卡片
        final removeFile = File('${tempDir.path}/remove_me.txt')
          ..writeAsBytesSync(const [0xFF, 0xFE, 0x00]);
        await triggerPickFile(removeFile, 'remove_me.txt');
        await waitUntil(
          () => find.text(l10n.aiFileUploadFailed).evaluate().isNotEmpty,
        );
        expect(find.byType(AiDocumentTile), findsOneWidget);
        expect(removeFile.existsSync(), isTrue);
        await _drainToasts(tester);

        await tester.tap(find.byTooltip(l10n.aiFileRemove));
        await _settle(tester, 4);
        await waitUntil(() => !removeFile.existsSync());
        expect(find.byType(AiDocumentTile), findsNothing);
        expect(removeFile.existsSync(), isFalse);

        // 2) 同帧重复触发 onRetry 防重入：仅入队 1 份文档并删除临时文件
        final retryFile = File('${tempDir.path}/retry_once.txt')
          ..writeAsBytesSync(const [0xFF, 0xFE, 0x00]);
        await triggerPickFile(retryFile, 'retry_once.txt');
        await waitUntil(
          () => find.text(l10n.aiFileUploadFailed).evaluate().isNotEmpty,
        );
        expect(retryFile.existsSync(), isTrue);
        await _drainToasts(tester);

        retryFile.writeAsStringSync('重试成功正文');
        final failedTile = tester.widget<AiDocumentTile>(
          find.byType(AiDocumentTile),
        );
        expect(failedTile.failed, isTrue);
        expect(failedTile.onRetry, isNotNull);
        failedTile.onRetry!();
        failedTile.onRetry!();
        await waitUntil(
          () =>
              container
                  .read(aiAssistantControllerProvider)
                  .requireValue
                  .pendingAttachments
                  .isNotEmpty &&
              !retryFile.existsSync(),
        );
        await _settle(tester, 4);
        final pendingAfterRetry = container
            .read(aiAssistantControllerProvider)
            .requireValue
            .pendingAttachments;
        expect(pendingAfterRetry, hasLength(1));
        expect(pendingAfterRetry.single.documentText, '重试成功正文');
        expect(retryFile.existsSync(), isFalse);
        expect(
          find.text(l10n.aiFileError('retry_once.txt', l10n.aiFileReadFailed)),
          findsNothing,
        );

        // 3) 切换会话时清理挂起失败条目并删除临时文件
        final switchFile = File('${tempDir.path}/switch_session.txt')
          ..writeAsBytesSync(const [0xFF, 0xFE, 0x00]);
        await triggerPickFile(switchFile, 'switch_session.txt');
        await waitUntil(
          () => find.text(l10n.aiFileUploadFailed).evaluate().isNotEmpty,
        );
        expect(switchFile.existsSync(), isTrue);
        await _drainToasts(tester);

        await container
            .read(aiAssistantControllerProvider.notifier)
            .startNewSession();
        await _settle(tester, 4);
        await waitUntil(() => !switchFile.existsSync());
        expect(find.text(l10n.aiFileUploadFailed), findsNothing);
        expect(switchFile.existsSync(), isFalse);

        // 4) dispose 时清理挂起失败条目并删除临时文件
        final disposeFile = File('${tempDir.path}/dispose_me.txt')
          ..writeAsBytesSync(const [0xFF, 0xFE, 0x00]);
        await triggerPickFile(disposeFile, 'dispose_me.txt');
        await waitUntil(
          () => find.text(l10n.aiFileUploadFailed).evaluate().isNotEmpty,
        );
        expect(disposeFile.existsSync(), isTrue);
        await _drainToasts(tester);

        await tester.tap(find.text(l10n.aiHubDashboardViewLabel));
        await _settle(tester, 6);
        await waitUntil(() => !disposeFile.existsSync());
        expect(disposeFile.existsSync(), isFalse);
        expect(tester.takeException(), isNull);
      } finally {
        debugDefaultTargetPlatformOverride = null;
      }
    });
  });
}
