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
    final session = raw['session'];
    final username = raw['username'];
    final password = raw['password'];
    if ((raw.containsKey('session') &&
            (session is! String || session.isEmpty)) ||
        ((raw.containsKey('username') || raw.containsKey('password')) &&
            (username is! String ||
                username.trim().isEmpty ||
                password is! String ||
                password.isEmpty))) {
      return null;
    }
    final bucket = HomeworkVaultBucket(
      session: session as String?,
      username: (username as String?)?.trim(),
      password: password as String?,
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

  Future<Map<String, HomeworkVaultBucket>> _readAllLocked({
    bool readOnly = false,
  }) async {
    try {
      final envelope = await _store.read();
      if (envelope == null) return <String, HomeworkVaultBucket>{};
      final decoded = jsonDecode(envelope.value);
      if (envelope.account != _accountKey || decoded is! Map<String, dynamic>) {
        throw const FormatException('Invalid homework vault payload');
      }
      final result = <String, HomeworkVaultBucket>{};
      for (final entry in decoded.entries) {
        final bucket = HomeworkVaultBucket.fromJson(entry.value);
        if (bucket != null) {
          result[entry.key] = bucket;
        } else if (!readOnly) {
          throw const FormatException('Invalid homework vault bucket');
        }
      }
      return result;
    } on FormatException {
      if (!readOnly) rethrow;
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

  Future<bool> _writeWithRollbackLocked(
    Map<String, HomeworkVaultBucket> previous,
    Map<String, HomeworkVaultBucket> next, {
    bool Function()? shouldRollback,
  }) async {
    try {
      await _writeAllLocked(next);
      if (shouldRollback?.call() != true) return true;
    } on Object {
      // 安全存储可能已写入新值，随后才在提交确认阶段抛错。
      await _writeAllLocked(previous);
      rethrow;
    }
    await _writeAllLocked(previous);
    return false;
  }

  Future<HomeworkVaultBucket?> readBucket(String pluginId) => _store.serial(
    () async => (await _readAllLocked(readOnly: true))[pluginId],
  );

  Future<void> writeSession(
    String pluginId,
    String? session, {
    bool Function()? shouldRollbackOnCancel,
  }) => _store.serial(() async {
    final previous = await _readAllLocked();
    final current = previous[pluginId] ?? const HomeworkVaultBucket();
    final next = session == null || session.isEmpty
        ? current.copyWith(clearSession: true)
        : current.copyWith(session: session);
    final buckets = {...previous};
    if (next.isEmpty) {
      buckets.remove(pluginId);
    } else {
      buckets[pluginId] = next;
    }
    await _writeWithRollbackLocked(
      previous,
      buckets,
      shouldRollback: session != null && session.isNotEmpty
          ? shouldRollbackOnCancel
          : null,
    );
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
          final bucket = (await _readAllLocked(readOnly: true))[pluginId];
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
    String? verifiedSession,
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
      if (isCancelled?.call() == true ||
          (!level.canSavePassword && verifiedSession == null)) {
        return false;
      }
      final previous = await _readAllLocked();
      if (isCancelled?.call() == true) return false;
      final current = previous[pluginId] ?? const HomeworkVaultBucket();
      // 设备只能保存会话时，不能把它与另一账号残留的密码组合。
      if (!level.canSavePassword && current.hasCredentials) return false;
      final next = level.canSavePassword
          ? current.copyWith(
              session: verifiedSession,
              username: normalizedUser,
              password: password,
            )
          : HomeworkVaultBucket(session: verifiedSession);
      final committed = await _writeWithRollbackLocked(previous, {
        ...previous,
        pluginId: next,
      }, shouldRollback: isCancelled);
      return committed && level.canSavePassword;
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
