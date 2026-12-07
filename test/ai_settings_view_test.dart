import 'dart:async';
import 'dart:convert';

import 'package:drift/native.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hatucampushub/app/ui_localizations.dart';
import 'package:hatucampushub/data/ai/ai_client.dart';
import 'package:hatucampushub/data/ai/ai_config_store.dart';
import 'package:hatucampushub/data/ai/ai_models.dart';
import 'package:hatucampushub/data/app/app_providers.dart';
import 'package:hatucampushub/data/schedule/schedule_import_api.dart';
import 'package:hatucampushub/data/ai/ai_providers.dart';
import 'package:hatucampushub/data/app/app_store.dart';
import 'package:hatucampushub/data/core/school_cache_database.dart';
import 'package:hatucampushub/l10n/l10n.dart';
import 'package:hatucampushub/views/settings/ai_settings_view.dart';
import 'package:prism_ui/prism_ui.dart';

import 'data/homework/homework_fakes.dart';

typedef _AiTestEnv = ({
  AiConfigStore store,
  MemorySecrets secrets,
  FixtureAdapter adapter,
});

Future<_AiTestEnv> _pumpAiSettings(
  WidgetTester tester, {
  AiSettingsState? initialState,
  Map<String, String> initialKeys = const {},
  FixtureAdapter? adapter,
}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(412, 915);
  addTearDown(() {
    tester.view.resetDevicePixelRatio();
    tester.view.resetPhysicalSize();
  });

  final db = SchoolCacheDatabase(NativeDatabase.memory());
  addTearDown(db.close);
  final appStore = AppStore(db);
  final secrets = MemorySecrets();
  final aiStore = AiConfigStore(appStore, storage: secrets);
  if (initialState != null) {
    if (initialKeys.isEmpty) {
      await aiStore.writeState(initialState);
    }
    for (final entry in initialKeys.entries) {
      await aiStore.writeStateWithApiKey(
        initialState,
        initialState.providerById(entry.key)!,
        entry.value,
      );
    }
  }

  final httpAdapter =
      adapter ??
      FixtureAdapter((req) {
        if (req.uri.path.endsWith('/models')) {
          return body(
            jsonEncode({
              'data': [
                {'id': 'deepseek-chat'},
                {'id': 'deepseek-reasoner'},
              ],
            }),
          );
        }
        if (req.uri.path.endsWith('/responses')) {
          return body(jsonEncode({'output_text': 'OK'}));
        }
        return body(
          jsonEncode({
            'choices': [
              {
                'message': {'content': 'OK'},
              },
            ],
          }),
        );
      });
  final client = AiClient(adapter: httpAdapter);
  addTearDown(client.close);

  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        appStoreProvider.overrideWith((_) async => appStore),
        aiConfigStoreProvider.overrideWith((_) async => aiStore),
        aiClientProvider.overrideWithValue(client),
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
          isMobile: true,
          child: BannerHost(stacked: false, topInset: 0, child: child!),
        ),
        onGenerateRoute: (route) =>
            HomeRoute(settings: route, builder: (_) => const AiSettingsView()),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return (store: aiStore, secrets: secrets, adapter: httpAdapter);
}

Future<void> _scrollAndTap(WidgetTester tester, Finder finder) async {
  await Scrollable.ensureVisible(tester.element(finder), alignment: 0.5);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

void main() {
  final l10n = lookupAppLocalizations(const Locale('zh'));
  for (final title in [l10n.aiSettingsButler, l10n.aiSettingsSchedule]) {
    testWidgets('$title 无模型时可直接打开供应商选择', (tester) async {
      await _pumpAiSettings(tester);
      await _scrollAndTap(tester, find.text(title));
      await _scrollAndTap(tester, find.text('添加模型'));
      expect(find.text('DeepSeek'), findsOneWidget);
      expect(find.text('自定义供应商'), findsOneWidget);
    });
  }

  testWidgets('共用模型默认开启，关闭后日程导入使用独立配置', (tester) async {
    final env = await _pumpAiSettings(
      tester,
      initialState: const AiSettingsState(
        providers: [
          AiProviderConfig(
            id: 'first',
            name: 'Provider A',
            baseUrl: 'https://a.example.com/v1',
            protocol: AiProtocol.chatCompletions,
            models: [
              AiModelConfig(
                id: 'a',
                displayName: 'Model A',
                providerId: 'first',
              ),
            ],
          ),
          AiProviderConfig(
            id: 'second',
            name: 'Provider B',
            baseUrl: 'https://b.example.com/v1',
            protocol: AiProtocol.chatCompletions,
            models: [
              AiModelConfig(
                id: 'b',
                displayName: 'Model B',
                providerId: 'second',
              ),
            ],
          ),
        ],
        activeProviderId: 'first',
        activeModelId: 'a',
      ),
      initialKeys: const {'first': 'key-a', 'second': 'key-b'},
    );
    final share = find.byKey(const ValueKey('ai-share-model'));
    expect(tester.widget<Switch>(share).value, isTrue);
    expect((await resolveScheduleModel(env.store))?.model.id, 'a');

    await _scrollAndTap(tester, share);
    expect(tester.widget<Switch>(share).value, isFalse);
    expect(await resolveScheduleModel(env.store), isNull);
    await _scrollAndTap(tester, find.text('日程助手'));
    await _scrollAndTap(tester, find.text('Model B'));

    final schedule = await resolveScheduleModel(env.store);
    expect(schedule?.provider.id, 'second');
    expect(schedule?.model.id, 'b');
    expect(schedule?.apiKey, 'key-b');
    expect((await env.store.readActiveCredentials())?.model.id, 'a');

    Navigator.of(tester.element(find.text('Model B'))).pop();
    await tester.pumpAndSettle();
    await _scrollAndTap(tester, share);
    expect((await resolveScheduleModel(env.store))?.model.id, 'a');
    await _scrollAndTap(tester, share);
    expect((await resolveScheduleModel(env.store))?.model.id, 'b');
  });

  testWidgets('三档权限按序展示，请求批准免弹窗，完全权限需要确认且取消保留原档位', (tester) async {
    final env = await _pumpAiSettings(tester);
    await _scrollAndTap(tester, find.text('AI 助手'));
    final requireApproval = find.text('请求批准');
    final yolo = find.text('YOLO 模式');
    final full = find.text('完全权限');
    expect(requireApproval, findsOneWidget);
    expect(yolo, findsOneWidget);
    expect(full, findsOneWidget);
    expect(find.text('自动审查'), findsNothing);
    expect(find.text('完全放行'), findsNothing);
    expect(
      tester.getTopLeft(requireApproval).dy,
      lessThan(tester.getTopLeft(yolo).dy),
    );
    expect(tester.getTopLeft(yolo).dy, lessThan(tester.getTopLeft(full).dy));

    await _scrollAndTap(tester, requireApproval);
    expect(find.byType(AlertDialog), findsNothing);
    expect(
      await env.store.store.readDevicePreference('ai-harness-permission'),
      'requireApproval',
    );

    await _scrollAndTap(tester, full);
    expect(find.textContaining('开启后，AI 可直接'), findsOneWidget);
    expect(
      tester.widget<AlertDialog>(find.byType(AlertDialog)).destructive,
      isTrue,
    );
    await _scrollAndTap(tester, find.text('取消'));
    expect(find.byType(AlertDialog), findsNothing);
    expect(
      await env.store.store.readDevicePreference('ai-harness-permission'),
      'requireApproval',
    );

    await _scrollAndTap(tester, full);
    await _scrollAndTap(tester, find.text('仍要开启'));
    expect(
      await env.store.store.readDevicePreference('ai-harness-permission'),
      'fullAccess',
    );
    await _scrollAndTap(tester, yolo);
    expect(find.byType(AlertDialog), findsNothing);
    expect(
      await env.store.store.readDevicePreference('ai-harness-permission'),
      'autoReview',
    );
  });

  testWidgets('空态顶部展示引导卡并提供五个预设和自定义供应商', (tester) async {
    await _pumpAiSettings(tester);

    expect(find.text('AI'), findsOneWidget);
    expect(
      find.ancestor(of: find.text('连接模型服务'), matching: find.byType(Card)),
      findsOneWidget,
    );
    expect(find.text('共用模型'), findsNothing);
    expect(find.byKey(const ValueKey('ai-share-model')), findsNothing);
    expect(find.text('添加 AI 供应商'), findsOneWidget);

    await tester.tap(find.text('添加 AI 供应商'));
    await tester.pumpAndSettle();

    expect(find.text('Xiaomi MiMo'), findsOneWidget);
    expect(find.text('DeepSeek'), findsOneWidget);
    expect(find.text('Kimi (Moonshot)'), findsOneWidget);
    expect(find.text('火山引擎'), findsOneWidget);
    expect(find.text('智谱 GLM'), findsOneWidget);
    expect(find.text('自定义供应商'), findsOneWidget);
  });

  testWidgets('完整两步 SOP：Step 1 协议提示与凭据 -> Step 2 隐藏输入并自动拉取/测速/自定义模型 -> 完成设置', (
    tester,
  ) async {
    final modelsGate = Completer<void>();
    final adapter = FixtureAdapter((req) async {
      if (req.uri.path.endsWith('/models')) {
        await modelsGate.future;
        return body(
          jsonEncode({
            'data': [
              {'id': 'deepseek-chat'},
              {'id': 'deepseek-reasoner'},
            ],
          }),
        );
      }
      return body(
        jsonEncode({
          'choices': [
            {
              'message': {'content': 'OK'},
            },
          ],
        }),
      );
    });

    final env = await _pumpAiSettings(tester, adapter: adapter);

    // 点击空态主按钮打开供应商弹窗，再选择 DeepSeek 进入 Step 1。
    await tester.tap(find.text('添加 AI 供应商'));
    await tester.pumpAndSettle();
    await _scrollAndTap(tester, find.text('DeepSeek'));

    // Step 1 默认 OpenAI Chat Completions 协议且有清晰提示。
    expect(find.text('Chat Completions'), findsOneWidget);
    expect(find.text('Responses'), findsOneWidget);
    expect(
      find.textContaining('默认使用 OpenAI Chat Completions 协议'),
      findsOneWidget,
    );
    expect(find.byKey(const ValueKey('ai-base-url-field')), findsOneWidget);
    expect(find.byKey(const ValueKey('ai-api-key-field')), findsOneWidget);
    expect(find.text('去哪里申请 API Key'), findsOneWidget);

    // 填写 API Key 并点击「下一步」。
    await tester.enterText(
      find.byKey(const ValueKey('ai-api-key-field')),
      'sk-deepseek-demo',
    );
    await tester.pumpAndSettle();
    final nextButton = find.byKey(const ValueKey('ai-wizard-next-button'));
    await Scrollable.ensureVisible(tester.element(nextButton), alignment: 0.5);
    await tester.pumpAndSettle();
    await tester.tap(nextButton);
    // AnimatedSwitcher (220ms) 切换至 Step 2，同时 ActivityIndicator 仍在旋转，不可 pumpAndSettle。
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    // Step 2：URL 与 API Key 输入框消失，进入「正在从接口获取模型列表…」状态。
    expect(find.byKey(const ValueKey('ai-base-url-field')), findsNothing);
    expect(find.byKey(const ValueKey('ai-api-key-field')), findsNothing);
    expect(find.text('正在从接口获取模型列表…'), findsOneWidget);

    // 模型列表返回。
    modelsGate.complete();
    await tester.pumpAndSettle();

    expect(find.text('deepseek-chat'), findsOneWidget);
    expect(find.text('deepseek-reasoner'), findsOneWidget);
    expect(find.text('思考: 中'), findsOneWidget);

    // 在 Step 2 直接测速第一个模型。
    await tester.tap(find.byTooltip('测试/测速').first);
    await tester.pumpAndSettle();
    expect(find.textContaining('ms'), findsWidgets);

    // 点击「+ 自定义模型」，填写全部自定义参数。
    await tester.tap(find.text('+ 自定义模型'));
    await tester.pumpAndSettle();
    expect(
      find.byKey(const ValueKey('ai-model-provider-id-field')),
      findsNothing,
    );
    final modelId = find.byKey(const ValueKey('ai-model-id-field'));
    final saveModel = find.byKey(const ValueKey('ai-model-save-button'));
    await tester.enterText(modelId, 'deepseek-chat');
    await _scrollAndTap(tester, saveModel);
    expect(find.text(l10n.aiSettingsDuplicateModelId), findsOneWidget);
    await Scrollable.ensureVisible(tester.element(modelId), alignment: 0.5);
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('ai-model-display-name-field')),
      '视觉主力模型',
    );
    await tester.enterText(modelId, 'my-vision-pro');
    await tester.enterText(
      find.byKey(const ValueKey('ai-model-endpoint-field')),
      'https://api.deepseek.com/v1/custom',
    );
    await _scrollAndTap(tester, find.byType(Switch));
    await _scrollAndTap(tester, saveModel);

    expect(find.text('视觉主力模型'), findsOneWidget);
    expect(find.text('识图'), findsOneWidget);

    // 点击「完成设置」，返回主页并持久化。
    await _scrollAndTap(
      tester,
      find.byKey(const ValueKey('ai-wizard-complete-button')),
    );

    expect(find.text('当前使用模型'), findsOneWidget);
    expect(find.text('连接模型服务'), findsNothing);
    expect(find.text('DeepSeek'), findsWidgets);
    expect(find.text('视觉主力模型'), findsWidgets);

    final saved = await env.store.readState();
    expect(saved.providers, hasLength(1));
    expect(
      saved.providers.single.models
          .singleWhere((m) => m.id == 'my-vision-pro')
          .providerId,
      saved.providers.single.id,
    );
    expect(
      await env.store.readApiKey(saved.providers.single),
      'sk-deepseek-demo',
    );

    // 等待底部 Toast 定时器自然收尾。
    await tester.pump(const Duration(seconds: 4));
    await tester.pumpAndSettle();
  });

  for (final reduced in [false, true]) {
    testWidgets('服务商向导切换步骤的过渡（减少动画 $reduced）', (tester) async {
      tester.binding.platformDispatcher.accessibilityFeaturesTestValue =
          FakeAccessibilityFeatures(disableAnimations: reduced);
      addTearDown(
        tester.binding.platformDispatcher.clearAccessibilityFeaturesTestValue,
      );
      await _pumpAiSettings(tester);

      await tester.tap(find.text('添加 AI 供应商'));
      await tester.pumpAndSettle();
      await _scrollAndTap(tester, find.text('DeepSeek'));
      await tester.enterText(
        find.byKey(const ValueKey('ai-api-key-field')),
        'sk-deepseek-demo',
      );
      await tester.pumpAndSettle();
      final nextButton = find.byKey(const ValueKey('ai-wizard-next-button'));
      await Scrollable.ensureVisible(
        tester.element(nextButton),
        alignment: 0.5,
      );
      await tester.pumpAndSettle();
      await tester.tap(nextButton);
      await tester.pump();

      final step1Field = find.byKey(const ValueKey('ai-api-key-field'));
      final switcher = find.byType(AnimatedSwitcher);
      if (reduced) {
        // 减少动画时跳过 AnimatedSwitcher，旧步骤不留退场帧。
        expect(switcher, findsNothing);
        expect(step1Field, findsNothing);
      } else {
        final widget = tester.widget<AnimatedSwitcher>(switcher);
        expect(widget.duration, const Duration(milliseconds: 220));
        expect(widget.switchInCurve, Curves.easeOutCubic);
        expect(widget.switchOutCurve, Curves.easeInCubic);
        expect(step1Field, findsOneWidget);
      }
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pump();
      expect(step1Field, findsNothing);
    });
  }

  testWidgets('主界面支持按供应商分组列表快速切换激活模型与实时测速', (tester) async {
    final env = await _pumpAiSettings(
      tester,
      initialState: const AiSettingsState(
        providers: [
          AiProviderConfig(
            id: 'deepseek',
            name: 'DeepSeek',
            baseUrl: 'https://api.deepseek.com/v1',
            protocol: AiProtocol.chatCompletions,
            models: [
              AiModelConfig(
                id: 'deepseek-chat',
                displayName: 'DeepSeek V3',
                providerId: 'deepseek',
              ),
              AiModelConfig(
                id: 'deepseek-reasoner',
                displayName: 'DeepSeek R1',
                providerId: 'deepseek',
                reasoningEffort: AiReasoningEffort.high,
              ),
            ],
          ),
          AiProviderConfig(
            id: 'volcengine',
            name: '火山引擎',
            baseUrl: 'https://ark.cn-beijing.volces.com/api/v3',
            protocol: AiProtocol.responses,
            models: [
              AiModelConfig(
                id: 'doubao-seed',
                displayName: '豆包 Seed',
                providerId: 'volcengine',
                supportsVision: true,
              ),
            ],
          ),
        ],
        activeProviderId: 'deepseek',
        activeModelId: 'deepseek-chat',
      ),
      initialKeys: const {'deepseek': 'sk-ds', 'volcengine': 'sk-ark'},
    );

    expect(find.text('当前使用模型'), findsOneWidget);
    expect(find.text('DeepSeek V3'), findsWidgets);
    expect(find.text('火山引擎'), findsOneWidget);

    // 点击「豆包 Seed」即刻切换激活模型。
    await _scrollAndTap(tester, find.text('豆包 Seed'));
    final afterSwitch = await env.store.readState();
    expect(afterSwitch.activeProviderId, 'volcengine');
    expect(afterSwitch.activeModelId, 'doubao-seed');

    // 点击顶部当前模型的「测速」按钮，触发 Responses 协议测速并展示耗时徽章。
    await _scrollAndTap(tester, find.text('测速'));
    expect(
      env.adapter.requests.last.uri.toString(),
      'https://ark.cn-beijing.volces.com/api/v3/responses',
    );
    expect(find.textContaining('✓'), findsWidgets);

    // 等待底部 Toast 定时器自然收尾。
    await tester.pump(const Duration(seconds: 4));
    await tester.pumpAndSettle();
  });

  testWidgets('语义召回设置可保存 embedding 供应商与模型', (tester) async {
    final env = await _pumpAiSettings(
      tester,
      initialState: const AiSettingsState(
        providers: [
          AiProviderConfig(
            id: 'first',
            name: 'Provider A',
            baseUrl: 'https://a.example.com/v1',
            protocol: AiProtocol.chatCompletions,
            models: [
              AiModelConfig(
                id: 'a',
                displayName: 'Model A',
                providerId: 'first',
              ),
            ],
          ),
        ],
        activeProviderId: 'first',
        activeModelId: 'a',
      ),
      initialKeys: const {'first': 'sk-test'},
    );
    final l10n = lookupAppLocalizations(const Locale('zh'));
    await _scrollAndTap(tester, find.text(l10n.aiSettingsButler));
    final title = find.text(l10n.aiSettingsEmbeddingTitle);
    await Scrollable.ensureVisible(tester.element(title), alignment: 0.2);
    await tester.pumpAndSettle();
    expect(title, findsOneWidget);
    expect(find.text(l10n.aiSettingsCurationTitle), findsWidgets);

    final toggle = find.byType(Switch).first;
    await tester.tap(toggle);
    await tester.pumpAndSettle();
    await _scrollAndTap(tester, find.text(l10n.aiSettingsEmbeddingProvider));
    await tester.tap(find.text('Provider A').last);
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('ai_settings_embedding_model')),
      'text-embedding-3-small',
    );
    await tester.pumpAndSettle();
    await _scrollAndTap(tester, find.text(l10n.aiHubSaveAction));
    final state = await env.store.readState();
    expect(state.embedding.enabled, isTrue);
    expect(state.embedding.providerId, 'first');
    expect(state.embedding.modelId, 'text-embedding-3-small');
    await tester.pump(const Duration(seconds: 3));
    await tester.pumpAndSettle();
  });

  testWidgets('供应商换源不继承已保存和已输入的密钥，同源改路径仍可用', (tester) async {
    final env = await _pumpAiSettings(
      tester,
      initialState: const AiSettingsState(
        providers: [
          AiProviderConfig(
            id: 'provider',
            name: 'Provider',
            baseUrl: 'https://original.invalid/v1',
            protocol: AiProtocol.chatCompletions,
          ),
        ],
      ),
      initialKeys: const {'provider': 'old-key'},
    );
    await _scrollAndTap(tester, find.byTooltip(l10n.aiSettingsEditProvider));
    final baseUrl = find.byKey(const ValueKey('ai-base-url-field'));
    final apiKey = find.byKey(const ValueKey('ai-api-key-field'));
    await tester.enterText(baseUrl, 'https://updated.invalid/v1');
    final nextButton = find.byKey(const ValueKey('ai-wizard-next-button'));
    await _scrollAndTap(tester, nextButton);
    expect(find.text(l10n.aiSettingsNeedKey), findsOneWidget);
    expect(env.adapter.requests, isEmpty);

    await tester.enterText(baseUrl, 'https://original.invalid/v1');
    await tester.enterText(apiKey, 'replacement-for-original');
    await tester.enterText(baseUrl, 'https://updated.invalid/v1');
    await _scrollAndTap(tester, nextButton);
    expect(find.text(l10n.aiSettingsNeedKey), findsOneWidget);
    expect(env.adapter.requests, isEmpty);

    await tester.enterText(apiKey, 'new-key');
    await tester.enterText(baseUrl, 'https://updated.invalid:443/v2');
    await _scrollAndTap(tester, nextButton);
    final request = env.adapter.requests.single;
    expect(request.uri.host, 'updated.invalid');
    expect(request.uri.path, '/v2/models');
    expect(request.headers['Authorization'], 'Bearer new-key');
    final saved = await env.store.readState();
    expect(await env.store.readApiKey(saved.providers.single), 'old-key');
  });

  testWidgets('重复添加已配置的预设供应商提示冲突并保留原配置', (tester) async {
    const provider = AiProviderConfig(
      id: 'deepseek',
      name: '已有供应商',
      baseUrl: 'https://original.invalid/v1',
    );
    final env = await _pumpAiSettings(
      tester,
      initialState: const AiSettingsState(providers: [provider]),
      initialKeys: const {'deepseek': 'original-key'},
    );
    await _scrollAndTap(
      tester,
      find.byTooltip(l10n.aiSettingsAdd).hitTestable().first,
    );
    await _scrollAndTap(tester, find.text('DeepSeek'));
    await tester.enterText(
      find.byKey(const ValueKey('ai-api-key-field')),
      'replacement-key',
    );
    await _scrollAndTap(
      tester,
      find.byKey(const ValueKey('ai-wizard-next-button')),
    );
    expect(find.text(l10n.aiSettingsDuplicateProviderId), findsOneWidget);
    expect(env.adapter.requests, isEmpty);
    expect((await env.store.readState()).providers, [provider]);
    expect(await env.store.readApiKey(provider), 'original-key');
  });
}
