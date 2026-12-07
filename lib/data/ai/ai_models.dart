import 'package:flutter/foundation.dart';

/// AI 接口通信协议。
enum AiProtocol {
  chatCompletions(
    'chat_completions',
    'Chat Completions',
    'OpenAI Chat Completions',
  ),
  responses('responses', 'Responses', 'OpenAI Responses');

  const AiProtocol(this.wireValue, this.shortLabel, this.displayLabel);

  final String wireValue;
  final String shortLabel;
  final String displayLabel;

  static AiProtocol fromWire(String? value) {
    for (final protocol in values) {
      if (protocol.wireValue == value || protocol.name == value) {
        return protocol;
      }
    }
    return AiProtocol.chatCompletions;
  }
}

/// 推理/思考强度等级。
enum AiReasoningEffort {
  none('none', '不支持'),
  low('low', '低'),
  medium('medium', '中'),
  high('high', '高');

  const AiReasoningEffort(this.wireValue, this.label);

  final String wireValue;
  final String label;

  static AiReasoningEffort fromWire(String? value) {
    for (final effort in values) {
      if (effort.wireValue == value || effort.name == value) {
        return effort;
      }
    }
    return AiReasoningEffort.none;
  }
}

/// 单个 AI 模型配置及最近一次测速状态。
@immutable
class AiModelConfig {
  const AiModelConfig({
    required this.id,
    required this.displayName,
    required this.providerId,
    this.customEndpoint,
    this.inputContextLength = 128000,
    this.outputContextLength = 8192,
    this.supportsVision = false,
    this.supportsTools = true,
    this.disableThinking = false,
    this.reasoningEffort = AiReasoningEffort.none,
    this.lastLatencyMs,
    this.lastTestOk,
  });

  final String id;
  final String displayName;
  final String providerId;
  final String? customEndpoint;
  final int inputContextLength;
  final int outputContextLength;
  final bool supportsVision;
  final bool supportsTools;

  /// 用户显式要求关闭思考；仅在供应商声明支持非标准思考开关时才上抛到请求体。
  final bool disableThinking;
  final AiReasoningEffort reasoningEffort;
  final int? lastLatencyMs;
  final bool? lastTestOk;

  String get effectiveDisplayName {
    final trimmed = displayName.trim();
    return trimmed.isEmpty ? id : trimmed;
  }

  String? get normalizedCustomEndpoint {
    final trimmed = customEndpoint?.trim();
    if (trimmed == null || trimmed.isEmpty) return null;
    return trimmed;
  }

  bool hasSameTestSettings(AiModelConfig other) =>
      id == other.id &&
      normalizedCustomEndpoint == other.normalizedCustomEndpoint &&
      disableThinking == other.disableThinking &&
      reasoningEffort == other.reasoningEffort;

  AiModelConfig copyWith({
    String? id,
    String? displayName,
    String? providerId,
    String? customEndpoint,
    bool clearCustomEndpoint = false,
    int? inputContextLength,
    int? outputContextLength,
    bool? supportsVision,
    bool? supportsTools,
    bool? disableThinking,
    AiReasoningEffort? reasoningEffort,
    int? lastLatencyMs,
    bool? lastTestOk,
    bool clearLastTest = false,
  }) => AiModelConfig(
    id: id ?? this.id,
    displayName: displayName ?? this.displayName,
    providerId: providerId ?? this.providerId,
    customEndpoint: clearCustomEndpoint
        ? null
        : (customEndpoint ?? this.customEndpoint),
    inputContextLength: inputContextLength ?? this.inputContextLength,
    outputContextLength: outputContextLength ?? this.outputContextLength,
    supportsVision: supportsVision ?? this.supportsVision,
    supportsTools: supportsTools ?? this.supportsTools,
    disableThinking: disableThinking ?? this.disableThinking,
    reasoningEffort: reasoningEffort ?? this.reasoningEffort,
    lastLatencyMs: clearLastTest ? null : (lastLatencyMs ?? this.lastLatencyMs),
    lastTestOk: clearLastTest ? null : (lastTestOk ?? this.lastTestOk),
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'displayName': displayName,
    'providerId': providerId,
    if (normalizedCustomEndpoint != null)
      'customEndpoint': normalizedCustomEndpoint,
    'inputContextLength': inputContextLength,
    'outputContextLength': outputContextLength,
    'supportsVision': supportsVision,
    'supportsTools': supportsTools,
    'disableThinking': disableThinking,
    'reasoningEffort': reasoningEffort.wireValue,
    if (lastLatencyMs != null) 'lastLatencyMs': lastLatencyMs,
    if (lastTestOk != null) 'lastTestOk': lastTestOk,
  };

  factory AiModelConfig.fromJson(
    Map<String, dynamic> json, {
    String? providerId,
  }) {
    final id = (json['id'] as String? ?? '').trim();
    final displayName = (json['displayName'] as String? ?? id).trim();
    final endpoint = (json['customEndpoint'] as String?)?.trim();
    return AiModelConfig(
      id: id,
      displayName: displayName.isEmpty ? id : displayName,
      providerId: providerId ?? (json['providerId'] as String? ?? '').trim(),
      customEndpoint: endpoint == null || endpoint.isEmpty ? null : endpoint,
      inputContextLength: _parsePositiveInt(json['inputContextLength'], 128000),
      outputContextLength: _parsePositiveInt(json['outputContextLength'], 8192),
      supportsVision: json['supportsVision'] == true,
      supportsTools: json['supportsTools'] != false,
      disableThinking: json['disableThinking'] == true,
      reasoningEffort: AiReasoningEffort.fromWire(
        json['reasoningEffort'] as String?,
      ),
      lastLatencyMs: json['lastLatencyMs'] is int
          ? json['lastLatencyMs'] as int
          : int.tryParse('${json['lastLatencyMs'] ?? ''}'),
      lastTestOk: json['lastTestOk'] is bool
          ? json['lastTestOk'] as bool
          : null,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is AiModelConfig &&
      other.id == id &&
      other.displayName == displayName &&
      other.providerId == providerId &&
      other.normalizedCustomEndpoint == normalizedCustomEndpoint &&
      other.inputContextLength == inputContextLength &&
      other.outputContextLength == outputContextLength &&
      other.supportsVision == supportsVision &&
      other.supportsTools == supportsTools &&
      other.disableThinking == disableThinking &&
      other.reasoningEffort == reasoningEffort &&
      other.lastLatencyMs == lastLatencyMs &&
      other.lastTestOk == lastTestOk;

  @override
  int get hashCode => Object.hash(
    id,
    displayName,
    providerId,
    normalizedCustomEndpoint,
    inputContextLength,
    outputContextLength,
    supportsVision,
    supportsTools,
    disableThinking,
    reasoningEffort,
    lastLatencyMs,
    lastTestOk,
  );
}

/// 单个 AI 供应商及其已启用的模型列表。
@immutable
class AiProviderConfig {
  const AiProviderConfig({
    required this.id,
    required this.name,
    this.presetId,
    required this.baseUrl,
    this.protocol = AiProtocol.chatCompletions,
    this.models = const [],
  });

  final String id;
  final String name;
  final String? presetId;
  final String baseUrl;
  final AiProtocol protocol;
  final List<AiModelConfig> models;

  AiProviderConfig copyWith({
    String? id,
    String? name,
    String? presetId,
    bool clearPresetId = false,
    String? baseUrl,
    AiProtocol? protocol,
    List<AiModelConfig>? models,
  }) => AiProviderConfig(
    id: id ?? this.id,
    name: name ?? this.name,
    presetId: clearPresetId ? null : (presetId ?? this.presetId),
    baseUrl: baseUrl ?? this.baseUrl,
    protocol: protocol ?? this.protocol,
    models: models ?? this.models,
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    if (presetId != null && presetId!.trim().isNotEmpty) 'presetId': presetId,
    'baseUrl': baseUrl,
    'protocol': protocol.wireValue,
    'models': [for (final model in models) model.toJson()],
  };

  factory AiProviderConfig.fromJson(Map<String, dynamic> json) {
    final id = (json['id'] as String? ?? '').trim();
    final name = (json['name'] as String? ?? id).trim();
    final presetId = (json['presetId'] as String?)?.trim();
    final baseUrl = (json['baseUrl'] as String? ?? '').trim();
    final rawModels = json['models'];
    final models = <AiModelConfig>[];
    final seenModelIds = <String>{};
    if (rawModels is List) {
      for (final item in rawModels) {
        if (item is! Map) continue;
        final parsed = AiModelConfig.fromJson(
          Map<String, dynamic>.from(item),
          providerId: id,
        );
        if (parsed.id.isNotEmpty && seenModelIds.add(parsed.id)) {
          models.add(parsed);
        }
      }
    }
    return AiProviderConfig(
      id: id,
      name: name.isEmpty ? id : name,
      presetId: presetId == null || presetId.isEmpty ? null : presetId,
      baseUrl: baseUrl,
      protocol: AiProtocol.fromWire(json['protocol'] as String?),
      models: List.unmodifiable(models),
    );
  }

  @override
  bool operator ==(Object other) =>
      other is AiProviderConfig &&
      other.id == id &&
      other.name == name &&
      other.presetId == presetId &&
      other.baseUrl == baseUrl &&
      other.protocol == protocol &&
      listEquals(other.models, models);

  @override
  int get hashCode => Object.hash(
    id,
    name,
    presetId,
    baseUrl,
    protocol,
    Object.hashAll(models),
  );
}

/// 语义记忆召回的 embedding 路由配置（复用供应商端点与已存密钥）。
@immutable
class AiEmbeddingSettings {
  const AiEmbeddingSettings({
    this.enabled = false,
    this.providerId,
    this.modelId,
  });

  final bool enabled;
  final String? providerId;
  final String? modelId;

  bool get isConfigured =>
      enabled &&
      (providerId?.trim().isNotEmpty ?? false) &&
      (modelId?.trim().isNotEmpty ?? false);

  AiEmbeddingSettings copyWith({
    bool? enabled,
    String? providerId,
    bool clearProvider = false,
    String? modelId,
    bool clearModel = false,
  }) => AiEmbeddingSettings(
    enabled: enabled ?? this.enabled,
    providerId: clearProvider ? null : (providerId ?? this.providerId),
    modelId: clearModel ? null : (modelId ?? this.modelId),
  );

  Map<String, dynamic> toJson() => {
    'enabled': enabled,
    if (providerId?.trim().isNotEmpty ?? false)
      'providerId': providerId!.trim(),
    if (modelId?.trim().isNotEmpty ?? false) 'modelId': modelId!.trim(),
  };

  factory AiEmbeddingSettings.fromJson(Map<String, dynamic> json) =>
      AiEmbeddingSettings(
        enabled: json['enabled'] == true,
        providerId: (json['providerId'] as String?)?.trim(),
        modelId: (json['modelId'] as String?)?.trim(),
      );

  @override
  bool operator ==(Object other) =>
      other is AiEmbeddingSettings &&
      other.enabled == enabled &&
      other.providerId == providerId &&
      other.modelId == modelId;

  @override
  int get hashCode => Object.hash(enabled, providerId, modelId);
}

/// 全局 AI 接口配置状态。
@immutable
class AiSettingsState {
  const AiSettingsState({
    this.providers = const [],
    this.activeProviderId,
    this.activeModelId,
    this.shareScheduleModel = true,
    this.scheduleSelection,
    this.embedding = const AiEmbeddingSettings(),
  });

  final List<AiProviderConfig> providers;
  final String? activeProviderId;
  final String? activeModelId;
  final bool shareScheduleModel;
  final (String, String)? scheduleSelection;
  final AiEmbeddingSettings embedding;

  AiProviderConfig? get activeProvider => providerById(activeProviderId);
  AiModelConfig? get activeModel => _model(activeProvider, activeModelId);

  AiProviderConfig? get embeddingProvider => providerById(embedding.providerId);

  AiModelConfig? get embeddingModel {
    final provider = embeddingProvider;
    final modelId = embedding.modelId?.trim() ?? '';
    if (provider == null || modelId.isEmpty) return null;
    return AiModelConfig(
      id: modelId,
      displayName: modelId,
      providerId: provider.id,
    );
  }

  AiProviderConfig? get scheduleProvider =>
      shareScheduleModel ? activeProvider : providerById(scheduleSelection?.$1);

  AiModelConfig? get scheduleModel => _model(
    scheduleProvider,
    shareScheduleModel ? activeModelId : scheduleSelection?.$2,
  );

  AiProviderConfig? providerById(String? id) {
    if (id == null || id.isEmpty) return null;
    for (final provider in providers) {
      if (provider.id == id) return provider;
    }
    return null;
  }

  AiModelConfig? _model(AiProviderConfig? provider, String? id) {
    if (provider == null || id == null || id.isEmpty) return null;
    for (final model in provider.models) {
      if (model.id == id) return model;
    }
    return null;
  }

  bool get isConfigured => activeProvider != null && activeModel != null;

  AiSettingsState copyWith({
    List<AiProviderConfig>? providers,
    String? activeProviderId,
    bool clearActiveProvider = false,
    String? activeModelId,
    bool clearActiveModel = false,
    bool? shareScheduleModel,
    (String, String)? scheduleSelection,
    bool clearScheduleSelection = false,
    AiEmbeddingSettings? embedding,
  }) => AiSettingsState(
    providers: providers ?? this.providers,
    shareScheduleModel: shareScheduleModel ?? this.shareScheduleModel,
    scheduleSelection: clearScheduleSelection
        ? null
        : scheduleSelection ?? this.scheduleSelection,
    embedding: embedding ?? this.embedding,
    activeProviderId: clearActiveProvider
        ? null
        : (activeProviderId ?? this.activeProviderId),
    activeModelId: clearActiveModel
        ? null
        : (activeModelId ?? this.activeModelId),
  );

  Map<String, dynamic> toJson() => {
    'version': 2,
    'shareScheduleModel': shareScheduleModel,
    'embedding': embedding.toJson(),
    if (scheduleSelection case (final providerId, final modelId))
      'scheduleModel': {'providerId': providerId, 'modelId': modelId},
    'providers': [for (final provider in providers) provider.toJson()],
    if (activeProviderId != null) 'activeProviderId': activeProviderId,
    if (activeModelId != null) 'activeModelId': activeModelId,
  };

  factory AiSettingsState.fromJson(Map<String, dynamic> json) {
    final rawProviders = json['providers'];
    final providers = <AiProviderConfig>[];
    if (rawProviders is List) {
      for (final item in rawProviders) {
        if (item is Map<String, dynamic>) {
          final parsed = AiProviderConfig.fromJson(item);
          if (parsed.id.isNotEmpty) providers.add(parsed);
        } else if (item is Map) {
          final parsed = AiProviderConfig.fromJson(
            Map<String, dynamic>.from(item),
          );
          if (parsed.id.isNotEmpty) providers.add(parsed);
        }
      }
    }
    final scheduleSelection = switch (json['scheduleModel']) {
      {'providerId': final String provider, 'modelId': final String model} => (
        provider,
        model,
      ),
      _ => null,
    };
    final activeProviderId = (json['activeProviderId'] as String?)?.trim();
    final activeModelId = (json['activeModelId'] as String?)?.trim();
    return AiSettingsState(
      providers: List.unmodifiable(providers),
      shareScheduleModel: json['shareScheduleModel'] != false,
      scheduleSelection: scheduleSelection,
      activeProviderId: activeProviderId == null || activeProviderId.isEmpty
          ? null
          : activeProviderId,
      activeModelId: activeModelId == null || activeModelId.isEmpty
          ? null
          : activeModelId,
      embedding: switch (json['embedding']) {
        final Map<String, dynamic> value => AiEmbeddingSettings.fromJson(value),
        final Map value => AiEmbeddingSettings.fromJson(
          Map<String, dynamic>.from(value),
        ),
        _ => const AiEmbeddingSettings(),
      },
    );
  }

  @override
  bool operator ==(Object other) =>
      other is AiSettingsState &&
      listEquals(other.providers, providers) &&
      other.activeProviderId == activeProviderId &&
      other.activeModelId == activeModelId &&
      other.shareScheduleModel == shareScheduleModel &&
      other.scheduleSelection == scheduleSelection &&
      other.embedding == embedding;

  @override
  int get hashCode => Object.hash(
    Object.hashAll(providers),
    activeProviderId,
    activeModelId,
    shareScheduleModel,
    scheduleSelection,
    embedding,
  );
}

/// 格式化上下文长度为紧凑标签（如 128000 -> 128K，1000000 -> 1M）。
String formatContextLength(int tokens) {
  if (tokens >= 1000000) {
    final millions = tokens / 1000000;
    final text = millions == millions.roundToDouble()
        ? millions.round().toString()
        : millions.toStringAsFixed(1);
    return '${text}M';
  }
  if (tokens >= 1024) {
    if (tokens % 1000 == 0) {
      return '${tokens ~/ 1000}K';
    }
    if (tokens % 1024 == 0) {
      return '${tokens ~/ 1024}K';
    }
    return '${(tokens / 1000).round()}K';
  }
  return '$tokens';
}

int _parsePositiveInt(Object? raw, int fallback) {
  if (raw is int && raw > 0) return raw;
  final parsed = int.tryParse('${raw ?? ''}');
  return parsed != null && parsed > 0 ? parsed : fallback;
}
