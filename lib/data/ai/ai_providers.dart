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

class AiModelIdConflict implements Exception {
  const AiModelIdConflict();
}

enum AiProviderSaveConflict implements Exception { duplicateId, staleEdit }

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

  /// 新增供应商，或在现有配置仍匹配编辑起点时保存修改。
  Future<void> saveProviderWithModels(
    AiProviderConfig provider,
    String apiKey, {
    AiProviderConfig? existingProvider,
    Map<String, String> renamedModelIds = const {},
  }) => _write(() async {
    final store = await _store();
    if (!ref.mounted) return;
    final saved = _current();
    final existingIndex = saved.providers.indexWhere(
      (p) => p.id == provider.id,
    );
    if (existingProvider == null) {
      if (existingIndex >= 0) throw AiProviderSaveConflict.duplicateId;
    } else if (existingIndex < 0 ||
        saved.providers[existingIndex] != existingProvider) {
      throw AiProviderSaveConflict.staleEdit;
    }

    final modelIds = <String>{};
    final models = [
      for (final model in provider.models)
        model.copyWith(id: model.id.trim(), providerId: provider.id),
    ];
    for (final model in models) {
      if (!modelIds.add(model.id)) throw const AiModelIdConflict();
    }
    final normalized = provider.copyWith(models: List.unmodifiable(models));
    final current = _remapModelReferences(saved, provider.id, renamedModelIds);
    final nextProviders = [...current.providers];
    if (existingIndex >= 0) {
      nextProviders[existingIndex] = normalized;
    } else {
      nextProviders.add(normalized);
    }

    var nextActiveProviderId = current.activeProviderId;
    var nextActiveModelId = current.activeModelId;

    final hasValidActive = _hasModel(
      nextProviders,
      nextActiveProviderId,
      nextActiveModelId,
    );
    if (!hasValidActive && models.isNotEmpty) {
      nextActiveProviderId = provider.id;
      nextActiveModelId = models.first.id;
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
    await store.writeStateWithApiKey(next, normalized, apiKey);
    if (ref.mounted) state = AsyncData(next);
  });

  /// 删除指定供应商及其密钥，并自动切到下一个可用模型（如有）。
  Future<void> deleteProvider(String providerId) => _write(() async {
    final store = await _store();
    if (!ref.mounted) return;
    final current = _current();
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
    await store.writeStateWithoutApiKey(next, providerId);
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
    bool requireNew = false,
  }) => _write(() async {
    final current = _current();
    final idx = current.providers.indexWhere((p) => p.id == providerId);
    if (idx < 0) return;

    final store = await _store();
    final provider = current.providers[idx];
    final normalized = model.copyWith(
      id: model.id.trim(),
      providerId: providerId,
    );
    final matchId = previousModelId ?? normalized.id;
    final models = [...provider.models];
    if ((requireNew || matchId != normalized.id) &&
        models.any((m) => m.id == normalized.id)) {
      throw const AiModelIdConflict();
    }
    final modelIdx = models.indexWhere((m) => m.id == matchId);
    if (modelIdx >= 0) {
      models[modelIdx] = normalized;
    } else {
      models.add(normalized);
    }

    final nextProviders = [...current.providers];
    nextProviders[idx] = provider.copyWith(models: List.unmodifiable(models));

    final remapped = _remapModelReferences(
      current,
      providerId,
      matchId == normalized.id ? const {} : {matchId: normalized.id},
    );
    final next = remapped.copyWith(
      providers: List.unmodifiable(nextProviders),
      activeProviderId: current.isConfigured ? null : providerId,
      activeModelId: current.isConfigured ? null : normalized.id,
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

  /// 仅在测速所用的配置仍然有效时持久化结果。
  Future<bool> updateModelTestResult(
    AiProviderConfig testedProvider,
    AiModelConfig testedModel, {
    required String testedApiKey,
    required bool ok,
    required int latencyMs,
  }) async {
    var applied = false;
    await _write(() async {
      final current = _current();
      final idx = current.providers.indexWhere(
        (p) => p.id == testedProvider.id,
      );
      if (idx < 0) return;
      final provider = current.providers[idx];
      if (provider.baseUrl != testedProvider.baseUrl ||
          provider.protocol != testedProvider.protocol ||
          provider.presetId != testedProvider.presetId) {
        return;
      }
      final modelIdx = provider.models.indexWhere(
        (model) => model.hasSameTestSettings(testedModel),
      );
      if (modelIdx < 0) return;
      final store = await _store();
      if (await store.readApiKey(provider) != testedApiKey || !ref.mounted) {
        return;
      }

      final models = [...provider.models];
      models[modelIdx] = models[modelIdx].copyWith(
        lastTestOk: ok,
        lastLatencyMs: latencyMs,
      );
      final nextProviders = [...current.providers];
      nextProviders[idx] = provider.copyWith(models: List.unmodifiable(models));
      final next = current.copyWith(
        providers: List.unmodifiable(nextProviders),
      );
      await store.writeState(next);
      if (ref.mounted) state = AsyncData(next);
      applied = true;
    });
    return applied;
  }

  Future<String?> readApiKey(AiProviderConfig provider) async {
    final store = await _store();
    return store.readApiKey(provider);
  }

  static AiSettingsState _remapModelReferences(
    AiSettingsState current,
    String providerId,
    Map<String, String> renamedModelIds,
  ) {
    if (renamedModelIds.isEmpty) return current;
    final schedule = current.scheduleSelection;
    final scheduleModelId = schedule?.$1 == providerId
        ? renamedModelIds[schedule?.$2]
        : null;
    final embeddingModelId = current.embedding.providerId == providerId
        ? renamedModelIds[current.embedding.modelId]
        : null;
    return current.copyWith(
      activeModelId: current.activeProviderId == providerId
          ? renamedModelIds[current.activeModelId]
          : null,
      scheduleSelection: scheduleModelId == null
          ? null
          : (providerId, scheduleModelId),
      embedding: embeddingModelId == null
          ? null
          : current.embedding.copyWith(modelId: embeddingModelId),
    );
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
