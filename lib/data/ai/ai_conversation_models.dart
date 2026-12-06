import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';

/// 对话附件中的本地图片描述（支持异步读取并编码为 data URI）。
@immutable
class AiImageAttachment {
  const AiImageAttachment({
    required this.id,
    required this.path,
    required this.mimeType,
    required this.name,
    required this.sizeBytes,
    this.base64Data,
    this.documentText,
    this.documentUnits = 0,
    this.omittedCharacters = 0,
    this.scannedPages = const [],
  });

  final String id;
  final String path;
  final String mimeType;
  final String name;
  final int sizeBytes;
  final String? base64Data;
  final String? documentText;
  final int documentUnits;
  final int omittedCharacters;
  final List<String> scannedPages;

  bool get isDocument => documentText != null;

  Future<List<String>> resolveDataUris() async {
    if (isDocument) {
      return [for (final page in scannedPages) 'data:image/jpeg;base64,$page'];
    }
    final uri = await resolveDataUri();
    return [?uri];
  }

  String get normalizedMimeType {
    final trimmed = mimeType.trim().toLowerCase();
    return trimmed.isEmpty ? 'image/jpeg' : trimmed;
  }

  /// 生成适用于 OpenAI 视觉消息的 `data:<mime>;base64,<data>` URI；失败时返回 null。
  Future<String?> resolveDataUri() async {
    final inline = base64Data?.trim();
    if (inline != null && inline.isNotEmpty) {
      if (inline.startsWith('data:')) {
        return inline;
      }
      return 'data:$normalizedMimeType;base64,$inline';
    }
    final trimmedPath = path.trim();
    if (trimmedPath.isEmpty) return null;
    try {
      final file = File(trimmedPath);
      if (!await file.exists()) return null;
      final bytes = await file.readAsBytes();
      if (bytes.isEmpty) return null;
      return 'data:$normalizedMimeType;base64,${base64Encode(bytes)}';
    } on Object {
      return null;
    }
  }

  AiImageAttachment copyWith({
    String? id,
    String? path,
    String? mimeType,
    String? name,
    int? sizeBytes,
    String? base64Data,
    bool clearBase64Data = false,
  }) => AiImageAttachment(
    id: id ?? this.id,
    path: path ?? this.path,
    mimeType: mimeType ?? this.mimeType,
    name: name ?? this.name,
    sizeBytes: sizeBytes ?? this.sizeBytes,
    base64Data: clearBase64Data ? null : (base64Data ?? this.base64Data),
    documentText: documentText,
    documentUnits: documentUnits,
    omittedCharacters: omittedCharacters,
    scannedPages: scannedPages,
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'path': path,
    'mimeType': mimeType,
    'name': name,
    'sizeBytes': sizeBytes,
    if (isDocument) 'documentText': documentText,
    if (documentUnits > 0) 'documentUnits': documentUnits,
    if (omittedCharacters > 0) 'omittedCharacters': omittedCharacters,
    if (scannedPages.isNotEmpty) 'scannedPages': scannedPages,
    if (base64Data != null && base64Data!.isNotEmpty) 'base64Data': base64Data,
  };

  factory AiImageAttachment.fromJson(Map<String, dynamic> json) {
    final rawSize = json['sizeBytes'];
    final sizeBytes = rawSize is int
        ? rawSize
        : int.tryParse('${rawSize ?? 0}') ?? 0;
    final rawB64 = json['base64Data'] as String?;
    return AiImageAttachment(
      id: (json['id'] as String? ?? '').trim(),
      path: (json['path'] as String? ?? '').trim(),
      mimeType: (json['mimeType'] as String? ?? 'image/jpeg').trim(),
      name: (json['name'] as String? ?? '').trim(),
      sizeBytes: sizeBytes < 0 ? 0 : sizeBytes,
      documentText: json['documentText'] as String?,
      documentUnits: json['documentUnits'] as int? ?? 0,
      omittedCharacters: json['omittedCharacters'] as int? ?? 0,
      scannedPages: List.unmodifiable(
        (json['scannedPages'] as List? ?? const []).whereType<String>(),
      ),
      base64Data: rawB64 != null && rawB64.isNotEmpty ? rawB64 : null,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is AiImageAttachment &&
          other.id == id &&
          other.path == path &&
          other.mimeType == mimeType &&
          other.name == name &&
          other.sizeBytes == sizeBytes &&
          other.base64Data == base64Data &&
          other.documentText == documentText &&
          other.documentUnits == documentUnits &&
          other.omittedCharacters == omittedCharacters &&
          listEquals(other.scannedPages, scannedPages);

  @override
  int get hashCode => Object.hash(
    id,
    path,
    mimeType,
    name,
    sizeBytes,
    base64Data,
    documentText,
    documentUnits,
    omittedCharacters,
    Object.hashAll(scannedPages),
  );
}

/// 模型可调用工具的声明描述。
@immutable
class AiToolSpec {
  const AiToolSpec({
    required this.name,
    required this.description,
    required this.parametersSchema,
  });

  final String name;
  final String description;
  final Map<String, dynamic> parametersSchema;

  Map<String, dynamic> toChatCompletionsJson() => {
    'type': 'function',
    'function': {
      'name': name,
      'description': description,
      'parameters': parametersSchema,
    },
  };

  Map<String, dynamic> toResponsesJson() => {
    'type': 'function',
    'name': name,
    'description': description,
    'parameters': parametersSchema,
  };
}

/// 模型单次发起的工具调用请求。
@immutable
class AiToolCall {
  const AiToolCall({
    required this.id,
    required this.name,
    required this.argumentsJson,
  });

  final String id;
  final String name;
  final String argumentsJson;

  Map<String, dynamic> decodeArguments() {
    final trimmed = argumentsJson.trim();
    if (trimmed.isEmpty) return const {};
    try {
      final decoded = jsonDecode(trimmed);
      if (decoded is Map<String, dynamic>) {
        return decoded;
      }
      if (decoded is Map) {
        return Map<String, dynamic>.from(decoded);
      }
    } on FormatException {
      return const {};
    }
    return const {};
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'argumentsJson': argumentsJson,
  };

  factory AiToolCall.fromJson(Map<String, dynamic> json) => AiToolCall(
    id: (json['id'] as String? ?? '').trim(),
    name: (json['name'] as String? ?? '').trim(),
    argumentsJson: json['argumentsJson'] as String? ?? '{}',
  );

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is AiToolCall &&
          other.id == id &&
          other.name == name &&
          other.argumentsJson == argumentsJson;

  @override
  int get hashCode => Object.hash(id, name, argumentsJson);
}

/// 工具执行回传结果。
@immutable
class AiToolResult {
  const AiToolResult({
    required this.callId,
    required this.name,
    required this.outputJson,
    this.isError = false,
  });

  final String callId;
  final String name;
  final String outputJson;
  final bool isError;

  Map<String, dynamic> toJson() => {
    'callId': callId,
    'name': name,
    'outputJson': outputJson,
    'isError': isError,
  };

  factory AiToolResult.fromJson(Map<String, dynamic> json) => AiToolResult(
    callId: (json['callId'] as String? ?? '').trim(),
    name: (json['name'] as String? ?? '').trim(),
    outputJson: json['outputJson'] as String? ?? '{}',
    isError: json['isError'] == true,
  );

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is AiToolResult &&
          other.callId == callId &&
          other.name == name &&
          other.outputJson == outputJson &&
          other.isError == isError;

  @override
  int get hashCode => Object.hash(callId, name, outputJson, isError);
}

/// 对话消息角色。
enum AiConversationRole {
  system,
  user,
  assistant,
  tool;

  static AiConversationRole fromWire(String? value) {
    for (final role in values) {
      if (role.name == value) return role;
    }
    return AiConversationRole.user;
  }
}

/// 发送给模型接口的多模态与工具调用对话消息。
@immutable
class AiConversationMessage {
  const AiConversationMessage({
    required this.role,
    this.text = '',
    this.attachments = const [],
    this.toolCalls = const [],
    this.toolCallId,
    this.toolName,
  });

  final AiConversationRole role;
  final String text;
  final List<AiImageAttachment> attachments;

  String get userContent => [
    if (text.isNotEmpty) text,
    for (final file in attachments.where((entry) => entry.isDocument))
      ('--- BEGIN ATTACHED FILE ${jsonEncode(file.name)} ---\n'
          '${file.documentText}\n'
          '--- END ATTACHED FILE ${jsonEncode(file.name)} ---'),
  ].join('\n\n');
  final List<AiToolCall> toolCalls;
  final String? toolCallId;
  final String? toolName;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is AiConversationMessage &&
          other.role == role &&
          other.text == text &&
          listEquals(other.attachments, attachments) &&
          listEquals(other.toolCalls, toolCalls) &&
          other.toolCallId == toolCallId &&
          other.toolName == toolName;

  @override
  int get hashCode => Object.hash(
    role,
    text,
    Object.hashAll(attachments),
    Object.hashAll(toolCalls),
    toolCallId,
    toolName,
  );
}

/// 流式对话增量事件。
sealed class AiStreamEvent {
  const AiStreamEvent();
}

final class AiTextDeltaEvent extends AiStreamEvent {
  const AiTextDeltaEvent(this.delta);

  final String delta;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is AiTextDeltaEvent && other.delta == delta;

  @override
  int get hashCode => delta.hashCode;

  @override
  String toString() => 'AiTextDeltaEvent($delta)';
}

final class AiReasoningDeltaEvent extends AiStreamEvent {
  const AiReasoningDeltaEvent(this.delta);

  final String delta;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is AiReasoningDeltaEvent && other.delta == delta;

  @override
  int get hashCode => delta.hashCode;

  @override
  String toString() => 'AiReasoningDeltaEvent($delta)';
}

final class AiToolCallsEvent extends AiStreamEvent {
  AiToolCallsEvent(List<AiToolCall> toolCalls)
    : toolCalls = List.unmodifiable(toolCalls);

  final List<AiToolCall> toolCalls;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is AiToolCallsEvent && listEquals(other.toolCalls, toolCalls);

  @override
  int get hashCode => Object.hashAll(toolCalls);

  @override
  String toString() => 'AiToolCallsEvent(${toolCalls.length})';
}

final class AiToolsUnavailableEvent extends AiStreamEvent {
  const AiToolsUnavailableEvent();
}

final class AiTurnCompleteEvent extends AiStreamEvent {
  const AiTurnCompleteEvent({this.responseId, this.finishReason});

  final String? responseId;
  final String? finishReason;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is AiTurnCompleteEvent &&
          other.responseId == responseId &&
          other.finishReason == finishReason;

  @override
  int get hashCode => Object.hash(responseId, finishReason);

  @override
  String toString() =>
      'AiTurnCompleteEvent(responseId: $responseId, finishReason: $finishReason)';
}
