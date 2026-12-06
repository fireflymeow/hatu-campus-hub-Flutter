import '../core/school_clock.dart';
import 'schedule_models.dart';

enum QuickTokenKind { date, time, category, course, quadrant }

class QuickParsedToken {
  const QuickParsedToken({
    required this.kind,
    required this.label,
    required this.matchedText,
  });

  final QuickTokenKind kind;
  final String label;
  final String matchedText;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is QuickParsedToken &&
          kind == other.kind &&
          label == other.label &&
          matchedText == other.matchedText;

  @override
  int get hashCode => Object.hash(QuickParsedToken, kind, label, matchedText);
}

class QuickScheduleDraft {
  const QuickScheduleDraft({
    required this.title,
    this.when,
    this.category,
    this.courseName,
    this.quadrant,
    this.note = '',
    this.tokens = const [],
  });

  final String title;
  final ScheduleWhen? when;
  final String? category;
  final String? courseName;
  final Quadrant? quadrant;
  final String note;
  final List<QuickParsedToken> tokens;
}

const _weekdayMap = <String, int>{
  '一': DateTime.monday,
  '二': DateTime.tuesday,
  '三': DateTime.wednesday,
  '四': DateTime.thursday,
  '五': DateTime.friday,
  '六': DateTime.saturday,
  '日': DateTime.sunday,
  '天': DateTime.sunday,
};

const _chineseDigitMap = <String, int>{
  '零': 0,
  '〇': 0,
  '一': 1,
  '二': 2,
  '两': 2,
  '三': 3,
  '四': 4,
  '五': 5,
  '六': 6,
  '七': 7,
  '八': 8,
  '九': 9,
};

const _examCategoryKeywords = <String>[
  '期末',
  '期中',
  '四级',
  '六级',
  '考试',
  '答辩',
  '补考',
  '重修',
];

final _quadrantPattern = RegExp(
  r'[!！]{2}|[!！](?:重要(?:[且又而]?紧急|不紧急)?|紧急(?:不重要)?|不重要(?:不紧急)?)',
);
final _hashtagPattern = RegExp(r'[#＃]([^\s#＃!！@＠，,。；;：:]+)');
final _atCoursePattern = RegExp(r'[@＠]([^\s#＃!！@＠，,。；;：:]+)');
final _fullDatePattern = RegExp(
  r'(?<!\d)(\d{4})[-/.年](\d{1,2})[-/.月](\d{1,2})[日号]?(?!\d)',
);
final _monthDayPattern = RegExp(r'(?<!\d)(\d{1,2})月(\d{1,2})[日号](?!\d)');
final _weekdayPattern = RegExp(r'(下下周|下周|下星期|本周|这周|这星期|周|星期)([一二三四五六日天])');
final _relativeDayPattern = RegExp(r'大后天|后天|明天|明日|今天|今日');
final _unscheduledPattern = RegExp(r'待定|未安排|收集箱');
final _timePattern = RegExp(
  r'(凌晨|早上|早|上午|中午|下午|傍晚|晚上|夜里|今晚|今早|明早|明晚)?\s*'
  r'(?:(?<!\d)(\d{1,2}|[零〇一二两三四五六七八九十]+)\s*[:：]\s*(\d{1,2})(?!\d)'
  r'|(?<!\d)(\d{1,2}|[零〇一二两三四五六七八九十]+)\s*[点时]\s*(半|一刻|三刻|\d{1,2}分?|[零〇一二两三四五六七八九十]+分?)?(?!\d))',
);
final _standalonePeriodPattern = RegExp(r'明早|明晚|今早|今晚');
final _nonTimeAfterUnitPattern = RegExp(r'^(?:点|儿|东西|想法|建议|要求|意见|说明)');
final _noticeCuePattern = RegExp(r'截止|截至|前|于|时间|日期|开始');
final _noticeSentenceBoundary = RegExp(r'[\r\n。；;]');

bool _hasConsumed(List<bool> consumed, int start, int end) {
  for (var i = start; i < end; i++) {
    if (consumed[i]) return true;
  }
  return false;
}

void _markConsumed(List<bool> consumed, int start, int end) {
  for (var i = start; i < end; i++) {
    consumed[i] = true;
  }
}

int? _parseFlexibleNumber(String raw) {
  final text = raw.trim();
  if (text.isEmpty) return null;
  final digits = int.tryParse(text);
  if (digits != null) return digits;
  if (text.length == 1) {
    if (text == '十') return 10;
    return _chineseDigitMap[text];
  }
  final cleaned = text.startsWith('零') || text.startsWith('〇')
      ? text.substring(1)
      : text;
  if (cleaned.length == 1 && cleaned != '十') {
    return _chineseDigitMap[cleaned];
  }
  final tenIdx = cleaned.indexOf('十');
  if (tenIdx < 0) return null;
  final tens = tenIdx == 0 ? 1 : _chineseDigitMap[cleaned.substring(0, tenIdx)];
  if (tens == null) return null;
  final onesText = cleaned.substring(tenIdx + 1);
  final ones = onesText.isEmpty ? 0 : _chineseDigitMap[onesText];
  if (ones == null) return null;
  return tens * 10 + ones;
}

DateTime? _validCalendarDate(int year, int month, int day) {
  if (month < 1 || month > 12 || day < 1 || day > 31) return null;
  final date = DateTime.utc(year, month, day);
  if (date.year != year || date.month != month || date.day != day) return null;
  return date;
}

String _formatClock(int hour, int minute) =>
    '${hour.toString().padLeft(2, '0')}:${minute.toString().padLeft(2, '0')}';

String _quadrantLabel(Quadrant quadrant) => switch (quadrant) {
  Quadrant.importantUrgent => '重要紧急',
  Quadrant.important => '重要',
  Quadrant.urgent => '紧急',
  Quadrant.neither => '不重要',
};

String _stripConsumedText(String input, List<bool> consumed) {
  final buf = StringBuffer();
  var prevSkipped = false;
  for (var i = 0; i < input.length; i++) {
    if (consumed[i]) {
      prevSkipped = true;
      continue;
    }
    if (prevSkipped && buf.isNotEmpty) {
      final current = input[i];
      if (!_isPunctOrSpace(current)) {
        final built = buf.toString();
        if (!built.endsWith(' ') &&
            _isAsciiWordChar(built.codeUnitAt(built.length - 1)) &&
            _isAsciiWordChar(current.codeUnitAt(0))) {
          buf.write(' ');
        }
      }
    }
    prevSkipped = false;
    buf.write(input[i]);
  }
  var cleaned = buf.toString().replaceAll(RegExp(r'\s+'), ' ').trim();
  cleaned = cleaned.replaceAll(RegExp(r'^[，,、；;：:\s]+'), '');
  cleaned = cleaned.replaceAll(RegExp(r'[，,、；;：:\s]+$'), '');
  cleaned = cleaned.trim();
  return cleaned.isEmpty ? input.trim() : cleaned;
}

bool _isPunctOrSpace(String ch) => RegExp(r'[\s，,。；;：:、!！?？]').hasMatch(ch);

bool _isAsciiWordChar(int code) =>
    (code >= 0x30 && code <= 0x39) ||
    (code >= 0x41 && code <= 0x5A) ||
    (code >= 0x61 && code <= 0x7A);

QuickScheduleDraft parseQuickScheduleInput(
  String input, {
  required DateTime now,
  List<String> courseNames = const [],
  List<String> categories = const [],
}) {
  final raw = input.trim();
  if (raw.isEmpty) {
    return const QuickScheduleDraft(title: '');
  }

  final localNow = shanghaiTime(now);
  final today = calendarDay(localNow);
  final consumed = List<bool>.filled(input.length, false);
  final tokens = <QuickParsedToken>[];

  Quadrant? quadrant;
  String? category;
  String? courseName;
  DateTime? resolvedDate;
  var isUnscheduled = false;
  String? resolvedTime;

  // 1. 象限标记 !重要紧急 / !! / !重要 / !紧急 / !不重要
  for (final m in _quadrantPattern.allMatches(input)) {
    if (_hasConsumed(consumed, m.start, m.end)) continue;
    final text = m.group(0)!;
    final parsed = switch (text) {
      '!!' || '！！' => Quadrant.importantUrgent,
      _ when text.contains('不重要') => Quadrant.neither,
      _ when text.contains('紧急') && text.contains('重要') =>
        Quadrant.importantUrgent,
      _ when text.contains('紧急') => Quadrant.urgent,
      _ => Quadrant.important,
    };
    quadrant ??= parsed;
    _markConsumed(consumed, m.start, m.end);
    tokens.add(
      QuickParsedToken(
        kind: QuickTokenKind.quadrant,
        label: _quadrantLabel(parsed),
        matchedText: text,
      ),
    );
  }

  // 2. 分类标签 #名称（匹配内置与自定义列表，最长优先）
  final allCategories = <String>{
    ...builtInCategories,
    for (final c in categories)
      if (c.trim().isNotEmpty) c.trim(),
  }.toList()..sort((a, b) => b.length.compareTo(a.length));
  for (final m in _hashtagPattern.allMatches(input)) {
    if (_hasConsumed(consumed, m.start, m.end)) continue;
    final afterHash = input.substring(m.start + 1);
    String? matchedCategory;
    var matchEnd = m.end;
    for (final candidate in allCategories) {
      if (afterHash.toLowerCase().startsWith(candidate.toLowerCase())) {
        matchedCategory = candidate;
        matchEnd = m.start + 1 + candidate.length;
        break;
      }
    }
    if (matchedCategory == null) {
      final fallbackTag = m.group(1)!.trim();
      if (fallbackTag.isNotEmpty &&
          fallbackTag.length <= 12 &&
          !RegExp(r'^\d+$').hasMatch(fallbackTag)) {
        matchedCategory = fallbackTag;
        matchEnd = m.end;
      }
    }
    if (matchedCategory != null) {
      category ??= matchedCategory;
      _markConsumed(consumed, m.start, matchEnd);
      tokens.add(
        QuickParsedToken(
          kind: QuickTokenKind.category,
          label: matchedCategory,
          matchedText: input.substring(m.start, matchEnd),
        ),
      );
    }
  }

  // 3. 课程标记 @名称 或正文最长匹配
  final sortedCourses = {
    for (final c in courseNames)
      if (c.trim().isNotEmpty) c.trim(),
  }.toList()..sort((a, b) => b.length.compareTo(a.length));
  for (final m in _atCoursePattern.allMatches(input)) {
    if (_hasConsumed(consumed, m.start, m.end)) continue;
    final afterAt = input.substring(m.start + 1);
    String? matchedCourse;
    var endOffset = m.end;
    for (final c in sortedCourses) {
      if (afterAt.toLowerCase().startsWith(c.toLowerCase())) {
        matchedCourse = c;
        endOffset = m.start + 1 + c.length;
        break;
      }
    }
    matchedCourse ??= m.group(1)!.trim();
    if (matchedCourse.isNotEmpty) {
      courseName ??= matchedCourse;
      _markConsumed(consumed, m.start, endOffset);
      tokens.add(
        QuickParsedToken(
          kind: QuickTokenKind.course,
          label: matchedCourse,
          matchedText: input.substring(m.start, endOffset),
        ),
      );
    }
  }
  if (courseName == null && sortedCourses.isNotEmpty) {
    final lowerInput = input.toLowerCase();
    for (final c in sortedCourses) {
      final idx = lowerInput.indexOf(c.toLowerCase());
      if (idx >= 0 && !_hasConsumed(consumed, idx, idx + c.length)) {
        courseName = c;
        tokens.add(
          QuickParsedToken(
            kind: QuickTokenKind.course,
            label: c,
            matchedText: input.substring(idx, idx + c.length),
          ),
        );
        break;
      }
    }
  }

  // 4. 日期识别（待定 / 完整日期 / M月D日 / 周几 / 相对日期）
  for (final m in _unscheduledPattern.allMatches(input)) {
    if (_hasConsumed(consumed, m.start, m.end)) continue;
    isUnscheduled = true;
    _markConsumed(consumed, m.start, m.end);
    tokens.add(
      QuickParsedToken(
        kind: QuickTokenKind.date,
        label: '待定',
        matchedText: m.group(0)!,
      ),
    );
    break;
  }

  if (!isUnscheduled) {
    for (final m in _fullDatePattern.allMatches(input)) {
      if (_hasConsumed(consumed, m.start, m.end)) continue;
      final year = int.tryParse(m.group(1)!);
      final month = int.tryParse(m.group(2)!);
      final day = int.tryParse(m.group(3)!);
      if (year != null && month != null && day != null) {
        final parsed = _validCalendarDate(year, month, day);
        if (parsed != null) {
          resolvedDate = parsed;
          _markConsumed(consumed, m.start, m.end);
          tokens.add(
            QuickParsedToken(
              kind: QuickTokenKind.date,
              label: dayText(parsed),
              matchedText: m.group(0)!,
            ),
          );
          break;
        }
      }
    }
  }

  if (!isUnscheduled && resolvedDate == null) {
    for (final m in _monthDayPattern.allMatches(input)) {
      if (_hasConsumed(consumed, m.start, m.end)) continue;
      final month = int.tryParse(m.group(1)!);
      final day = int.tryParse(m.group(2)!);
      if (month != null && day != null) {
        final year = (localNow.month >= 11 && month <= 2)
            ? localNow.year + 1
            : localNow.year;
        final parsed = _validCalendarDate(year, month, day);
        if (parsed != null) {
          resolvedDate = parsed;
          _markConsumed(consumed, m.start, m.end);
          tokens.add(
            QuickParsedToken(
              kind: QuickTokenKind.date,
              label: dayText(parsed),
              matchedText: m.group(0)!,
            ),
          );
          break;
        }
      }
    }
  }

  if (!isUnscheduled && resolvedDate == null) {
    for (final m in _weekdayPattern.allMatches(input)) {
      if (_hasConsumed(consumed, m.start, m.end)) continue;
      final prefix = m.group(1)!;
      final targetWeekday = _weekdayMap[m.group(2)!];
      if (targetWeekday == null) continue;
      final monday = today.subtract(Duration(days: today.weekday - 1));
      final DateTime parsed;
      if (prefix == '下下周') {
        parsed = monday.add(Duration(days: 14 + targetWeekday - 1));
      } else if (prefix.startsWith('下')) {
        parsed = monday.add(Duration(days: 7 + targetWeekday - 1));
      } else if (prefix.startsWith('本') || prefix.startsWith('这')) {
        parsed = monday.add(Duration(days: targetWeekday - 1));
      } else {
        final delta = targetWeekday >= today.weekday
            ? targetWeekday - today.weekday
            : 7 + targetWeekday - today.weekday;
        parsed = today.add(Duration(days: delta));
      }
      resolvedDate = parsed;
      _markConsumed(consumed, m.start, m.end);
      tokens.add(
        QuickParsedToken(
          kind: QuickTokenKind.date,
          label: dayText(parsed),
          matchedText: m.group(0)!,
        ),
      );
      break;
    }
  }

  if (!isUnscheduled && resolvedDate == null) {
    for (final m in _relativeDayPattern.allMatches(input)) {
      if (_hasConsumed(consumed, m.start, m.end)) continue;
      final word = m.group(0)!;
      final offset = switch (word) {
        '大后天' => 3,
        '后天' => 2,
        '明天' || '明日' => 1,
        _ => 0,
      };
      resolvedDate = today.add(Duration(days: offset));
      _markConsumed(consumed, m.start, m.end);
      tokens.add(
        QuickParsedToken(
          kind: QuickTokenKind.date,
          label: dayText(resolvedDate),
          matchedText: word,
        ),
      );
      break;
    }
  }

  // 5. 时刻识别（含中文数字及明早/今晚等时段前缀）
  for (final m in _timePattern.allMatches(input)) {
    if (_hasConsumed(consumed, m.start, m.end)) continue;
    final period = m.group(1);
    final isColon = m.group(2) != null;
    final hourRaw = isColon ? m.group(2)! : m.group(4)!;
    final minuteRaw = isColon ? m.group(3)! : m.group(5);

    if (!isColon && period == null && minuteRaw == null) {
      final trailing = input.substring(m.end);
      if ((hourRaw == '一' || hourRaw == '两') &&
          _nonTimeAfterUnitPattern.hasMatch(trailing)) {
        continue;
      }
    }

    var hour = _parseFlexibleNumber(hourRaw);
    if (hour == null || hour < 0 || hour > 23) continue;

    int minute = 0;
    if (minuteRaw != null && minuteRaw.isNotEmpty) {
      if (minuteRaw == '半') {
        minute = 30;
      } else if (minuteRaw == '一刻') {
        minute = 15;
      } else if (minuteRaw == '三刻') {
        minute = 45;
      } else {
        final cleanedMin = minuteRaw.endsWith('分')
            ? minuteRaw.substring(0, minuteRaw.length - 1)
            : minuteRaw;
        final parsedMin = _parseFlexibleNumber(cleanedMin);
        if (parsedMin == null || parsedMin < 0 || parsedMin > 59) continue;
        minute = parsedMin;
      }
    }

    if (period != null) {
      if ((period == '下午' ||
              period == '傍晚' ||
              period == '晚上' ||
              period == '夜里' ||
              period == '今晚' ||
              period == '明晚') &&
          hour >= 1 &&
          hour <= 11) {
        hour += 12;
      } else if (period == '中午' && hour >= 1 && hour <= 10) {
        hour += 12;
      } else if (period == '凌晨' && hour == 12) {
        hour = 0;
      }
      if (!isUnscheduled && resolvedDate == null) {
        if (period == '明早' || period == '明晚') {
          resolvedDate = today.add(const Duration(days: 1));
          tokens.add(
            QuickParsedToken(
              kind: QuickTokenKind.date,
              label: dayText(resolvedDate),
              matchedText: period,
            ),
          );
        } else if (period == '今早' || period == '今晚') {
          resolvedDate = today;
          tokens.add(
            QuickParsedToken(
              kind: QuickTokenKind.date,
              label: dayText(resolvedDate),
              matchedText: period,
            ),
          );
        }
      }
    }

    final formatted = _formatClock(hour, minute);
    resolvedTime = formatted;
    _markConsumed(consumed, m.start, m.end);
    tokens.add(
      QuickParsedToken(
        kind: QuickTokenKind.time,
        label: formatted,
        matchedText: m.group(0)!,
      ),
    );
    break;
  }

  // 若未命中数字时刻，单独识别 明早/明晚/今早/今晚 并赋予合理默认时刻（早 08:00 / 晚 19:00）。
  if (resolvedTime == null) {
    for (final m in _standalonePeriodPattern.allMatches(input)) {
      if (_hasConsumed(consumed, m.start, m.end)) continue;
      final word = m.group(0)!;
      if (!isUnscheduled && resolvedDate == null) {
        resolvedDate = word.startsWith('明')
            ? today.add(const Duration(days: 1))
            : today;
        tokens.add(
          QuickParsedToken(
            kind: QuickTokenKind.date,
            label: dayText(resolvedDate),
            matchedText: word,
          ),
        );
      }
      resolvedTime = word.endsWith('早') ? '08:00' : '19:00';
      _markConsumed(consumed, m.start, m.end);
      tokens.add(
        QuickParsedToken(
          kind: QuickTokenKind.time,
          label: resolvedTime,
          matchedText: word,
        ),
      );
      break;
    }
  }

  // 6. 未显式指定分类且含考试类关键词时建议分类「考试」（不剥离原文）。
  if (category == null) {
    for (final kw in _examCategoryKeywords) {
      if (input.contains(kw)) {
        category = '考试';
        tokens.add(
          QuickParsedToken(
            kind: QuickTokenKind.category,
            label: '考试',
            matchedText: kw,
          ),
        );
        break;
      }
    }
  }

  final ScheduleWhen? when;
  if (isUnscheduled) {
    when = const ScheduleUnscheduled();
  } else if (resolvedDate != null) {
    when = ScheduleOnDay(resolvedDate, time: resolvedTime);
  } else if (resolvedTime != null) {
    when = ScheduleOnDay(today, time: resolvedTime);
  } else {
    when = null;
  }

  return QuickScheduleDraft(
    title: _stripConsumedText(input, consumed),
    when: when,
    category: category,
    courseName: courseName,
    quadrant: quadrant,
    tokens: List.unmodifiable(tokens),
  );
}

QuickScheduleDraft extractNoticeScheduleDraft({
  required String title,
  required String plainBody,
  required DateTime now,
}) {
  final cleanTitle = title.replaceAll(RegExp(r'\s+'), ' ').trim();
  final clippedTitle = cleanTitle.length > 60
      ? cleanTitle.substring(0, 60)
      : cleanTitle;
  final cleanBody = plainBody.replaceAll(RegExp(r'\s+'), ' ').trim();
  final clippedNote = cleanBody.length > 200
      ? cleanBody.substring(0, 200)
      : cleanBody;

  final merged = '$title\n$plainBody';
  QuickScheduleDraft? matchedDraft;

  for (final cue in _noticeCuePattern.allMatches(merged)) {
    var winStart = cue.start - 20;
    if (winStart < 0) winStart = 0;
    var winEnd = cue.end + 28;
    if (winEnd > merged.length) winEnd = merged.length;

    final leftBound = merged.lastIndexOf(_noticeSentenceBoundary, cue.start);
    if (leftBound >= winStart) {
      winStart = leftBound + 1;
    }
    final rightBound = merged.indexOf(_noticeSentenceBoundary, cue.end);
    if (rightBound >= 0 && rightBound < winEnd) {
      winEnd = rightBound;
    }
    if (winStart >= winEnd) continue;

    final candidate = parseQuickScheduleInput(
      merged.substring(winStart, winEnd),
      now: now,
    );
    if (candidate.when is ScheduleOnDay) {
      matchedDraft = candidate;
      break;
    }
  }

  final titleDraft = parseQuickScheduleInput(title, now: now);
  final fullDraft = parseQuickScheduleInput(merged, now: now);

  final ScheduleWhen when = switch (matchedDraft?.when ?? titleDraft.when) {
    final ScheduleOnDay day => day,
    _ => const ScheduleUnscheduled(),
  };

  return QuickScheduleDraft(
    title: clippedTitle,
    when: when,
    category:
        matchedDraft?.category ?? titleDraft.category ?? fullDraft.category,
    courseName:
        matchedDraft?.courseName ??
        titleDraft.courseName ??
        fullDraft.courseName,
    quadrant:
        matchedDraft?.quadrant ?? titleDraft.quadrant ?? fullDraft.quadrant,
    note: clippedNote,
    tokens: (matchedDraft ?? titleDraft).tokens,
  );
}
