import 'dart:convert';
import 'dart:typed_data';

import 'package:pointycastle/digests/sha256.dart';

import '../schedule/schedule_models.dart';

const _hexDigits = '0123456789abcdef';

String? _lastAccount;
String? _lastAccountKey;

String reminderAccountKey(String account) {
  if (_lastAccount == account && _lastAccountKey != null) {
    return _lastAccountKey!;
  }
  final key = _digest(account, 32);
  _lastAccount = account;
  _lastAccountKey = key;
  return key;
}

/// 统一派生日程提醒归属 key（64 位十六进制）：
/// - 访客基于 `reminderRevisionKey` 隔离，避免对空串取哈希或出现空 key；
/// - 登录账号沿用 `reminderAccountKey(account)`，与课程提醒及聚焦校验一致。
String scheduleReminderOwnerKey(ScheduleOwner owner) => switch (owner) {
  GuestScheduleOwner(:final reminderRevisionKey) => reminderAccountKey(
    reminderRevisionKey,
  ),
  AccountScheduleOwner(:final account) => reminderAccountKey(account),
};

/// 编码作业覆盖层的安全闹钟/通知 `taskId`（纯 ASCII，不含 `\u0000`，避免 Android XML 序列化异常）。
String homeworkReminderTaskId(String pluginId, String taskId) {
  final normalizedPluginId = pluginId.trim();
  final normalizedTaskId = taskId.trim();
  if (normalizedPluginId.isEmpty || normalizedTaskId.isEmpty) {
    throw const FormatException('Invalid homework reminder id');
  }
  return 'hw:${Uri.encodeComponent(normalizedPluginId)}:${Uri.encodeComponent(normalizedTaskId)}';
}

({String pluginId, String taskId})? parseHomeworkReminderTaskId(
  String rawTaskId,
) {
  if (!rawTaskId.startsWith('hw:')) return null;
  final parts = rawTaskId.split(':');
  if (parts.length != 3 || parts[1].isEmpty || parts[2].isEmpty) {
    return null;
  }
  try {
    final pluginId = Uri.decodeComponent(parts[1]).trim();
    final taskId = Uri.decodeComponent(parts[2]).trim();
    if (pluginId.isEmpty || taskId.isEmpty) return null;
    return (pluginId: pluginId, taskId: taskId);
  } on ArgumentError {
    return null;
  }
}

String reminderOccurrenceKey(Iterable<Object> parts) =>
    _digest(parts.join('\u0000'), 16);

String _digest(String input, int bytes) {
  final hash = SHA256Digest().process(utf8.encode(input));
  final codes = Uint8List(bytes * 2);
  for (var i = 0; i < bytes; i++) {
    final byte = hash[i];
    codes[i * 2] = _hexDigits.codeUnitAt(byte >> 4);
    codes[i * 2 + 1] = _hexDigits.codeUnitAt(byte & 0x0f);
  }
  return String.fromCharCodes(codes);
}
