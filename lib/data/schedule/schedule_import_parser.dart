import 'dart:convert';
import 'dart:math';

import 'schedule_models.dart';

Iterable<Map<String, dynamic>> _objects(String raw) sync* {
  var depth = 0, start = 0, quoted = false, escaped = false;
  for (var i = 0; i < raw.length; i++) {
    final c = raw[i];
    if (quoted) {
      if (escaped) {
        escaped = false;
      } else if (c == r'\') {
        escaped = true;
      } else if (c == '"') {
        quoted = false;
      }
    } else if (c == '"') {
      quoted = true;
    } else if (c == '{') {
      if (depth++ == 0) start = i;
    } else if (c == '}' && depth > 0 && --depth == 0) {
      final body = raw.substring(start, i + 1);
      for (final candidate in [body, body.replaceAll(RegExp(r'[\[\]]'), '')]) {
        try {
          yield jsonDecode(candidate) as Map<String, dynamic>;
          break;
        } on FormatException {
          continue;
        }
      }
    }
  }
}

String? _clock(String value) {
  if (value.isEmpty || value == 'null' || value.contains('全天')) return null;
  final parts = value
      .replaceAll(RegExp('[：点]'), ':')
      .replaceAll(RegExp('[^0-9:]'), '')
      .split(':')
      .where((p) => p.isNotEmpty);
  final hour = int.tryParse(parts.firstOrNull ?? '');
  final minute = int.tryParse(parts.skip(1).firstOrNull ?? '') ?? 0;
  return '${(hour ?? 0).clamp(0, 23).toString().padLeft(2, '0')}:${(hour == null ? 0 : minute).clamp(0, 59).toString().padLeft(2, '0')}';
}

Quadrant _quadrant(String value) {
  const exact = {
    'IMPORTANT_URGENT': Quadrant.importantUrgent,
    '1': Quadrant.importantUrgent,
    '一': Quadrant.importantUrgent,
    'URGENT': Quadrant.urgent,
    '紧急不重要': Quadrant.urgent,
    '3': Quadrant.urgent,
    '三': Quadrant.urgent,
    'NEITHER': Quadrant.neither,
    '4': Quadrant.neither,
    '四': Quadrant.neither,
  };
  if (exact.containsKey(value)) return exact[value]!;
  if (value.contains('不重要') && value.contains('不紧急')) return Quadrant.neither;
  if (!value.contains('不') && value.contains('紧急')) {
    return value.contains('重要') ? Quadrant.importantUrgent : Quadrant.urgent;
  }
  return Quadrant.important;
}

RepeatRule? _repeat(String value) {
  const names = {
    '每天': RepeatKind.daily,
    '每日': RepeatKind.daily,
    '每周': RepeatKind.weekly,
    '隔周': RepeatKind.biweekly,
    '每两周': RepeatKind.biweekly,
    '每月': RepeatKind.monthly,
    '每年': RepeatKind.yearly,
  };
  final kind =
      names[value] ??
      RepeatKind.values
          .where((k) => k.name == value || k.name.toUpperCase() == value)
          .firstOrNull;
  if (kind != null) return RepeatRule(kind);
  if (!value.contains('周') && !value.contains('星期')) return null;
  final days = <int>{};
  for (final c in value.replaceAll('天', '日').split('')) {
    final day = int.tryParse(c) ?? '一二三四五六日'.indexOf(c) + 1;
    if (day >= 1 && day <= 7) days.add(day);
  }
  return days.isEmpty ? null : RepeatRule(RepeatKind.weekly, days);
}

final _random = Random.secure();

List<ScheduleTask> parseImportedSchedules(
  String raw,
  DateTime now, {
  String Function()? newId,
}) {
  final tasks = <ScheduleTask>[];
  for (final j in _objects(raw)) {
    String field(String key) => (j[key] ?? '').toString().trim();
    final title = field('title');
    if (title.isEmpty) continue;

    final rawDate = field('date');
    ScheduleWhen when = const ScheduleUnscheduled();
    if (rawDate.isNotEmpty && rawDate != 'null') {
      try {
        when = ScheduleOnDay(parseDay(rawDate), time: _clock(field('time')));
      } on FormatException {
        when = const ScheduleUnscheduled();
      }
    }

    final unscheduled = when is ScheduleUnscheduled;
    final repeat = unscheduled ? null : _repeat(field('repeat'));
    final minutes = j['reminderMinutes'];
    final int? reminderMinutes;
    if (unscheduled) {
      reminderMinutes = null;
    } else if (minutes == null && j.containsKey('reminderMinutes')) {
      reminderMinutes = null;
    } else {
      reminderMinutes =
          (minutes is num
                  ? minutes.toInt()
                  : int.tryParse(field('reminderMinutes')) ?? 0)
              .clamp(0, 1440);
    }

    tasks.add(
      ScheduleTask(
        id:
            newId?.call() ??
            '${now.microsecondsSinceEpoch}-${_random.nextInt(1 << 30)}-${tasks.length}',
        title: title.substring(0, min(title.length, 60)),
        when: when,
        quadrant: _quadrant(field('quadrant')),
        note: field('note'),
        courseName: field('courseName'),
        category: field('category').isEmpty ? '其他' : field('category'),
        repeat: repeat,
        isCountdown: !unscheduled && repeat == null && j['isCountdown'] == true,
        createdAt: now.millisecondsSinceEpoch,
        reminderMinutes: reminderMinutes,
      ),
    );
  }
  return tasks;
}
