import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:ui' show Locale;

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';

import '../../l10n/l10n.dart';
import 'ai_conversation_models.dart';
import 'ai_models.dart';
import 'ai_provider_presets.dart';

AppLocalizations get _l10n => lookupAppLocalizations(const Locale('zh'));

enum AiClientErrorKind {
  invalidEndpoint,
  invalidModel,
  missingKey,
  rejectedKey,
  quota,
  server,
  http,
  dns,
  timeout,
  network,
  invalidResponse,
}

bool aiToolCapabilityRejected(int status, String error) {
  if (status != 400 && status != 422) return false;
  final body = error.toLowerCase();
  return const ['tool', 'function call'].any(body.contains) &&
      const [
        'not support',
        'unsupported',
        'unknown parameter',
        'unrecognized parameter',
      ].any(body.contains);
}

class AiClientException implements Exception {
  const AiClientException(this.kind, {this.message, this.statusCode});

  final AiClientErrorKind kind;
  final String? message;
  final int? statusCode;

  String toDisplayMessage() {
    final detail = message?.trim();
    return switch (kind) {
      AiClientErrorKind.invalidEndpoint =>
        detail != null && detail.isNotEmpty
            ? detail
            : _l10n.aiErrorInvalidEndpoint,
      AiClientErrorKind.invalidModel => _l10n.aiErrorEmptyModelId,
      AiClientErrorKind.missingKey => _l10n.aiErrorMissingApiKey,
      AiClientErrorKind.rejectedKey =>
        detail != null && detail.isNotEmpty
            ? _l10n.aiErrorRejectedApiKeyDetail(detail)
            : _l10n.aiErrorRejectedApiKeyStatus(statusCode ?? 401),
      AiClientErrorKind.quota =>
        detail != null && detail.isNotEmpty
            ? _l10n.aiErrorQuotaDetail(detail)
            : _l10n.aiErrorQuotaStatus,
      AiClientErrorKind.server =>
        detail != null && detail.isNotEmpty
            ? _l10n.aiErrorServerDetail(detail)
            : _l10n.aiErrorServerStatus(statusCode ?? 500),
      AiClientErrorKind.http =>
        detail != null && detail.isNotEmpty
            ? _l10n.aiErrorHttpDetail(statusCode ?? 0, detail)
            : _l10n.aiErrorHttpStatus(statusCode ?? 0),
      AiClientErrorKind.dns => _l10n.aiErrorDns,
      AiClientErrorKind.timeout => _l10n.aiErrorTimeout,
      AiClientErrorKind.network => _l10n.aiErrorNetwork,
      AiClientErrorKind.invalidResponse =>
        detail != null && detail.isNotEmpty
            ? detail
            : _l10n.aiErrorInvalidResponse,
    };
  }

  @override
  String toString() =>
      'AiClientException($kind, statusCode: $statusCode, message: $message)';
}

@immutable
class AiTestResult {
  const AiTestResult({
    required this.ok,
    required this.latencyMs,
    required this.message,
    this.errorDetail,
  });

  final bool ok;
  final int latencyMs;
  final String message;
  final String? errorDetail;
}

/// 校验 AI 接口地址，保留用户配置的 HTTP 或 HTTPS 协议。
Uri validateAiEndpointUri(String rawUrl) {
  final trimmed = rawUrl.trim().replaceFirst(RegExp(r'/+$'), '');
  final uri = Uri.tryParse(trimmed);
  if (uri == null ||
      (!uri.isScheme('https') && !uri.isScheme('http')) ||
      uri.host.isEmpty ||
      uri.userInfo.isNotEmpty ||
      uri.hasQuery ||
      uri.hasFragment) {
    throw const AiClientException(AiClientErrorKind.invalidEndpoint);
  }
  return uri;
}

/// 解析 `/models` 端点。
Uri resolveModelsEndpoint(String baseUrl) {
  final uri = validateAiEndpointUri(baseUrl);
  var path = uri.path;
  for (final suffix in ['/chat/completions', '/responses', '/models']) {
    if (path.endsWith(suffix)) {
      path = path.substring(0, path.length - suffix.length);
      break;
    }
  }
  return uri.replace(path: '$path/models');
}

/// 解析文本补全端点（支持模型级自定义端点覆写与双协议路由）。
Uri resolveCompletionEndpoint({
  required String baseUrl,
  String? customEndpoint,
  required AiProtocol protocol,
}) {
  final override = customEndpoint?.trim();
  final base = validateAiEndpointUri(baseUrl);
  final uri = override != null && override.isNotEmpty
      ? validateAiEndpointUri(override)
      : base;
  if (uri.origin != base.origin) {
    throw AiClientException(
      AiClientErrorKind.invalidEndpoint,
      message: _l10n.aiErrorEndpointOriginMismatch,
    );
  }
  final suffix = switch (protocol) {
    AiProtocol.chatCompletions => '/chat/completions',
    AiProtocol.responses => '/responses',
  };
  return uri.path.endsWith(suffix)
      ? uri
      : uri.replace(path: '${uri.path}$suffix');
}

/// 解析 OpenAI 兼容的 `/embeddings` 端点。
Uri resolveEmbeddingsEndpoint(String baseUrl) {
  final uri = validateAiEndpointUri(baseUrl);
  var path = uri.path;
  for (final suffix in [
    '/chat/completions',
    '/responses',
    '/models',
    '/embeddings',
  ]) {
    if (path.endsWith(suffix)) {
      path = path.substring(0, path.length - suffix.length);
      break;
    }
  }
  return uri.replace(path: '$path/embeddings');
}

/// 统一的 OpenAI 兼容 AI 客户端，同时支持 Chat Completions 与 Responses 协议。
class AiClient {
  AiClient({HttpClientAdapter? adapter}) {
    if (adapter != null) {
      _client.httpClientAdapter = adapter;
    }
  }

  final _client = Dio(
    BaseOptions(
      connectTimeout: const Duration(seconds: 20),
      receiveTimeout: const Duration(seconds: 90),
      followRedirects: false,
      validateStatus: (_) => true,
      responseType: ResponseType.plain,
    ),
  );

  void close() => _client.close(force: true);

  /// 拉取供应商 `/models` 模型列表并自动推断能力元数据。
  Future<List<AiModelConfig>> fetchModels({
    required String baseUrl,
    required String apiKey,
    String providerId = '',
    String? presetId,
    CancelToken? cancelToken,
  }) async {
    final key = apiKey.trim();
    if (key.isEmpty) {
      throw const AiClientException(AiClientErrorKind.missingKey);
    }
    final endpoint = resolveModelsEndpoint(baseUrl);
    final response = await _sendRequest(
      () => _client.getUri<String>(
        endpoint,
        cancelToken: cancelToken,
        options: Options(headers: {'Authorization': 'Bearer $key'}),
      ),
    );
    final body = _decodeAndValidateResponse(response);
    final rawList = switch (body) {
      {'data': final List items} => items,
      {'models': final List items} => items,
      final List items => items,
      _ => throw AiClientException(
        AiClientErrorKind.invalidResponse,
        message: _l10n.aiErrorModelsMissingData,
      ),
    };
    final seen = <String>{};
    final models = <AiModelConfig>[];
    for (final item in rawList) {
      final rawId = switch (item) {
        {'id': final String id} => id.trim(),
        final String id => id.trim(),
        _ => '',
      };
      if (rawId.isEmpty || !seen.add(rawId)) continue;
      models.add(
        inferAiModelCapabilities(rawId, providerId, presetId: presetId),
      );
    }
    models.sort((a, b) => a.id.toLowerCase().compareTo(b.id.toLowerCase()));
    return models;
  }

  /// 对指定模型发送轻量低 token 探测请求并测量真实往返耗时。
  Future<AiTestResult> testModel({
    required AiProviderConfig provider,
    required AiModelConfig model,
    required String apiKey,
    CancelToken? cancelToken,
  }) async {
    final sw = Stopwatch()..start();
    try {
      final reply = await completeText(
        provider: provider,
        model: model,
        apiKey: apiKey,
        systemPrompt: 'Connectivity test. Reply concisely.',
        userPrompt: 'Reply with OK',
        temperature: 0,
        maxTokens: provider.protocol == AiProtocol.responses ? 16 : 8,
        cancelToken: cancelToken,
      );
      sw.stop();
      final preview = reply.trim();
      return AiTestResult(
        ok: true,
        latencyMs: sw.elapsedMilliseconds,
        message: preview.isEmpty
            ? _l10n.aiTestConnectionSuccess
            : _l10n.aiTestConnectionSuccessPreview(
                preview.length > 24 ? '${preview.substring(0, 24)}…' : preview,
              ),
      );
    } on DioException catch (e) {
      if (CancelToken.isCancel(e)) rethrow;
      sw.stop();
      return AiTestResult(
        ok: false,
        latencyMs: sw.elapsedMilliseconds,
        message: _l10n.aiTestNetworkFailed,
        errorDetail: e.message,
      );
    } on AiClientException catch (e) {
      sw.stop();
      return AiTestResult(
        ok: false,
        latencyMs: sw.elapsedMilliseconds,
        message: e.toDisplayMessage(),
        errorDetail: e.message,
      );
    } on Object catch (e) {
      sw.stop();
      return AiTestResult(
        ok: false,
        latencyMs: sw.elapsedMilliseconds,
        message: _l10n.aiTestFailed,
        errorDetail: '$e',
      );
    }
  }

  /// 统一文本补全调用，自动按供应商协议路由到 Chat Completions 或 Responses。
  Future<String> completeText({
    required AiProviderConfig provider,
    required AiModelConfig model,
    required String apiKey,
    required String userPrompt,
    String? systemPrompt,
    double? temperature,
    int? maxTokens,
    CancelToken? cancelToken,
  }) async {
    final key = apiKey.trim();
    if (key.isEmpty) {
      throw const AiClientException(AiClientErrorKind.missingKey);
    }
    final modelId = model.id.trim();
    if (modelId.isEmpty) {
      throw const AiClientException(AiClientErrorKind.invalidModel);
    }
    final endpoint = resolveCompletionEndpoint(
      baseUrl: provider.baseUrl,
      customEndpoint: model.normalizedCustomEndpoint,
      protocol: provider.protocol,
    );
    final capabilities = aiProviderCapabilitiesOf(provider);

    final payload = switch (provider.protocol) {
      AiProtocol.chatCompletions => _buildChatCompletionsPayload(
        capabilities: capabilities,
        model: model,
        modelId: modelId,
        userPrompt: userPrompt,
        systemPrompt: systemPrompt,
        temperature: temperature,
        maxTokens: maxTokens,
      ),
      AiProtocol.responses => _buildResponsesPayload(
        capabilities: capabilities,
        model: model,
        modelId: modelId,
        userPrompt: userPrompt,
        systemPrompt: systemPrompt,
        temperature: temperature,
        maxTokens: maxTokens,
      ),
    };

    final response = await _sendRequest(
      () => _client.postUri<String>(
        endpoint,
        cancelToken: cancelToken,
        options: Options(
          headers: {
            'Authorization': 'Bearer $key',
            'Content-Type': 'application/json; charset=utf-8',
          },
        ),
        data: payload,
      ),
    );
    final body = _decodeAndValidateResponse(response);
    final content = switch (provider.protocol) {
      AiProtocol.chatCompletions => _extractChatCompletionsText(body),
      AiProtocol.responses => _extractResponsesText(body),
    };
    if (content == null) {
      throw AiClientException(
        AiClientErrorKind.invalidResponse,
        message: _l10n.aiErrorEmptyModelText,
      );
    }
    return content;
  }

  /// 请求 OpenAI 兼容的文本向量接口；超时与错误由调用方降级处理。
  Future<List<List<double>>> embedTexts({
    required AiProviderConfig provider,
    required AiModelConfig model,
    required String apiKey,
    required List<String> inputs,
    Duration timeout = const Duration(seconds: 6),
    CancelToken? cancelToken,
  }) async {
    final key = apiKey.trim();
    if (key.isEmpty) {
      throw const AiClientException(AiClientErrorKind.missingKey);
    }
    final modelId = model.id.trim();
    if (modelId.isEmpty || inputs.isEmpty) {
      throw const AiClientException(AiClientErrorKind.invalidModel);
    }
    final endpoint = resolveEmbeddingsEndpoint(provider.baseUrl);
    final response = await _sendRequest(
      () => _client.postUri<String>(
        endpoint,
        cancelToken: cancelToken,
        options: Options(
          headers: {
            'Authorization': 'Bearer $key',
            'Content-Type': 'application/json; charset=utf-8',
          },
          receiveTimeout: timeout,
          sendTimeout: timeout,
        ),
        data: {
          'model': modelId,
          'input': inputs.length == 1 ? inputs.single : inputs,
        },
      ),
    );
    final body = _decodeAndValidateResponse(response);
    final data = body is Map ? body['data'] : null;
    if (data is! List || data.length != inputs.length) {
      throw const AiClientException(
        AiClientErrorKind.invalidResponse,
        message: '向量接口返回数量与请求不一致',
      );
    }
    final vectors = <List<double>>[];
    for (final entry in data) {
      final raw = entry is Map ? entry['embedding'] : null;
      if (raw is! List || raw.isEmpty) {
        throw const AiClientException(
          AiClientErrorKind.invalidResponse,
          message: '向量接口返回格式异常',
        );
      }
      vectors.add([
        for (final value in raw)
          if (value is num)
            value.toDouble()
          else
            throw const AiClientException(
              AiClientErrorKind.invalidResponse,
              message: '向量元素不是数字',
            ),
      ]);
    }
    return vectors;
  }

  /// 流式多轮对话与工具调用（双协议 SSE 逐行解码，并自动兜底非流式 JSON 响应）。
  Stream<AiStreamEvent> streamConversation({
    required AiProviderConfig provider,
    required AiModelConfig model,
    required String apiKey,
    required List<AiConversationMessage> messages,
    String? systemPrompt,
    List<AiToolSpec> tools = const [],
    double? temperature,
    int? maxTokens,
    CancelToken? cancelToken,
  }) async* {
    final key = apiKey.trim();
    if (key.isEmpty) {
      throw const AiClientException(AiClientErrorKind.missingKey);
    }
    final modelId = model.id.trim();
    if (modelId.isEmpty) {
      throw const AiClientException(AiClientErrorKind.invalidModel);
    }
    final endpoint = resolveCompletionEndpoint(
      baseUrl: provider.baseUrl,
      customEndpoint: model.normalizedCustomEndpoint,
      protocol: provider.protocol,
    );

    final enabledTools = model.supportsTools ? tools : const <AiToolSpec>[];
    final capabilities = aiProviderCapabilitiesOf(provider);
    final payload = switch (provider.protocol) {
      AiProtocol.chatCompletions => await _buildChatConversationPayload(
        capabilities: capabilities,
        model: model,
        modelId: modelId,
        messages: messages,
        systemPrompt: systemPrompt,
        tools: enabledTools,
        temperature: temperature,
        maxTokens: maxTokens,
      ),
      AiProtocol.responses => await _buildResponsesConversationPayload(
        capabilities: capabilities,
        model: model,
        modelId: modelId,
        messages: messages,
        systemPrompt: systemPrompt,
        tools: enabledTools,
        temperature: temperature,
        maxTokens: maxTokens,
      ),
    };

    final response = await _sendStreamRequest(
      () => _client.postUri<ResponseBody>(
        endpoint,
        cancelToken: cancelToken,
        options: Options(
          responseType: ResponseType.stream,
          headers: {
            'Authorization': 'Bearer $key',
            'Content-Type': 'application/json; charset=utf-8',
            'Accept': 'text/event-stream, application/json',
          },
        ),
        data: payload,
      ),
    );

    final status = response.statusCode ?? 0;
    final responseBody = response.data;
    if (status < 200 || status >= 300) {
      var rawError = '';
      if (responseBody != null) {
        try {
          rawError = await utf8.decodeStream(responseBody.stream);
        } on Object {
          // 忽略读取错误体失败。
        }
      }
      if (enabledTools.isNotEmpty &&
          aiToolCapabilityRejected(status, rawError)) {
        yield const AiToolsUnavailableEvent();
        yield* streamConversation(
          provider: provider,
          model: model.copyWith(supportsTools: false),
          apiKey: apiKey,
          messages: messages,
          systemPrompt: systemPrompt,
          temperature: temperature,
          maxTokens: maxTokens,
          cancelToken: cancelToken,
        );
        return;
      }
      _validateStatusOrThrow(status, _tryDecodeJson(rawError));
      throw AiClientException(AiClientErrorKind.http, statusCode: status);
    }
    if (responseBody == null) {
      throw AiClientException(
        AiClientErrorKind.invalidResponse,
        message: _l10n.aiErrorMissingResponseStream,
      );
    }

    final contentType =
        (response.headers.value(Headers.contentTypeHeader) ?? '').toLowerCase();
    final byteStream = _cancellableBytes(
      responseBody.stream,
      response.requestOptions,
      cancelToken,
    );

    if (contentType.contains('application/json') &&
        !contentType.contains('text/event-stream')) {
      final rawJson = await utf8.decodeStream(byteStream);
      for (final event in _parseNonStreamingPayload(
        provider.protocol,
        rawJson,
      )) {
        yield event;
      }
      return;
    }

    final explicitSse = contentType.contains('text/event-stream');
    final lineStream = utf8.decoder
        .bind(byteStream)
        .transform(const LineSplitter());

    var detectedMode = explicitSse;
    var bufferingJson = false;
    final jsonBuffer = StringBuffer();
    final sseState = _SseStreamState(provider.protocol);

    await for (final rawLine in lineStream) {
      if (cancelToken?.isCancelled ?? false) {
        throw DioException.requestCancelled(
          requestOptions: response.requestOptions,
          reason: 'Cancelled',
        );
      }

      if (!detectedMode && !bufferingJson) {
        final trimmed = rawLine.trimLeft();
        if (trimmed.isEmpty) continue;
        if (trimmed.startsWith('{') || trimmed.startsWith('[')) {
          bufferingJson = true;
          jsonBuffer.writeln(rawLine);
          continue;
        }
        detectedMode = true;
      }

      if (bufferingJson) {
        jsonBuffer.writeln(rawLine);
        continue;
      }

      for (final event in sseState.consumeLine(rawLine)) {
        yield event;
      }
    }

    if (bufferingJson) {
      for (final event in _parseNonStreamingPayload(
        provider.protocol,
        jsonBuffer.toString(),
      )) {
        yield event;
      }
      return;
    }

    for (final event in sseState.finish()) {
      yield event;
    }
  }

  Map<String, dynamic> _buildChatCompletionsPayload({
    required AiProviderCapabilities capabilities,
    required AiModelConfig model,
    required String modelId,
    required String userPrompt,
    String? systemPrompt,
    double? temperature,
    int? maxTokens,
  }) {
    final messages = <Map<String, String>>[
      if (systemPrompt != null && systemPrompt.isNotEmpty)
        {'role': 'system', 'content': systemPrompt},
      {'role': 'user', 'content': userPrompt},
    ];
    return {
      'model': modelId,
      'temperature': ?temperature,
      ..._outputLimitFields(capabilities: capabilities, maxTokens: maxTokens),
      ..._reasoningFields(capabilities: capabilities, model: model),
      ..._thinkingToggleFields(capabilities: capabilities, model: model),
      'messages': messages,
    };
  }

  Map<String, dynamic> _buildResponsesPayload({
    required AiProviderCapabilities capabilities,
    required AiModelConfig model,
    required String modelId,
    required String userPrompt,
    String? systemPrompt,
    double? temperature,
    int? maxTokens,
  }) {
    final usesReasoning =
        capabilities.supportsReasoningEffort &&
        model.reasoningEffort != AiReasoningEffort.none;
    return {
      'model': modelId,
      if (systemPrompt != null && systemPrompt.isNotEmpty)
        'instructions': systemPrompt,
      'input': userPrompt,
      'temperature': ?temperature,
      'max_output_tokens': ?maxTokens,
      if (usesReasoning)
        'reasoning': {'effort': model.reasoningEffort.wireValue},
    };
  }

  /// 输出上限字段：差异供应商使用 `max_completion_tokens`，其余保持 `max_tokens`。
  Map<String, dynamic> _outputLimitFields({
    required AiProviderCapabilities capabilities,
    required int? maxTokens,
  }) {
    if (maxTokens == null) return const {};
    final key = capabilities.usesMaxCompletionTokens
        ? 'max_completion_tokens'
        : 'max_tokens';
    return {key: maxTokens};
  }

  /// 思考强度字段：供应商未声明支持时不发送，也不在 UI 层暗示其生效。
  Map<String, dynamic> _reasoningFields({
    required AiProviderCapabilities capabilities,
    required AiModelConfig model,
  }) {
    if (!capabilities.supportsReasoningEffort ||
        model.reasoningEffort == AiReasoningEffort.none) {
      return const {};
    }
    return {'reasoning_effort': model.reasoningEffort.wireValue};
  }

  /// 非标准思考开关：仅在供应商声明支持且用户显式关闭思考时附加。
  Map<String, dynamic> _thinkingToggleFields({
    required AiProviderCapabilities capabilities,
    required AiModelConfig model,
  }) {
    if (!capabilities.supportsThinkingToggle || !model.disableThinking) {
      return const {};
    }
    return {
      'chat_template_kwargs': {'enable_thinking': false},
    };
  }

  Future<Map<String, dynamic>> _buildChatConversationPayload({
    required AiProviderCapabilities capabilities,
    required AiModelConfig model,
    required String modelId,
    required List<AiConversationMessage> messages,
    String? systemPrompt,
    required List<AiToolSpec> tools,
    double? temperature,
    int? maxTokens,
  }) async {
    final builtMessages = <Map<String, dynamic>>[
      if (systemPrompt != null && systemPrompt.isNotEmpty)
        {'role': 'system', 'content': systemPrompt},
    ];

    for (final msg in messages) {
      switch (msg.role) {
        case AiConversationRole.system:
          if (msg.text.isNotEmpty) {
            builtMessages.add({'role': 'system', 'content': msg.text});
          }
        case AiConversationRole.user:
          final userContent = msg.userContent;
          if (model.supportsVision && msg.attachments.isNotEmpty) {
            final parts = <Map<String, dynamic>>[
              if (userContent.isNotEmpty) {'type': 'text', 'text': userContent},
            ];
            for (final att in msg.attachments) {
              for (final dataUri in await att.resolveDataUris()) {
                parts.add({
                  'type': 'image_url',
                  'image_url': {'url': dataUri},
                });
              }
            }
            if (parts.length > (userContent.isNotEmpty ? 1 : 0)) {
              builtMessages.add({'role': 'user', 'content': parts});
            } else {
              builtMessages.add({'role': 'user', 'content': userContent});
            }
          } else {
            builtMessages.add({'role': 'user', 'content': userContent});
          }
        case AiConversationRole.assistant:
          if (msg.text.isEmpty && msg.toolCalls.isEmpty) break;
          builtMessages.add({
            'role': 'assistant',
            if (msg.text.isNotEmpty) 'content': msg.text,
            if (msg.toolCalls.isNotEmpty)
              'tool_calls': [
                for (final tc in msg.toolCalls)
                  {
                    'id': tc.id,
                    'type': 'function',
                    'function': {
                      'name': tc.name,
                      'arguments': tc.argumentsJson,
                    },
                  },
              ],
          });
        case AiConversationRole.tool:
          builtMessages.add({
            'role': 'tool',
            'tool_call_id': msg.toolCallId ?? '',
            'content': msg.text,
            if (msg.toolName != null && msg.toolName!.isNotEmpty)
              'name': msg.toolName,
          });
      }
    }

    return {
      'model': modelId,
      'stream': true,
      'temperature': ?temperature,
      ..._outputLimitFields(capabilities: capabilities, maxTokens: maxTokens),
      ..._reasoningFields(capabilities: capabilities, model: model),
      ..._thinkingToggleFields(capabilities: capabilities, model: model),
      'messages': builtMessages,
      if (tools.isNotEmpty)
        'tools': [for (final tool in tools) tool.toChatCompletionsJson()],
    };
  }

  Future<Map<String, dynamic>> _buildResponsesConversationPayload({
    required AiProviderCapabilities capabilities,
    required AiModelConfig model,
    required String modelId,
    required List<AiConversationMessage> messages,
    String? systemPrompt,
    required List<AiToolSpec> tools,
    double? temperature,
    int? maxTokens,
  }) async {
    final inputItems = <Map<String, dynamic>>[];

    for (final msg in messages) {
      switch (msg.role) {
        case AiConversationRole.system:
          if (msg.text.isNotEmpty) {
            inputItems.add({
              'role': 'system',
              'content': [
                {'type': 'input_text', 'text': msg.text},
              ],
            });
          }
        case AiConversationRole.user:
          final userContent = msg.userContent;
          final contentParts = <Map<String, dynamic>>[
            if (userContent.isNotEmpty)
              {'type': 'input_text', 'text': userContent},
          ];
          if (model.supportsVision && msg.attachments.isNotEmpty) {
            for (final att in msg.attachments) {
              for (final dataUri in await att.resolveDataUris()) {
                contentParts.add({'type': 'input_image', 'image_url': dataUri});
              }
            }
          }
          if (contentParts.isEmpty) {
            contentParts.add({'type': 'input_text', 'text': userContent});
          }
          inputItems.add({'role': 'user', 'content': contentParts});
        case AiConversationRole.assistant:
          if (msg.text.isNotEmpty) {
            inputItems.add({
              'type': 'message',
              'role': 'assistant',
              'content': [
                {'type': 'output_text', 'text': msg.text},
              ],
            });
          }
          for (final tc in msg.toolCalls) {
            inputItems.add({
              'type': 'function_call',
              'call_id': tc.id,
              'name': tc.name,
              'arguments': tc.argumentsJson,
            });
          }
        case AiConversationRole.tool:
          inputItems.add({
            'type': 'function_call_output',
            'call_id': msg.toolCallId ?? '',
            'output': msg.text,
          });
      }
    }

    final usesReasoning =
        capabilities.supportsReasoningEffort &&
        model.reasoningEffort != AiReasoningEffort.none;
    return {
      'model': modelId,
      if (systemPrompt != null && systemPrompt.isNotEmpty)
        'instructions': systemPrompt,
      'input': inputItems,
      'stream': true,
      'temperature': ?temperature,
      'max_output_tokens': ?maxTokens,
      if (usesReasoning)
        'reasoning': {'effort': model.reasoningEffort.wireValue},
      if (tools.isNotEmpty)
        'tools': [for (final tool in tools) tool.toResponsesJson()],
    };
  }

  Stream<List<int>> _cancellableBytes(
    Stream<Uint8List> source,
    RequestOptions options,
    CancelToken? cancelToken,
  ) {
    if (cancelToken == null) return source;
    return Stream.multi((output) {
      if (cancelToken.isCancelled) {
        output.addError(
          DioException.requestCancelled(
            requestOptions: options,
            reason: 'Cancelled',
          ),
        );
        unawaited(output.close());
        return;
      }
      var finished = false;
      StreamSubscription<Uint8List>? subscription;
      subscription = source.listen(
        output.addSync,
        onError: (Object error, StackTrace stack) {
          if (finished) return;
          finished = true;
          output.addErrorSync(error, stack);
          output.closeSync();
        },
        onDone: () {
          if (finished) return;
          finished = true;
          output.closeSync();
        },
      );
      output.onCancel = () async {
        finished = true;
        await subscription?.cancel();
      };
      unawaited(
        cancelToken.whenCancel.then((_) async {
          if (finished) return;
          finished = true;
          output.addErrorSync(
            DioException.requestCancelled(
              requestOptions: options,
              reason: 'Cancelled',
            ),
          );
          output.closeSync();
          await subscription?.cancel();
        }),
      );
    });
  }

  Iterable<AiStreamEvent> _parseNonStreamingPayload(
    AiProtocol protocol,
    String raw,
  ) sync* {
    final decoded = _tryDecodeJson(raw);
    if (decoded is! Map) {
      throw AiClientException(
        AiClientErrorKind.invalidResponse,
        message: _l10n.aiErrorInvalidJsonObject,
      );
    }
    final body = decoded is Map<String, dynamic>
        ? decoded
        : Map<String, dynamic>.from(decoded);
    if (body['error'] != null) {
      final errMsg = _extractErrorMessage(body);
      throw AiClientException(
        AiClientErrorKind.server,
        message: errMsg.isEmpty ? null : errMsg,
      );
    }

    if (protocol == AiProtocol.chatCompletions) {
      yield* _eventsFromChatMessageJson(body);
      return;
    }

    // Responses 非流式 JSON 兼容解析。
    final responseId = body['id'] as String?;
    final status = body['status'] as String?;
    _requireResponsesComplete(status);
    final toolCalls = <AiToolCall>[];
    var emittedAnyText = false;

    if (body['output'] case final List items) {
      for (var i = 0; i < items.length; i++) {
        final item = items[i];
        if (item is! Map) continue;
        final itemType = item['type'] as String? ?? '';
        if (itemType == 'reasoning') {
          final summary = item['summary'];
          if (summary is List) {
            for (final part in summary) {
              if (part case {'text': final String text} when text.isNotEmpty) {
                yield AiReasoningDeltaEvent(text);
              }
            }
          }
          if (item['content'] case final List contentParts) {
            for (final part in contentParts) {
              if (part case {'text': final String text} when text.isNotEmpty) {
                yield AiReasoningDeltaEvent(text);
              }
            }
          }
        } else if (itemType == 'function_call') {
          _requireResponsesComplete(item['status'] as String?);
          final callId =
              (item['call_id'] as String?) ??
              (item['id'] as String?) ??
              'call_$i';
          toolCalls.add(_validatedToolCall(callId, item));
        } else {
          if (item['content'] case final List contentParts) {
            for (final part in contentParts) {
              if (part case {'text': final String text} when text.isNotEmpty) {
                emittedAnyText = true;
                yield AiTextDeltaEvent(text);
              }
            }
          } else if (item case {'text': final String text}
              when text.isNotEmpty) {
            emittedAnyText = true;
            yield AiTextDeltaEvent(text);
          }
        }
      }
    }

    if (!emittedAnyText) {
      if (body case {'output_text': final String text} when text.isNotEmpty) {
        emittedAnyText = true;
        yield AiTextDeltaEvent(text);
      } else if (body['choices'] is List) {
        yield* _eventsFromChatMessageJson(body);
        return;
      }
    }

    if (toolCalls.isNotEmpty) {
      yield AiToolCallsEvent(toolCalls);
    }
    yield AiTurnCompleteEvent(responseId: responseId, finishReason: status);
  }

  Iterable<AiStreamEvent> _eventsFromChatMessageJson(
    Map<String, dynamic> body,
  ) sync* {
    final responseId = body['id'] as String?;
    final choices = body['choices'];
    if (choices is! List || choices.isEmpty) {
      throw AiClientException(
        AiClientErrorKind.invalidResponse,
        message: _l10n.aiErrorMissingChoices,
      );
    }
    final first = choices.first;
    if (first is! Map) {
      throw AiClientException(
        AiClientErrorKind.invalidResponse,
        message: _l10n.aiErrorInvalidChoices,
      );
    }
    final finishReason = first['finish_reason'] as String?;
    _requireChatComplete(finishReason);
    final message = first['message'];
    final rawTools = message is Map ? message['tool_calls'] : null;
    if ((rawTools != null && rawTools is! List) ||
        (finishReason == 'tool_calls' &&
            (rawTools is! List || rawTools.isEmpty))) {
      throw _incompleteAiResponse();
    }
    if (message is Map) {
      final reasoning = message['reasoning_content'] ?? message['reasoning'];
      if (reasoning is String && reasoning.isNotEmpty) {
        yield AiReasoningDeltaEvent(reasoning);
      }
      final content = message['content'];
      if (content is String && content.isNotEmpty) {
        yield AiTextDeltaEvent(content);
      } else if (content is List) {
        for (final part in content) {
          if (part case {'text': final String text} when text.isNotEmpty) {
            yield AiTextDeltaEvent(text);
          }
        }
      }
      if (rawTools is List && rawTools.isNotEmpty) {
        final parsedTools = <AiToolCall>[];
        for (var i = 0; i < rawTools.length; i++) {
          final tc = rawTools[i];
          if (tc is! Map) throw _incompleteAiResponse();
          final fn = tc['function'];
          if (fn is! Map) throw _incompleteAiResponse();
          final id = (tc['id'] as String?)?.trim();
          parsedTools.add(
            _validatedToolCall(
              id != null && id.isNotEmpty ? id : 'call_$i',
              fn,
            ),
          );
        }
        if (parsedTools.isNotEmpty) {
          yield AiToolCallsEvent(parsedTools);
        }
      }
    }
    yield AiTurnCompleteEvent(
      responseId: responseId,
      finishReason: finishReason,
    );
  }

  String? _extractChatCompletionsText(Object? body) {
    if (body case {'choices': [final first, ...]}) {
      if (first case {'message': {'content': final String text}}) {
        return text;
      }
      if (first case {'message': {'content': final List parts}}) {
        final buf = StringBuffer();
        for (final part in parts) {
          if (part case {'text': final String text}) {
            buf.write(text);
          }
        }
        final joined = buf.toString();
        if (joined.isNotEmpty) return joined;
      }
    }
    return null;
  }

  String? _extractResponsesText(Object? body) {
    if (body case {'output_text': final String text} when text.isNotEmpty) {
      return text;
    }
    if (body case {'output': final List items}) {
      final buf = StringBuffer();
      for (final item in items) {
        if (item case {'content': final List contentParts}) {
          for (final part in contentParts) {
            if (part case {'text': final String text}) {
              buf.write(text);
            }
          }
        } else if (item case {'text': final String text}) {
          buf.write(text);
        }
      }
      final joined = buf.toString();
      if (joined.isNotEmpty) return joined;
    }
    // 兼容部分服务商在 Responses 端点下返回了 choices 结构。
    return _extractChatCompletionsText(body);
  }

  Future<Response<String>> _sendRequest(
    Future<Response<String>> Function() action,
  ) async {
    try {
      return await action();
    } on DioException catch (e) {
      throw _mapDioException(e);
    }
  }

  Future<Response<ResponseBody>> _sendStreamRequest(
    Future<Response<ResponseBody>> Function() action,
  ) async {
    try {
      return await action();
    } on DioException catch (e) {
      throw _mapDioException(e);
    }
  }

  Exception _mapDioException(DioException e) {
    if (CancelToken.isCancel(e)) return e;
    if (const [
      DioExceptionType.connectionTimeout,
      DioExceptionType.receiveTimeout,
      DioExceptionType.sendTimeout,
    ].contains(e.type)) {
      return const AiClientException(AiClientErrorKind.timeout);
    }
    final error = e.error;
    if (error is SocketException &&
        error.message.toLowerCase().contains('host lookup')) {
      return const AiClientException(AiClientErrorKind.dns);
    }
    return const AiClientException(AiClientErrorKind.network);
  }

  Object? _decodeAndValidateResponse(Response<String> response) {
    final body = _tryDecodeJson(response.data ?? '');
    final status = response.statusCode ?? 0;
    _validateStatusOrThrow(status, body);
    return body;
  }

  void _validateStatusOrThrow(int status, Object? body) {
    if (status >= 200 && status < 300) return;
    final kind = switch (status) {
      401 || 403 => AiClientErrorKind.rejectedKey,
      429 => AiClientErrorKind.quota,
      >= 500 && <= 599 => AiClientErrorKind.server,
      _ => AiClientErrorKind.http,
    };
    final detail = _extractErrorMessage(body);
    throw AiClientException(
      kind,
      message: detail.isNotEmpty ? detail : null,
      statusCode: status,
    );
  }
}

String _extractErrorMessage(Object? body) => switch (body) {
  {'error': {'message': final String m}} => m.trim(),
  {'message': final String m} => m.trim(),
  _ => '',
};

Object? _tryDecodeJson(String raw) {
  if (raw.trim().isEmpty) return null;
  try {
    return jsonDecode(raw);
  } on FormatException {
    return null;
  }
}

class _ToolCallAccumulator {
  _ToolCallAccumulator(this.key);

  final String key;
  String id = '';
  String name = '';
  final StringBuffer arguments = StringBuffer();

  AiToolCall toToolCall(int fallbackIndex) {
    final argumentsJson = arguments.toString();
    if (name.trim().isEmpty || _tryDecodeJson(argumentsJson) is! Map) {
      throw _incompleteAiResponse();
    }
    return AiToolCall(
      id: id.trim().isNotEmpty ? id.trim() : 'call_$fallbackIndex',
      name: name.trim(),
      argumentsJson: argumentsJson,
    );
  }
}

AiClientException _incompleteAiResponse() => AiClientException(
  AiClientErrorKind.invalidResponse,
  message: _l10n.aiErrorIncompleteResponse,
);

AiToolCall _validatedToolCall(String id, Map<dynamic, dynamic> fields) {
  final name = fields['name'];
  final arguments = fields['arguments'];
  if (name is! String || name.trim().isEmpty) throw _incompleteAiResponse();
  if (arguments is Map) {
    return AiToolCall(
      id: id,
      name: name.trim(),
      argumentsJson: jsonEncode(arguments),
    );
  }
  if (arguments is! String || _tryDecodeJson(arguments) is! Map) {
    throw _incompleteAiResponse();
  }
  return AiToolCall(id: id, name: name.trim(), argumentsJson: arguments);
}

void _requireChatComplete(String? finishReason) {
  if (finishReason != null &&
      !const ['stop', 'tool_calls', 'function_call'].contains(finishReason)) {
    throw _incompleteAiResponse();
  }
}

void _requireResponsesComplete(String? status) {
  if (status != null && status != 'completed') throw _incompleteAiResponse();
}

class _SseStreamState {
  _SseStreamState(this.protocol);

  final AiProtocol protocol;
  final List<String> _dataLines = [];
  String? _eventName;
  String? _responseId;
  String? _finishReason;
  bool _completed = false;

  // Chat Completions 工具调用累加器（按 index 排序）。
  final Map<int, _ToolCallAccumulator> _chatTools = {};

  // Responses 工具调用累加器（按输出项顺序保序）。
  final List<_ToolCallAccumulator> _responseTools = [];
  final Map<String, _ToolCallAccumulator> _responseToolByKey = {};
  final Map<int, _ToolCallAccumulator> _responseToolByIndex = {};

  List<AiStreamEvent> consumeLine(String rawLine) {
    final events = <AiStreamEvent>[];
    final line = rawLine.endsWith('\r')
        ? rawLine.substring(0, rawLine.length - 1)
        : rawLine;
    if (line.isEmpty) {
      events.addAll(_flushEvent());
      return events;
    }
    if (line.startsWith(':')) {
      return events;
    }
    if (line.startsWith('event:')) {
      _eventName = line.substring(6).trim();
      return events;
    }
    if (line.startsWith('data:')) {
      var payload = line.substring(5);
      if (payload.startsWith(' ')) {
        payload = payload.substring(1);
      }
      if (_dataLines.isNotEmpty && _looksLikeCompleteFrame(_dataLines)) {
        events.addAll(_flushEvent());
      }
      _dataLines.add(payload);
    }
    return events;
  }

  List<AiStreamEvent> finish() {
    final events = <AiStreamEvent>[..._flushEvent()];
    if (!_completed) {
      if (protocol != AiProtocol.chatCompletions || _finishReason == null) {
        throw _incompleteAiResponse();
      }
      events.addAll(_complete());
    }
    return events;
  }

  List<AiStreamEvent> _complete() {
    if (_completed) return const [];
    _completed = true;
    return [
      ..._drainToolCalls(),
      AiTurnCompleteEvent(responseId: _responseId, finishReason: _finishReason),
    ];
  }

  bool _looksLikeCompleteFrame(List<String> lines) {
    final joined = lines.join('\n').trim();
    if (joined == '[DONE]') return true;
    return joined.startsWith('{') && joined.endsWith('}');
  }

  List<AiStreamEvent> _flushEvent() {
    if (_dataLines.isEmpty) {
      _eventName = null;
      return const [];
    }
    final payload = _dataLines.join('\n').trim();
    final eventName = _eventName;
    _dataLines.clear();
    _eventName = null;

    if (payload.isEmpty || _completed) return const [];
    if (payload == '[DONE]') {
      if (protocol != AiProtocol.chatCompletions) {
        throw _incompleteAiResponse();
      }
      return _complete();
    }

    Object? decoded;
    try {
      decoded = jsonDecode(payload);
    } on FormatException {
      throw _incompleteAiResponse();
    }
    if (decoded is! Map) return const [];
    final json = decoded is Map<String, dynamic>
        ? decoded
        : Map<String, dynamic>.from(decoded);

    if (json['error'] != null) {
      final msg = _extractErrorMessage(json);
      throw AiClientException(
        AiClientErrorKind.server,
        message: msg.isNotEmpty ? msg : null,
      );
    }

    return switch (protocol) {
      AiProtocol.chatCompletions => _handleChatChunk(json),
      AiProtocol.responses => _handleResponsesChunk(json, eventName),
    };
  }

  List<AiStreamEvent> _handleChatChunk(Map<String, dynamic> json) {
    final out = <AiStreamEvent>[];
    final id = json['id'];
    if (id is String && id.isNotEmpty) {
      _responseId = id;
    }
    final choices = json['choices'];
    if (choices is! List || choices.isEmpty) return out;
    final first = choices.first;
    if (first is! Map) return out;

    final delta = first['delta'];
    if (delta is Map) {
      final reasoning = delta['reasoning_content'] ?? delta['reasoning'];
      if (reasoning is String && reasoning.isNotEmpty) {
        out.add(AiReasoningDeltaEvent(reasoning));
      }
      final content = delta['content'];
      if (content is String && content.isNotEmpty) {
        out.add(AiTextDeltaEvent(content));
      } else if (content is List) {
        for (final part in content) {
          if (part case {'text': final String text} when text.isNotEmpty) {
            out.add(AiTextDeltaEvent(text));
          }
        }
      }
      final toolCalls = delta['tool_calls'];
      if (toolCalls is List) {
        for (var pos = 0; pos < toolCalls.length; pos++) {
          final tc = toolCalls[pos];
          if (tc is! Map) continue;
          final rawIdx = tc['index'];
          final idx = rawIdx is int ? rawIdx : pos;
          final builder = _chatTools.putIfAbsent(
            idx,
            () => _ToolCallAccumulator('$idx'),
          );
          final tcId = tc['id'];
          if (tcId is String && tcId.isNotEmpty) {
            builder.id = tcId;
          }
          final fn = tc['function'];
          if (fn is Map) {
            final fnName = fn['name'];
            if (fnName is String && fnName.isNotEmpty && builder.name.isEmpty) {
              builder.name = fnName;
            }
            final fnArgs = fn['arguments'];
            if (fnArgs is String && fnArgs.isNotEmpty) {
              builder.arguments.write(fnArgs);
            }
          }
        }
      }
    }

    final finishReason = first['finish_reason'];
    if (finishReason is String && finishReason.isNotEmpty) {
      _requireChatComplete(finishReason);
      _finishReason = finishReason;
    }
    return out;
  }

  List<AiStreamEvent> _handleResponsesChunk(
    Map<String, dynamic> json,
    String? sseEventName,
  ) {
    final out = <AiStreamEvent>[];
    final type = (json['type'] as String?) ?? sseEventName ?? '';

    if (json['response'] case final Map resp) {
      final respId = resp['id'];
      if (respId is String && respId.isNotEmpty) {
        _responseId = respId;
      }
    }

    switch (type) {
      case 'response.output_text.delta':
        final delta = json['delta'];
        if (delta is String && delta.isNotEmpty) {
          out.add(AiTextDeltaEvent(delta));
        }
      case 'response.reasoning_summary_text.delta':
      case 'response.reasoning.delta':
      case 'response.reasoning_text.delta':
        final delta = json['delta'];
        if (delta is String && delta.isNotEmpty) {
          out.add(AiReasoningDeltaEvent(delta));
        }
      case 'response.output_item.added':
        final item = json['item'];
        if (item is Map && item['type'] == 'function_call') {
          final outputIndex = json['output_index'] is int
              ? json['output_index'] as int
              : _responseTools.length;
          final itemId = (item['id'] as String?)?.trim() ?? '';
          final callId = (item['call_id'] as String?)?.trim() ?? itemId;
          final key = itemId.isNotEmpty ? itemId : 'idx_$outputIndex';
          final acc = _resolveResponseTool(key, outputIndex);
          if (callId.isNotEmpty) acc.id = callId;
          final name = item['name'];
          if (name is String && name.isNotEmpty) acc.name = name;
          final args = item['arguments'];
          if (args is String && args.isNotEmpty && acc.arguments.isEmpty) {
            acc.arguments.write(args);
          }
        }
      case 'response.function_call_arguments.delta':
        final itemId = (json['item_id'] as String?)?.trim() ?? '';
        final outputIndex = json['output_index'] is int
            ? json['output_index'] as int
            : null;
        final acc = _resolveResponseTool(
          itemId.isNotEmpty ? itemId : 'idx_${outputIndex ?? 0}',
          outputIndex,
        );
        final delta = json['delta'];
        if (delta is String && delta.isNotEmpty) {
          acc.arguments.write(delta);
        }
      case 'response.function_call_arguments.done':
        final itemId = (json['item_id'] as String?)?.trim() ?? '';
        final outputIndex = json['output_index'] is int
            ? json['output_index'] as int
            : null;
        final acc = _resolveResponseTool(
          itemId.isNotEmpty ? itemId : 'idx_${outputIndex ?? 0}',
          outputIndex,
        );
        final name = json['name'];
        if (name is String && name.isNotEmpty && acc.name.isEmpty) {
          acc.name = name;
        }
        final args = json['arguments'];
        if (args is String && args.isNotEmpty) {
          acc.arguments
            ..clear()
            ..write(args);
        }
      case 'response.output_item.done':
        final item = json['item'];
        if (item is Map && item['type'] == 'function_call') {
          final outputIndex = json['output_index'] is int
              ? json['output_index'] as int
              : null;
          final itemId = (item['id'] as String?)?.trim() ?? '';
          final key = itemId.isNotEmpty
              ? itemId
              : 'idx_${outputIndex ?? _responseTools.length}';
          final acc = _resolveResponseTool(key, outputIndex);
          final callId = (item['call_id'] as String?)?.trim() ?? itemId;
          if (callId.isNotEmpty) acc.id = callId;
          final name = item['name'];
          if (name is String && name.isNotEmpty) acc.name = name;
          final args = item['arguments'];
          if (args is String && args.isNotEmpty) {
            acc.arguments
              ..clear()
              ..write(args);
          }
        }
      case 'response.completed':
      case 'response.done':
        final resp = json['response'];
        if (resp is Map) {
          final status = resp['status'];
          if (status is String && status.isNotEmpty) {
            _requireResponsesComplete(status);
            _finishReason = status;
          }
          if (_responseTools.isEmpty && resp['output'] is List) {
            final outputs = resp['output'] as List;
            for (var i = 0; i < outputs.length; i++) {
              final item = outputs[i];
              if (item is Map && item['type'] == 'function_call') {
                final itemId = (item['id'] as String?)?.trim() ?? '';
                final callId = (item['call_id'] as String?)?.trim() ?? itemId;
                final acc = _resolveResponseTool(
                  itemId.isNotEmpty ? itemId : 'idx_$i',
                  i,
                );
                if (callId.isNotEmpty) acc.id = callId;
                final name = item['name'];
                if (name is String && name.isNotEmpty) acc.name = name;
                final args = item['arguments'];
                if (args is String && args.isNotEmpty) {
                  acc.arguments.write(args);
                }
              }
            }
          }
        }
        _finishReason ??= 'completed';
        out.addAll(_complete());
      case 'response.incomplete':
        throw _incompleteAiResponse();
      case 'response.failed':
      case 'error':
        final respError = switch (json['response']) {
          {'error': final err} => _extractErrorMessage({'error': err}),
          _ => '',
        };
        final err = _extractErrorMessage(json);
        final msg = err.isNotEmpty ? err : respError;
        throw AiClientException(
          AiClientErrorKind.server,
          message: msg.isNotEmpty ? msg : null,
        );
    }

    return out;
  }

  _ToolCallAccumulator _resolveResponseTool(String key, int? outputIndex) {
    final existing =
        _responseToolByKey[key] ??
        (outputIndex != null ? _responseToolByIndex[outputIndex] : null);
    if (existing != null) {
      _responseToolByKey[key] = existing;
      if (outputIndex != null) {
        _responseToolByIndex[outputIndex] = existing;
      }
      return existing;
    }
    final created = _ToolCallAccumulator(key);
    _responseTools.add(created);
    _responseToolByKey[key] = created;
    if (outputIndex != null) {
      _responseToolByIndex[outputIndex] = created;
    }
    return created;
  }

  List<AiStreamEvent> _drainToolCalls() {
    if (protocol == AiProtocol.chatCompletions) {
      if (_chatTools.isEmpty) return const [];
      final keys = _chatTools.keys.toList()..sort();
      final calls = <AiToolCall>[
        for (var i = 0; i < keys.length; i++)
          _chatTools[keys[i]]!.toToolCall(keys[i]),
      ];
      _chatTools.clear();
      return calls.isEmpty ? const [] : [AiToolCallsEvent(calls)];
    }

    if (_responseTools.isEmpty) return const [];
    final calls = <AiToolCall>[
      for (var i = 0; i < _responseTools.length; i++)
        _responseTools[i].toToolCall(i),
    ];
    _responseTools.clear();
    _responseToolByKey.clear();
    _responseToolByIndex.clear();
    return calls.isEmpty ? const [] : [AiToolCallsEvent(calls)];
  }
}
