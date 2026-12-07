import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hatucampushub/data/ai/ai_client.dart';
import 'package:hatucampushub/data/ai/ai_config_store.dart';
import 'package:hatucampushub/data/ai/ai_conversation_models.dart';
import 'package:hatucampushub/data/ai/ai_models.dart';
import 'package:hatucampushub/data/ai/ai_provider_presets.dart';
import 'package:hatucampushub/data/ai/ai_providers.dart';
import 'package:hatucampushub/data/app/app_store.dart';
import 'package:hatucampushub/data/core/school_cache_database.dart';
import 'package:hatucampushub/data/schedule/schedule_import_api.dart';
import 'package:hatucampushub/data/security/password_protection.dart';

import '../homework/homework_fakes.dart';

class _ReadFailingSecrets extends MemorySecrets {
  bool failRead = false;

  @override
  Future<String?> read(SecretPurpose purpose) async {
    if (failRead) throw StateError('Key vault temporarily unavailable');
    return super.read(purpose);
  }
}

class _FailingPreferenceStore extends AppStore {
  _FailingPreferenceStore(super.database);

  bool failWrite = false;
  Future<void> Function()? beforeWrite;
  int reads = 0;

  @override
  Future<String?> readDevicePreference(String key) {
    reads++;
    return super.readDevicePreference(key);
  }

  @override
  Future<void> writeDevicePreference(String key, String value) async {
    if (failWrite) throw StateError('Preference write failed');
    await beforeWrite?.call();
    await super.writeDevicePreference(key, value);
  }
}

class _ConfirmFailingSecrets extends MemorySecrets {
  bool failNextConfirmation = false;

  @override
  Future<void> write(SecretPurpose purpose, String value) async {
    await super.write(purpose, value);
    _confirm();
  }

  @override
  Future<void> delete(SecretPurpose purpose) async {
    await super.delete(purpose);
    _confirm();
  }

  void _confirm() {
    if (!failNextConfirmation) return;
    failNextConfirmation = false;
    throw StateError('Secret mutation could not be confirmed');
  }
}

void main() {
  for (final protocol in AiProtocol.values) {
    test('文件内容进入 ${protocol.name} 用户请求，扫描页复用图片字段', () async {
      final adapter = FixtureAdapter(
        (_) => body(
          protocol == AiProtocol.responses
              ? '{"output_text":"ok"}'
              : '{"choices":[{"message":{"content":"ok"}}]}',
        ),
      );
      final client = AiClient(adapter: adapter);
      addTearDown(client.close);
      await client
          .streamConversation(
            provider: AiProviderConfig(
              id: 'p',
              name: 'P',
              baseUrl: 'https://test.invalid/v1',
              protocol: protocol,
            ),
            model: const AiModelConfig(
              id: 'm',
              displayName: 'M',
              providerId: 'p',
              supportsVision: true,
            ),
            apiKey: 'test',
            systemPrompt: 'system only',
            messages: const [
              AiConversationMessage(
                role: AiConversationRole.user,
                text: 'request',
                attachments: [
                  AiImageAttachment(
                    id: 'data',
                    path: '',
                    mimeType: '',
                    name: 'sample.pdf',
                    sizeBytes: 42,
                    documentText: 'document contents',
                    scannedPages: ['YWJj'],
                  ),
                ],
              ),
            ],
          )
          .drain<void>();
      final request = adapter.requests.single.data as Map<String, dynamic>;
      final items =
          request[protocol == AiProtocol.responses ? 'input' : 'messages']
              as List;
      final user = items.singleWhere((dynamic item) => item['role'] == 'user');
      final other = items.where((dynamic item) => item['role'] != 'user');
      expect(jsonEncode(user), contains('BEGIN ATTACHED FILE'));
      expect(jsonEncode(user), contains('document contents'));
      expect(jsonEncode(user), contains('data:image/jpeg;base64,YWJj'));
      expect(jsonEncode(other.toList()), isNot(contains('document contents')));
      expect(request['instructions'], isNot(contains('document contents')));
    });
  }
  group('AiProviderPresets & 能力推断', () {
    test('内置 6 个主流供应商预设完整且均为 HTTPS', () {
      expect(aiProviderPresets.map((p) => p.id), [
        'xiaomi_mimo',
        'deepseek',
        'kimi',
        'volcengine',
        'zhipu_glm',
        'teleai',
      ]);
      for (final preset in aiProviderPresets) {
        expect(preset.baseUrl, startsWith('https://'));
        expect(preset.defaultProtocol, AiProtocol.chatCompletions);
      }
    });

    test('智能推断识图、思考强度与上下文窗口', () {
      final deepseekChat = inferAiModelCapabilities(
        'deepseek-chat',
        'deepseek',
      );
      expect(deepseekChat.supportsVision, isFalse);
      expect(deepseekChat.reasoningEffort, AiReasoningEffort.none);
      expect(deepseekChat.inputContextLength, 128000);
      expect(deepseekChat.outputContextLength, 8192);

      final deepseekR1 = inferAiModelCapabilities(
        'deepseek-reasoner',
        'deepseek',
      );
      expect(deepseekR1.supportsVision, isFalse);
      expect(deepseekR1.reasoningEffort, AiReasoningEffort.medium);
      expect(deepseekR1.outputContextLength, 32768);

      final mimoRl = inferAiModelCapabilities('mimo-v2-rl', 'xiaomi_mimo');
      expect(mimoRl.reasoningEffort, AiReasoningEffort.medium);

      final glmVision = inferAiModelCapabilities('glm-4.5v', 'zhipu_glm');
      expect(glmVision.supportsVision, isTrue);

      final kimi = inferAiModelCapabilities('kimi-k2-thinking', 'kimi');
      expect(kimi.supportsVision, isTrue);
      expect(kimi.reasoningEffort, AiReasoningEffort.medium);

      final gemini = inferAiModelCapabilities('gemini-2.5-pro', 'custom');
      expect(gemini.supportsVision, isTrue);
      expect(gemini.inputContextLength, 1000000);
      expect(gemini.outputContextLength, 65536);

      final doubao32k = inferAiModelCapabilities(
        'doubao-1-5-vision-pro-32k',
        'volcengine',
      );
      expect(doubao32k.supportsVision, isTrue);
      expect(doubao32k.inputContextLength, 32000);
    });
  });

  group('AiConfigStore 持久化与多供应商状态管理', () {
    late SchoolCacheDatabase db;
    late AppStore appStore;
    late MemorySecrets secrets;
    late AiConfigStore configStore;

    setUp(() {
      db = SchoolCacheDatabase(NativeDatabase.memory());
      addTearDown(db.close);
      appStore = AppStore(db);
      secrets = MemorySecrets();
      configStore = AiConfigStore(appStore, storage: secrets);
    });

    Future<AiSettingsNotifier> bootSettings() async {
      final container = ProviderContainer(
        overrides: [
          aiConfigStoreProvider.overrideWith((_) async => configStore),
        ],
      );
      addTearDown(container.dispose);
      await container.read(aiSettingsProvider.future);
      return container.read(aiSettingsProvider.notifier);
    }

    test('新增供应商禁止覆盖已有 ID，旧编辑也不能覆盖更新或恢复删除', () async {
      const provider = AiProviderConfig(
        id: 'p',
        name: 'Original',
        baseUrl: 'https://api.invalid/v1',
      );
      final settings = await bootSettings();
      await settings.saveProviderWithModels(provider, 'original-key');
      final edit = provider.copyWith(name: 'Updated');
      await expectLater(
        settings.saveProviderWithModels(edit, 'duplicate-key'),
        throwsA(AiProviderSaveConflict.duplicateId),
      );
      expect((await configStore.readState()).providers, [provider]);
      expect(await configStore.readApiKey(provider), 'original-key');

      await settings.saveProviderWithModels(
        edit,
        'updated-key',
        existingProvider: provider,
      );
      final stale = provider.copyWith(name: 'Stale draft');
      await expectLater(
        settings.saveProviderWithModels(
          stale,
          'stale-key',
          existingProvider: provider,
        ),
        throwsA(AiProviderSaveConflict.staleEdit),
      );
      expect((await configStore.readState()).providers, [edit]);
      expect(await configStore.readApiKey(provider), 'updated-key');

      await settings.deleteProvider(provider.id);
      await expectLater(
        settings.saveProviderWithModels(
          edit,
          'stale-key',
          existingProvider: edit,
        ),
        throwsA(AiProviderSaveConflict.staleEdit),
      );
      expect((await configStore.readState()).providers, isEmpty);
      expect(await configStore.readApiKey(provider), isNull);
    });

    test('密钥保险库不可读或内容损坏时更新和删除都保留原记录', () async {
      const purpose = SecretPurpose.aiProviderKeys;
      const provider = AiProviderConfig(
        id: 'p',
        name: 'Provider',
        baseUrl: 'https://api.invalid/v1',
      );
      const state = AiSettingsState(providers: [provider]);
      final faultySecrets = _ReadFailingSecrets();
      final store = AiConfigStore(appStore, storage: faultySecrets);
      await store.writeStateWithApiKey(state, provider, 'original-key');
      final rawVault = faultySecrets.values[purpose]!;
      final edit = provider.copyWith(name: 'Replacement');
      final editedState = state.copyWith(providers: [edit]);
      Future<void> expectWritesBlocked(Matcher error, String original) async {
        await expectLater(
          store.writeStateWithApiKey(editedState, edit, 'replacement-key'),
          throwsA(error),
        );
        await expectLater(
          store.writeStateWithoutApiKey(const AiSettingsState(), provider.id),
          throwsA(error),
        );
        expect(faultySecrets.values[purpose], original);
        expect(await store.readState(), state);
      }

      faultySecrets.failRead = true;
      expect(await store.readApiKey(provider), isNull);
      await expectWritesBlocked(isA<StateError>(), rawVault);
      faultySecrets.failRead = false;

      faultySecrets.values[purpose] = '{';
      expect(await store.readApiKey(provider), isNull);
      await expectWritesBlocked(isA<FormatException>(), '{');

      final envelope = jsonDecode(rawVault) as Map<String, dynamic>;
      final keys =
          jsonDecode(envelope['value'] as String) as Map<String, dynamic>;
      keys['other'] = {'key': 'incomplete-key'};
      envelope['value'] = jsonEncode(keys);
      final partialVault = jsonEncode(envelope);
      faultySecrets.values[purpose] = partialVault;
      expect(await store.readApiKey(provider), 'original-key');
      await expectWritesBlocked(isA<FormatException>(), partialVault);
    });

    test('删除供应商的设置写入失败时恢复密钥，重试只删除目标密钥', () async {
      final preferences = _FailingPreferenceStore(db);
      configStore = AiConfigStore(preferences, storage: secrets);
      const provider = AiProviderConfig(
        id: 'p',
        name: 'Provider',
        baseUrl: 'https://api.invalid/v1',
      );
      const other = AiProviderConfig(
        id: 'q',
        name: 'Other',
        baseUrl: 'https://other.invalid/v1',
      );
      final settings = await bootSettings();
      await settings.saveProviderWithModels(provider, 'first-key');
      await settings.saveProviderWithModels(other, 'second-key');

      preferences.failWrite = true;
      await expectLater(settings.deleteProvider(provider.id), throwsStateError);
      expect((await configStore.readState()).providers, [provider, other]);
      expect(await configStore.readApiKey(provider), 'first-key');
      expect(await configStore.readApiKey(other), 'second-key');

      preferences.failWrite = false;
      await settings.deleteProvider(provider.id);
      expect((await configStore.readState()).providers, [other]);
      expect(await configStore.readApiKey(provider), isNull);
      expect(await configStore.readApiKey(other), 'second-key');
    });

    test('密文已经写入或删除而确认失败时恢复原密文', () async {
      const provider = AiProviderConfig(
        id: 'p',
        name: 'Provider',
        baseUrl: 'https://api.invalid/v1',
      );
      const state = AiSettingsState(providers: [provider]);
      final faultySecrets = _ConfirmFailingSecrets();
      final store = AiConfigStore(appStore, storage: faultySecrets);
      await store.writeStateWithApiKey(state, provider, 'original-key');

      final edit = provider.copyWith(name: 'Replacement');
      faultySecrets.failNextConfirmation = true;
      await expectLater(
        store.writeStateWithApiKey(
          state.copyWith(providers: [edit]),
          edit,
          'new-key',
        ),
        throwsStateError,
      );
      expect(await store.readState(), state);
      expect(await store.readApiKey(provider), 'original-key');

      faultySecrets.failNextConfirmation = true;
      await expectLater(
        store.writeStateWithoutApiKey(const AiSettingsState(), provider.id),
        throwsStateError,
      );
      expect(await store.readState(), state);
      expect(await store.readApiKey(provider), 'original-key');
    });

    test('读取当前模型及密钥等待同一次配置写入完成', () async {
      final preferences = _FailingPreferenceStore(db);
      final store = AiConfigStore(preferences, storage: secrets);
      const first = AiModelConfig(
        id: 'old',
        displayName: 'Old',
        providerId: 'p',
      );
      const provider = AiProviderConfig(
        id: 'p',
        name: 'Provider',
        baseUrl: 'https://api.invalid/v1',
        models: [first],
      );
      const state = AiSettingsState(
        providers: [provider],
        activeProviderId: 'p',
        activeModelId: 'old',
      );
      await store.writeStateWithApiKey(state, provider, 'old-key');

      final reachedPreference = Completer<void>();
      final resume = Completer<void>();
      preferences.beforeWrite = () {
        reachedPreference.complete();
        return resume.future;
      };
      final updated = provider.copyWith(models: [first.copyWith(id: 'new')]);
      final write = store.writeStateWithApiKey(
        state.copyWith(providers: [updated], activeModelId: 'new'),
        updated,
        'new-key',
      );
      await reachedPreference.future;
      final read = store.readActiveCredentials();
      final readsBeforeCommit = preferences.reads;
      resume.complete();
      await write;

      final credentials = await read;
      expect(readsBeforeCommit, 0);
      expect(credentials?.model.id, 'new');
      expect(credentials?.apiKey, 'new-key');
    });

    test('同一供应商禁止重复模型，重命名同步保留三个引用', () async {
      const first = AiModelConfig(
        id: 'first',
        displayName: 'First',
        providerId: 'wrong',
      );
      const second = AiModelConfig(
        id: 'second',
        displayName: 'Second',
        providerId: 'p',
      );
      const provider = AiProviderConfig(
        id: 'p',
        name: 'Provider',
        baseUrl: 'https://api.invalid/v1',
        models: [first, second],
      );
      final settings = await bootSettings();
      await settings.saveProviderWithModels(provider, 'test-key');
      await settings.setShareScheduleModel(false);
      await settings.selectScheduleModel('p', 'first');
      await settings.setEmbedding(
        const AiEmbeddingSettings(providerId: 'p', modelId: 'first'),
      );

      final before = await configStore.readState();
      expect(before.providers.single.models.map((m) => m.providerId), [
        'p',
        'p',
      ]);
      for (final save in [
        () => settings.upsertModel('p', second, previousModelId: 'first'),
        () => settings.upsertModel('p', second, requireNew: true),
        () => settings.saveProviderWithModels(
          provider.copyWith(
            models: [
              first,
              first.copyWith(id: ' first '),
            ],
          ),
          '',
          existingProvider: before.providers.single,
        ),
      ]) {
        await expectLater(save(), throwsA(isA<AiModelIdConflict>()));
      }
      expect(await configStore.readState(), before);

      final renamed = first.copyWith(id: 'renamed');
      await settings.upsertModel('p', renamed, previousModelId: 'first');
      final afterEdit = await configStore.readState();
      expect(afterEdit.activeModelId, 'renamed');
      expect(afterEdit.scheduleSelection, ('p', 'renamed'));
      expect(afterEdit.embedding.modelId, 'renamed');
      expect(afterEdit.embedding.enabled, isFalse);

      await settings.saveProviderWithModels(
        provider.copyWith(
          models: [
            second,
            renamed.copyWith(id: 'final'),
          ],
        ),
        '',
        existingProvider: afterEdit.providers.single,
        renamedModelIds: const {'renamed': 'final'},
      );
      final afterWizard = await configStore.readState();
      expect(afterWizard.activeModelId, 'final');
      expect(afterWizard.scheduleSelection, ('p', 'final'));
      expect(afterWizard.embedding.modelId, 'final');
    });

    test('测速结果仅写入发起探测时使用的模型、供应商端点和密钥', () async {
      const model = AiModelConfig(id: 'm', displayName: 'M', providerId: 'p');
      const provider = AiProviderConfig(
        id: 'p',
        name: 'Provider',
        baseUrl: 'https://api.invalid/v1',
        models: [model],
      );
      final settings = await bootSettings();
      await settings.saveProviderWithModels(provider, 'first-key');
      final updatedModel = model.copyWith(customEndpoint: '/v2/completions');
      final updatedProvider = provider.copyWith(
        baseUrl: 'https://api.invalid/v2',
        models: [updatedModel],
      );
      await settings.saveProviderWithModels(
        updatedProvider,
        'next-key',
        existingProvider: provider,
      );

      for (final (source, testedModel, key) in [
        (provider, updatedModel, 'next-key'),
        (updatedProvider, model, 'next-key'),
        (updatedProvider, updatedModel, 'first-key'),
      ]) {
        expect(
          await settings.updateModelTestResult(
            source,
            testedModel,
            testedApiKey: key,
            ok: false,
            latencyMs: 90,
          ),
          isFalse,
        );
      }
      expect((await configStore.readState()).activeModel?.lastTestOk, isNull);
      expect(
        await settings.updateModelTestResult(
          updatedProvider,
          updatedModel,
          testedApiKey: 'next-key',
          ok: true,
          latencyMs: 50,
        ),
        isTrue,
      );
      expect((await configStore.readState()).activeModel?.lastLatencyMs, 50);
    });

    test('供应商改源须提供新密钥，按旧来源读取不会拿到新密钥', () async {
      const provider = AiProviderConfig(
        id: 'test',
        name: 'Test',
        baseUrl: 'https://a.invalid/v1',
        protocol: AiProtocol.chatCompletions,
      );
      const current = AiSettingsState(providers: [provider]);
      await configStore.writeStateWithApiKey(current, provider, 'first-key');

      final sameOrigin = provider.copyWith(baseUrl: 'https://a.invalid:443/v2');
      final sameOriginState = current.copyWith(providers: [sameOrigin]);
      await configStore.writeStateWithApiKey(sameOriginState, sameOrigin, '');
      expect(await configStore.readApiKey(sameOrigin), 'first-key');

      final otherOrigin = provider.copyWith(baseUrl: 'https://b.invalid/v1');
      final otherState = current.copyWith(providers: [otherOrigin]);
      await expectLater(
        configStore.writeStateWithApiKey(otherState, otherOrigin, ''),
        throwsA(isA<AiClientException>()),
      );
      expect(await configStore.readState(), sameOriginState);
      expect(await configStore.readApiKey(sameOrigin), 'first-key');

      await configStore.writeStateWithApiKey(
        otherState,
        otherOrigin,
        'next-key',
      );
      expect(await configStore.readApiKey(otherOrigin), 'next-key');
      expect(await configStore.readApiKey(provider), isNull);
    });

    test('完整读写供应商配置与安全密钥池', () async {
      const model = AiModelConfig(
        id: 'deepseek-reasoner',
        displayName: 'DeepSeek R1',
        providerId: 'deepseek',
        customEndpoint: 'https://custom.deepseek.invalid/v1',
        inputContextLength: 128000,
        outputContextLength: 32768,
        supportsVision: false,
        reasoningEffort: AiReasoningEffort.high,
        lastLatencyMs: 320,
        lastTestOk: true,
      );
      const state = AiSettingsState(
        providers: [
          AiProviderConfig(
            id: 'deepseek',
            name: 'DeepSeek',
            presetId: 'deepseek',
            baseUrl: 'https://api.deepseek.com/v1',
            protocol: AiProtocol.responses,
            models: [model],
          ),
        ],
        activeProviderId: 'deepseek',
        activeModelId: 'deepseek-reasoner',
      );

      final provider = state.providers.single;
      await configStore.writeStateWithApiKey(state, provider, 'sk-secret-123');

      final restored = await configStore.readState();
      expect(restored, state);
      expect(restored.isConfigured, isTrue);
      expect(await configStore.readApiKey(provider), 'sk-secret-123');

      // 偏好中不含明文 API Key。
      expect(
        await appStore.readDevicePreference('ai-interface-settings'),
        isNot(contains('sk-secret-123')),
      );

      final creds = await configStore.readActiveCredentials();
      expect(creds, isNotNull);
      expect(creds!.provider.id, 'deepseek');
      expect(creds.model.id, 'deepseek-reasoner');
      expect(creds.apiKey, 'sk-secret-123');

      await configStore.writeStateWithoutApiKey(
        const AiSettingsState(),
        provider.id,
      );
      expect((await configStore.readState()).providers, isEmpty);
      expect(await configStore.readApiKey(provider), isNull);
      expect(await configStore.readActiveCredentials(), isNull);
    });
  });

  group('AiClient 双协议与测速', () {
    const source = AiProviderConfig(
      id: 'p',
      name: 'P',
      baseUrl: 'https://api.invalid/v1',
      protocol: AiProtocol.chatCompletions,
    );
    const model = AiModelConfig(id: 'm', displayName: 'M', providerId: 'p');

    test('模型端点切换协议、主机或端口时发请求前拦截', () async {
      final adapter = FixtureAdapter((_) => body('{}'));
      final client = AiClient(adapter: adapter);
      addTearDown(client.close);

      for (final endpoint in [
        'http://api.invalid/v1',
        'https://other.invalid/v1',
        'https://api.invalid:8443/v1',
      ]) {
        final result = await client.testModel(
          provider: source,
          model: model.copyWith(customEndpoint: endpoint),
          apiKey: 'test-key',
        );
        expect(result.ok, isFalse);
      }
      expect(adapter.requests, isEmpty);
    });

    for (final (index, (protocol, frames)) in [
      (
        AiProtocol.chatCompletions,
        'data: {"choices":[{"delta":{"content":"partial"}}]}\n\n',
      ),
      (
        AiProtocol.chatCompletions,
        'data: {"choices":[{"delta":{"tool_calls":[{"function":{"name":"test","arguments":"{"}}]}}]}\n\n'
            'data: {"choices":[{"finish_reason":"tool_calls"}]}\n\n',
      ),
      (
        AiProtocol.responses,
        'event: response.output_text.delta\ndata: {"delta":"partial"}\n\n'
            'event: response.incomplete\ndata: {}\n\n',
      ),
      (
        AiProtocol.responses,
        'event: response.output_text.delta\ndata: {"delta":"partial"}\n\n',
      ),
    ].indexed) {
      test('未完整结束的 SSE 不产生工具调用或完成事件 ${protocol.name} $index', () async {
        final client = AiClient(
          adapter: FixtureAdapter(
            (_) => body(
              frames,
              headers: {
                Headers.contentTypeHeader: ['text/event-stream'],
              },
            ),
          ),
        );
        addTearDown(client.close);
        final events = <AiStreamEvent>[];
        await expectLater(
          client
              .streamConversation(
                provider: source.copyWith(protocol: protocol),
                model: model,
                apiKey: 'test-key',
                messages: const [],
              )
              .forEach(events.add),
          throwsA(
            isA<AiClientException>().having(
              (e) => e.kind,
              'kind',
              AiClientErrorKind.invalidResponse,
            ),
          ),
        );
        expect(events.whereType<AiToolCallsEvent>(), isEmpty);
        expect(events.whereType<AiTurnCompleteEvent>(), isEmpty);
      });
    }

    for (final protocol in AiProtocol.values) {
      for (final (caseName, incomplete, arguments) in [
        ('显式截断', true, '{}'),
        ('参数截断', false, '{'),
        ('缺少参数', false, null),
        ('供应商省略状态', false, '{}'),
        ('供应商直接返回参数对象', false, <String, Object>{'limit': 2}),
      ]) {
        test('${protocol.name} JSON 回退检查$caseName', () async {
          final function = {'name': 'lookup', 'arguments': arguments};
          final payload = switch (protocol) {
            AiProtocol.chatCompletions => {
              'choices': [
                {
                  if (incomplete) 'finish_reason': 'length',
                  'message': {
                    'tool_calls': [
                      {'id': 'call_test', 'function': function},
                    ],
                  },
                },
              ],
            },
            AiProtocol.responses => {
              if (incomplete) 'status': 'incomplete',
              'output': [
                {'type': 'function_call', 'call_id': 'call_test', ...function},
              ],
            },
          };
          final client = AiClient(
            adapter: FixtureAdapter(
              (_) => body(
                jsonEncode(payload),
                headers: {
                  Headers.contentTypeHeader: ['application/json'],
                },
              ),
            ),
          );
          addTearDown(client.close);
          final events = <AiStreamEvent>[];
          final stream = client.streamConversation(
            provider: source.copyWith(protocol: protocol),
            model: model,
            apiKey: 'test-key',
            messages: const [],
          );
          if (incomplete || arguments == '{' || arguments == null) {
            await expectLater(
              stream.forEach(events.add),
              throwsA(
                isA<AiClientException>().having(
                  (e) => e.kind,
                  'kind',
                  AiClientErrorKind.invalidResponse,
                ),
              ),
            );
            expect(events.whereType<AiToolCallsEvent>(), isEmpty);
            expect(events.whereType<AiTurnCompleteEvent>(), isEmpty);
          } else {
            await stream.forEach(events.add);
            final call = events
                .whereType<AiToolCallsEvent>()
                .single
                .toolCalls
                .single;
            expect(call.id, 'call_test');
            expect(
              call.decodeArguments(),
              arguments is Map ? arguments : isEmpty,
            );
            expect(events.whereType<AiTurnCompleteEvent>(), hasLength(1));
          }
        });
      }
    }

    test('fetchModels 校验 HTTPS、解析并排序模型列表', () async {
      final adapter = FixtureAdapter(
        (_) => body(
          jsonEncode({
            'data': [
              {'id': 'deepseek-reasoner'},
              {'id': 'deepseek-chat'},
              {'id': 'deepseek-chat'},
            ],
          }),
        ),
      );
      final client = AiClient(adapter: adapter);
      addTearDown(client.close);

      final models = await client.fetchModels(
        baseUrl: 'https://api.deepseek.com/v1/',
        apiKey: 'sk-test',
        providerId: 'deepseek',
      );
      expect(
        adapter.requests.single.uri.toString(),
        'https://api.deepseek.com/v1/models',
      );
      expect(
        adapter.requests.single.headers['Authorization'],
        'Bearer sk-test',
      );
      expect(models.map((m) => m.id), ['deepseek-chat', 'deepseek-reasoner']);
      expect(models[1].reasoningEffort, AiReasoningEffort.medium);

      await expectLater(
        client.fetchModels(baseUrl: 'ftp://example.invalid/v1', apiKey: 'sk'),
        throwsA(
          isA<AiClientException>().having(
            (e) => e.kind,
            'kind',
            AiClientErrorKind.invalidEndpoint,
          ),
        ),
      );
    });

    test('自定义 HTTP 接口可拉取模型和接收流式回复', () async {
      final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      addTearDown(() => server.close(force: true));
      final requests = <(String, String, String?)>[];
      server.listen((request) async {
        requests.add((
          request.method,
          request.uri.path,
          request.headers.value(HttpHeaders.authorizationHeader),
        ));
        await request.drain<void>();
        if (request.uri.path.endsWith('/models')) {
          request.response.headers.contentType = ContentType.json;
          request.response.write('{"data":[{"id":"local-model"}]}');
        } else {
          request.response.headers.contentType = ContentType(
            'text',
            'event-stream',
          );
          request.response.write(
            'data: {"choices":[{"delta":{"content":"HTTP stream"}}]}\n\n'
            'data: [DONE]\n\n',
          );
        }
        await request.response.close();
      });
      final origin = 'http://127.0.0.1:${server.port}';
      final provider = AiProviderConfig(
        id: 'local',
        name: 'Local',
        baseUrl: '$origin/v1',
        protocol: AiProtocol.chatCompletions,
      );
      final client = AiClient();
      addTearDown(client.close);

      final models = await client.fetchModels(
        baseUrl: provider.baseUrl,
        apiKey: 'fixture-key',
      );
      final reply = await client
          .streamConversation(
            provider: provider,
            model: models.single.copyWith(customEndpoint: '$origin/custom/v1'),
            apiKey: 'fixture-key',
            messages: const [
              AiConversationMessage(role: AiConversationRole.user, text: 'Hi'),
            ],
          )
          .toList();
      expect(reply.whereType<AiTextDeltaEvent>().single.delta, 'HTTP stream');
      expect(requests, [
        ('GET', '/v1/models', 'Bearer fixture-key'),
        ('POST', '/custom/v1/chat/completions', 'Bearer fixture-key'),
      ]);
    });

    test('completeText 与 testModel 支持 Chat Completions、reasoning_effort 与 customEndpoint', () async {
      final adapter = FixtureAdapter(
        (_) => body(
          jsonEncode({
            'choices': [
              {
                'message': {'content': 'OK'},
              },
            ],
          }),
        ),
      );
      final client = AiClient(adapter: adapter);
      addTearDown(client.close);

      const provider = AiProviderConfig(
        id: 'deepseek',
        name: 'DeepSeek',
        baseUrl: 'https://api.deepseek.com/v1',
        protocol: AiProtocol.chatCompletions,
      );
      const model = AiModelConfig(
        id: 'deepseek-reasoner',
        displayName: 'DeepSeek R1',
        providerId: 'deepseek',
        customEndpoint: 'https://api.deepseek.com:443/custom/v1',
        reasoningEffort: AiReasoningEffort.high,
      );

      final result = await client.testModel(
        provider: provider,
        model: model,
        apiKey: 'sk-live',
      );
      expect(result.ok, isTrue);
      expect(result.latencyMs, greaterThanOrEqualTo(0));

      final req = adapter.requests.single;
      expect(
        req.uri.toString(),
        'https://api.deepseek.com/custom/v1/chat/completions',
      );
      expect(req.data['model'], 'deepseek-reasoner');
      expect(req.data['reasoning_effort'], 'high');
      expect(req.data['max_tokens'], 8);
    });

    test(
      'completeText 与 testModel 支持 OpenAI Responses 协议（output_text 与 output[]）',
      () async {
        var round = 0;
        final adapter = FixtureAdapter((_) {
          round++;
          if (round == 1) {
            return body(jsonEncode({'output_text': 'OK'}));
          }
          return body(
            jsonEncode({
              'output': [
                {
                  'type': 'message',
                  'content': [
                    {'type': 'output_text', 'text': '[{"title":"开会"}]'},
                  ],
                },
              ],
            }),
          );
        });
        final client = AiClient(adapter: adapter);
        addTearDown(client.close);

        const provider = AiProviderConfig(
          id: 'volcengine',
          name: '火山引擎',
          baseUrl: 'https://ark.cn-beijing.volces.com/api/v3',
          protocol: AiProtocol.responses,
        );
        const model = AiModelConfig(
          id: 'doubao-seed-1-6-thinking',
          displayName: '豆包思考',
          providerId: 'volcengine',
          reasoningEffort: AiReasoningEffort.medium,
        );

        final testResult = await client.testModel(
          provider: provider,
          model: model,
          apiKey: 'sk-volc',
        );
        expect(testResult.ok, isTrue);
        final req1 = adapter.requests.first;
        expect(
          req1.uri.toString(),
          'https://ark.cn-beijing.volces.com/api/v3/responses',
        );
        expect(req1.data['input'], 'Reply with OK');
        expect(req1.data['max_output_tokens'], 16);
        expect(req1.data['reasoning'], {'effort': 'medium'});

        final text = await client.completeText(
          provider: provider,
          model: model,
          apiKey: 'sk-volc',
          systemPrompt: '你是日程助手',
          userPrompt: '明天开会',
        );
        expect(text, '[{"title":"开会"}]');
        expect(adapter.requests[1].data['instructions'], '你是日程助手');
      },
    );

    test('testModel 捕获 HTTP/网络错误并返回 ok=false 与错误详情', () async {
      final adapter = FixtureAdapter(
        (r) => throw DioException(
          requestOptions: r,
          type: DioExceptionType.connectionError,
          error: const SocketException('Failed host lookup'),
        ),
      );
      final client = AiClient(adapter: adapter);
      addTearDown(client.close);

      final result = await client.testModel(
        provider: const AiProviderConfig(
          id: 'p1',
          name: 'P1',
          baseUrl: 'https://bad.invalid/v1',
        ),
        model: const AiModelConfig(
          id: 'm1',
          displayName: 'M1',
          providerId: 'p1',
        ),
        apiKey: 'sk',
      );
      expect(result.ok, isFalse);
      expect(result.message, contains('域名'));
    });

    test('ScheduleImportApi 优先走 AiConfigStore 激活模型且支持 Responses 协议', () async {
      final db = SchoolCacheDatabase(NativeDatabase.memory());
      addTearDown(db.close);
      final appStore = AppStore(db);
      final secrets = MemorySecrets();
      final aiStore = AiConfigStore(appStore, storage: secrets);

      const state = AiSettingsState(
        providers: [
          AiProviderConfig(
            id: 'volcengine',
            name: '火山引擎',
            baseUrl: 'https://ark.cn-beijing.volces.com/api/v3',
            protocol: AiProtocol.responses,
            models: [
              AiModelConfig(
                id: 'doubao-seed',
                displayName: 'Doubao',
                providerId: 'volcengine',
              ),
            ],
          ),
        ],
        activeProviderId: 'volcengine',
        activeModelId: 'doubao-seed',
      );
      await aiStore.writeStateWithApiKey(
        state,
        state.providers.single,
        'sk-ark-key',
      );

      final adapter = FixtureAdapter(
        (_) => body(jsonEncode({'output_text': '[{"title":"交实验报告"}]'})),
      );
      final api = ScheduleImportApi(
        aiStore,
        adapter: adapter,
        now: () => DateTime.utc(2026, 11, 25, 2, 0),
      );
      addTearDown(api.close);

      final result = await api.call('明天交实验报告', CancelToken());
      expect(result.tasks.single.title, '交实验报告');
      expect(
        adapter.requests.single.uri.toString(),
        'https://ark.cn-beijing.volces.com/api/v3/responses',
      );
      expect(
        adapter.requests.single.headers['Authorization'],
        'Bearer sk-ark-key',
      );
    });
  });

  test('embedTexts 请求 /embeddings 且不在正文泄漏密钥，解析向量与错误', () async {
    final requests = <RequestOptions>[];
    final adapter = FixtureAdapter((request) {
      requests.add(request);
      return body(
        jsonEncode({
          'data': [
            {
              'embedding': [0.1, 0.2, 0.3],
            },
            {
              'embedding': [0.4, 0.5, 0.6],
            },
          ],
        }),
      );
    });
    final client = AiClient(adapter: adapter);
    addTearDown(client.close);
    const provider = AiProviderConfig(
      id: 'p',
      name: 'P',
      baseUrl: 'https://test.invalid/v1',
    );
    const model = AiModelConfig(
      id: 'text-embedding-3-small',
      displayName: 'embedding',
      providerId: 'p',
    );
    final vectors = await client.embedTexts(
      provider: provider,
      model: model,
      apiKey: 'sk-secret-value',
      inputs: const ['我喜欢在图书馆自习', '我周三有实验课'],
    );
    expect(vectors, hasLength(2));
    expect(vectors.first, [0.1, 0.2, 0.3]);
    final request = requests.single;
    expect(request.uri.path, '/v1/embeddings');
    expect(request.headers['Authorization'], 'Bearer sk-secret-value');
    final data = request.data as Map;
    expect(data['model'], 'text-embedding-3-small');
    expect(data['input'], ['我喜欢在图书馆自习', '我周三有实验课']);
    expect(jsonEncode(data), isNot(contains('sk-secret-value')));

    final quota = AiClient(
      adapter: FixtureAdapter(
        (_) => body('{"error":{"message":"rate limited"}}', status: 429),
      ),
    );
    addTearDown(quota.close);
    await expectLater(
      quota.embedTexts(
        provider: provider,
        model: model,
        apiKey: 'k',
        inputs: const ['x'],
      ),
      throwsA(
        isA<AiClientException>().having(
          (error) => error.kind,
          'kind',
          AiClientErrorKind.quota,
        ),
      ),
    );

    final malformed = AiClient(
      adapter: FixtureAdapter((_) => body('{"data":[]}')),
    );
    addTearDown(malformed.close);
    await expectLater(
      malformed.embedTexts(
        provider: provider,
        model: model,
        apiKey: 'k',
        inputs: const ['x'],
      ),
      throwsA(
        isA<AiClientException>().having(
          (error) => error.kind,
          'kind',
          AiClientErrorKind.invalidResponse,
        ),
      ),
    );
  });
}
