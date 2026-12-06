import 'package:flutter/foundation.dart';

import 'ai_models.dart';

/// 内置 AI 供应商预设信息。
///
/// 能力开关只登记与服务端真实实现存在差异的供应商，未登记的一律沿用既有
/// OpenAI 兼容默认行为（`max_tokens`、支持 `reasoning_effort`、允许图片输入）。
@immutable
class AiProviderPreset {
  const AiProviderPreset({
    required this.id,
    required this.name,
    required this.subtitle,
    required this.baseUrl,
    this.keyApplicationUrl,
    this.defaultProtocol = AiProtocol.chatCompletions,
    this.fallbackModelIds = const [],
    this.usesMaxCompletionTokens = false,
    this.supportsReasoningEffort = true,
    this.supportsImageInput = true,
    this.supportsThinkingToggle = false,
  });

  final String id;
  final String name;
  final String subtitle;
  final String baseUrl;
  final String? keyApplicationUrl;
  final AiProtocol defaultProtocol;
  final List<String> fallbackModelIds;

  /// 输出上限字段使用 `max_completion_tokens` 而非 `max_tokens`。
  final bool usesMaxCompletionTokens;

  /// 服务端是否真正采纳 `reasoning_effort` / `reasoning.effort` 参数。
  final bool supportsReasoningEffort;

  /// 供应商的已登记模型是否接受图片输入（关闭后即使模型名命中视觉正则也不判为识图）。
  final bool supportsImageInput;

  /// 是否支持通过非标准字段 `chat_template_kwargs.enable_thinking` 关闭思考。
  final bool supportsThinkingToggle;
}

/// 六个内置主流供应商预设。
const List<AiProviderPreset> aiProviderPresets = [
  AiProviderPreset(
    id: 'xiaomi_mimo',
    keyApplicationUrl: 'https://platform.xiaomimimo.com/',
    name: 'Xiaomi MiMo',
    subtitle: '小米 MiMo 大模型开放平台',
    baseUrl: 'https://api.xiaomimimo.com/v1',
    defaultProtocol: AiProtocol.chatCompletions,
    fallbackModelIds: ['mimo-v2-flash', 'mimo-v2-rl'],
  ),
  AiProviderPreset(
    id: 'deepseek',
    keyApplicationUrl: 'https://platform.deepseek.com/api_keys',
    name: 'DeepSeek',
    subtitle: 'DeepSeek 开放平台',
    baseUrl: 'https://api.deepseek.com/v1',
    defaultProtocol: AiProtocol.chatCompletions,
    fallbackModelIds: ['deepseek-chat', 'deepseek-reasoner'],
  ),
  AiProviderPreset(
    id: 'kimi',
    keyApplicationUrl: 'https://platform.moonshot.cn/console/api-keys',
    name: 'Kimi (Moonshot)',
    subtitle: '月之暗面 Kimi 开放平台',
    baseUrl: 'https://api.moonshot.cn/v1',
    defaultProtocol: AiProtocol.chatCompletions,
    fallbackModelIds: [
      'kimi-k2-0905-preview',
      'kimi-k2-thinking',
      'moonshot-v1-auto',
    ],
  ),
  AiProviderPreset(
    id: 'volcengine',
    keyApplicationUrl: 'https://console.volcengine.com/ark/',
    name: '火山引擎',
    subtitle: '火山方舟（支持 Chat Completions 与 Responses）',
    baseUrl: 'https://ark.cn-beijing.volces.com/api/v3',
    defaultProtocol: AiProtocol.chatCompletions,
    fallbackModelIds: [
      'doubao-seed-1-6-250615',
      'doubao-seed-1-6-thinking-250615',
      'doubao-1-5-vision-pro-32k',
    ],
  ),
  AiProviderPreset(
    id: 'zhipu_glm',
    keyApplicationUrl: 'https://open.bigmodel.cn/usercenter/apikeys',
    name: '智谱 GLM',
    subtitle: '智谱开放平台 BigModel',
    baseUrl: 'https://open.bigmodel.cn/api/paas/v4',
    defaultProtocol: AiProtocol.chatCompletions,
    fallbackModelIds: ['glm-4.5', 'glm-4.5-flash', 'glm-4.5v'],
  ),
  // 星辰 MaaS 与 OpenAI 兼容层的差异：输出上限字段、不生效的 reasoning_effort、
  // 仅文本输入，以及非标准思考开关字段。
  AiProviderPreset(
    id: 'teleai',
    keyApplicationUrl: 'https://console.teleai.com.cn/model-service-web/system-management/api-key',
    name: '电信星辰',
    subtitle: '天翼 AI 开放平台 · 星辰 MaaS',
    baseUrl: 'https://api-maas.teleai.com.cn/v1',
    defaultProtocol: AiProtocol.chatCompletions,
    fallbackModelIds: [
      'Xing4.1-Preview',
      'TeleChat3-438B-A24B',
      'Xing4.0-29B-A4B',
    ],
    usesMaxCompletionTokens: true,
    supportsReasoningEffort: false,
    supportsImageInput: false,
    supportsThinkingToggle: true,
  ),
];

AiProviderPreset? findAiProviderPreset(String? presetId) {
  if (presetId == null || presetId.trim().isEmpty) return null;
  for (final preset in aiProviderPresets) {
    if (preset.id == presetId) return preset;
  }
  return null;
}

AiProviderPreset? findAiProviderPresetByHost(String host) {
  final lower = host.toLowerCase();
  for (final preset in aiProviderPresets) {
    final presetHost = Uri.tryParse(preset.baseUrl)?.host.toLowerCase();
    if (presetHost != null && presetHost == lower) {
      return preset;
    }
  }
  return null;
}

/// 供应商级能力开关集合，供请求构造与 UI 能力展示统一读取。
@immutable
class AiProviderCapabilities {
  const AiProviderCapabilities({
    this.usesMaxCompletionTokens = false,
    this.supportsReasoningEffort = true,
    this.supportsImageInput = true,
    this.supportsThinkingToggle = false,
  });

  /// 未登记供应商沿用的既有 OpenAI 兼容默认行为。
  static const defaults = AiProviderCapabilities();

  final bool usesMaxCompletionTokens;
  final bool supportsReasoningEffort;
  final bool supportsImageInput;
  final bool supportsThinkingToggle;
}

/// 按预设 ID（或预设自动生成的供应商 ID）解析能力开关。
AiProviderCapabilities aiProviderCapabilitiesOfPreset(String? presetId) {
  final preset = findAiProviderPreset(presetId);
  if (preset == null) return AiProviderCapabilities.defaults;
  return AiProviderCapabilities(
    usesMaxCompletionTokens: preset.usesMaxCompletionTokens,
    supportsReasoningEffort: preset.supportsReasoningEffort,
    supportsImageInput: preset.supportsImageInput,
    supportsThinkingToggle: preset.supportsThinkingToggle,
  );
}

/// 从已保存的供应商配置解析能力开关：优先 presetId，其次供应商 ID。
AiProviderCapabilities aiProviderCapabilitiesOf(AiProviderConfig provider) =>
    aiProviderCapabilitiesOfPreset(provider.presetId ?? provider.id);

final _reasoningTokenPattern = RegExp(
  r'(^|[-_/.:])(r1|o1|o3|o4|qwq|reasoner|thinking|think|mimo-v2-rl|glm-z1)($|[-_/.:])',
);
final _visionTokenPattern = RegExp(
  r'(^|[-_/.:])(vl|vision|omni|pixtral|llava|4o|gpt-4\.1|gpt-5|kimi-k2|doubao-seed|gemini|claude)($|[-_/.:])|glm-4(\.\d+)?v',
);
final _nonChatExcludePattern = RegExp(
  r'(embedding|whisper|tts|rerank|moderation|dall-e|sora)',
);
final _contextKPattern = RegExp(
  r'(^|[-_/])(8|16|32|64|128|200|256|512)k($|[-_/])',
);

/// 官方公布的建议上下文上限（非服务端硬限制），新建默认模型配置时优先于
/// 模型名正则推断。
///
/// 键为「供应商预设 ID|小写模型 ID」；input 取官方建议输入上限，output 取官方
/// 建议输出上限，按 1024 进制折算（如 896K → 917504、128K → 131072）。
const _officialModelContextDefaults = <String, ({int input, int output})>{
  'teleai|xing4.1-preview': (input: 917504, output: 131072),
  'teleai|telechat3-438b-a24b': (input: 196608, output: 65536),
  'teleai|xing4.0-29b-a4b': (input: 196608, output: 65536),
};

/// 基于模型 ID 与供应商 ID 智能推断默认能力（识图、思考强度、上下文窗口）。
///
/// 供应商级开关优先于模型名正则：声明 `supportsImageInput=false` /
/// `supportsReasoningEffort=false` 的供应商，其模型一律不判为识图、不带思考强度。
AiModelConfig inferAiModelCapabilities(
  String modelId,
  String providerId, {
  String? presetId,
}) {
  final id = modelId.trim();
  final lower = id.toLowerCase();
  final capabilities = aiProviderCapabilitiesOfPreset(presetId ?? providerId);

  final isNonVisionFamily =
      _nonChatExcludePattern.hasMatch(lower) ||
      lower.contains('deepseek-chat') ||
      lower.contains('deepseek-reasoner') ||
      lower.contains('deepseek-v3');

  final supportsVision =
      capabilities.supportsImageInput &&
      !isNonVisionFamily &&
      (_visionTokenPattern.hasMatch(lower) ||
          lower.contains('-vl') ||
          lower.contains('vision') ||
          lower.contains('glm-4v') ||
          lower.contains('glm-4.5v') ||
          lower.contains('glm-4.6v') ||
          lower.contains('mimo-vl'));

  final supportsReasoning =
      capabilities.supportsReasoningEffort &&
      (_reasoningTokenPattern.hasMatch(lower) ||
          lower.contains('reasoner') ||
          lower.contains('thinking') ||
          lower.contains('mimo-v2-rl') ||
          lower.contains('gpt-5') ||
          lower.contains('doubao-seed-1-6') ||
          lower.contains('claude-3-7') ||
          lower.contains('claude-sonnet-4') ||
          lower.contains('claude-opus-4'));

  final reasoningEffort = supportsReasoning
      ? AiReasoningEffort.medium
      : AiReasoningEffort.none;

  var inputContext = 128000;
  var outputContext = 8192;

  if (lower.contains('gemini')) {
    inputContext = 1000000;
    outputContext = 65536;
  } else if (lower.contains('claude')) {
    inputContext = 200000;
    outputContext = 16384;
  } else if (lower.contains('deepseek-reasoner') ||
      lower.contains('deepseek-r1')) {
    inputContext = 128000;
    outputContext = 32768;
  } else if (lower.contains('deepseek')) {
    inputContext = 128000;
    outputContext = 8192;
  } else if (lower.contains('kimi-k2') || lower.contains('moonshot')) {
    inputContext = 128000;
    outputContext = 16384;
  } else if (lower.contains('mimo')) {
    inputContext = 128000;
    outputContext = 16384;
  } else if (lower.contains('doubao') || providerId == 'volcengine') {
    inputContext = 128000;
    outputContext = 16384;
  } else if (lower.contains('glm')) {
    inputContext = 128000;
    outputContext = lower.contains('4.5') || lower.contains('z1')
        ? 16384
        : 8192;
  } else if (lower.startsWith('o1') ||
      lower.startsWith('o3') ||
      lower.startsWith('o4') ||
      lower.contains('gpt-5') ||
      lower.contains('gpt-4.1')) {
    inputContext = 200000;
    outputContext = 32768;
  } else if (lower.contains('gpt-4o')) {
    inputContext = 128000;
    outputContext = 16384;
  }

  final kMatch = _contextKPattern.firstMatch(lower);
  if (kMatch != null) {
    final kValue = int.tryParse(kMatch.group(2)!);
    if (kValue != null) {
      inputContext = kValue * 1000;
    }
  }

  // 显式登记的官方建议上限优先级最高：既覆盖族名正则，也覆盖 `256K` 之类的
  // 模型名后缀折算；仅在新建默认配置时生效，用户已保存的模型参数不读此表。
  final explicitContext =
      _officialModelContextDefaults['${(presetId ?? providerId).trim().toLowerCase()}|$lower'] ??
      _officialModelContextDefaults['${providerId.trim().toLowerCase()}|$lower'];
  if (explicitContext != null) {
    inputContext = explicitContext.input;
    outputContext = explicitContext.output;
  }

  return AiModelConfig(
    id: id,
    displayName: id,
    providerId: providerId,
    inputContextLength: inputContext,
    outputContextLength: outputContext,
    supportsVision: supportsVision,
    reasoningEffort: reasoningEffort,
  );
}
