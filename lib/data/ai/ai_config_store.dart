import 'dart:convert';

import '../app/app_store.dart';
import '../security/password_protection.dart';
import '../security/secure_secret_store.dart';
import 'ai_client.dart';
import 'ai_models.dart';

/// 持久化 AI 供应商/模型配置与安全密钥池。
class AiConfigStore {
  AiConfigStore(
    this.store, {
    SecretStorage storage = const FlutterSecretStorage(),
  }) : _providerKeys = SecureSecretStore(SecretPurpose.aiProviderKeys, storage);

  final AppStore store;
  final SecureSecretStore _providerKeys;

  static const _prefKey = 'ai-interface-settings';
  static const _keysEnvelopeAccount = 'ai-provider-keys';

  /// 读取当前 AI 接口配置。
  Future<AiSettingsState> readState() async {
    final encoded = await store.readDevicePreference(_prefKey);
    if (encoded == null) return const AiSettingsState();
    try {
      final decoded = jsonDecode(encoded);
      if (decoded is Map<String, dynamic>) {
        return AiSettingsState.fromJson(decoded);
      }
      if (decoded is Map) {
        return AiSettingsState.fromJson(Map<String, dynamic>.from(decoded));
      }
    } on Object {
      return const AiSettingsState();
    }
    return const AiSettingsState();
  }

  Future<void> writeState(AiSettingsState state) =>
      store.writeDevicePreference(_prefKey, jsonEncode(state.toJson()));

  Future<String?> readApiKey(AiProviderConfig provider) =>
      _providerKeys.serial(() => _readApiKeyUnlocked(provider));

  Future<String?> _readApiKeyUnlocked(AiProviderConfig provider) async {
    final id = provider.id.trim();
    if (id.isEmpty) return null;
    try {
      final keys = await _readAllApiKeysUnlocked(requireComplete: false);
      return _keyForOrigin(keys[id], provider.baseUrl);
    } on Object {
      return null;
    }
  }

  Future<void> writeStateWithApiKey(
    AiSettingsState state,
    AiProviderConfig provider,
    String apiKey,
  ) => _providerKeys.serial(() async {
    final trimmedKey = apiKey.trim();
    if (trimmedKey.isEmpty) {
      final currentProvider = (await readState()).providerById(provider.id);
      if (currentProvider != null &&
          _origin(currentProvider.baseUrl) != _origin(provider.baseUrl)) {
        throw const AiClientException(AiClientErrorKind.missingKey);
      }
      await writeState(state);
      return;
    }

    final keys = await _readAllApiKeysUnlocked();
    final updated = {...keys, provider.id: _makeKey(provider, trimmedKey)};
    await _writeStateAndKeysUnlocked(state, keys, updated);
  });

  Future<void> writeStateWithoutApiKey(
    AiSettingsState state,
    String providerId,
  ) => _providerKeys.serial(() async {
    final keys = await _readAllApiKeysUnlocked();
    final updated = {...keys};
    if (updated.remove(providerId.trim()) == null) {
      await writeState(state);
      return;
    }
    await _writeStateAndKeysUnlocked(state, keys, updated);
  });

  Future<void> _writeStateAndKeysUnlocked(
    AiSettingsState state,
    Map<String, Map<String, String>> previous,
    Map<String, Map<String, String>> updated,
  ) async {
    try {
      await _writeAllApiKeysUnlocked(updated);
      await writeState(state);
    } on Object {
      // 原生层确认落盘前，插件可能已经改动了密文。
      await _writeAllApiKeysUnlocked(previous);
      rethrow;
    }
  }

  /// 读取当前已激活的供应商、模型及有效 API Key；任一缺失返回 null。
  Future<({AiProviderConfig provider, AiModelConfig model, String apiKey})?>
  readActiveCredentials({bool forSchedule = false}) =>
      _providerKeys.serial(() async {
        final state = await readState();
        final provider = forSchedule
            ? state.scheduleProvider
            : state.activeProvider;
        final model = forSchedule ? state.scheduleModel : state.activeModel;
        if (provider == null || model == null) return null;
        final key = await _readApiKeyUnlocked(provider);
        if (key == null || key.isEmpty) return null;
        return (provider: provider, model: model, apiKey: key);
      });

  /// 读取语义记忆召回所需的 embedding 路由与密钥；未启用或缺少任一项返回 null。
  Future<({AiProviderConfig provider, AiModelConfig model, String apiKey})?>
  readEmbeddingCredentials() => _providerKeys.serial(() async {
    final state = await readState();
    if (!state.embedding.isConfigured) return null;
    final provider = state.embeddingProvider;
    final model = state.embeddingModel;
    if (provider == null || model == null) return null;
    final key = await _readApiKeyUnlocked(provider);
    if (key == null || key.isEmpty) return null;
    return (provider: provider, model: model, apiKey: key);
  });

  String? _origin(String baseUrl) {
    try {
      return validateAiEndpointUri(baseUrl).origin;
    } on AiClientException {
      return null;
    }
  }

  String? _keyForOrigin(Map<String, String>? key, String baseUrl) =>
      key != null && key['origin'] == _origin(baseUrl) ? key['key'] : null;

  Map<String, String> _makeKey(AiProviderConfig provider, String apiKey) => {
    'origin': validateAiEndpointUri(provider.baseUrl).origin,
    'key': apiKey,
  };

  Future<Map<String, Map<String, String>>> _readAllApiKeysUnlocked({
    bool requireComplete = true,
  }) async {
    final envelope = await _providerKeys.read();
    if (envelope == null) return {};
    if (envelope.account != _keysEnvelopeAccount) {
      throw const FormatException('Invalid AI provider keys account');
    }
    final decoded = jsonDecode(envelope.value);
    if (decoded is! Map<String, dynamic>) {
      throw const FormatException('Invalid AI provider keys collection');
    }
    final keys = <String, Map<String, String>>{};
    for (final entry in decoded.entries) {
      if (entry.value
          case {'origin': final String origin, 'key': final String key}
          when origin.isNotEmpty && key.isNotEmpty) {
        keys[entry.key] = {'origin': origin, 'key': key};
      } else if (requireComplete) {
        throw const FormatException('Invalid AI provider key entry');
      }
    }
    return keys;
  }

  Future<void> _writeAllApiKeysUnlocked(
    Map<String, Map<String, String>> keys,
  ) async {
    if (keys.isEmpty) {
      await _providerKeys.clear();
      return;
    }
    await _providerKeys.write(_keysEnvelopeAccount, jsonEncode(keys));
  }
}
