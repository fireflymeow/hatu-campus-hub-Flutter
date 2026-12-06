import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import 'password_protection.dart';

const secureStorageChannel = MethodChannel('hatucampushub/secure_storage');

abstract interface class SecretStorage {
  Future<String?> read(SecretPurpose purpose);
  Future<void> write(SecretPurpose purpose, String value);
  Future<void> delete(SecretPurpose purpose);
}

class FlutterSecretStorage implements SecretStorage {
  const FlutterSecretStorage() : _entry = 'envelope';

  const FlutterSecretStorage.academicSuite(String suiteId)
    : _entry = 'academic:$suiteId';

  final String _entry;

  FlutterSecureStorage _storage(SecretPurpose purpose) => FlutterSecureStorage(
    aOptions: AndroidOptions(
      storageNamespace: purpose.namespace,
      migrateOnAlgorithmChange: false,
    ),
  );

  Future<void> initialize(SecretPurpose purpose) async {
    await _storage(purpose).containsKey(key: _entry);
  }

  @override
  Future<String?> read(SecretPurpose purpose) async {
    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
      try {
        final exists = await secureStorageChannel.invokeMethod<bool>(
          'hasStoredNamespace',
          purpose.namespace,
        );
        if (exists == false) return null;
      } on MissingPluginException {
        // 测试环境或非 Android 宿主未注册原生通道时，回退到插件读取。
      }
    }
    return _storage(purpose).read(key: _entry);
  }

  @override
  Future<void> write(SecretPurpose purpose, String value) async {
    final storage = _storage(purpose);
    await storage.write(key: _entry, value: value);
    // 插件用 apply()，需先等待同一份 SharedPreferences 同步写入。
    final committed = await secureStorageChannel.invokeMethod<bool>(
      'commit',
      purpose.namespace,
    );
    if (committed != true || await storage.read(key: _entry) != value) {
      throw StateError('Secure storage write could not be confirmed');
    }
  }

  @override
  Future<void> delete(SecretPurpose purpose) async {
    // 插件在进程内缓存已解包的密钥，清除记录时必须保留 Keystore 密钥。
    final storage = _storage(purpose);
    await storage.delete(key: _entry);
    // 删除同样走 apply()，需同步提交，否则进程被杀后旧凭据可能复活。
    final committed = await secureStorageChannel.invokeMethod<bool>(
      'commit',
      purpose.namespace,
    );
    if (committed != true || await storage.containsKey(key: _entry)) {
      throw StateError('Secure storage delete could not be confirmed');
    }
  }
}

class SecureSecretStore {
  SecureSecretStore(this.purpose, this._storage);

  final SecretPurpose purpose;
  final SecretStorage _storage;
  static final _pending = <SecretPurpose, Future<void>>{};

  Future<T> serial<T>(Future<T> Function() operation) {
    final previous = _pending[purpose] ?? Future<void>.value();
    final result = previous.then((_) => operation());
    final tail = result.then<void>(
      (_) {},
      onError: (Object _, StackTrace _) {},
    );
    _pending[purpose] = tail;
    unawaited(
      tail.whenComplete(() {
        if (identical(_pending[purpose], tail)) _pending.remove(purpose);
      }),
    );
    return result;
  }

  Future<({String account, String value})?> read() async {
    final encoded = await _storage.read(purpose);
    if (encoded == null) return null;
    final envelope = jsonDecode(encoded);
    if (envelope
        case {
          'version': 1,
          'purpose': final String namespace,
          'account': final String account,
          'value': final String value,
        }
        when namespace == purpose.namespace &&
            account.trim().isNotEmpty &&
            value.isNotEmpty) {
      return (account: account, value: value);
    }
    throw const FormatException('Invalid secure storage envelope');
  }

  Future<void> write(String account, String value) => _storage.write(
    purpose,
    jsonEncode({
      'version': 1,
      'purpose': purpose.namespace,
      'account': account,
      'value': value,
    }),
  );

  Future<void> clear() => _storage.delete(purpose);

  Future<void> discardInvalid() async {
    try {
      await clear();
    } on Object {
      // 存储自身异常时，读取和写入仍按失败回报。
    }
  }
}
