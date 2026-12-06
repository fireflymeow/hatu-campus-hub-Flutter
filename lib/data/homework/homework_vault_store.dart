import 'dart:convert';

import '../security/android_key_security_level_probe.dart';
import '../security/password_protection.dart';
import '../security/secure_secret_store.dart';

/// 单个作业平台插件在加密信封中的凭据桶。
class HomeworkVaultBucket {
  const HomeworkVaultBucket({this.session, this.username, this.password});

  final String? session;
  final String? username;
  final String? password;

  bool get hasCredentials =>
      username != null &&
      username!.trim().isNotEmpty &&
      password != null &&
      password!.isNotEmpty;

  bool get isEmpty => (session == null || session!.isEmpty) && !hasCredentials;

  HomeworkVaultBucket copyWith({
    String? session,
    bool clearSession = false,
    String? username,
    String? password,
    bool clearCredentials = false,
  }) => HomeworkVaultBucket(
    session: clearSession ? null : (session ?? this.session),
    username: clearCredentials ? null : (username ?? this.username),
    password: clearCredentials ? null : (password ?? this.password),
  );

  Map<String, dynamic> toJson() => {
    if (session != null && session!.isNotEmpty) 'session': session,
    if (hasCredentials) ...{'username': username!.trim(), 'password': password},
  };

  static HomeworkVaultBucket? fromJson(Object? raw) {
    if (raw is! Map) return null;
    final session =
        raw['session'] is String && (raw['session'] as String).isNotEmpty
        ? raw['session'] as String
        : null;
    final username =
        raw['username'] is String &&
            (raw['username'] as String).trim().isNotEmpty
        ? (raw['username'] as String).trim()
        : null;
    final password =
        raw['password'] is String && (raw['password'] as String).isNotEmpty
        ? raw['password'] as String
        : null;
    final bucket = HomeworkVaultBucket(
      session: session,
      username: username != null && password != null ? username : null,
      password: username != null && password != null ? password : null,
    );
    return bucket.isEmpty ? null : bucket;
  }
}

/// 单信封多作业平台安全存储：全部内置与导入作业平台共享 `SecretPurpose.homeworkVault`，
/// 避免每接入一个平台就新增 Keystore 命名空间与密钥对。
class HomeworkVaultStore {
  HomeworkVaultStore({
    SecretStorage storage = const FlutterSecretStorage(),
    KeySecurityLevelProbe? probe,
  }) : _store = SecureSecretStore(SecretPurpose.homeworkVault, storage),
       _probe = probe ?? const AndroidKeySecurityLevelProbe();

  static const _accountKey = 'plugins';

  final SecureSecretStore _store;
  final KeySecurityLevelProbe _probe;

  Future<Map<String, HomeworkVaultBucket>> _readAllLocked() async {
    try {
      final envelope = await _store.read();
      if (envelope == null) return <String, HomeworkVaultBucket>{};
      final decoded = jsonDecode(envelope.value);
      if (decoded is! Map) return <String, HomeworkVaultBucket>{};
      final result = <String, HomeworkVaultBucket>{};
      for (final entry in decoded.entries) {
        if (entry.key is! String) continue;
        final bucket = HomeworkVaultBucket.fromJson(entry.value);
        if (bucket != null) {
          result[entry.key as String] = bucket;
        }
      }
      return result;
    } on FormatException {
      await _store.discardInvalid();
      return <String, HomeworkVaultBucket>{};
    }
  }

  Future<void> _writeAllLocked(Map<String, HomeworkVaultBucket> buckets) async {
    if (buckets.isEmpty) {
      await _store.clear();
      return;
    }
    final payload = <String, dynamic>{
      for (final entry in buckets.entries)
        if (!entry.value.isEmpty) entry.key: entry.value.toJson(),
    };
    if (payload.isEmpty) {
      await _store.clear();
      return;
    }
    await _store.write(_accountKey, jsonEncode(payload));
  }

  Future<HomeworkVaultBucket?> readBucket(String pluginId) =>
      _store.serial(() async => (await _readAllLocked())[pluginId]);

  Future<void> writeSession(
    String pluginId,
    String? session, {
    bool Function()? shouldRollbackOnCancel,
  }) => _store.serial(() async {
    final buckets = await _readAllLocked();
    final current = buckets[pluginId] ?? const HomeworkVaultBucket();
    final next = session == null || session.isEmpty
        ? current.copyWith(clearSession: true)
        : current.copyWith(session: session);
    if (next.isEmpty) {
      buckets.remove(pluginId);
    } else {
      buckets[pluginId] = next;
    }
    await _writeAllLocked(buckets);
    if (session != null &&
        session.isNotEmpty &&
        shouldRollbackOnCancel != null &&
        shouldRollbackOnCancel()) {
      if (current.isEmpty) {
        buckets.remove(pluginId);
      } else {
        buckets[pluginId] = current;
      }
      await _writeAllLocked(buckets);
    }
  });

  Future<(String, String)?> readCredentials(String pluginId) =>
      _store.serial(() async {
        try {
          final level = await _probe.levelFor(
            SecretPurpose.homeworkVault,
            create: false,
          );
          if (!level.canSavePassword) {
            // 仅当探测明确证实当前设备安全等级不足时清理凭证，保留现有会话与其余平台桶。
            if (level != KeySecurityLevel.notSaved &&
                level != KeySecurityLevel.unavailable) {
              final buckets = await _readAllLocked();
              final current = buckets[pluginId];
              if (current != null && current.hasCredentials) {
                final next = current.copyWith(clearCredentials: true);
                if (next.isEmpty) {
                  buckets.remove(pluginId);
                } else {
                  buckets[pluginId] = next;
                }
                await _writeAllLocked(buckets);
              }
            }
            return null;
          }
          final bucket = (await _readAllLocked())[pluginId];
          if (bucket == null || !bucket.hasCredentials) return null;
          return (bucket.username!, bucket.password!);
        } on Object {
          return null;
        }
      });

  Future<bool> writeCredentials(
    String pluginId,
    String username,
    String password, {
    bool Function()? isCancelled,
  }) => _store.serial(() async {
    final normalizedUser = username.trim();
    if (normalizedUser.isEmpty || password.isEmpty) return false;
    if (isCancelled?.call() == true) return false;
    try {
      final level = await _probe.levelFor(
        SecretPurpose.homeworkVault,
        create: true,
      );
      if (isCancelled?.call() == true || !level.canSavePassword) return false;
      final buckets = await _readAllLocked();
      final current = buckets[pluginId] ?? const HomeworkVaultBucket();
      buckets[pluginId] = current.copyWith(
        username: normalizedUser,
        password: password,
      );
      await _writeAllLocked(buckets);
      if (isCancelled?.call() == true) {
        if (current.isEmpty) {
          buckets.remove(pluginId);
        } else {
          buckets[pluginId] = current;
        }
        await _writeAllLocked(buckets);
        return false;
      }
      return true;
    } on Object {
      return false;
    }
  });

  Future<void> clearCredentials(String pluginId) => _store.serial(() async {
    final buckets = await _readAllLocked();
    final current = buckets[pluginId];
    if (current == null) return;
    final next = current.copyWith(clearCredentials: true);
    if (next.isEmpty) {
      buckets.remove(pluginId);
    } else {
      buckets[pluginId] = next;
    }
    await _writeAllLocked(buckets);
  });

  Future<void> clearPlugin(String pluginId) => _store.serial(() async {
    final buckets = await _readAllLocked();
    if (buckets.remove(pluginId) != null) {
      await _writeAllLocked(buckets);
    }
  });
}
