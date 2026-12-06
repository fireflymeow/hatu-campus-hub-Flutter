import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../app/app_providers.dart';
import '../security/secure_secret_store.dart';
import 'ai_client.dart';
import 'ai_config_store.dart';
import 'ai_models.dart';

final aiSecretStorageProvider = Provider<SecretStorage>(
  (ref) => const FlutterSecretStorage(),
);

final aiConfigStoreProvider = FutureProvider<AiConfigStore>((ref) async {
  final store = await ref.watch(appStoreProvider.future);
  if (!ref.mounted) throw StateError('Disposed AI config store provider');
  return AiConfigStore(store, storage: ref.watch(aiSecretStorageProvider));
});

final aiClientProvider = Provider<AiClient>((ref) {
  final client = AiClient();
  ref.onDispose(client.close);
  return client;
});

final aiSettingsProvider =
    AsyncNotifierProvider<AiSettingsNotifier, AiSettingsState>(
      AiSettingsNotifier.new,
    );

class AiSettingsNotifier extends AsyncNotifier<AiSettingsState> {
  @override
  Future<AiSettingsState> build() async {
    final store = await ref.watch(aiConfigStoreProvider.future);
    return store.readState();
  }

  Future<AiConfigStore> _store() => ref.read(aiConfigStoreProvider.future);

  AiSettingsState _current() => state.value ?? const AiSettingsState();

  Future<void> _pendingWrite = Future.value();

  Future<void> _write(Future<void> Function() action) {
    final next = _pendingWrite.then((_) async {
      if (!ref.mounted) return;
      await future;
      if (ref.mounted) await action();
    });
    _pendingWrite = next.then<void>(
      (_) {},
      onError: (Object _, StackTrace _) {},
    );
    return next;
  }

  /// 保存语义召回开关与 embedding 路由；关闭时保留上次选择。
  Future<void> setEmbedding(AiEmbeddingSettings embedding) => _write(() async {
    final store = await _store();
    if (!ref.mounted) return;
    final current = _current();
    final next = current.copyWith(embedding: embedding);
    await store.writeState(next);
    if (ref.mounted) state = AsyncData(next);
  });

  Future<void> markToolsUnsupported(
    AiProviderConfig usedProvider,
    AiModelConfig usedModel,
  ) => _write(() async {
    final store = await _store();
    if (!ref.mounted) return;
    final current = _current();
    final index = current.providers.indexWhere(
      (provider) => provider.id == usedProvider.id,
    );
    if (index < 0) return;
    final provider = current.providers[index];
    if (provider.baseUrl != usedProvider.baseUrl ||
        provider.protocol != usedProvider.protocol) {
      return;
    }
    final models = [...provider.models];
    final modelIndex = models.indexWhere(
      (model) =>
          model.id == usedModel.id &&
          model.normalizedCustomEndpoint == usedModel.normalizedCustomEndpoint,
    );
    if (modelIndex < 0 || !models[modelIndex].supportsTools) return;
    models[modelIndex] = models[modelIndex].copyWith(supportsTools: false);
    final providers = [...current.providers];
    providers[index] = provider.copyWith(models: List.unmodifiable(models));
    final next = current.copyWith(providers: List.unmodifiable(providers));
    await store.writeState(next);
    if (ref.mounted) state = AsyncData(next);
  });

  /// 保存或更新供应商及其选中的模型列表，并按需写入 API Key。
  Future<void> saveProviderWithModels(
    AiProviderConfig provider,
    String apiKey, {
    bool activateFirst = true,
  }) => _write(() async {
    final store = await _store();
    if (!ref.mounted) return;
    final current = _current();
    final trimmedKey = apiKey.trim();
    if (trimmedKey.isNotEmpty) {
      await store.saveApiKey(provider.id, trimmedKey);
    }
    final nextProviders = [...current.providers];
    final existingIndex = nextProviders.indexWhere((p) => p.id == provider.id);
    if (existingIndex >= 0) {
      nextProviders[existingIndex] = provider;
    } else {
      nextProviders.add(provider);
    }

    var nextActiveProviderId = current.activeProviderId;
    var nextActiveModelId = current.activeModelId;

    final hasValidActive = _hasModel(
      nextProviders,
      nextActiveProviderId,
      nextActiveModelId,
    );
    if (!hasValidActive && activateFirst && provider.models.isNotEmpty) {
      nextActiveProviderId = provider.id;
      nextActiveModelId = provider.models.first.id;
    } else if (!hasValidActive) {
      final fallback = _firstAvailable(nextProviders);
      nextActiveProviderId = fallback?.$1;
      nextActiveModelId = fallback?.$2;
    }

    final next = current.copyWith(
      providers: List.unmodifiable(nextProviders),
      activeProviderId: nextActiveProviderId,
      activeModelId: nextActiveModelId,
      clearActiveProvider: nextActiveProviderId == null,
      clearActiveModel: nextActiveModelId == null,
      clearScheduleSelection: !_hasModel(
        nextProviders,
        current.scheduleSelection?.$1,
        current.scheduleSelection?.$2,
      ),
    );
    await store.writeState(next);
    if (ref.mounted) state = AsyncData(next);
  });

  /// 删除指定供应商及其密钥，并自动切到下一个可用模型（如有）。
  Future<void> deleteProvider(String providerId) => _write(() async {
    final store = await _store();
    if (!ref.mounted) return;
    final current = _current();
    await store.deleteApiKey(providerId);
    final nextProviders = [
      for (final provider in current.providers)
        if (provider.id != providerId) provider,
    ];

    var nextActiveProviderId = current.activeProviderId;
    var nextActiveModelId = current.activeModelId;
    if (nextActiveProviderId == providerId) {
      final fallback = _firstAvailable(nextProviders);
      nextActiveProviderId = fallback?.$1;
      nextActiveModelId = fallback?.$2;
    }

    final next = current.copyWith(
      providers: List.unmodifiable(nextProviders),
      activeProviderId: nextActiveProviderId,
      activeModelId: nextActiveModelId,
      clearActiveProvider: nextActiveProviderId == null,
      clearActiveModel: nextActiveModelId == null,
      clearScheduleSelection: !_hasModel(
        nextProviders,
        current.scheduleSelection?.$1,
        current.scheduleSelection?.$2,
      ),
    );
    await store.writeState(next);
    if (ref.mounted) state = AsyncData(next);
  });

  /// 切换当前激活使用的供应商与模型。
  Future<void> selectActiveModel(String providerId, String modelId) =>
      _write(() async {
        final current = _current();
        if (!_hasModel(current.providers, providerId, modelId)) return;
        final store = await _store();
        final next = current.copyWith(
          activeProviderId: providerId,
          activeModelId: modelId,
        );
        await store.writeState(next);
        if (ref.mounted) state = AsyncData(next);
      });

  Future<void> setShareScheduleModel(bool share) => _write(() async {
    final store = await _store();
    if (!ref.mounted) return;
    final next = _current().copyWith(shareScheduleModel: share);
    await store.writeState(next);
    if (ref.mounted) state = AsyncData(next);
  });

  Future<void> selectScheduleModel(String providerId, String modelId) =>
      _write(() async {
        final store = await _store();
        if (!ref.mounted) return;
        final current = _current();
        if (current.shareScheduleModel ||
            !_hasModel(current.providers, providerId, modelId)) {
          return;
        }
        final next = current.copyWith(scheduleSelection: (providerId, modelId));
        await store.writeState(next);
        if (ref.mounted) state = AsyncData(next);
      });

  /// 新增或更新指定供应商下的某个模型配置。
  Future<void> upsertModel(
    String providerId,
    AiModelConfig model, {
    String? previousModelId,
  }) => _write(() async {
    final current = _current();
    final idx = current.providers.indexWhere((p) => p.id == providerId);
    if (idx < 0) return;

    final store = await _store();
    final provider = current.providers[idx];
    final normalized = model.copyWith(providerId: providerId);
    final matchId = previousModelId ?? normalized.id;
    final models = [...provider.models];
    final modelIdx = models.indexWhere((m) => m.id == matchId);
    if (modelIdx >= 0) {
      models[modelIdx] = normalized;
    } else {
      models.add(normalized);
    }

    final nextProviders = [...current.providers];
    nextProviders[idx] = provider.copyWith(models: List.unmodifiable(models));

    var nextActiveProviderId = current.activeProviderId;
    var nextActiveModelId = current.activeModelId;
    if (previousModelId != null &&
        current.activeProviderId == providerId &&
        current.activeModelId == previousModelId) {
      nextActiveModelId = normalized.id;
    } else if (!current.isConfigured) {
      nextActiveProviderId = providerId;
      nextActiveModelId = normalized.id;
    }

    final next = current.copyWith(
      providers: List.unmodifiable(nextProviders),
      activeProviderId: nextActiveProviderId,
      activeModelId: nextActiveModelId,
      scheduleSelection:
          current.scheduleSelection == (providerId, previousModelId)
          ? (providerId, normalized.id)
          : current.scheduleSelection,
    );
    await store.writeState(next);
    if (ref.mounted) state = AsyncData(next);
  });

  /// 从指定供应商移除模型。
  Future<void> removeModel(String providerId, String modelId) => _write(
    () async {
      final current = _current();
      final idx = current.providers.indexWhere((p) => p.id == providerId);
      if (idx < 0) return;

      final store = await _store();
      final provider = current.providers[idx];
      final models = [
        for (final model in provider.models)
          if (model.id != modelId) model,
      ];
      final nextProviders = [...current.providers];
      nextProviders[idx] = provider.copyWith(models: List.unmodifiable(models));

      var nextActiveProviderId = current.activeProviderId;
      var nextActiveModelId = current.activeModelId;
      if (nextActiveProviderId == providerId && nextActiveModelId == modelId) {
        final fallback = _firstAvailable(nextProviders);
        nextActiveProviderId = fallback?.$1;
        nextActiveModelId = fallback?.$2;
      }

      final next = current.copyWith(
        providers: List.unmodifiable(nextProviders),
        activeProviderId: nextActiveProviderId,
        activeModelId: nextActiveModelId,
        clearActiveProvider: nextActiveProviderId == null,
        clearActiveModel: nextActiveModelId == null,
        clearScheduleSelection: !_hasModel(
          nextProviders,
          current.scheduleSelection?.$1,
          current.scheduleSelection?.$2,
        ),
      );
      await store.writeState(next);
      if (ref.mounted) state = AsyncData(next);
    },
  );

  /// 持久化单次模型连通测速结果。
  Future<void> updateModelTestResult(
    String providerId,
    String modelId, {
    required bool ok,
    required int latencyMs,
  }) => _write(() async {
    final current = _current();
    final idx = current.providers.indexWhere((p) => p.id == providerId);
    if (idx < 0) return;
    final provider = current.providers[idx];
    final modelIdx = provider.models.indexWhere((m) => m.id == modelId);
    if (modelIdx < 0) return;

    final store = await _store();
    final models = [...provider.models];
    models[modelIdx] = models[modelIdx].copyWith(
      lastTestOk: ok,
      lastLatencyMs: latencyMs,
    );
    final nextProviders = [...current.providers];
    nextProviders[idx] = provider.copyWith(models: List.unmodifiable(models));

    final next = current.copyWith(providers: List.unmodifiable(nextProviders));
    await store.writeState(next);
    if (ref.mounted) state = AsyncData(next);
  });

  Future<String?> readApiKey(String providerId) async {
    final store = await _store();
    return store.readApiKey(providerId);
  }

  static bool _hasModel(
    List<AiProviderConfig> providers,
    String? providerId,
    String? modelId,
  ) {
    if (providerId == null || modelId == null) return false;
    for (final provider in providers) {
      if (provider.id == providerId) {
        return provider.models.any((m) => m.id == modelId);
      }
    }
    return false;
  }

  static (String, String)? _firstAvailable(List<AiProviderConfig> providers) {
    for (final provider in providers) {
      if (provider.models.isNotEmpty) {
        return (provider.id, provider.models.first.id);
      }
    }
    return null;
  }
}
