import '../core/school_clock.dart';
import 'ai_assistant_models.dart';

Map<String, Object?>? aiP0ListCardData(
  AiHarnessCardKind kind,
  Map<String, dynamic> payload,
) {
  final collection = switch (kind) {
    AiHarnessCardKind.timetable => 'courses',
    AiHarnessCardKind.homework => 'tasks',
    _ => null,
  };
  if (collection == null) return null;
  final items = payload[collection];
  if (items is! List) return null;
  final requiredText = kind == AiHarnessCardKind.timetable
      ? const ['id', 'name', 'startTime', 'endTime']
      : const ['platformId', 'platformName', 'taskId', 'title', 'status'];
  if (items.any(
    (item) =>
        item is! Map<String, dynamic> ||
        requiredText.any((field) => item[field] is! String),
  )) {
    return null;
  }
  return freezeAiPayload(payload);
}

/// 数据结构损坏时只丢弃预制数据，保留行文本。
Map<String, Object?> decodeAiPresetData(AiHarnessCardKind kind, Object? raw) {
  if (raw is! Map<String, dynamic>) return const {};
  bool optionalText(Map item, List<String> keys) =>
      keys.every((key) => item[key] == null || item[key] is String);
  bool optionalInt(Map item, String key) =>
      item[key] == null || item[key] is int;
  bool itemsMatch(Object? items, bool Function(Map<String, dynamic>) match) =>
      items is List &&
      items.every((item) => item is Map<String, dynamic> && match(item));
  bool gradeRows(Map item) =>
      (item['courses'] == null ||
          itemsMatch(item['courses'], (row) => row['name'] is String)) &&
      optionalInt(item, 'totalCount');
  bool snapshot(Map item) =>
      item['rows'] is List &&
      optionalText(item, const ['fetchedAt']) &&
      (item['courses'] == null ? item['status'] != 'ok' : gradeRows(item));

  final valid = switch (kind) {
    AiHarnessCardKind.timetable =>
      optionalText(raw, const ['date']) &&
          optionalInt(raw, 'week') &&
          itemsMatch(
            raw['courses'],
            (row) =>
                optionalText(row, const [
                  'courseId',
                  'teacher',
                  'location',
                  'teachingWeeks',
                ]) &&
                optionalInt(row, 'dayOfWeek'),
          ),
    AiHarnessCardKind.homework =>
      optionalInt(raw, 'totalCount') &&
          itemsMatch(
            raw['tasks'],
            (row) => optionalText(row, const ['deadline', 'courseId']),
          ),
    AiHarnessCardKind.grades =>
      (raw.containsKey('courses') && gradeRows(raw)) &&
          raw['semesterFilter'] is String &&
          (raw['semesters'] == null ||
              itemsMatch(
                raw['semesters'],
                (term) =>
                    term['id'] is String &&
                    term['name'] is String &&
                    snapshot(term),
              )) &&
          (raw['allGrades'] == null ||
              (raw['allGrades'] is Map && snapshot(raw['allGrades'] as Map))),
    _ => false,
  };
  if (!valid) return const {};
  return switch (kind) {
    AiHarnessCardKind.timetable ||
    AiHarnessCardKind.homework => aiP0ListCardData(kind, raw) ?? const {},
    _ => freezeAiPayload(raw),
  };
}

Map<String, Object?> freezeAiPayload(Map<String, dynamic> payload) =>
    Map.unmodifiable({
      for (final entry in payload.entries) entry.key: _freeze(entry.value),
    });

Object? _freeze(Object? value) => switch (value) {
  Map<String, dynamic>() => freezeAiPayload(value),
  List() => List<Object?>.unmodifiable(value.map(_freeze)),
  _ => value,
};

/// 用学校墙钟筛选尚未开始的课程，忽略未配置时间的课节。
String? aiNextCourseId(
  List<Map<String, Object?>> courses,
  DateTime now, {
  bool futureDay = false,
}) {
  final wall = shanghaiTime(now);
  final minutes = futureDay ? -1 : wall.hour * 60 + wall.minute;
  var best = 1440;
  String? id;
  for (final course in courses) {
    if (course case {
      'id': final String courseId,
      'startTime': final String time,
    }) {
      final parts = time.split(':');
      if (parts.length != 2) continue;
      final hour = int.tryParse(parts.first);
      final minute = int.tryParse(parts.last);
      if (hour == null ||
          hour < 0 ||
          hour > 23 ||
          minute == null ||
          minute < 0 ||
          minute > 59) {
        continue;
      }
      final start = hour * 60 + minute;
      if (start <= minutes || start >= best) continue;
      best = start;
      id = courseId;
    }
  }
  return id;
}

bool aiGradeSemesterAllowed(AiHarnessCard card, String semester) {
  if (semester.isEmpty) return true;
  final terms = card.data['semesters'];
  return terms is List &&
      terms.any((term) => term is Map && term['id'] == semester);
}

AiHarnessCard? aiGradeCardForSemester(AiHarnessCard card, String semester) {
  final terms = card.data['semesters'];
  final snapshot = semester.isEmpty
      ? card.data['allGrades']
      : terms is List
      ? terms
            .whereType<Map<String, Object?>>()
            .where((term) => term['id'] == semester)
            .firstOrNull
      : null;
  if (snapshot is! Map<String, Object?> || snapshot['rows'] is! List) {
    return null;
  }
  return AiHarnessCard(
    cardId: card.cardId,
    kind: card.kind,
    accountScope: card.accountScope,
    fetchedAt: DateTime.tryParse(snapshot['fetchedAt'] as String? ?? ''),
    stale: snapshot['fromCache'] == true,
    rows: List<String>.unmodifiable(
      (snapshot['rows'] as List).whereType<String>(),
    ),
    data: Map.unmodifiable({
      ...card.data,
      for (final key in ['averageGpa', 'courses', 'totalCount'])
        key: snapshot[key],
      'semesterFilter': semester,
    }),
  );
}

String sanitizeAiGradeSemester(String value) {
  final cleaned = value
      .replaceAll(RegExp(r'[\x00-\x1f\x7f-\x9f\u2028\u2029]'), '')
      .trim();
  return String.fromCharCodes(cleaned.runes.take(64));
}

String? aiGradeSelectionContext(
  Iterable<AiChatTurnMessage> messages, {
  String? account,
}) {
  AiChatTurnMessage? latest;
  for (final message in messages) {
    if (message.gradeSelections.keys.any(
          (id) => message.cards.whereType<AiHarnessCard>().any(
            (card) =>
                card.cardId == id &&
                card.kind == AiHarnessCardKind.grades &&
                card.accountScope == account,
          ),
        ) &&
        message.gradeSelectionRevision >=
            (latest?.gradeSelectionRevision ?? 0)) {
      latest = message;
    }
  }
  if (latest == null) return null;
  final activeIds = latest.cards
      .whereType<AiHarnessCard>()
      .where(
        (card) =>
            card.kind == AiHarnessCardKind.grades &&
            card.accountScope == account,
      )
      .map((card) => card.cardId)
      .toSet();
  return sanitizeAiGradeSemester(
    latest.gradeSelections.entries
        .lastWhere((entry) => activeIds.contains(entry.key))
        .value,
  );
}
