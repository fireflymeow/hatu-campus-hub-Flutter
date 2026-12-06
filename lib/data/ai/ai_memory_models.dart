import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:pointycastle/digests/sha256.dart';

/// 长期记忆的五类用户可见分类。
enum AiMemoryCategory {
  profile('画像'),
  study('学习'),
  life('生活'),
  task('任务'),
  assistantHabit('助手习惯');

  const AiMemoryCategory(this.label);

  final String label;

  /// 共享画像由分类决定，其余分类默认归属当前人格。
  AiMemoryScope get defaultScope => this == AiMemoryCategory.profile
      ? AiMemoryScope.sharedProfile
      : AiMemoryScope.personaPrivate;

  bool get isSharedProfile => defaultScope == AiMemoryScope.sharedProfile;

  static AiMemoryCategory fromWire(String? raw) {
    final normalized = raw?.trim().toLowerCase() ?? '';
    for (final item in values) {
      if (item.name.toLowerCase() == normalized || item.label == raw?.trim()) {
        return item;
      }
    }
    // 旧版序列化值只做读取映射，不产生新的写入别名。
    return switch (normalized) {
      'preference' => AiMemoryCategory.profile,
      'habit' => AiMemoryCategory.life,
      _ => AiMemoryCategory.profile,
    };
  }
}

/// 记忆可见范围：共享画像跨人格常驻，其余记忆默认人格私有。
enum AiMemoryScope {
  sharedProfile('sharedProfile'),
  personaPrivate('personaPrivate');

  const AiMemoryScope(this.wireValue);

  final String wireValue;

  static AiMemoryScope fromWire(String? raw) {
    for (final item in values) {
      if (item.wireValue == raw?.trim() || item.name == raw?.trim()) {
        return item;
      }
    }
    return AiMemoryScope.personaPrivate;
  }
}

/// 记忆生命周期状态；只有 [active] 参与常驻与自动召回。
enum AiMemoryStatus {
  active('active'),
  archived('archived'),
  deleted('deleted');

  const AiMemoryStatus(this.wireValue);

  final String wireValue;

  bool get isVisible => this == AiMemoryStatus.active;

  static AiMemoryStatus fromWire(String? raw) {
    for (final item in values) {
      if (item.wireValue == raw?.trim() || item.name == raw?.trim()) {
        return item;
      }
    }
    return AiMemoryStatus.active;
  }
}

/// 生命周期提示，仅作为整理信号，不触发自动删除。
enum AiMemoryRetention {
  durable('durable'),
  semester('semester'),
  untilCompleted('untilCompleted');

  const AiMemoryRetention(this.wireValue);

  final String wireValue;

  static AiMemoryRetention fromWire(String? raw) {
    for (final item in values) {
      if (item.wireValue == raw?.trim() || item.name == raw?.trim()) {
        return item;
      }
    }
    return AiMemoryRetention.durable;
  }
}

/// 单条记忆的历史版本（安全快照，不含凭据）。
@immutable
class AiMemoryRevision {
  const AiMemoryRevision({
    required this.memoryId,
    required this.revision,
    required this.beforeContent,
    required this.afterContent,
    required this.category,
    required this.status,
    required this.actor,
    required this.createdAt,
    this.sourceSessionId,
    this.reason = '',
  });

  final String memoryId;
  final int revision;
  final String beforeContent;
  final String afterContent;
  final AiMemoryCategory category;
  final AiMemoryStatus status;
  final AiMemoryOperationActor actor;
  final int createdAt;
  final String? sourceSessionId;
  final String reason;

  Map<String, dynamic> toJson() => {
    'memoryId': memoryId,
    'revision': revision,
    'beforeContent': beforeContent,
    'afterContent': afterContent,
    'category': category.name,
    'status': status.wireValue,
    'actor': actor.wireValue,
    'createdAt': createdAt,
    if (sourceSessionId != null && sourceSessionId!.isNotEmpty)
      'sourceSessionId': sourceSessionId,
    if (reason.isNotEmpty) 'reason': reason,
  };

  factory AiMemoryRevision.fromJson(Map<String, dynamic> json) =>
      AiMemoryRevision(
        memoryId: (json['memoryId'] as String? ?? '').trim(),
        revision: _readInt(json['revision']),
        beforeContent: json['beforeContent'] as String? ?? '',
        afterContent: json['afterContent'] as String? ?? '',
        category: AiMemoryCategory.fromWire(json['category'] as String?),
        status: AiMemoryStatus.fromWire(json['status'] as String?),
        actor: AiMemoryOperationActor.fromWire(json['actor'] as String?),
        createdAt: _readInt(json['createdAt']),
        sourceSessionId: (json['sourceSessionId'] as String?)?.trim(),
        reason: (json['reason'] as String? ?? '').trim(),
      );

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is AiMemoryRevision &&
          other.memoryId == memoryId &&
          other.revision == revision &&
          other.beforeContent == beforeContent &&
          other.afterContent == afterContent &&
          other.category == category &&
          other.status == status &&
          other.actor == actor &&
          other.createdAt == createdAt &&
          other.sourceSessionId == sourceSessionId &&
          other.reason == reason;

  @override
  int get hashCode => Object.hash(
    memoryId,
    revision,
    beforeContent,
    afterContent,
    category,
    status,
    actor,
    createdAt,
    sourceSessionId,
    reason,
  );
}

/// 记忆操作类型。
enum AiMemoryOperationKind {
  add('add'),
  update('update'),
  merge('merge'),
  archive('archive'),
  restore('restore'),
  forget('forget'),
  import('import'),
  curation('curation');

  const AiMemoryOperationKind(this.wireValue);

  final String wireValue;

  static AiMemoryOperationKind fromWire(String? raw) {
    for (final item in values) {
      if (item.wireValue == raw?.trim() || item.name == raw?.trim()) {
        return item;
      }
    }
    return AiMemoryOperationKind.update;
  }
}

/// 操作执行来源。
enum AiMemoryOperationActor {
  user('user'),
  dialogueModel('dialogueModel'),
  background('background'),
  import('import');

  const AiMemoryOperationActor(this.wireValue);

  final String wireValue;

  static AiMemoryOperationActor fromWire(String? raw) {
    for (final item in values) {
      if (item.wireValue == raw?.trim() || item.name == raw?.trim()) {
        return item;
      }
    }
    return AiMemoryOperationActor.dialogueModel;
  }
}

/// 整理记录：保留可审查的关系与结果，不保存敏感正文。
@immutable
class AiMemoryOperation {
  const AiMemoryOperation({
    required this.id,
    required this.kind,
    required this.actor,
    required this.memoryIds,
    required this.result,
    required this.createdAt,
    this.reason = '',
    this.contentPreview = '',
    this.category,
    this.conflictCount = 0,
  });

  final String id;
  final AiMemoryOperationKind kind;
  final AiMemoryOperationActor actor;
  final List<String> memoryIds;
  final String result;
  final int createdAt;
  final String reason;
  final String contentPreview;
  final AiMemoryCategory? category;
  final int conflictCount;

  bool get succeeded => result == 'applied';

  Map<String, dynamic> toJson() => {
    'id': id,
    'kind': kind.wireValue,
    'actor': actor.wireValue,
    'memoryIds': memoryIds,
    'result': result,
    'createdAt': createdAt,
    if (reason.isNotEmpty) 'reason': reason,
    if (contentPreview.isNotEmpty) 'contentPreview': contentPreview,
    if (category != null) 'category': category!.name,
    if (conflictCount > 0) 'conflictCount': conflictCount,
  };

  factory AiMemoryOperation.fromJson(Map<String, dynamic> json) =>
      AiMemoryOperation(
        id: (json['id'] as String? ?? '').trim(),
        kind: AiMemoryOperationKind.fromWire(json['kind'] as String?),
        actor: AiMemoryOperationActor.fromWire(json['actor'] as String?),
        memoryIds: List.unmodifiable(
          (json['memoryIds'] as List? ?? const [])
              .map((entry) => '$entry'.trim())
              .where((entry) => entry.isNotEmpty),
        ),
        result: (json['result'] as String? ?? 'applied').trim(),
        createdAt: _readInt(json['createdAt']),
        reason: (json['reason'] as String? ?? '').trim(),
        contentPreview: (json['contentPreview'] as String? ?? '').trim(),
        category: json['category'] == null
            ? null
            : AiMemoryCategory.fromWire(json['category'] as String?),
        conflictCount: _readInt(json['conflictCount']),
      );

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is AiMemoryOperation &&
          other.id == id &&
          other.kind == kind &&
          other.actor == actor &&
          listEquals(other.memoryIds, memoryIds) &&
          other.result == result &&
          other.createdAt == createdAt &&
          other.reason == reason &&
          other.contentPreview == contentPreview &&
          other.category == category &&
          other.conflictCount == conflictCount;

  @override
  int get hashCode => Object.hash(
    id,
    kind,
    actor,
    Object.hashAll(memoryIds),
    result,
    createdAt,
    reason,
    contentPreview,
    category,
    conflictCount,
  );
}

/// 常驻预算：按分类统计近似 Dart 字符数，不是 token 保证。
@immutable
class AiMemoryBudget {
  const AiMemoryBudget({
    this.profile = 1200,
    this.study = 900,
    this.life = 900,
    this.task = 1000,
    this.assistantHabit = 800,
    this.total = 3600,
  });

  static const standard = AiMemoryBudget();

  final int profile;
  final int study;
  final int life;
  final int task;
  final int assistantHabit;
  final int total;

  int limitFor(AiMemoryCategory category) => switch (category) {
    AiMemoryCategory.profile => profile,
    AiMemoryCategory.study => study,
    AiMemoryCategory.life => life,
    AiMemoryCategory.task => task,
    AiMemoryCategory.assistantHabit => assistantHabit,
  };

  /// 统计常驻字符用量；[coreContent] 返回该条目是否常驻及其正文。
  AiMemoryBudgetUsage usage(Iterable<(AiMemoryCategory, String)> entries) {
    final perCategory = {for (final item in AiMemoryCategory.values) item: 0};
    var total = 0;
    for (final (category, content) in entries) {
      final length = content.length + 1;
      perCategory[category] = (perCategory[category] ?? 0) + length;
      total += length;
    }
    return AiMemoryBudgetUsage(perCategory: perCategory, total: total);
  }
}

/// 常驻预算实际用量。
@immutable
class AiMemoryBudgetUsage {
  const AiMemoryBudgetUsage({required this.perCategory, required this.total});

  final Map<AiMemoryCategory, int> perCategory;
  final int total;

  int of(AiMemoryCategory category) => perCategory[category] ?? 0;
}

/// 预算检查结果；[overBudget] 为空表示可提交。
@immutable
class AiMemoryBudgetCheck {
  const AiMemoryBudgetCheck({
    required this.budget,
    required this.usage,
    required this.overBudget,
    required this.coreItems,
    this.totalExceeded = false,
  });

  final AiMemoryBudget budget;
  final AiMemoryBudgetUsage usage;
  final List<AiMemoryCategory> overBudget;
  final bool totalExceeded;

  /// 当前常驻条目（分类 + 记忆 ID + 正文），用于让调用方在同一批次内替换或合并。
  final List<({String id, AiMemoryCategory category, String content})>
  coreItems;

  bool get ok => overBudget.isEmpty && !totalExceeded;

  Map<String, dynamic> toJson() => {
    'ok': ok,
    'totalChars': usage.total,
    'totalLimit': budget.total,
    'totalExceeded': totalExceeded,
    'overBudget': [for (final item in overBudget) item.name],
    'categories': {
      for (final category in AiMemoryCategory.values)
        category.name: {
          'used': usage.of(category),
          'limit': budget.limitFor(category),
        },
    },
    'coreItems': [
      for (final item in coreItems)
        {
          'memory_id': item.id,
          'category': item.category.name,
          'chars': item.content.length,
        },
    ],
  };
}

/// 敏感内容硬过滤：凭据与身份敏感信息不得进入长期记忆或外发。
final _sensitivePattern = RegExp(
  r'密码|口令|验证码|身份证|银行卡|护照号|私钥|助记词|'
  r'\b(?:password|passwd|secret|api[ _-]?key|access[ _-]?token|refresh[ _-]?token|'
  r'cookie|session[ _-]?id|authorization|bearer)\b|'
  r'\bsk-[a-z0-9_-]{12,}\b|\b\d{17}[\dXx]\b|\b\d{16,19}\b',
  caseSensitive: false,
);

bool isSensitiveMemoryContent(String text) => _sensitivePattern.hasMatch(text);

/// 标准化正文：用于精确去重指纹，不做语义改写。
String normalizeMemoryContent(String content) {
  final lower = content.toLowerCase();
  final buffer = StringBuffer();
  for (final rune in lower.runes) {
    final char = String.fromCharCode(rune);
    if (_punctuation.hasMatch(char) || char.trim().isEmpty) continue;
    buffer.write(char);
  }
  return buffer.toString();
}

final _punctuation = RegExp(
  r'''[\s，。！？、；：""''“”‘’（）【】《》〈〉·,.!?;:()\[\]{}<>/\\|@#$%^&*+=~`_-]''',
);

/// 内容指纹：标准化正文的 SHA-256 十六进制摘要。
String memoryContentFingerprint(String content) {
  final normalized = normalizeMemoryContent(content);
  if (normalized.isEmpty) return '';
  final digest = SHA256Digest().process(utf8.encode(normalized));
  return digest.map((byte) => byte.toRadixString(16).padLeft(2, '0')).join();
}

/// 安全快照：去除换行、截断长度，供整理记录展示。
String safeMemoryPreview(String content, {int maxChars = 60}) {
  final singleLine = content.replaceAll(RegExp(r'\s+'), ' ').trim();
  if (singleLine.isEmpty) return '';
  return singleLine.length > maxChars
      ? '${singleLine.substring(0, maxChars)}…'
      : singleLine;
}

/// 中文二字切片 + 拉丁词元，供本地关键词与 FTS5 索引共用。
Set<String> memorySearchTokens(String text) {
  final lower = text.toLowerCase();
  final tokens = <String>{};
  for (final run in _wordRun.allMatches(lower)) {
    final word = run[0]!;
    if (_hanRun.hasMatch(word)) {
      for (var i = 0; i + 1 < word.length; i++) {
        tokens.add(word.substring(i, i + 2));
      }
      if (word.length == 1) tokens.add(word);
    } else if (word.length >= 2) {
      tokens.add(word);
    }
  }
  return tokens;
}

final _wordRun = RegExp(r'[\u3400-\u9fff]+|[a-z0-9]{2,}');
final _hanRun = RegExp(r'[\u3400-\u9fff]');

/// 有序字节 → Base64（float32 向量压缩存储）。
String encodeVector(List<double> values) {
  final data = ByteData(values.length * 4);
  for (var i = 0; i < values.length; i++) {
    data.setFloat32(i * 4, values[i], Endian.little);
  }
  return base64Encode(data.buffer.asUint8List());
}

List<double> decodeVector(String encoded) {
  if (encoded.trim().isEmpty) return const [];
  final bytes = base64Decode(encoded);
  if (bytes.length % 4 != 0) return const [];
  final data = ByteData.sublistView(Uint8List.fromList(bytes));
  return [
    for (var i = 0; i < bytes.length ~/ 4; i++)
      data.getFloat32(i * 4, Endian.little),
  ];
}

int _readInt(Object? raw) =>
    raw is int ? raw : int.tryParse('${raw ?? ''}') ?? 0;
