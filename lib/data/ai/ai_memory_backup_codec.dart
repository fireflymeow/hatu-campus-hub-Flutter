import 'dart:convert';
import 'dart:isolate';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:pointycastle/export.dart';

import 'ai_assistant_models.dart';

/// 加密备份错误类型；解密失败、篡改与版本不支持均不得改动现有数据。
enum AiMemoryBackupError {
  passwordTooShort,
  wrongPasswordOrTampered,
  unsupportedVersion,
  corrupt,
  empty,
}

class AiMemoryBackupException implements Exception {
  const AiMemoryBackupException(this.error, [this.detail = '']);

  final AiMemoryBackupError error;
  final String detail;

  @override
  String toString() => 'AiMemoryBackupException(${error.name}, $detail)';
}

/// 备份包明文头（不含密钥或口令）。
@immutable
class AiMemoryBackupHeader {
  const AiMemoryBackupHeader({
    required this.version,
    required this.kdfMemoryKiB,
    required this.kdfIterations,
    required this.kdfLanes,
    required this.createdAt,
    required this.backupId,
    required this.deviceId,
    required this.contentDigest,
  });

  final int version;
  final int kdfMemoryKiB;
  final int kdfIterations;
  final int kdfLanes;
  final int createdAt;
  final String backupId;
  final String deviceId;
  final String contentDigest;
}

/// 可导出的完整数据快照；聊天正文默认不包含。
@immutable
class AiMemoryExportData {
  AiMemoryExportData({
    required this.backupId,
    required this.deviceId,
    required this.createdAt,
    required List<AiPersona> personas,
    required List<AiMemoryItem> memories,
    required List<AiMemoryRevision> revisions,
    required List<AiMemoryOperation> operations,
    List<AiChatSession> sessions = const [],
  }) : personas = List.unmodifiable(personas),
       memories = List.unmodifiable(memories),
       revisions = List.unmodifiable(revisions),
       operations = List.unmodifiable(operations),
       sessions = List.unmodifiable(sessions);

  static const formatVersion = 1;

  final String backupId;
  final String deviceId;
  final int createdAt;
  final List<AiPersona> personas;
  final List<AiMemoryItem> memories;
  final List<AiMemoryRevision> revisions;
  final List<AiMemoryOperation> operations;
  final List<AiChatSession> sessions;

  /// 同步元数据：供后续 WebDAV 冲突处理复用 revision、更新时间与删除标记。
  List<Map<String, dynamic>> get syncItems => [
    for (final memory in memories)
      {
        'id': memory.id,
        'revision': memory.revision,
        'updatedAt': memory.effectiveUpdatedAt,
        'status': memory.status.wireValue,
        'deleted': memory.isForgotten,
        'fingerprint': memory.contentFingerprint,
      },
  ];

  Map<String, dynamic> toPayloadJson() => {
    'format': 'hatu.ai.memory.backup',
    'version': formatVersion,
    'backupId': backupId,
    'deviceId': deviceId,
    'createdAt': createdAt,
    'personas': [for (final persona in personas) persona.toJson()],
    'memories': [for (final memory in memories) memory.toJson()],
    'revisions': [for (final revision in revisions) revision.toJson()],
    'operations': [for (final operation in operations) operation.toJson()],
    if (sessions.isNotEmpty)
      'sessions': [for (final session in sessions) session.toJson()],
    'sync': {
      'deviceId': deviceId,
      'backupId': backupId,
      'createdAt': createdAt,
      'items': syncItems,
    },
  };

  factory AiMemoryExportData.fromPayloadJson(Map<String, dynamic> json) {
    if (json['version'] != formatVersion) {
      throw const AiMemoryBackupException(
        AiMemoryBackupError.unsupportedVersion,
      );
    }
    List<Map<String, dynamic>> maps(Object? raw) => raw is List
        ? [
            for (final entry in raw)
              if (entry is Map<String, dynamic>)
                entry
              else if (entry is Map)
                Map<String, dynamic>.from(entry),
          ]
        : const [];
    return AiMemoryExportData(
      backupId: (json['backupId'] as String? ?? '').trim(),
      deviceId: (json['deviceId'] as String? ?? '').trim(),
      createdAt: json['createdAt'] is int
          ? json['createdAt'] as int
          : int.tryParse('${json['createdAt'] ?? ''}') ?? 0,
      personas: [
        for (final map in maps(json['personas'])) AiPersona.fromJson(map),
      ],
      memories: [
        for (final map in maps(json['memories'])) AiMemoryItem.fromJson(map),
      ],
      revisions: [
        for (final map in maps(json['revisions']))
          AiMemoryRevision.fromJson(map),
      ],
      operations: [
        for (final map in maps(json['operations']))
          AiMemoryOperation.fromJson(map),
      ],
      sessions: [
        for (final map in maps(json['sessions'])) AiChatSession.fromJson(map),
      ],
    );
  }
}

/// 口令加密备份编解码：Argon2id 派生密钥 + ChaCha20-Poly1305 认证加密。
///
/// 包内只包含格式版本、KDF 参数、随机 salt/nonce、密文与认证标签，不含口令或
/// 可还原密钥；AAD 绑定明文头，任何头字段被改动都会导致解密失败。
class AiMemoryBackupCodec {
  const AiMemoryBackupCodec({
    this.kdfMemoryKiB = recommendedMemoryKiB,
    this.kdfIterations = recommendedIterations,
    this.kdfLanes = recommendedLanes,
  });

  static const String formatName = 'hatu.ai.memory.backup';
  static const int envelopeVersion = 1;
  static const int minPasswordLength = 8;
  static const int recommendedMemoryKiB = 32768;
  static const int recommendedIterations = 3;
  static const int recommendedLanes = 4;

  final int kdfMemoryKiB;
  final int kdfIterations;
  final int kdfLanes;

  Future<String> seal({
    required String password,
    required AiMemoryExportData data,
  }) async {
    if (password.length < minPasswordLength) {
      throw const AiMemoryBackupException(AiMemoryBackupError.passwordTooShort);
    }
    final unsigned = data.toPayloadJson();
    final digest = _sha256Hex(utf8.encode(jsonEncode(unsigned)));
    final plaintext = utf8.encode(
      jsonEncode({...unsigned, 'contentDigest': digest}),
    );
    final salt = _randomBytes(16);
    final nonce = _randomBytes(12);
    final aad = _canonicalAad(
      version: envelopeVersion,
      memoryKiB: kdfMemoryKiB,
      iterations: kdfIterations,
      lanes: kdfLanes,
      salt: salt,
      nonce: nonce,
      createdAt: data.createdAt,
      backupId: data.backupId,
      digest: digest,
    );
    final ciphertext = await Isolate.run(
      () => _encryptPayload(
        password: password,
        salt: salt,
        nonce: nonce,
        aad: aad,
        plaintext: plaintext,
        memoryKiB: kdfMemoryKiB,
        iterations: kdfIterations,
        lanes: kdfLanes,
      ),
    );
    return jsonEncode({
      'format': formatName,
      'version': envelopeVersion,
      'kdf': {
        'algorithm': 'argon2id',
        'version': 19,
        'memoryKiB': kdfMemoryKiB,
        'iterations': kdfIterations,
        'lanes': kdfLanes,
        'keyLength': 32,
        'salt': base64Encode(salt),
      },
      'cipher': {'algorithm': 'chacha20poly1305', 'nonce': base64Encode(nonce)},
      'createdAt': data.createdAt,
      'backupId': data.backupId,
      'deviceId': data.deviceId,
      'contentDigest': digest,
      'ciphertext': base64Encode(ciphertext),
    });
  }

  Future<AiMemoryExportData> open({
    required String password,
    required String envelope,
  }) async {
    if (password.isEmpty) {
      throw const AiMemoryBackupException(AiMemoryBackupError.empty);
    }
    final parsed = _parseEnvelope(envelope);
    final plaintext = await Isolate.run(
      () => _decryptPayload(
        password: password,
        salt: parsed.salt,
        nonce: parsed.nonce,
        aad: parsed.aad,
        ciphertext: parsed.ciphertext,
        memoryKiB: parsed.memoryKiB,
        iterations: parsed.iterations,
        lanes: parsed.lanes,
      ),
    );
    final Map<String, dynamic> payload;
    try {
      final decoded = jsonDecode(utf8.decode(plaintext));
      if (decoded is! Map<String, dynamic>) {
        throw const AiMemoryBackupException(AiMemoryBackupError.corrupt);
      }
      payload = decoded;
    } on FormatException {
      throw const AiMemoryBackupException(AiMemoryBackupError.corrupt);
    }
    final declaredDigest = payload.remove('contentDigest');
    final digest = _sha256Hex(utf8.encode(jsonEncode(payload)));
    if (declaredDigest is! String ||
        declaredDigest != parsed.digest ||
        digest != parsed.digest) {
      throw const AiMemoryBackupException(
        AiMemoryBackupError.wrongPasswordOrTampered,
      );
    }
    return AiMemoryExportData.fromPayloadJson(payload);
  }

  AiMemoryBackupHeader inspect(String envelope) {
    final parsed = _parseEnvelope(envelope);
    return AiMemoryBackupHeader(
      version: parsed.version,
      kdfMemoryKiB: parsed.memoryKiB,
      kdfIterations: parsed.iterations,
      kdfLanes: parsed.lanes,
      createdAt: parsed.createdAt,
      backupId: parsed.backupId,
      deviceId: parsed.deviceId,
      contentDigest: parsed.digest,
    );
  }

  _ParsedEnvelope _parseEnvelope(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) {
      throw const AiMemoryBackupException(AiMemoryBackupError.empty);
    }
    final Map<String, dynamic> json;
    try {
      final decoded = jsonDecode(trimmed);
      if (decoded is! Map<String, dynamic>) {
        throw const AiMemoryBackupException(AiMemoryBackupError.corrupt);
      }
      json = decoded;
    } on FormatException {
      throw const AiMemoryBackupException(AiMemoryBackupError.corrupt);
    }
    if (json['format'] != formatName) {
      throw const AiMemoryBackupException(AiMemoryBackupError.corrupt);
    }
    final version = json['version'];
    if (version is! int || version != envelopeVersion) {
      throw const AiMemoryBackupException(
        AiMemoryBackupError.unsupportedVersion,
      );
    }
    final kdf = json['kdf'];
    final cipher = json['cipher'];
    if (kdf is! Map || cipher is! Map) {
      throw const AiMemoryBackupException(AiMemoryBackupError.corrupt);
    }
    if (kdf['algorithm'] != 'argon2id' ||
        cipher['algorithm'] != 'chacha20poly1305') {
      throw const AiMemoryBackupException(
        AiMemoryBackupError.unsupportedVersion,
      );
    }
    final salt = _decodeBase64(kdf['salt']);
    final nonce = _decodeBase64(cipher['nonce']);
    final ciphertext = _decodeBase64(json['ciphertext']);
    final createdAt = json['createdAt'];
    final backupId = json['backupId'];
    final deviceId = json['deviceId'];
    final digest = json['contentDigest'];
    final memoryKiB = kdf['memoryKiB'];
    final iterations = kdf['iterations'];
    final lanes = kdf['lanes'];
    if (salt.length != 16 ||
        nonce.length != 12 ||
        ciphertext.length < 16 ||
        createdAt is! int ||
        backupId is! String ||
        deviceId is! String ||
        digest is! String ||
        memoryKiB is! int ||
        iterations is! int ||
        lanes is! int ||
        memoryKiB < 8 ||
        memoryKiB > 64 * 1024 ||
        iterations < 1 ||
        iterations > 10 ||
        lanes < 1 ||
        lanes > 16) {
      throw const AiMemoryBackupException(AiMemoryBackupError.corrupt);
    }
    return _ParsedEnvelope(
      version: version,
      memoryKiB: memoryKiB,
      iterations: iterations,
      lanes: lanes,
      salt: salt,
      nonce: nonce,
      ciphertext: ciphertext,
      createdAt: createdAt,
      backupId: backupId,
      deviceId: deviceId,
      digest: digest,
      aad: _canonicalAad(
        version: version,
        memoryKiB: memoryKiB,
        iterations: iterations,
        lanes: lanes,
        salt: salt,
        nonce: nonce,
        createdAt: createdAt,
        backupId: backupId,
        digest: digest,
      ),
    );
  }

  static Uint8List _decodeBase64(Object? raw) {
    if (raw is! String || raw.isEmpty) {
      throw const AiMemoryBackupException(AiMemoryBackupError.corrupt);
    }
    try {
      return base64Decode(raw);
    } on FormatException {
      throw const AiMemoryBackupException(AiMemoryBackupError.corrupt);
    }
  }
}

Uint8List _randomBytes(int length) {
  final random = Random.secure();
  return Uint8List.fromList([
    for (var i = 0; i < length; i++) random.nextInt(256),
  ]);
}

String _canonicalAad({
  required int version,
  required int memoryKiB,
  required int iterations,
  required int lanes,
  required Uint8List salt,
  required Uint8List nonce,
  required int createdAt,
  required String backupId,
  required String digest,
}) => [
  AiMemoryBackupCodec.formatName,
  version,
  'argon2id',
  'm=$memoryKiB,t=$iterations,p=$lanes',
  base64Encode(salt),
  base64Encode(nonce),
  createdAt,
  backupId,
  digest,
].join('|');

Uint8List _deriveKey({
  required String password,
  required Uint8List salt,
  required int memoryKiB,
  required int iterations,
  required int lanes,
}) {
  final generator = Argon2BytesGenerator();
  generator.init(
    Argon2Parameters(
      Argon2Parameters.ARGON2_id,
      salt,
      desiredKeyLength: 32,
      memory: memoryKiB,
      iterations: iterations,
      lanes: lanes,
    ),
  );
  return generator.process(utf8.encode(password));
}

Uint8List _encryptPayload({
  required String password,
  required Uint8List salt,
  required Uint8List nonce,
  required String aad,
  required List<int> plaintext,
  required int memoryKiB,
  required int iterations,
  required int lanes,
}) {
  final key = _deriveKey(
    password: password,
    salt: salt,
    memoryKiB: memoryKiB,
    iterations: iterations,
    lanes: lanes,
  );
  final cipher = ChaCha20Poly1305(ChaCha7539Engine(), Poly1305());
  cipher.init(
    true,
    AEADParameters(
      KeyParameter(key),
      128,
      nonce,
      Uint8List.fromList(utf8.encode(aad)),
    ),
  );
  final input = Uint8List.fromList(plaintext);
  final output = Uint8List(input.length + 16);
  final length = cipher.processBytes(input, 0, input.length, output, 0);
  final finalLength = cipher.doFinal(output, length);
  return output.sublist(0, length + finalLength);
}

Uint8List _decryptPayload({
  required String password,
  required Uint8List salt,
  required Uint8List nonce,
  required String aad,
  required Uint8List ciphertext,
  required int memoryKiB,
  required int iterations,
  required int lanes,
}) {
  final key = _deriveKey(
    password: password,
    salt: salt,
    memoryKiB: memoryKiB,
    iterations: iterations,
    lanes: lanes,
  );
  final cipher = ChaCha20Poly1305(ChaCha7539Engine(), Poly1305());
  cipher.init(
    false,
    AEADParameters(
      KeyParameter(key),
      128,
      nonce,
      Uint8List.fromList(utf8.encode(aad)),
    ),
  );
  final output = Uint8List(ciphertext.length);
  try {
    final length = cipher.processBytes(
      ciphertext,
      0,
      ciphertext.length,
      output,
      0,
    );
    final finalLength = cipher.doFinal(output, length);
    return output.sublist(0, length + finalLength);
  } on Object {
    throw const AiMemoryBackupException(
      AiMemoryBackupError.wrongPasswordOrTampered,
    );
  }
}

String _sha256Hex(List<int> bytes) {
  final digest = SHA256Digest().process(Uint8List.fromList(bytes));
  return digest.map((byte) => byte.toRadixString(16).padLeft(2, '0')).join();
}

class _ParsedEnvelope {
  const _ParsedEnvelope({
    required this.version,
    required this.memoryKiB,
    required this.iterations,
    required this.lanes,
    required this.salt,
    required this.nonce,
    required this.ciphertext,
    required this.createdAt,
    required this.backupId,
    required this.deviceId,
    required this.digest,
    required this.aad,
  });

  final int version;
  final int memoryKiB;
  final int iterations;
  final int lanes;
  final Uint8List salt;
  final Uint8List nonce;
  final Uint8List ciphertext;
  final int createdAt;
  final String backupId;
  final String deviceId;
  final String digest;
  final String aad;
}
