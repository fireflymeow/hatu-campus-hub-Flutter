import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:hatucampushub/data/schedule/schedule_import_parser.dart';
import 'package:hatucampushub/data/schedule/schedule_models.dart';

final today = DateTime.utc(2026, 9, 28);

void main() {
  List<ScheduleTask> parse(String raw) {
    var n = 0;
    return parseImportedSchedules(raw, today, newId: () => 't_${n++}');
  }

  ScheduleTask parseFields(Map<String, Object?> fields) =>
      parse(jsonEncode({'title': 'x', 'date': '2026-09-28', ...fields})).single;

  test('标准数组顺序和所有导入字段', () {
    final tasks = parse(
      '[{"title":"交英语作文","date":"2026-10-28","time":"20:00","quadrant":"重要紧急","note":"写到第三单元","category":"作业","courseName":"大学英语","reminderMinutes":15},{"title":"复习","date":"2026-09-29","repeat":"每周","reminderMinutes":0}]',
    );
    final t = tasks.first;
    expect(
      [
        t.id,
        t.title,
        dayText(t.date!),
        t.time,
        t.quadrant,
        t.note,
        t.category,
        t.courseName,
        t.reminderMinutes,
        t.repeat,
      ],
      [
        't_0',
        '交英语作文',
        '2026-10-28',
        '20:00',
        Quadrant.importantUrgent,
        '写到第三单元',
        '作业',
        '大学英语',
        15,
        null,
      ],
    );
    expect(t.createdAt, greaterThan(0));
    final second = tasks.last;
    expect(
      [
        second.id,
        dayText(second.date!),
        second.repeat!.kind,
        second.reminderMinutes,
        second.quadrant,
        second.createdAt,
      ],
      [
        't_1',
        '2026-09-29',
        RepeatKind.weekly,
        0,
        Quadrant.important,
        t.createdAt,
      ],
    );
  });

  test('无日期、空日期与非法日期均落入未安排收集箱并清空重复与提醒', () {
    final tasks = parse(
      '[{"title":"缺日期","repeat":"每周","reminderMinutes":15,"isCountdown":true},'
      '{"title":"null日期","date":null,"time":"10:00","reminderMinutes":5},'
      '{"title":"空串日期","date":"","repeat":"每天"},'
      '{"title":"字符null","date":"null"},'
      '{"title":"非法日期","date":"2026-02-30","time":"10:00","repeat":"每周","reminderMinutes":30}]',
    );
    expect(tasks, hasLength(5));
    for (final item in tasks) {
      expect(item.when, const ScheduleUnscheduled());
      expect(item.isUnscheduled, isTrue);
      expect(item.date, isNull);
      expect(item.time, isNull);
      expect(item.repeat, isNull);
      expect(item.reminderMinutes, isNull);
      expect(item.isCountdown, isFalse);
    }
  });

  test('围栏说明与字符串内花括号', () {
    final t = parse(
      '好的 ```json [{"title":"开}班会","date":"2026-09-28","time":"18:00","quadrant":"紧急","reminderMinutes":30}] ``` 完毕',
    ).single;
    expect(
      [t.title, t.time, t.quadrant, t.reminderMinutes],
      ['开}班会', '18:00', Quadrant.urgent, 30],
    );
  });

  test('象限变体', () {
    for (final pair in [
      ('重要紧急', Quadrant.importantUrgent),
      ('重要且紧急', Quadrant.importantUrgent),
      ('重要', Quadrant.important),
      ('1', Quadrant.importantUrgent),
      ('紧急', Quadrant.urgent),
      ('随手写的', Quadrant.important),
      ('不重要不紧急', Quadrant.neither),
    ]) {
      expect(parseFields({'quadrant': pair.$1}).quadrant, pair.$2);
    }
  });

  test('重复变体及星期集合', () {
    for (final (index, s) in ['每天', '每周', '每两周', '每月', '每年'].indexed) {
      expect(parseFields({'repeat': s}).repeat!.kind, RepeatKind.values[index]);
    }
    expect(parseFields({'repeat': '每周一三五'}).repeat!.weekdays, {1, 3, 5});
    for (final s in [null, 'null', '']) {
      expect(parseFields({'repeat': s}).repeat, isNull);
    }
    expect(parseFields({}).repeat, isNull);
  });

  test('提醒缺失、空与边界', () {
    expect(parseFields({}).reminderMinutes, 0);
    for (final pair in [
      (null, null),
      (15, 15),
      (-5, 0),
      (99999, 1440),
      ('30', 30),
    ]) {
      expect(
        parseFields({'reminderMinutes': pair.$1}).reminderMinutes,
        pair.$2,
      );
    }
  });

  test('坏对象逐条跳过与宽松时钟', () {
    final ts = parse(
      '[{},{"title":"九点课","date":"2026-09-28","time":"9点"},{"title":"九点零五","date":"2026-09-28","time":"9:5"},{"title":"全天自习","date":"2026-09-28","time":"全天"},"不是对象"]',
    );
    expect(ts.map((t) => t.time), ['09:00', '09:05', null]);
    expect(ts.first.date, today);
    expect(ts.first.category, '其他');
  });

  test('错位的数组尾仍可恢复完整对象', () {
    expect(parse('[{"title":"交作业"},{"title":"买牛奶"]}').map((t) => t.title), [
      '交作业',
      '买牛奶',
    ]);
  });

  test('单对象', () {
    final item = parse('{"title":"开班会"}').single;
    expect(item.title, '开班会');
    expect(item.isUnscheduled, isTrue);
  });

  test('非 JSON 与截断对象', () {
    for (final raw in [
      '今天没什么要记的',
      '',
      '{broken json',
      '[]',
      '前缀 [ 不是数组 ] 后缀',
    ]) {
      expect(parse(raw), isEmpty);
    }
  });
}
