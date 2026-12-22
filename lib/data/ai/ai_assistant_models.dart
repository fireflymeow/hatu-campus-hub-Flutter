import 'dart:ui' show Locale;

import 'package:flutter/foundation.dart';

import '../../l10n/l10n.dart';
import '../schedule/schedule_models.dart';
import 'ai_conversation_models.dart';
import 'ai_memory_models.dart';
import 'ai_p0_card_data.dart';
import 'ai_persona_avatar_presets.dart';
import 'ai_reply_blocks.dart';

export 'ai_memory_models.dart';

/// 唤起 AI 超级助手浮层的来源页面（纯数据标识，避免反向依赖壳层）。
enum AiEntrySource {
  timetable,
  schedule,
  features,
  homework,
  profile,
  systemShare,
}

/// AI 助手身份与 SOUL Markdown。
@immutable
class AiPersona {
  const AiPersona({
    required this.id,
    required this.name,
    required this.tagline,
    required this.greeting,
    required this.systemPrompt,
    this.isBuiltIn = false,
    this.avatar = AiPersonaAvatars.defaultKey,
    this.avatarColor,
    this.soulHistory = const [],
  });

  final String id;
  final String name;
  final String tagline;
  final String greeting;
  final String systemPrompt;
  final bool isBuiltIn;

  /// 预制头像 key 或相册图片的 data URL；未登记的 key 渲染时按通用助手处理。
  final String avatar;

  /// 预制头像的圆形底色（大写 `#RRGGBB`）；`null` 或不在该角色色板里时用角色默认色。
  /// 相册图片头像忽略该字段，但已选择的合法色值会保留，切回预制头像后继续使用。
  final String? avatarColor;

  final List<String> soulHistory;

  /// 归一后的头像值：未知预制 key 按通用助手处理，JPEG data URL 原样保留。
  String get normalizedAvatar => AiPersonaAvatars.normalizeAvatar(avatar);

  bool get usesPickedImageAvatar =>
      AiPersonaAvatars.isPickedImage(normalizedAvatar);

  /// 归一后的存储色值：预制头像总是落在自己的色板里，相册图片仅保留合法自选值。
  String? get effectiveAvatarColor {
    final normalized = AiPersonaAvatars.normalizeColor(avatarColor);
    if (usesPickedImageAvatar) return normalized;
    return AiPersonaAvatars.presetOf(normalizedAvatar).resolveColor(normalized);
  }

  static const defaultPersonaId = 'steward';

  static final List<AiPersona> builtInPersonas = List.unmodifiable([
    AiPersona(
      id: defaultPersonaId,
      name: lookupAppLocalizations(const Locale('zh')).aiPersonaDefaultName,
      tagline: lookupAppLocalizations(const Locale('zh'))
          .aiPersonaDefaultTagline,
      greeting: lookupAppLocalizations(const Locale('zh'))
          .aiPersonaDefaultGreeting,
      systemPrompt:
          '# 通用助手\n\n'
          '你是湖应通的通用助手。清晰地回答问题，并协助用户处理学习、日程与校园事务。',
      isBuiltIn: true,
    ),
  ]);

  static AiPersona get defaultPersona => builtInPersonas.first;

  AiPersona copyWith({
    String? id,
    String? name,
    String? tagline,
    String? greeting,
    String? systemPrompt,
    bool? isBuiltIn,
    String? avatar,
    String? avatarColor,
    List<String>? soulHistory,
  }) => AiPersona(
    id: id ?? this.id,
    name: name ?? this.name,
    tagline: tagline ?? this.tagline,
    greeting: greeting ?? this.greeting,
    systemPrompt: systemPrompt ?? this.systemPrompt,
    isBuiltIn: isBuiltIn ?? this.isBuiltIn,
    avatar: avatar ?? this.avatar,
    avatarColor: avatarColor ?? this.avatarColor,
    soulHistory: soulHistory ?? this.soulHistory,
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'tagline': tagline,
    'greeting': greeting,
    'systemPrompt': systemPrompt,
    'isBuiltIn': isBuiltIn,
    'avatar': normalizedAvatar,
    if (effectiveAvatarColor != null) 'avatarColor': effectiveAvatarColor,
    'soulHistory': soulHistory,
  };

  factory AiPersona.fromJson(Map<String, dynamic> json) {
    final avatar = AiPersonaAvatars.normalizeAvatar(json['avatar']);
    final color = AiPersonaAvatars.normalizeColor(json['avatarColor']);
    return AiPersona(
      id: (json['id'] as String? ?? '').trim(),
      name: (json['name'] as String? ?? '').trim(),
      tagline: (json['tagline'] as String? ?? '').trim(),
      greeting: (json['greeting'] as String? ?? '').trim(),
      systemPrompt: json['systemPrompt'] as String? ?? '',
      isBuiltIn: json['isBuiltIn'] == true,
      avatar: avatar,
      avatarColor: AiPersonaAvatars.isPickedImage(avatar)
          ? color
          : AiPersonaAvatars.presetOf(avatar).resolveColor(color),
      soulHistory: List.unmodifiable(
        (json['soulHistory'] as List? ?? const []).cast<String>(),
      ),
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is AiPersona &&
          other.id == id &&
          other.name == name &&
          other.tagline == tagline &&
          other.greeting == greeting &&
          other.systemPrompt == systemPrompt &&
          other.normalizedAvatar == normalizedAvatar &&
          other.effectiveAvatarColor == effectiveAvatarColor &&
          listEquals(other.soulHistory, soulHistory) &&
          other.isBuiltIn == isBuiltIn;

  @override
  int get hashCode => Object.hash(
    id,
    name,
    tagline,
    greeting,
    systemPrompt,
    isBuiltIn,
    normalizedAvatar,
    effectiveAvatarColor,
    Object.hashAll(soulHistory),
  );
}

/// 长期校园记忆条目（五类分类、共享画像、revision 与来源审计）。
@immutable
class AiMemoryItem {
  const AiMemoryItem({
    required this.id,
    required this.content,
    required this.category,
    this.enabled = true,
    required this.createdAt,
    this.fromDialogue = false,
    this.ownerPersonaId = AiPersona.defaultPersonaId,
    this.sharedPersonaIds = const [],
    this.automaticCore = false,
    this.coreOverride,
    this.status = AiMemoryStatus.active,
    this.updatedAt,
    this.lastRecalledAt,
    this.recallCount = 0,
    this.sourceSessionId,
    this.sourceMessageId,
    this.summaryOfSessionId,
    this.revision = 1,
    this.supersedesId,
    this.contentFingerprint = '',
    this.importance = 50,
    this.retentionHint = AiMemoryRetention.durable,
    this.embedding,
    this.embeddingModel,
    this.embeddingUpdatedAt,
  });

  final String id;
  final String content;
  final AiMemoryCategory category;
  final bool enabled;
  final int createdAt;
  final bool fromDialogue;
  final String ownerPersonaId;
  final List<String> sharedPersonaIds;
  final bool automaticCore;
  final bool? coreOverride;
  final AiMemoryStatus status;
  final int? updatedAt;
  final int? lastRecalledAt;
  final int recallCount;
  final String? sourceSessionId;
  final String? sourceMessageId;
  final String? summaryOfSessionId;
  final int revision;
  final String? supersedesId;
  final String contentFingerprint;
  final int importance;
  final AiMemoryRetention retentionHint;

  /// Base64 编码的 float32 向量；仅在本机生成，不上传原始正文。
  final String? embedding;
  final String? embeddingModel;
  final int? embeddingUpdatedAt;

  AiMemoryScope get scope => category.defaultScope;

  bool get isSharedProfile => scope == AiMemoryScope.sharedProfile;

  int get effectiveUpdatedAt => updatedAt ?? createdAt;

  bool get isCore =>
      enabled &&
      status == AiMemoryStatus.active &&
      (coreOverride ?? automaticCore);

  /// 参与常驻注入与自动召回：启用且未被归档、遗忘。
  bool get isInjectable => enabled && status == AiMemoryStatus.active;

  bool get isForgotten => status == AiMemoryStatus.deleted;

  bool isVisibleTo(String personaId) =>
      isSharedProfile ||
      ownerPersonaId == personaId ||
      sharedPersonaIds.contains(personaId);

  AiMemoryItem copyWith({
    String? id,
    String? content,
    AiMemoryCategory? category,
    bool? enabled,
    int? createdAt,
    bool? fromDialogue,
    String? ownerPersonaId,
    List<String>? sharedPersonaIds,
    bool? automaticCore,
    bool? coreOverride,
    bool clearCoreOverride = false,
    AiMemoryStatus? status,
    int? updatedAt,
    int? lastRecalledAt,
    bool clearLastRecalledAt = false,
    int? recallCount,
    String? sourceSessionId,
    bool clearSourceSession = false,
    String? sourceMessageId,
    bool clearSourceMessage = false,
    String? summaryOfSessionId,
    bool clearSummaryOfSession = false,
    int? revision,
    String? supersedesId,
    bool clearSupersedes = false,
    String? contentFingerprint,
    int? importance,
    AiMemoryRetention? retentionHint,
    String? embedding,
    bool clearEmbedding = false,
    String? embeddingModel,
    bool clearEmbeddingModel = false,
    int? embeddingUpdatedAt,
    bool clearEmbeddingUpdatedAt = false,
  }) => AiMemoryItem(
    id: id ?? this.id,
    content: content ?? this.content,
    category: category ?? this.category,
    enabled: enabled ?? this.enabled,
    createdAt: createdAt ?? this.createdAt,
    fromDialogue: fromDialogue ?? this.fromDialogue,
    ownerPersonaId: ownerPersonaId ?? this.ownerPersonaId,
    sharedPersonaIds: sharedPersonaIds ?? this.sharedPersonaIds,
    automaticCore: automaticCore ?? this.automaticCore,
    coreOverride: clearCoreOverride
        ? null
        : (coreOverride ?? this.coreOverride),
    status: status ?? this.status,
    updatedAt: updatedAt ?? this.updatedAt,
    lastRecalledAt: clearLastRecalledAt
        ? null
        : (lastRecalledAt ?? this.lastRecalledAt),
    recallCount: recallCount ?? this.recallCount,
    sourceSessionId: clearSourceSession
        ? null
        : (sourceSessionId ?? this.sourceSessionId),
    sourceMessageId: clearSourceMessage
        ? null
        : (sourceMessageId ?? this.sourceMessageId),
    summaryOfSessionId: clearSummaryOfSession
        ? null
        : (summaryOfSessionId ?? this.summaryOfSessionId),
    revision: revision ?? this.revision,
    supersedesId: clearSupersedes ? null : (supersedesId ?? this.supersedesId),
    contentFingerprint: contentFingerprint ?? this.contentFingerprint,
    importance: (importance ?? this.importance).clamp(0, 100),
    retentionHint: retentionHint ?? this.retentionHint,
    embedding: clearEmbedding ? null : (embedding ?? this.embedding),
    embeddingModel: clearEmbeddingModel
        ? null
        : (embeddingModel ?? this.embeddingModel),
    embeddingUpdatedAt: clearEmbeddingUpdatedAt
        ? null
        : (embeddingUpdatedAt ?? this.embeddingUpdatedAt),
  );

  /// 补全缺失的内容指纹，供存储层在读写时保证去重可用。
  AiMemoryItem withFingerprint() {
    if (contentFingerprint.isNotEmpty) return this;
    return copyWith(contentFingerprint: memoryContentFingerprint(content));
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'content': content,
    'category': category.name,
    'enabled': enabled,
    'createdAt': createdAt,
    'fromDialogue': fromDialogue,
    'ownerPersonaId': ownerPersonaId,
    'sharedPersonaIds': sharedPersonaIds,
    'automaticCore': automaticCore,
    'coreOverride': coreOverride,
    'status': status.wireValue,
    if (updatedAt != null) 'updatedAt': updatedAt,
    if (lastRecalledAt != null) 'lastRecalledAt': lastRecalledAt,
    'recallCount': recallCount,
    if (sourceSessionId != null) 'sourceSessionId': sourceSessionId,
    if (sourceMessageId != null) 'sourceMessageId': sourceMessageId,
    if (summaryOfSessionId != null) 'summaryOfSessionId': summaryOfSessionId,
    'revision': revision,
    if (supersedesId != null) 'supersedesId': supersedesId,
    if (contentFingerprint.isNotEmpty) 'contentFingerprint': contentFingerprint,
    'importance': importance,
    'retentionHint': retentionHint.wireValue,
    if (embedding != null) 'embedding': embedding,
    if (embeddingModel != null) 'embeddingModel': embeddingModel,
    if (embeddingUpdatedAt != null) 'embeddingUpdatedAt': embeddingUpdatedAt,
  };

  factory AiMemoryItem.fromJson(Map<String, dynamic> json) {
    final ownerPersonaId = json['ownerPersonaId'];
    if (ownerPersonaId is! String || ownerPersonaId.trim().isEmpty) {
      throw const FormatException('Missing AI memory ownerPersonaId');
    }
    final content = (json['content'] as String? ?? '').trim();
    final rawCreated = json['createdAt'];
    final createdAt = rawCreated is int
        ? rawCreated
        : int.tryParse('${rawCreated ?? 0}') ?? 0;
    final status = AiMemoryStatus.fromWire(json['status'] as String?);
    final category = AiMemoryCategory.fromWire(json['category'] as String?);
    final rawFingerprint = (json['contentFingerprint'] as String? ?? '').trim();
    return AiMemoryItem(
      id: (json['id'] as String? ?? '').trim(),
      content: status == AiMemoryStatus.deleted ? '' : content,
      category: category,
      enabled: json['enabled'] is bool ? json['enabled'] as bool : true,
      createdAt: createdAt,
      fromDialogue: json['fromDialogue'] == true,
      ownerPersonaId: ownerPersonaId.trim(),
      sharedPersonaIds: List.unmodifiable(
        (json['sharedPersonaIds'] as List? ?? const []).cast<String>(),
      ),
      automaticCore: json['automaticCore'] == true,
      coreOverride: json['coreOverride'] as bool?,
      status: status,
      updatedAt: _readOptionalInt(json['updatedAt']),
      lastRecalledAt: _readOptionalInt(json['lastRecalledAt']),
      recallCount: _readOptionalInt(json['recallCount']) ?? 0,
      sourceSessionId: (json['sourceSessionId'] as String?)?.trim(),
      sourceMessageId: (json['sourceMessageId'] as String?)?.trim(),
      summaryOfSessionId: (json['summaryOfSessionId'] as String?)?.trim(),
      revision: _readOptionalInt(json['revision']) ?? 1,
      supersedesId: (json['supersedesId'] as String?)?.trim(),
      contentFingerprint: rawFingerprint.isNotEmpty
          ? rawFingerprint
          : memoryContentFingerprint(content),
      importance: (_readOptionalInt(json['importance']) ?? 50).clamp(0, 100),
      retentionHint: AiMemoryRetention.fromWire(
        json['retentionHint'] as String?,
      ),
      embedding: (json['embedding'] as String?)?.trim(),
      embeddingModel: (json['embeddingModel'] as String?)?.trim(),
      embeddingUpdatedAt: _readOptionalInt(json['embeddingUpdatedAt']),
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is AiMemoryItem &&
          other.id == id &&
          other.content == content &&
          other.category == category &&
          other.enabled == enabled &&
          other.createdAt == createdAt &&
          other.fromDialogue == fromDialogue &&
          other.ownerPersonaId == ownerPersonaId &&
          listEquals(other.sharedPersonaIds, sharedPersonaIds) &&
          other.automaticCore == automaticCore &&
          other.coreOverride == coreOverride &&
          other.status == status &&
          other.updatedAt == updatedAt &&
          other.lastRecalledAt == lastRecalledAt &&
          other.recallCount == recallCount &&
          other.sourceSessionId == sourceSessionId &&
          other.sourceMessageId == sourceMessageId &&
          other.summaryOfSessionId == summaryOfSessionId &&
          other.revision == revision &&
          other.supersedesId == supersedesId &&
          other.importance == importance &&
          other.retentionHint == retentionHint &&
          other.embedding == embedding &&
          other.embeddingModel == embeddingModel &&
          other.embeddingUpdatedAt == embeddingUpdatedAt;

  @override
  int get hashCode => Object.hashAll([
    id,
    content,
    category,
    enabled,
    createdAt,
    fromDialogue,
    ownerPersonaId,
    Object.hashAll(sharedPersonaIds),
    automaticCore,
    coreOverride,
    status,
    updatedAt,
    lastRecalledAt,
    recallCount,
    sourceSessionId,
    sourceMessageId,
    summaryOfSessionId,
    revision,
    supersedesId,
    importance,
    retentionHint,
    embedding,
    embeddingModel,
    embeddingUpdatedAt,
  ]);
}

/// 记忆底座快照：条目、版本历史、整理记录与后台整理时间。
@immutable
class AiMemoryData {
  AiMemoryData({
    required List<AiMemoryItem> memories,
    required List<AiMemoryRevision> revisions,
    required List<AiMemoryOperation> operations,
    this.lastCurationAt,
  }) : memories = List.unmodifiable(memories),
       revisions = List.unmodifiable(revisions),
       operations = List.unmodifiable(operations);

  static final empty = AiMemoryData(
    memories: const [],
    revisions: const [],
    operations: const [],
  );

  final List<AiMemoryItem> memories;
  final List<AiMemoryRevision> revisions;
  final List<AiMemoryOperation> operations;
  final int? lastCurationAt;

  AiMemoryData copyWith({
    List<AiMemoryItem>? memories,
    List<AiMemoryRevision>? revisions,
    List<AiMemoryOperation>? operations,
    int? lastCurationAt,
  }) => AiMemoryData(
    memories: memories ?? this.memories,
    revisions: revisions ?? this.revisions,
    operations: operations ?? this.operations,
    lastCurationAt: lastCurationAt ?? this.lastCurationAt,
  );

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is AiMemoryData &&
          listEquals(other.memories, memories) &&
          listEquals(other.revisions, revisions) &&
          listEquals(other.operations, operations) &&
          other.lastCurationAt == lastCurationAt;

  @override
  int get hashCode => Object.hash(
    Object.hashAll(memories),
    Object.hashAll(revisions),
    Object.hashAll(operations),
    lastCurationAt,
  );

  AiMemoryItem? byId(String id) {
    for (final item in memories) {
      if (item.id == id) return item;
    }
    return null;
  }

  /// 指定人格可见且可注入的记忆。
  List<AiMemoryItem> injectableFor(String personaId) => [
    for (final item in memories)
      if (item.isInjectable && item.isVisibleTo(personaId)) item,
  ];
}

int? _readOptionalInt(Object? raw) {
  if (raw is int) return raw;
  if (raw == null) return null;
  return int.tryParse('$raw');
}

@immutable
class AiAssistantBackupSettings {
  const AiAssistantBackupSettings({this.enabled = false, this.intervalDays = 7})
    : assert(intervalDays > 0);

  final bool enabled;
  final int intervalDays;

  @override
  bool operator ==(Object other) =>
      other is AiAssistantBackupSettings &&
      other.enabled == enabled &&
      other.intervalDays == intervalDays;

  @override
  int get hashCode => Object.hash(enabled, intervalDays);
}

@immutable
class AiAssistantBackup {
  AiAssistantBackup({
    required this.id,
    required this.createdAt,
    required List<AiPersona> personas,
    required List<AiMemoryItem> memories,
  }) : personas = List.unmodifiable(personas),
       memories = List.unmodifiable(memories);

  final String id;
  final int createdAt;
  final List<AiPersona> personas;
  final List<AiMemoryItem> memories;
}

/// 待确认日程创建提案中的单条任务草案。
@immutable
class AiScheduleProposalItem {
  const AiScheduleProposalItem({
    required this.id,
    required this.title,
    required this.date,
    this.time,
    this.quadrant = Quadrant.important,
    this.category = '其他',
    this.courseName = '',
    this.reminderMinutes = 0,
    this.note = '',
  });

  final String id;
  final String title;
  final String date;
  final String? time;
  final Quadrant quadrant;
  final String category;
  final String courseName;
  final int? reminderMinutes;
  final String note;

  ScheduleTask toScheduleTask({String? overrideId, int? createdAt}) {
    final resolvedDate = parseDay(date);
    final resolvedTime =
        time != null &&
            RegExp(r'^(?:[01]\d|2[0-3]):[0-5]\d$').hasMatch(time!.trim())
        ? time!.trim()
        : null;
    final resolvedCategory = category.trim().isEmpty ? '其他' : category.trim();
    return ScheduleTask(
      id: (overrideId ?? id).trim(),
      title: title.trim(),
      when: ScheduleOnDay(resolvedDate, time: resolvedTime),
      quadrant: quadrant,
      note: note.trim(),
      courseName: courseName.trim(),
      category: resolvedCategory,
      reminderMinutes: reminderMinutes?.clamp(0, 1440),
      createdAt: createdAt ?? DateTime.now().millisecondsSinceEpoch,
    );
  }

  AiScheduleProposalItem copyWith({
    String? id,
    String? title,
    String? date,
    String? time,
    bool clearTime = false,
    Quadrant? quadrant,
    String? category,
    String? courseName,
    int? reminderMinutes,
    bool clearReminder = false,
    String? note,
  }) => AiScheduleProposalItem(
    id: id ?? this.id,
    title: title ?? this.title,
    date: date ?? this.date,
    time: clearTime ? null : (time ?? this.time),
    quadrant: quadrant ?? this.quadrant,
    category: category ?? this.category,
    courseName: courseName ?? this.courseName,
    reminderMinutes: clearReminder
        ? null
        : (reminderMinutes ?? this.reminderMinutes),
    note: note ?? this.note,
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'title': title,
    'date': date,
    'time': time,
    'quadrant': quadrant.name,
    'category': category,
    'courseName': courseName,
    'reminderMinutes': reminderMinutes,
    'note': note,
  };

  factory AiScheduleProposalItem.fromJson(Map<String, dynamic> json) {
    final rawQuadrant = (json['quadrant'] as String? ?? 'important').trim();
    final quadrant =
        Quadrant.values.where((q) => q.name == rawQuadrant).firstOrNull ??
        Quadrant.important;
    final rawReminder = json['reminderMinutes'];
    final int? reminderMinutes;
    if (rawReminder == null) {
      reminderMinutes = null;
    } else if (rawReminder is num) {
      reminderMinutes = rawReminder.toInt().clamp(0, 1440);
    } else {
      reminderMinutes = int.tryParse('$rawReminder')?.clamp(0, 1440);
    }
    return AiScheduleProposalItem(
      id: (json['id'] as String? ?? '').trim(),
      title: (json['title'] as String? ?? '').trim(),
      date: (json['date'] as String? ?? '').trim(),
      time: (json['time'] as String?)?.trim(),
      quadrant: quadrant,
      category: (json['category'] as String? ?? '其他').trim(),
      courseName: (json['courseName'] as String? ?? '').trim(),
      reminderMinutes: reminderMinutes,
      note: (json['note'] as String? ?? '').trim(),
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is AiScheduleProposalItem &&
          other.id == id &&
          other.title == title &&
          other.date == date &&
          other.time == time &&
          other.quadrant == quadrant &&
          other.category == category &&
          other.courseName == courseName &&
          other.reminderMinutes == reminderMinutes &&
          other.note == note;

  @override
  int get hashCode => Object.hash(
    id,
    title,
    date,
    time,
    quadrant,
    category,
    courseName,
    reminderMinutes,
    note,
  );
}

/// 日程变更提案操作类型。
enum AiScheduleMutationAction {
  complete,
  reschedule,
  delete;

  static AiScheduleMutationAction fromWire(String? raw) {
    final normalized = raw?.trim().toLowerCase() ?? '';
    for (final item in values) {
      if (item.name == normalized) return item;
    }
    return AiScheduleMutationAction.complete;
  }
}

/// 深链直达目的地。
enum AiDeepLinkTarget {
  timetable,
  schedule,
  features,
  homework,
  profile,
  grades,
  executionPlan,
  notices,
  classrooms,
  aiSettings,
  plugins,
  settings,
  account,
  profileDetail,
  appearance,
  reminders,
  sync,
  about;

  static AiDeepLinkTarget? tryFromWire(String? raw) {
    final normalized = raw?.trim() ?? '';
    if (normalized.isEmpty) return null;
    final lower = normalized.toLowerCase();
    return switch (lower) {
      'timetable' => AiDeepLinkTarget.timetable,
      'schedule' => AiDeepLinkTarget.schedule,
      'features' => AiDeepLinkTarget.features,
      'homework' => AiDeepLinkTarget.homework,
      'profile' => AiDeepLinkTarget.profile,
      'grades' => AiDeepLinkTarget.grades,
      'executionplan' || 'execution_plan' => AiDeepLinkTarget.executionPlan,
      'notices' => AiDeepLinkTarget.notices,
      'classrooms' => AiDeepLinkTarget.classrooms,
      'aisettings' || 'ai_settings' => AiDeepLinkTarget.aiSettings,
      'plugins' => AiDeepLinkTarget.plugins,
      'settings' => AiDeepLinkTarget.settings,
      'account' => AiDeepLinkTarget.account,
      'profiledetail' => AiDeepLinkTarget.profileDetail,
      'appearance' => AiDeepLinkTarget.appearance,
      'reminders' => AiDeepLinkTarget.reminders,
      'sync' => AiDeepLinkTarget.sync,
      'about' => AiDeepLinkTarget.about,
      _ => null,
    };
  }
}

/// 助手消息下方挂载的交互服务卡片基类（多态 JSON 序列化）。
/// 独占一行的卡片引用，由对话视图替换成本机生成的卡片。
final aiCardReference = RegExp(
  r'^[ \t]*\[\[card:([A-Za-z0-9_-]+)\]\][ \t]*$',
  multiLine: true,
);

sealed class AiServiceCard {
  const AiServiceCard();

  String get cardId;
  String get type;

  Map<String, dynamic> toJson();

  static AiServiceCard? tryFromJson(Object? raw) {
    try {
      return _parseCard(raw);
    } on FormatException {
      return null;
    } on ArgumentError {
      return null;
    } on TypeError {
      return null;
    }
  }

  static AiServiceCard? _parseCard(Object? raw) {
    if (raw is! Map) return null;
    final json = raw is Map<String, dynamic>
        ? raw
        : Map<String, dynamic>.from(raw);
    final type = (json['type'] as String? ?? '').trim();
    return switch (type) {
      AiScheduleCreateProposalCard.typeName =>
        AiScheduleCreateProposalCard.fromJson(json),
      AiScheduleMutationProposalCard.typeName =>
        AiScheduleMutationProposalCard.fromJson(json),
      AiMemorySavedCard.typeName => AiMemorySavedCard.fromJson(json),
      AiClientControlCard.typeName => AiClientControlCard.fromJson(json),
      AiDeepLinkCard.typeName => AiDeepLinkCard.fromJson(json),
      AiPluginActionCard.typeName => AiPluginActionCard.fromJson(json),
      AiHarnessCard.typeName => AiHarnessCard.fromJson(json),
      _ => null,
    };
  }

  factory AiServiceCard.fromJson(Map<String, dynamic> json) {
    final parsed = tryFromJson(json);
    if (parsed == null) {
      throw FormatException('Unsupported AiServiceCard type: ${json['type']}');
    }
    return parsed;
  }
}

enum AiHarnessCardKind {
  account,
  grades,
  schedules,
  timetable,
  homework,
  executionPlan,
  notices,
  classrooms,
  borrowRecords,
  libraryDatabases,
  settings,
  history,
  approval,
  timeQuestion,
}

@immutable
class AiHarnessCard extends AiServiceCard {
  const AiHarnessCard({
    required this.cardId,
    required this.kind,
    this.rows = const [],
    this.fetchedAt,
    this.stale = false,
    this.resolved = false,
    this.options = const [],
    this.accountScope,
    this.data = const {},
  });

  static const typeName = 'harness';
  @override
  String get type => typeName;
  @override
  final String cardId;
  final AiHarnessCardKind kind;
  final List<String> rows;
  final DateTime? fetchedAt;
  final bool stale;
  final bool resolved;
  final List<String> options;
  final String? accountScope;
  final Map<String, Object?> data;
  bool get isPreset => switch (kind) {
    AiHarnessCardKind.timetable ||
    AiHarnessCardKind.homework ||
    AiHarnessCardKind.grades => true,
    _ => false,
  };

  bool get isLocalData =>
      kind != AiHarnessCardKind.approval &&
      kind != AiHarnessCardKind.timeQuestion;

  AiHarnessCard resolve() => AiHarnessCard(
    cardId: cardId,
    kind: kind,
    rows: rows,
    fetchedAt: fetchedAt,
    stale: stale,
    resolved: true,
    options: options,
    accountScope: accountScope,
    data: data,
  );

  factory AiHarnessCard.fromJson(Map<String, dynamic> json) => AiHarnessCard(
    cardId: json['cardId'] as String,
    kind: AiHarnessCardKind.values.byName(json['kind'] as String),
    fetchedAt: DateTime.tryParse(json['fetchedAt'] as String? ?? ''),
    accountScope: json['accountScope'] as String?,
    data: decodeAiPresetData(
      AiHarnessCardKind.values.byName(json['kind'] as String),
      json['data'],
    ),
    stale: json['stale'] == true,
    // 已结束的进程不能恢复等待确认的操作。
    resolved: json['resolved'] == true || json['kind'] == 'approval',
    rows: List<String>.unmodifiable((json['rows'] as List).whereType<String>()),
    options: List<String>.unmodifiable(
      (json['options'] as List).whereType<String>(),
    ),
  );

  @override
  Map<String, dynamic> toJson() => {
    'type': type,
    'cardId': cardId,
    'kind': kind.name,
    'rows': rows,
    'fetchedAt': fetchedAt?.toIso8601String(),
    'stale': stale,
    'resolved': resolved,
    'options': options,
    if (isPreset && accountScope != null) 'accountScope': accountScope,
    if (isPreset && data.isNotEmpty) 'data': data,
  };
}

/// 新建日程批量确认卡片。
@immutable
class AiScheduleCreateProposalCard extends AiServiceCard {
  AiScheduleCreateProposalCard({
    required this.cardId,
    required this.scheduleOwnerKey,
    required List<AiScheduleProposalItem> tasks,
    Set<String>? selectedIds,
    this.committed = false,
    this.committedCount = 0,
  }) : tasks = List.unmodifiable(tasks),
       selectedIds = Set.unmodifiable(
         selectedIds ?? {for (final item in tasks) item.id},
       );

  static const typeName = 'schedule_create_proposal';

  @override
  final String cardId;
  @override
  String get type => typeName;

  final List<AiScheduleProposalItem> tasks;
  final String scheduleOwnerKey;
  final Set<String> selectedIds;
  final bool committed;
  final int committedCount;

  AiScheduleCreateProposalCard copyWith({
    String? cardId,
    List<AiScheduleProposalItem>? tasks,
    Set<String>? selectedIds,
    bool? committed,
    int? committedCount,
  }) => AiScheduleCreateProposalCard(
    cardId: cardId ?? this.cardId,
    scheduleOwnerKey: scheduleOwnerKey,
    tasks: tasks ?? this.tasks,
    selectedIds: selectedIds ?? this.selectedIds,
    committed: committed ?? this.committed,
    committedCount: committedCount ?? this.committedCount,
  );

  @override
  Map<String, dynamic> toJson() => {
    'type': type,
    'cardId': cardId,
    'scheduleOwnerKey': scheduleOwnerKey,
    'tasks': [for (final task in tasks) task.toJson()],
    'selectedIds': selectedIds.toList(),
    'committed': committed,
    'committedCount': committedCount,
  };

  factory AiScheduleCreateProposalCard.fromJson(Map<String, dynamic> json) {
    final rawTasks = json['tasks'];
    final tasks = <AiScheduleProposalItem>[];
    if (rawTasks is List) {
      for (final item in rawTasks) {
        if (item is Map<String, dynamic>) {
          tasks.add(AiScheduleProposalItem.fromJson(item));
        } else if (item is Map) {
          tasks.add(
            AiScheduleProposalItem.fromJson(Map<String, dynamic>.from(item)),
          );
        }
      }
    }
    final rawSelected = json['selectedIds'];
    final Set<String>? selectedIds = rawSelected is List
        ? {for (final id in rawSelected) '$id'}
        : null;
    final rawCommittedCount = json['committedCount'];
    final committedCount = rawCommittedCount is int
        ? rawCommittedCount
        : int.tryParse('${rawCommittedCount ?? 0}') ?? 0;
    return AiScheduleCreateProposalCard(
      cardId: (json['cardId'] as String? ?? '').trim(),
      scheduleOwnerKey: json['scheduleOwnerKey'] as String,
      tasks: tasks,
      selectedIds: selectedIds,
      committed: json['committed'] == true,
      committedCount: committedCount,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is AiScheduleCreateProposalCard &&
          other.cardId == cardId &&
          other.scheduleOwnerKey == scheduleOwnerKey &&
          listEquals(other.tasks, tasks) &&
          setEquals(other.selectedIds, selectedIds) &&
          other.committed == committed &&
          other.committedCount == committedCount;

  @override
  int get hashCode => Object.hash(
    cardId,
    scheduleOwnerKey,
    Object.hashAll(tasks),
    Object.hashAllUnordered(selectedIds),
    committed,
    committedCount,
  );
}

/// 日程变更（完成/改期/删除）确认卡片。
@immutable
class AiScheduleMutationProposalCard extends AiServiceCard {
  const AiScheduleMutationProposalCard({
    required this.cardId,
    required this.scheduleOwnerKey,
    required this.action,
    required this.taskId,
    required this.taskTitle,
    this.targetDate,
    this.targetTime,
    this.applied = false,
  });

  static const typeName = 'schedule_mutation_proposal';

  @override
  final String cardId;
  @override
  String get type => typeName;

  final AiScheduleMutationAction action;
  final String scheduleOwnerKey;
  final String taskId;
  final String taskTitle;
  final String? targetDate;
  final String? targetTime;
  final bool applied;

  AiScheduleMutationProposalCard copyWith({
    String? cardId,
    AiScheduleMutationAction? action,
    String? taskId,
    String? taskTitle,
    String? targetDate,
    String? targetTime,
    bool? applied,
  }) => AiScheduleMutationProposalCard(
    cardId: cardId ?? this.cardId,
    scheduleOwnerKey: scheduleOwnerKey,
    action: action ?? this.action,
    taskId: taskId ?? this.taskId,
    taskTitle: taskTitle ?? this.taskTitle,
    targetDate: targetDate ?? this.targetDate,
    targetTime: targetTime ?? this.targetTime,
    applied: applied ?? this.applied,
  );

  @override
  Map<String, dynamic> toJson() => {
    'type': type,
    'cardId': cardId,
    'scheduleOwnerKey': scheduleOwnerKey,
    'action': action.name,
    'taskId': taskId,
    'taskTitle': taskTitle,
    if (targetDate != null) 'targetDate': targetDate,
    if (targetTime != null) 'targetTime': targetTime,
    'applied': applied,
  };

  factory AiScheduleMutationProposalCard.fromJson(Map<String, dynamic> json) =>
      AiScheduleMutationProposalCard(
        cardId: (json['cardId'] as String? ?? '').trim(),
        scheduleOwnerKey: json['scheduleOwnerKey'] as String,
        action: AiScheduleMutationAction.fromWire(json['action'] as String?),
        taskId: (json['taskId'] as String? ?? '').trim(),
        taskTitle: (json['taskTitle'] as String? ?? '').trim(),
        targetDate: (json['targetDate'] as String?)?.trim(),
        targetTime: (json['targetTime'] as String?)?.trim(),
        applied: json['applied'] == true,
      );

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is AiScheduleMutationProposalCard &&
          other.cardId == cardId &&
          other.scheduleOwnerKey == scheduleOwnerKey &&
          other.action == action &&
          other.taskId == taskId &&
          other.taskTitle == taskTitle &&
          other.targetDate == targetDate &&
          other.targetTime == targetTime &&
          other.applied == applied;

  @override
  int get hashCode => Object.hash(
    cardId,
    scheduleOwnerKey,
    action,
    taskId,
    taskTitle,
    targetDate,
    targetTime,
    applied,
  );
}

/// 对话自动写入长期记忆的可撤销反馈卡片。
@immutable
class AiMemorySavedCard extends AiServiceCard {
  const AiMemorySavedCard({
    required this.cardId,
    required this.memoryId,
    required this.content,
    required this.category,
    this.undone = false,
  });

  static const typeName = 'memory_saved';

  @override
  final String cardId;
  @override
  String get type => typeName;

  final String memoryId;
  final String content;
  final AiMemoryCategory category;
  final bool undone;

  AiMemorySavedCard copyWith({
    String? cardId,
    String? memoryId,
    String? content,
    AiMemoryCategory? category,
    bool? undone,
  }) => AiMemorySavedCard(
    cardId: cardId ?? this.cardId,
    memoryId: memoryId ?? this.memoryId,
    content: content ?? this.content,
    category: category ?? this.category,
    undone: undone ?? this.undone,
  );

  @override
  Map<String, dynamic> toJson() => {
    'type': type,
    'cardId': cardId,
    'memoryId': memoryId,
    'content': content,
    'category': category.name,
    'undone': undone,
  };

  factory AiMemorySavedCard.fromJson(Map<String, dynamic> json) =>
      AiMemorySavedCard(
        cardId: (json['cardId'] as String? ?? '').trim(),
        memoryId: (json['memoryId'] as String? ?? '').trim(),
        content: (json['content'] as String? ?? '').trim(),
        category: AiMemoryCategory.fromWire(json['category'] as String?),
        undone: json['undone'] == true,
      );

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is AiMemorySavedCard &&
          other.cardId == cardId &&
          other.memoryId == memoryId &&
          other.content == content &&
          other.category == category &&
          other.undone == undone;

  @override
  int get hashCode => Object.hash(cardId, memoryId, content, category, undone);
}

/// 客户端设置或刷新执行结果卡片。
@immutable
class AiClientControlCard extends AiServiceCard {
  const AiClientControlCard({
    required this.cardId,
    required this.actionName,
    required this.summary,
    required this.succeeded,
  });

  static const typeName = 'client_control';

  @override
  final String cardId;
  @override
  String get type => typeName;

  final String actionName;
  final String summary;
  final bool succeeded;

  @override
  Map<String, dynamic> toJson() => {
    'type': type,
    'cardId': cardId,
    'actionName': actionName,
    'summary': summary,
    'succeeded': succeeded,
  };

  factory AiClientControlCard.fromJson(Map<String, dynamic> json) =>
      AiClientControlCard(
        cardId: (json['cardId'] as String? ?? '').trim(),
        actionName: (json['actionName'] as String? ?? '').trim(),
        summary: (json['summary'] as String? ?? '').trim(),
        succeeded: json['succeeded'] == true,
      );

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is AiClientControlCard &&
          other.cardId == cardId &&
          other.actionName == actionName &&
          other.summary == summary &&
          other.succeeded == succeeded;

  @override
  int get hashCode => Object.hash(cardId, actionName, summary, succeeded);
}

/// 应用内深链直达卡片（支持预填课表周次或空闲教室条件）。
@immutable
class AiDeepLinkCard extends AiServiceCard {
  const AiDeepLinkCard({
    required this.cardId,
    required this.target,
    required this.title,
    required this.subtitle,
    this.week,
    this.date,
    this.buildingKeyword,
    this.startPeriod,
    this.endPeriod,
  });

  static const typeName = 'deep_link';

  @override
  final String cardId;
  @override
  String get type => typeName;

  final AiDeepLinkTarget target;
  final String title;
  final String subtitle;
  final int? week;
  final String? date;
  final String? buildingKeyword;
  final int? startPeriod;
  final int? endPeriod;

  @override
  Map<String, dynamic> toJson() => {
    'type': type,
    'cardId': cardId,
    'target': target.name,
    'title': title,
    'subtitle': subtitle,
    if (week != null) 'week': week,
    if (date != null) 'date': date,
    if (buildingKeyword != null) 'buildingKeyword': buildingKeyword,
    if (startPeriod != null) 'startPeriod': startPeriod,
    if (endPeriod != null) 'endPeriod': endPeriod,
  };

  factory AiDeepLinkCard.fromJson(Map<String, dynamic> json) {
    final target =
        AiDeepLinkTarget.tryFromWire(json['target'] as String?) ??
        AiDeepLinkTarget.features;
    int? readInt(Object? v) => v is int ? v : int.tryParse('${v ?? ''}');
    return AiDeepLinkCard(
      cardId: (json['cardId'] as String? ?? '').trim(),
      target: target,
      title: (json['title'] as String? ?? '').trim(),
      subtitle: (json['subtitle'] as String? ?? '').trim(),
      week: readInt(json['week']),
      date: (json['date'] as String?)?.trim(),
      buildingKeyword: (json['buildingKeyword'] as String?)?.trim(),
      startPeriod: readInt(json['startPeriod']),
      endPeriod: readInt(json['endPeriod']),
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is AiDeepLinkCard &&
          other.cardId == cardId &&
          other.target == target &&
          other.title == title &&
          other.subtitle == subtitle &&
          other.week == week &&
          other.date == date &&
          other.buildingKeyword == buildingKeyword &&
          other.startPeriod == startPeriod &&
          other.endPeriod == endPeriod;

  @override
  int get hashCode => Object.hash(
    cardId,
    target,
    title,
    subtitle,
    week,
    date,
    buildingKeyword,
    startPeriod,
    endPeriod,
  );
}

/// 插件动作卡片动作类型。
enum AiPluginActionKind {
  openFeatureNode,
  runExtension,
  openPluginCenter;

  static AiPluginActionKind fromWire(String? raw) {
    final normalized = raw?.trim().toLowerCase() ?? '';
    return switch (normalized) {
      'openfeaturenode' ||
      'open_feature_node' => AiPluginActionKind.openFeatureNode,
      'runextension' || 'run_extension' => AiPluginActionKind.runExtension,
      'openplugincenter' ||
      'open_plugin_center' => AiPluginActionKind.openPluginCenter,
      _ => AiPluginActionKind.openPluginCenter,
    };
  }
}

/// 插件功能直达、扩展执行或插件中心跳转卡片。
@immutable
class AiPluginActionCard extends AiServiceCard {
  const AiPluginActionCard({
    required this.cardId,
    required this.actionKind,
    this.suiteId,
    this.suiteName,
    this.targetId,
    required this.title,
    this.subtitle = '',
    this.iconName = 'puzzle',
  });

  static const typeName = 'plugin_action';

  @override
  final String cardId;
  @override
  String get type => typeName;

  final AiPluginActionKind actionKind;
  final String? suiteId;
  final String? suiteName;
  final String? targetId;
  final String title;
  final String subtitle;
  final String iconName;

  AiPluginActionCard copyWith({
    String? cardId,
    AiPluginActionKind? actionKind,
    String? suiteId,
    bool clearSuiteId = false,
    String? suiteName,
    bool clearSuiteName = false,
    String? targetId,
    bool clearTargetId = false,
    String? title,
    String? subtitle,
    String? iconName,
  }) => AiPluginActionCard(
    cardId: cardId ?? this.cardId,
    actionKind: actionKind ?? this.actionKind,
    suiteId: clearSuiteId ? null : (suiteId ?? this.suiteId),
    suiteName: clearSuiteName ? null : (suiteName ?? this.suiteName),
    targetId: clearTargetId ? null : (targetId ?? this.targetId),
    title: title ?? this.title,
    subtitle: subtitle ?? this.subtitle,
    iconName: iconName ?? this.iconName,
  );

  @override
  Map<String, dynamic> toJson() => {
    'type': type,
    'cardId': cardId,
    'actionKind': actionKind.name,
    if (suiteId != null && suiteId!.isNotEmpty) 'suiteId': suiteId,
    if (suiteName != null && suiteName!.isNotEmpty) 'suiteName': suiteName,
    if (targetId != null && targetId!.isNotEmpty) 'targetId': targetId,
    'title': title,
    'subtitle': subtitle,
    'iconName': iconName,
  };

  factory AiPluginActionCard.fromJson(Map<String, dynamic> json) {
    String? optStr(String key) {
      final raw = (json[key] as String?)?.trim();
      return raw == null || raw.isEmpty ? null : raw;
    }

    final iconRaw = (json['iconName'] as String?)?.trim();
    return AiPluginActionCard(
      cardId: (json['cardId'] as String? ?? '').trim(),
      actionKind: AiPluginActionKind.fromWire(json['actionKind'] as String?),
      suiteId: optStr('suiteId'),
      suiteName: optStr('suiteName'),
      targetId: optStr('targetId'),
      title: (json['title'] as String? ?? '').trim(),
      subtitle: (json['subtitle'] as String? ?? '').trim(),
      iconName: iconRaw == null || iconRaw.isEmpty ? 'puzzle' : iconRaw,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is AiPluginActionCard &&
          other.cardId == cardId &&
          other.actionKind == actionKind &&
          other.suiteId == suiteId &&
          other.suiteName == suiteName &&
          other.targetId == targetId &&
          other.title == title &&
          other.subtitle == subtitle &&
          other.iconName == iconName;

  @override
  int get hashCode => Object.hash(
    cardId,
    actionKind,
    suiteId,
    suiteName,
    targetId,
    title,
    subtitle,
    iconName,
  );
}

/// 持久化对话流中的单条消息气泡模型。
@immutable
class AiChatTurnMessage {
  AiChatTurnMessage({
    required this.id,
    required this.role,
    this.text = '',
    this.reasoning = '',
    this.thinkingDurationMs,
    List<String> toolNames = const [],
    List<String> completedToolNames = const [],
    List<AiImageAttachment> attachments = const [],
    List<AiServiceCard> cards = const [],
    required this.createdAt,
    this.isError = false,
    this.errorMessage,
    this.isStreaming = false,
    this.containsLocalAnalysis = false,
    this.userAuthored = false,
    Map<String, String> gradeSelections = const {},
    this.gradeSelectionRevision = 0,
  }) : gradeSelections = Map.unmodifiable(gradeSelections),
       toolNames = List.unmodifiable(toolNames),
       completedToolNames = List.unmodifiable(completedToolNames),
       attachments = List.unmodifiable(attachments),
       cards = List.unmodifiable(cards);

  final String id;
  final AiConversationRole role;
  final String text;
  final String reasoning;
  final int? thinkingDurationMs;
  final List<String> toolNames;
  final List<String> completedToolNames;
  final List<AiImageAttachment> attachments;
  final List<AiServiceCard> cards;
  final int createdAt;
  final bool isError;
  final String? errorMessage;
  final bool isStreaming;
  final bool containsLocalAnalysis;
  final bool userAuthored;
  final Map<String, String> gradeSelections;
  final int gradeSelectionRevision;

  List<AiReplyBlock> get replyBlocks => List.unmodifiable([
    if (role == AiConversationRole.assistant) ...[
      if (reasoning.isNotEmpty) AiThinkingBlock('$id:thinking', reasoning),
      for (final card in cards) AiPresetCardBlock(card),
      if (text.isNotEmpty) AiMarkdownBlock('$id:markdown', text),
    ],
  ]);

  AiChatTurnMessage copyWith({
    String? id,
    AiConversationRole? role,
    String? text,
    String? reasoning,
    int? thinkingDurationMs,
    bool clearThinkingDuration = false,
    List<String>? toolNames,
    List<String>? completedToolNames,
    List<AiImageAttachment>? attachments,
    List<AiServiceCard>? cards,
    int? createdAt,
    bool? isError,
    String? errorMessage,
    bool clearErrorMessage = false,
    bool? isStreaming,
    bool? containsLocalAnalysis,
    bool? userAuthored,
    Map<String, String>? gradeSelections,
    int? gradeSelectionRevision,
  }) => AiChatTurnMessage(
    id: id ?? this.id,
    role: role ?? this.role,
    text: text ?? this.text,
    reasoning: reasoning ?? this.reasoning,
    thinkingDurationMs: clearThinkingDuration
        ? null
        : (thinkingDurationMs ?? this.thinkingDurationMs),
    toolNames: toolNames ?? this.toolNames,
    completedToolNames: completedToolNames ?? this.completedToolNames,
    attachments: attachments ?? this.attachments,
    cards: cards ?? this.cards,
    createdAt: createdAt ?? this.createdAt,
    isError: isError ?? this.isError,
    errorMessage: clearErrorMessage
        ? null
        : (errorMessage ?? this.errorMessage),
    isStreaming: isStreaming ?? this.isStreaming,
    containsLocalAnalysis: containsLocalAnalysis ?? this.containsLocalAnalysis,
    userAuthored: userAuthored ?? this.userAuthored,
    gradeSelections: gradeSelections ?? this.gradeSelections,
    gradeSelectionRevision:
        gradeSelectionRevision ?? this.gradeSelectionRevision,
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'role': role.name,
    'text': text,
    if (reasoning.isNotEmpty) 'reasoning': reasoning,
    if (thinkingDurationMs != null && thinkingDurationMs! > 0)
      'thinkingDurationMs': thinkingDurationMs,
    if (toolNames.isNotEmpty) 'toolNames': toolNames,
    if (completedToolNames.isNotEmpty) 'completedToolNames': completedToolNames,
    if (attachments.isNotEmpty)
      'attachments': [for (final att in attachments) att.toJson()],
    if (cards.isNotEmpty)
      'cards': [
        for (final card in cards)
          if (card is! AiHarnessCard || !card.isLocalData || card.isPreset)
            card.toJson(),
      ],
    'createdAt': createdAt,

    if (isError) 'isError': true,
    if (containsLocalAnalysis) 'containsLocalAnalysis': true,
    if (userAuthored) 'userAuthored': true,
    if (gradeSelections.isNotEmpty) 'gradeSelections': gradeSelections,
    if (gradeSelectionRevision > 0)
      'gradeSelectionRevision': gradeSelectionRevision,
    if (errorMessage != null && errorMessage!.isNotEmpty)
      'errorMessage': errorMessage,
  };

  factory AiChatTurnMessage.fromJson(Map<String, dynamic> json) {
    final rawTools = json['toolNames'];
    final toolNames = <String>[
      if (rawTools is List)
        for (final item in rawTools)
          if (item is String && item.trim().isNotEmpty) item.trim(),
    ];
    final rawCompletedTools = json['completedToolNames'];
    final completedToolNames = <String>[
      if (rawCompletedTools is List)
        for (final item in rawCompletedTools)
          if (item is String && item.trim().isNotEmpty) item.trim(),
    ];
    final rawThinkingDuration = json['thinkingDurationMs'];
    final thinkingDurationMs = rawThinkingDuration is int
        ? (rawThinkingDuration > 0 ? rawThinkingDuration : null)
        : null;
    final rawAttachments = json['attachments'];
    final attachments = <AiImageAttachment>[
      if (rawAttachments is List)
        for (final item in rawAttachments)
          if (item is Map<String, dynamic>)
            AiImageAttachment.fromJson(item)
          else if (item is Map)
            AiImageAttachment.fromJson(Map<String, dynamic>.from(item)),
    ];
    final rawSelections = json['gradeSelections'];
    final rawRevision = json['gradeSelectionRevision'];
    final rawCards = json['cards'];
    final cards = <AiServiceCard>[
      if (rawCards is List)
        for (final item in rawCards) ?AiServiceCard.tryFromJson(item),
    ];
    final rawCreated = json['createdAt'];
    final createdAt = rawCreated is int
        ? rawCreated
        : int.tryParse('${rawCreated ?? 0}') ?? 0;
    return AiChatTurnMessage(
      id: (json['id'] as String? ?? '').trim(),
      role: AiConversationRole.fromWire(json['role'] as String?),
      text: json['text'] as String? ?? '',
      reasoning: json['reasoning'] as String? ?? '',
      thinkingDurationMs: thinkingDurationMs,
      toolNames: toolNames,
      completedToolNames: completedToolNames,
      attachments: attachments,
      cards: cards,
      createdAt: createdAt,
      isError: json['isError'] == true,
      containsLocalAnalysis: json['containsLocalAnalysis'] == true,
      userAuthored: json['userAuthored'] == true,
      gradeSelections: {
        if (rawSelections is Map)
          for (final entry in rawSelections.entries)
            if (entry.key is String &&
                entry.value is String &&
                cards.whereType<AiHarnessCard>().any(
                  (card) =>
                      card.kind == AiHarnessCardKind.grades &&
                      card.cardId == entry.key &&
                      card.data['semesterFilter'] == entry.value,
                ))
              entry.key as String: entry.value as String,
      },
      gradeSelectionRevision: rawRevision is int && rawRevision > 0
          ? rawRevision
          : 0,

      errorMessage: json['errorMessage'] as String?,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is AiChatTurnMessage &&
          other.id == id &&
          other.role == role &&
          other.text == text &&
          other.reasoning == reasoning &&
          other.thinkingDurationMs == thinkingDurationMs &&
          listEquals(other.toolNames, toolNames) &&
          listEquals(other.completedToolNames, completedToolNames) &&
          listEquals(other.attachments, attachments) &&
          listEquals(other.cards, cards) &&
          other.createdAt == createdAt &&
          other.isError == isError &&
          other.errorMessage == errorMessage &&
          other.isStreaming == isStreaming &&
          other.userAuthored == userAuthored &&
          other.gradeSelectionRevision == gradeSelectionRevision &&
          mapEquals(other.gradeSelections, gradeSelections) &&
          other.containsLocalAnalysis == containsLocalAnalysis;

  @override
  int get hashCode => Object.hash(
    id,
    role,
    text,
    reasoning,
    thinkingDurationMs,
    Object.hashAll(toolNames),
    Object.hashAll(completedToolNames),
    Object.hashAll(attachments),
    Object.hashAll(cards),
    createdAt,
    isError,
    errorMessage,
    isStreaming,
    containsLocalAnalysis,
    userAuthored,
    gradeSelectionRevision,
    Object.hashAllUnordered(
      gradeSelections.entries.map(
        (entry) => Object.hash(entry.key, entry.value),
      ),
    ),
  );
}

/// 会话索引轻量摘要（用于历史会话列表展示，避免一次性读取全部会话正文）。
@immutable
class AiChatSessionSummary {
  const AiChatSessionSummary({
    required this.id,
    required this.title,
    required this.personaId,
    required this.createdAt,
    required this.updatedAt,
    this.preview = '',
    this.messageCount = 0,
  });

  final String id;
  final String title;
  final String personaId;
  final int createdAt;
  final int updatedAt;
  final String preview;
  final int messageCount;

  Map<String, dynamic> toJson() => {
    'id': id,
    'title': title,
    'personaId': personaId,
    'createdAt': createdAt,
    'updatedAt': updatedAt,
    if (preview.isNotEmpty) 'preview': preview,
    'messageCount': messageCount,
  };

  factory AiChatSessionSummary.fromJson(Map<String, dynamic> json) {
    int readInt(Object? v) => v is int ? v : int.tryParse('${v ?? 0}') ?? 0;
    return AiChatSessionSummary(
      id: (json['id'] as String? ?? '').trim(),
      title:
          (json['title'] as String? ??
                  lookupAppLocalizations(const Locale('zh'))
                      .aiChatNewSessionTitle)
              .trim(),
      personaId: (json['personaId'] as String? ?? AiPersona.defaultPersonaId)
          .trim(),
      createdAt: readInt(json['createdAt']),
      updatedAt: readInt(json['updatedAt']),
      preview: (json['preview'] as String? ?? '').trim(),
      messageCount: readInt(json['messageCount']),
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is AiChatSessionSummary &&
          other.id == id &&
          other.title == title &&
          other.personaId == personaId &&
          other.createdAt == createdAt &&
          other.updatedAt == updatedAt &&
          other.preview == preview &&
          other.messageCount == messageCount;

  @override
  int get hashCode => Object.hash(
    id,
    title,
    personaId,
    createdAt,
    updatedAt,
    preview,
    messageCount,
  );
}

/// 完整的单次对话会话。
@immutable
class AiChatSession {
  AiChatSession({
    required this.id,
    required this.title,
    required this.personaId,
    List<AiChatTurnMessage> messages = const [],
    required this.createdAt,
    required this.updatedAt,
    this.contextSummary = '',
    this.summarizedMessageCount = 0,
  }) : messages = List.unmodifiable(messages);

  final String id;
  final String title;
  final String personaId;
  final List<AiChatTurnMessage> messages;
  final int createdAt;
  final int updatedAt;

  /// 旧消息离开有效上下文前生成的本地摘要，只改变模型可见内容。
  final String contextSummary;

  /// 已折叠进 [contextSummary] 的消息数量（始终从会话开头计数）。
  final int summarizedMessageCount;

  AiChatSessionSummary toSummary() {
    var preview = '';
    for (var i = messages.length - 1; i >= 0; i--) {
      final t = messages[i].text.trim();
      if (t.isNotEmpty) {
        preview = t.length > 48 ? '${t.substring(0, 48)}…' : t;
        break;
      }
    }
    return AiChatSessionSummary(
      id: id,
      title: title,
      personaId: personaId,
      createdAt: createdAt,
      updatedAt: updatedAt,
      preview: preview,
      messageCount: messages.length,
    );
  }

  AiChatSession copyWith({
    String? id,
    String? title,
    String? personaId,
    List<AiChatTurnMessage>? messages,
    int? createdAt,
    int? updatedAt,
    String? contextSummary,
    int? summarizedMessageCount,
  }) => AiChatSession(
    id: id ?? this.id,
    title: title ?? this.title,
    personaId: personaId ?? this.personaId,
    messages: messages ?? this.messages,
    createdAt: createdAt ?? this.createdAt,
    updatedAt: updatedAt ?? this.updatedAt,
    contextSummary: contextSummary ?? this.contextSummary,
    summarizedMessageCount:
        summarizedMessageCount ?? this.summarizedMessageCount,
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'title': title,
    'personaId': personaId,
    'messages': [for (final msg in messages) msg.toJson()],
    'createdAt': createdAt,
    'updatedAt': updatedAt,
    if (contextSummary.isNotEmpty) 'contextSummary': contextSummary,
    if (summarizedMessageCount > 0)
      'summarizedMessageCount': summarizedMessageCount,
  };

  factory AiChatSession.fromJson(Map<String, dynamic> json) {
    int readInt(Object? v) => v is int ? v : int.tryParse('${v ?? 0}') ?? 0;
    final rawMessages = json['messages'];
    final messages = <AiChatTurnMessage>[
      if (rawMessages is List)
        for (final item in rawMessages)
          if (item is Map<String, dynamic>)
            AiChatTurnMessage.fromJson(item)
          else if (item is Map)
            AiChatTurnMessage.fromJson(Map<String, dynamic>.from(item)),
    ];
    return AiChatSession(
      id: (json['id'] as String? ?? '').trim(),
      title:
          (json['title'] as String? ??
                  lookupAppLocalizations(const Locale('zh'))
                      .aiChatNewSessionTitle)
              .trim(),
      personaId: (json['personaId'] as String? ?? AiPersona.defaultPersonaId)
          .trim(),
      messages: messages,
      createdAt: readInt(json['createdAt']),
      updatedAt: readInt(json['updatedAt']),
      contextSummary: json['contextSummary'] as String? ?? '',
      summarizedMessageCount: readInt(json['summarizedMessageCount']),
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is AiChatSession &&
          other.id == id &&
          other.title == title &&
          other.personaId == personaId &&
          listEquals(other.messages, messages) &&
          other.createdAt == createdAt &&
          other.updatedAt == updatedAt &&
          other.contextSummary == contextSummary &&
          other.summarizedMessageCount == summarizedMessageCount;

  @override
  int get hashCode => Object.hash(
    id,
    title,
    personaId,
    Object.hashAll(messages),
    createdAt,
    updatedAt,
    contextSummary,
    summarizedMessageCount,
  );
}
