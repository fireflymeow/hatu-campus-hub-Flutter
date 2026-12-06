import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hatucampushub/data/ai/ai_client.dart';
import 'package:hatucampushub/data/ai/ai_conversation_models.dart';
import 'package:hatucampushub/data/ai/ai_models.dart';
import 'package:hatucampushub/data/ai/ai_provider_presets.dart';

import '../homework/homework_fakes.dart';

ResponseBody _sseResponse(List<String> chunks) {
  return ResponseBody(
    Stream<Uint8List>.fromIterable(
      chunks.map((chunk) => Uint8List.fromList(utf8.encode(chunk))),
    ),
    200,
    headers: const {
      Headers.contentTypeHeader: ['text/event-stream; charset=utf-8'],
    },
  );
}

const _teleAiProvider = AiProviderConfig(
  id: 'teleai',
  name: '电信星辰',
  presetId: 'teleai',
  baseUrl: 'https://api-maas.teleai.com.cn/v1',
  protocol: AiProtocol.chatCompletions,
  models: [
    AiModelConfig(
      id: 'Xing4.1-Preview',
      displayName: 'Xing4.1-Preview',
      providerId: 'teleai',
    ),
  ],
);

AiModelConfig _teleAiModel(String id) =>
    AiModelConfig(id: id, displayName: id, providerId: 'teleai');

ResponseBody _chatReply(String text) => body(
  jsonEncode({
    'choices': [
      {
        'message': {'content': text},
        'finish_reason': 'stop',
      },
    ],
  }),
  headers: const {
    Headers.contentTypeHeader: ['application/json'],
  },
);

void main() {
  group('电信星辰供应商预设', () {
    test('预设登记 id、名称、Base URL 与备用模型清单', () {
      final preset = findAiProviderPreset('teleai');
      expect(preset, isNotNull);
      expect(preset!.id, 'teleai');
      expect(preset.name, '电信星辰');
      expect(preset.subtitle, '天翼 AI 开放平台 · 星辰 MaaS');
      expect(preset.baseUrl, 'https://api-maas.teleai.com.cn/v1');
      expect(preset.defaultProtocol, AiProtocol.chatCompletions);
      expect(preset.keyApplicationUrl, contains('console.teleai.com.cn'));
      expect(preset.keyApplicationUrl, startsWith('https://'));
      expect(preset.fallbackModelIds, [
        'Xing4.1-Preview',
        'TeleChat3-438B-A24B',
        'Xing4.0-29B-A4B',
      ]);
      expect(aiProviderPresets.map((p) => p.id), contains('teleai'));
      expect(
        findAiProviderPresetByHost('api-maas.teleai.com.cn')?.id,
        'teleai',
      );
    });

    test('供应商级能力开关：max_completion_tokens / 不生效思考强度 / 仅文本 / 思考开关', () {
      final capabilities = aiProviderCapabilitiesOf(_teleAiProvider);
      expect(capabilities.usesMaxCompletionTokens, isTrue);
      expect(capabilities.supportsReasoningEffort, isFalse);
      expect(capabilities.supportsImageInput, isFalse);
      expect(capabilities.supportsThinkingToggle, isTrue);
    });

    test('未登记供应商沿用既有默认能力，不被星辰开关波及', () {
      const deepseek = AiProviderConfig(
        id: 'deepseek',
        name: 'DeepSeek',
        presetId: 'deepseek',
        baseUrl: 'https://api.deepseek.com/v1',
      );
      const volcengine = AiProviderConfig(
        id: 'volcengine',
        name: '火山引擎',
        presetId: 'volcengine',
        baseUrl: 'https://ark.cn-beijing.volces.com/api/v3',
      );
      const custom = AiProviderConfig(
        id: 'custom-p1',
        name: '自建',
        baseUrl: 'https://ai.example.test/v1',
      );
      for (final provider in [deepseek, volcengine, custom]) {
        final capabilities = aiProviderCapabilitiesOf(provider);
        expect(capabilities.usesMaxCompletionTokens, isFalse);
        expect(capabilities.supportsReasoningEffort, isTrue);
        expect(capabilities.supportsImageInput, isTrue);
        expect(capabilities.supportsThinkingToggle, isFalse);
      }
    });
  });

  group('电信星辰模型能力推断', () {
    test('三个星辰模型均不判为识图，也不推断思考强度', () {
      for (final id in [
        'Xing4.1-Preview',
        'TeleChat3-438B-A24B',
        'Xing4.0-29B-A4B',
      ]) {
        final byProviderId = inferAiModelCapabilities(id, 'teleai');
        expect(byProviderId.supportsVision, isFalse, reason: id);
        expect(
          byProviderId.reasoningEffort,
          AiReasoningEffort.none,
          reason: id,
        );

        // 用户改过供应商 ID 时按 presetId 依旧命中星辰能力开关。
        final byPresetId = inferAiModelCapabilities(
          id,
          'teleai-custom-id',
          presetId: 'teleai',
        );
        expect(byPresetId.supportsVision, isFalse, reason: id);
        expect(byPresetId.reasoningEffort, AiReasoningEffort.none, reason: id);
      }
    });

    test('三个星辰模型的默认上下文按官方建议上限登记', () {
      final preset = findAiProviderPreset('teleai')!;
      // 与新增预设时生成默认模型配置的路径一致。
      final byPreset = {
        for (final id in preset.fallbackModelIds)
          id: inferAiModelCapabilities(id, 'teleai', presetId: preset.id),
      };
      const expected = {
        'Xing4.1-Preview': (
          input: 917504,
          output: 131072,
          inputLabel: '896K',
          outputLabel: '128K',
        ),
        'TeleChat3-438B-A24B': (
          input: 196608,
          output: 65536,
          inputLabel: '192K',
          outputLabel: '64K',
        ),
        'Xing4.0-29B-A4B': (
          input: 196608,
          output: 65536,
          inputLabel: '192K',
          outputLabel: '64K',
        ),
      };
      expect(byPreset.keys, expected.keys);
      for (final entry in expected.entries) {
        final id = entry.key;
        final model = byPreset[id]!;
        expect(model.inputContextLength, entry.value.input, reason: id);
        expect(model.outputContextLength, entry.value.output, reason: id);
        expect(model.supportsVision, isFalse, reason: id);
        expect(
          formatContextLength(model.inputContextLength),
          entry.value.inputLabel,
          reason: id,
        );
        expect(
          formatContextLength(model.outputContextLength),
          entry.value.outputLabel,
          reason: id,
        );

        // 未携带 presetId 时按供应商 ID 也命中同一组显式默认值。
        final byProviderId = inferAiModelCapabilities(id, 'teleai');
        expect(byProviderId.inputContextLength, entry.value.input, reason: id);
        expect(
          byProviderId.outputContextLength,
          entry.value.output,
          reason: id,
        );
      }
    });

    test('显式星辰默认值不波及其它供应商与全局默认值', () {
      final deepseekChat = inferAiModelCapabilities(
        'deepseek-chat',
        'deepseek',
        presetId: 'deepseek',
      );
      expect(deepseekChat.inputContextLength, 128000);
      expect(deepseekChat.outputContextLength, 8192);

      const globalDefault = AiModelConfig(
        id: 'custom-model',
        displayName: 'custom-model',
        providerId: 'custom-p1',
      );
      expect(globalDefault.inputContextLength, 128000);
      expect(globalDefault.outputContextLength, 8192);

      // 用户已保存的自定义参数走反序列化还原，不被显式默认值覆盖。
      final saved = AiModelConfig.fromJson({
        'id': 'Xing4.1-Preview',
        'displayName': 'Xing4.1-Preview',
        'providerId': 'teleai',
        'inputContextLength': 64000,
        'outputContextLength': 4096,
      });
      expect(saved.inputContextLength, 64000);
      expect(saved.outputContextLength, 4096);
    });

    test('其它供应商的识图与思考强度推断保持原样', () {
      expect(
        inferAiModelCapabilities('glm-4.5v', 'zhipu_glm').supportsVision,
        isTrue,
      );
      expect(
        inferAiModelCapabilities('kimi-k2-thinking', 'kimi').reasoningEffort,
        AiReasoningEffort.medium,
      );
      expect(
        inferAiModelCapabilities(
          'doubao-seed-1-6-vision',
          'volcengine',
        ).supportsVision,
        isTrue,
      );
    });
  });

  group('电信星辰请求体字段', () {
    test('Chat Completions 发送 max_completion_tokens，不带 max_tokens 与 reasoning_effort', () async {
      final adapter = FixtureAdapter((_) => _chatReply('OK'));
      final client = AiClient(adapter: adapter);
      addTearDown(client.close);

      final text = await client.completeText(
        provider: _teleAiProvider,
        model: _teleAiModel('Xing4.1-Preview')
            .copyWith(reasoningEffort: AiReasoningEffort.high),
        apiKey: 'sk-test-key',
        userPrompt: '你好',
        maxTokens: 64,
      );
      expect(text, 'OK');

      final request = adapter.requests.single;
      expect(
        request.uri.toString(),
        'https://api-maas.teleai.com.cn/v1/chat/completions',
      );
      expect(request.headers['Authorization'], 'Bearer sk-test-key');
      final payload = request.data as Map<String, dynamic>;
      expect(payload['max_completion_tokens'], 64);
      expect(payload.containsKey('max_tokens'), isFalse);
      expect(payload.containsKey('reasoning_effort'), isFalse);
      expect(payload.containsKey('chat_template_kwargs'), isFalse);
    });

    test('流式会话同样使用 max_completion_tokens 且不带 reasoning_effort', () async {
      final adapter = FixtureAdapter(
        (_) => _sseResponse([
          'data: {"choices":[{"delta":{"content":"你好"},"finish_reason":"stop"}]}\n\n',
          'data: [DONE]\n\n',
        ]),
      );
      final client = AiClient(adapter: adapter);
      addTearDown(client.close);

      final events = await client
          .streamConversation(
            provider: _teleAiProvider,
            model: _teleAiModel('TeleChat3-438B-A24B')
                .copyWith(reasoningEffort: AiReasoningEffort.high),
            apiKey: 'sk-test-key',
            messages: const [
              AiConversationMessage(role: AiConversationRole.user, text: '你好'),
            ],
            maxTokens: 128,
          )
          .toList();
      expect(events.whereType<AiTextDeltaEvent>().single.delta, '你好');

      final payload = adapter.requests.single.data as Map<String, dynamic>;
      expect(payload['max_completion_tokens'], 128);
      expect(payload.containsKey('max_tokens'), isFalse);
      expect(payload.containsKey('reasoning_effort'), isFalse);
    });

    test('测速请求对星辰发送 max_completion_tokens', () async {
      final adapter = FixtureAdapter((_) => _chatReply('OK'));
      final client = AiClient(adapter: adapter);
      addTearDown(client.close);

      final result = await client.testModel(
        provider: _teleAiProvider,
        model: _teleAiModel('Xing4.0-29B-A4B'),
        apiKey: 'sk-test-key',
      );
      expect(result.ok, isTrue);
      final payload = adapter.requests.single.data as Map<String, dynamic>;
      expect(payload['max_completion_tokens'], 8);
      expect(payload.containsKey('max_tokens'), isFalse);
    });

    test('DeepSeek 与火山引擎请求体保持 max_tokens / reasoning_effort 原样', () async {
      final chatAdapter = FixtureAdapter((_) => _chatReply('OK'));
      final chatClient = AiClient(adapter: chatAdapter);
      addTearDown(chatClient.close);

      await chatClient.completeText(
        provider: const AiProviderConfig(
          id: 'deepseek',
          name: 'DeepSeek',
          presetId: 'deepseek',
          baseUrl: 'https://api.deepseek.com/v1',
        ),
        model: const AiModelConfig(
          id: 'deepseek-reasoner',
          displayName: 'DeepSeek R1',
          providerId: 'deepseek',
          reasoningEffort: AiReasoningEffort.high,
        ),
        apiKey: 'sk-deepseek',
        userPrompt: '你好',
        maxTokens: 64,
      );
      final deepseek = chatAdapter.requests.single.data as Map<String, dynamic>;
      expect(deepseek['max_tokens'], 64);
      expect(deepseek['reasoning_effort'], 'high');
      expect(deepseek.containsKey('max_completion_tokens'), isFalse);
      expect(deepseek.containsKey('chat_template_kwargs'), isFalse);

      final arkAdapter = FixtureAdapter(
        (_) => body(
          jsonEncode({
            'output': [
              {
                'type': 'message',
                'content': [
                  {'type': 'output_text', 'text': 'OK'},
                ],
              },
            ],
          }),
          headers: const {
            Headers.contentTypeHeader: ['application/json'],
          },
        ),
      );
      final arkClient = AiClient(adapter: arkAdapter);
      addTearDown(arkClient.close);

      await arkClient.testModel(
        provider: const AiProviderConfig(
          id: 'volcengine',
          name: '火山引擎',
          presetId: 'volcengine',
          baseUrl: 'https://ark.cn-beijing.volces.com/api/v3',
          protocol: AiProtocol.responses,
        ),
        model: const AiModelConfig(
          id: 'doubao-seed-1-6-thinking',
          displayName: '豆包思考',
          providerId: 'volcengine',
          reasoningEffort: AiReasoningEffort.medium,
        ),
        apiKey: 'sk-ark',
      );
      final ark = arkAdapter.requests.single.data as Map<String, dynamic>;
      expect(ark['max_output_tokens'], 16);
      expect(ark['reasoning'], {'effort': 'medium'});
      expect(ark.containsKey('max_tokens'), isFalse);
      expect(ark.containsKey('max_completion_tokens'), isFalse);
    });

    test('显式关闭思考才附加非标准 chat_template_kwargs，且仅星辰生效', () async {
      final teleAdapter = FixtureAdapter((_) => _chatReply('OK'));
      final teleClient = AiClient(adapter: teleAdapter);
      addTearDown(teleClient.close);

      await teleClient.completeText(
        provider: _teleAiProvider,
        model: _teleAiModel('Xing4.1-Preview').copyWith(disableThinking: true),
        apiKey: 'sk-test-key',
        userPrompt: '你好',
      );
      final telePayload =
          teleAdapter.requests.single.data as Map<String, dynamic>;
      expect(telePayload['chat_template_kwargs'], {'enable_thinking': false});

      final deepseekAdapter = FixtureAdapter((_) => _chatReply('OK'));
      final deepseekClient = AiClient(adapter: deepseekAdapter);
      addTearDown(deepseekClient.close);
      await deepseekClient.completeText(
        provider: const AiProviderConfig(
          id: 'deepseek',
          name: 'DeepSeek',
          presetId: 'deepseek',
          baseUrl: 'https://api.deepseek.com/v1',
        ),
        model: const AiModelConfig(
          id: 'deepseek-chat',
          displayName: 'DeepSeek Chat',
          providerId: 'deepseek',
          disableThinking: true,
        ),
        apiKey: 'sk-deepseek',
        userPrompt: '你好',
      );
      final deepseekPayload =
          deepseekAdapter.requests.single.data as Map<String, dynamic>;
      expect(deepseekPayload.containsKey('chat_template_kwargs'), isFalse);
    });
  });

  group('电信星辰 SSE 解析健壮性', () {
    test('reasoning_content、空 choices 的 usage 块与 [DONE] 不崩溃且正确收口', () async {
      final adapter = FixtureAdapter(
        (_) => _sseResponse([
          'data: {"choices":[{"delta":{"reasoning_content":"先想"}}]}\n\n',
          'data: {"choices":[{"delta":{"reasoning_content":"一下"}}]}\n\n',
          'data: {"choices":[{"delta":{"content":"你好"}}]}\n\n',
          'data: {"id":"chatcmpl-tele-1","choices":[],"usage":{"prompt_tokens":3,"completion_tokens":5}}\n\n',
          'data: {"id":"chatcmpl-tele-1","usage":{"prompt_tokens":3,"completion_tokens":5}}\n\n',
          'data: [DONE]\n\n',
        ]),
      );
      final client = AiClient(adapter: adapter);
      addTearDown(client.close);

      final events = await client
          .streamConversation(
            provider: _teleAiProvider,
            model: _teleAiModel('Xing4.1-Preview'),
            apiKey: 'sk-test-key',
            messages: const [
              AiConversationMessage(role: AiConversationRole.user, text: '你好'),
            ],
          )
          .toList();

      expect(
        events.whereType<AiReasoningDeltaEvent>().map((e) => e.delta).join(),
        '先想一下',
      );
      expect(events.whereType<AiTextDeltaEvent>().single.delta, '你好');
      final completes = events.whereType<AiTurnCompleteEvent>().toList();
      expect(completes, hasLength(1));
      expect(completes.single.responseId, 'chatcmpl-tele-1');
    });
  });
}
