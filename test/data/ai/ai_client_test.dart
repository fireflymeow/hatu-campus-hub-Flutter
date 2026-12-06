import 'dart:convert';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hatucampushub/data/ai/ai_client.dart';
import 'package:hatucampushub/data/ai/ai_config_store.dart';
import 'package:hatucampushub/data/ai/ai_conversation_models.dart';
import 'package:hatucampushub/data/ai/ai_models.dart';
import 'package:hatucampushub/data/ai/ai_provider_presets.dart';
import 'package:hatucampushub/data/app/app_store.dart';
import 'package:hatucampushub/data/core/school_cache_database.dart';
import 'package:hatucampushub/data/schedule/schedule_import_api.dart';

import '../homework/homework_fakes.dart';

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

      await configStore.writeState(state);
      await configStore.saveApiKey('deepseek', 'sk-secret-123');

      final restored = await configStore.readState();
      expect(restored, state);
      expect(restored.isConfigured, isTrue);
      expect(await configStore.readApiKey('deepseek'), 'sk-secret-123');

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

      await configStore.deleteApiKey('deepseek');
      expect(await configStore.readApiKey('deepseek'), isNull);
      expect(await configStore.readActiveCredentials(), isNull);
    });
  });

  group('AiClient 双协议与测速', () {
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
        customEndpoint: 'https://edge.deepseek.invalid/custom/v1',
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
        'https://edge.deepseek.invalid/custom/v1/chat/completions',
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

      await aiStore.writeState(
        const AiSettingsState(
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
        ),
      );
      await aiStore.saveApiKey('volcengine', 'sk-ark-key');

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
