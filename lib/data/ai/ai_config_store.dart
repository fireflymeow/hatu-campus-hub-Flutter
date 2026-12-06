import 'dart:convert';

import '../app/app_store.dart';
import '../security/password_protection.dart';
import '../security/secure_secret_store.dart';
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

  Future<Map<String, String>> readAllApiKeys() =>
      _providerKeys.serial(_readAllApiKeysUnlocked);

  Future<String?> readApiKey(String providerId) =>
      _providerKeys.serial(() async {
        final id = providerId.trim();
        if (id.isEmpty) return null;
        final keys = await _readAllApiKeysUnlocked();
        final value = keys[id]?.trim();
        return value == null || value.isEmpty ? null : value;
      });

  Future<void> saveApiKey(String providerId, String apiKey) =>
      _providerKeys.serial(() async {
        final id = providerId.trim();
        final trimmedKey = apiKey.trim();
        if (id.isEmpty || trimmedKey.isEmpty) return;
        final keys = await _readAllApiKeysUnlocked();
        keys[id] = trimmedKey;
        await _writeAllApiKeysUnlocked(keys);
      });

  Future<void> deleteApiKey(String providerId) =>
      _providerKeys.serial(() async {
        final id = providerId.trim();
        if (id.isEmpty) return;
        final keys = await _readAllApiKeysUnlocked();
        if (keys.remove(id) == null) return;
        await _writeAllApiKeysUnlocked(keys);
      });

  /// 读取当前已激活的供应商、模型及有效 API Key；任一缺失返回 null。
  Future<({AiProviderConfig provider, AiModelConfig model, String apiKey})?>
  readActiveCredentials({bool forSchedule = false}) async {
    final state = await readState();
    final provider = forSchedule
        ? state.scheduleProvider
        : state.activeProvider;
    final model = forSchedule ? state.scheduleModel : state.activeModel;
    if (provider == null || model == null) return null;
    final key = await readApiKey(provider.id);
    if (key == null || key.isEmpty) return null;
    return (provider: provider, model: model, apiKey: key);
  }

  /// 读取语义记忆召回所需的 embedding 路由与密钥；未启用或缺少任一项返回 null。
  Future<({AiProviderConfig provider, AiModelConfig model, String apiKey})?>
  readEmbeddingCredentials() async {
    final state = await readState();
    if (!state.embedding.isConfigured) return null;
    final provider = state.embeddingProvider;
    final model = state.embeddingModel;
    if (provider == null || model == null) return null;
    final key = await readApiKey(provider.id);
    if (key == null || key.isEmpty) return null;
    return (provider: provider, model: model, apiKey: key);
  }

  Future<Map<String, String>> _readAllApiKeysUnlocked() async {
    try {
      final envelope = await _providerKeys.read();
      if (envelope == null) return <String, String>{};
      final decoded = jsonDecode(envelope.value);
      if (decoded is! Map) return <String, String>{};
      final result = <String, String>{};
      for (final entry in decoded.entries) {
        final k = '${entry.key}'.trim();
        final v = '${entry.value}'.trim();
        if (k.isNotEmpty && v.isNotEmpty) {
          result[k] = v;
        }
      }
      return result;
    } on Object {
      return <String, String>{};
    }
  }

  Future<void> _writeAllApiKeysUnlocked(Map<String, String> keys) async {
    if (keys.isEmpty) {
      await _providerKeys.clear();
      return;
    }
    await _providerKeys.write(_keysEnvelopeAccount, jsonEncode(keys));
  }
}
