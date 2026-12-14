import 'dart:ui' show Locale;

import 'package:flutter/foundation.dart';

import '../../core/course.dart';
import '../../core/school_clock.dart';
import '../../core/week_date.dart';
import '../../core/week_timetable.dart';
import '../../../l10n/l10n.dart';

final _hhmmPattern = RegExp(r'^(?:[01]\d|2[0-3]):[0-5]\d$');
final _weekRangePattern = RegExp(r'^(\d+)\s*-\s*(\d+)$');
final _controlCharsOnlyPattern = RegExp(r'[\x00-\x1f\x7f]');
final _hostLabelPattern = RegExp(r'^[a-z0-9](?:[a-z0-9-]{0,61}[a-z0-9])?$');
final _numericOrHexLabelPattern = RegExp(r'^(?:0x[0-9a-f]+|\d+)$');
final _strictDecimalOctetPattern = RegExp(r'^(?:0|[1-9]\d{0,2})$');

/// 插件 JSON 解析与嵌套结构冻结允许的最大深度，防恶意深层嵌套触发栈溢出。
const int maxPluginJsonNestingDepth = 32;

const _blockedWildcardPublicSuffixes = <String>{
  // 中国大陆及港澳台二级公共后缀
  'edu.cn',
  'com.cn',
  'org.cn',
  'gov.cn',
  'net.cn',
  'ac.cn',
  'mil.cn',
  'com.hk',
  'edu.hk',
  'org.hk',
  'gov.hk',
  'net.hk',
  'com.tw',
  'edu.tw',
  'org.tw',
  'gov.tw',
  'net.tw',
  'com.mo',
  'edu.mo',
  // 常见国际二级公共后缀
  'co.uk',
  'org.uk',
  'ac.uk',
  'gov.uk',
  'me.uk',
  'co.jp',
  'ne.jp',
  'or.jp',
  'ac.jp',
  'go.jp',
  'com.au',
  'edu.au',
  'org.au',
  'gov.au',
  'com.sg',
  'edu.sg',
  'co.kr',
  'or.kr',
  'ac.kr',
  'com.br',
  'com.mx',
  'co.in',
  'ac.in',
  'edu.in',
  // 常见多租户托管公共后缀
  'github.io',
  'gitlab.io',
  'pages.dev',
  'workers.dev',
  'vercel.app',
  'netlify.app',
  'herokuapp.com',
  'appspot.com',
  'cloudfront.net',
  'amazonaws.com',
  'azurewebsites.net',
  'aliyuncs.com',
  'myqcloud.com',
};

/// 线性扫描 JSON 原始文本，判断对象/数组括号最大嵌套深度是否超过 [maxDepth]。
///
/// 在调用 `jsonDecode` 前执行，可避免深层嵌套 JSON 触发 Dart 解码器 `StackOverflowError`。
bool exceedsJsonNestingDepth(
  String source, {
  int maxDepth = maxPluginJsonNestingDepth,
}) {
  var inString = false;
  var escaped = false;
  var depth = 0;
  for (var i = 0; i < source.length; i++) {
    final ch = source.codeUnitAt(i);
    if (inString) {
      if (escaped) {
        escaped = false;
      } else if (ch == 0x5C) {
        escaped = true;
      } else if (ch == 0x22) {
        inString = false;
      }
      continue;
    }
    if (ch == 0x22) {
      inString = true;
    } else if (ch == 0x7B || ch == 0x5B) {
      depth++;
      if (depth > maxDepth) return true;
    } else if (ch == 0x7D || ch == 0x5D) {
      if (depth > 0) depth--;
    }
  }
  return false;
}

/// 递归检测已解码 Map/List 对象嵌套深度是否超过 [maxDepth]。
bool exceedsObjectNestingDepth(
  Object? value, {
  int maxDepth = maxPluginJsonNestingDepth,
  int depth = 0,
}) {
  if (value is Map) {
    final nextDepth = depth + 1;
    if (nextDepth > maxDepth) return true;
    for (final entry in value.values) {
      if (exceedsObjectNestingDepth(
        entry,
        maxDepth: maxDepth,
        depth: nextDepth,
      )) {
        return true;
      }
    }
  } else if (value is List) {
    final nextDepth = depth + 1;
    if (nextDepth > maxDepth) return true;
    for (final item in value) {
      if (exceedsObjectNestingDepth(
        item,
        maxDepth: maxDepth,
        depth: nextDepth,
      )) {
        return true;
      }
    }
  }
  return false;
}

int? parseClockMinutes(String? raw) {
  final text = raw?.trim() ?? '';
  if (!_hhmmPattern.hasMatch(text)) return null;
  final parts = text.split(':');
  final hour = int.parse(parts[0]);
  final minute = int.parse(parts[1]);
  return hour * 60 + minute;
}

bool _isBlockedIpv4(int a, int b, int c, int d) {
  if (a == 0) return true; // 0.0.0.0/8 未指定/本网络
  if (a == 10) return true; // 10.0.0.0/8 私网
  if (a == 100 && b >= 64 && b <= 127) return true; // 100.64.0.0/10 CGNAT
  if (a == 127) return true; // 127.0.0.0/8 环回
  if (a == 169 && b == 254) return true; // 169.254.0.0/16 链路本地/云元数据
  if (a == 172 && b >= 16 && b <= 31) return true; // 172.16.0.0/12 私网
  if (a == 192 && b == 0 && c == 0) return true; // 192.0.0.0/24 保留
  if (a == 192 && b == 0 && c == 2) return true; // 192.0.2.0/24 TEST-NET-1
  if (a == 192 && b == 168) return true; // 192.168.0.0/16 私网
  if (a == 198 && (b == 18 || b == 19)) return true; // 198.18.0.0/15 基准测试
  if (a == 198 && b == 51 && c == 100) {
    return true; // 198.51.100.0/24 TEST-NET-2
  }
  if (a == 203 && b == 0 && c == 113) return true; // 203.0.113.0/24 TEST-NET-3
  if (a >= 224) return true; // 224.0.0.0/4 组播、240.0.0.0/4 保留与广播
  return false;
}

bool isValidHttpsUrl(String raw) {
  if (_controlCharsOnlyPattern.hasMatch(raw)) return false;
  final trimmed = raw.trim();
  if (trimmed.isEmpty || trimmed.contains(r'\')) return false;
  final uri = Uri.tryParse(trimmed);
  if (uri == null ||
      uri.scheme.toLowerCase() != 'https' ||
      !uri.hasAuthority ||
      uri.userInfo.isNotEmpty) {
    return false;
  }
  if (uri.hasPort && (uri.port < 1 || uri.port > 65535)) return false;
  return isValidHostName(uri.host, allowWildcard: false);
}

bool isValidHostName(String raw, {bool allowWildcard = true}) {
  if (_controlCharsOnlyPattern.hasMatch(raw)) return false;
  final host = raw.trim().toLowerCase();
  if (host.isEmpty || host.length > 253) return false;
  if (host.contains('://') ||
      host.contains('/') ||
      host.contains(r'\') ||
      host.contains('?') ||
      host.contains('#') ||
      host.contains('@') ||
      host.contains(':') ||
      host.contains('[') ||
      host.contains(']') ||
      RegExp(r'\s').hasMatch(host)) {
    return false;
  }
  final isWildcard = host.startsWith('*.');
  if (isWildcard && !allowWildcard) return false;
  final normalized = isWildcard ? host.substring(2) : host;
  if (normalized.isEmpty ||
      normalized.contains('*') ||
      !normalized.contains('.')) {
    return false;
  }
  if (normalized == 'localhost' ||
      normalized.endsWith('.localhost') ||
      normalized == 'local' ||
      normalized.endsWith('.local') ||
      normalized == 'internal' ||
      normalized.endsWith('.internal')) {
    return false;
  }

  final labels = normalized.split('.');
  if (!labels.every(_hostLabelPattern.hasMatch)) return false;

  // 识别所有纯数字/十六进制/八进制类 IP 字面量，严禁通配符并阻断私网/环回/保留段及变体。
  final looksNumericIp =
      labels.every(_numericOrHexLabelPattern.hasMatch) ||
      _numericOrHexLabelPattern.hasMatch(labels.last);
  if (looksNumericIp) {
    if (isWildcard) return false;
    if (labels.length != 4 ||
        !labels.every(_strictDecimalOctetPattern.hasMatch)) {
      return false;
    }
    final octets = <int>[];
    for (final label in labels) {
      final value = int.tryParse(label);
      if (value == null || value < 0 || value > 255) return false;
      octets.add(value);
    }
    return !_isBlockedIpv4(octets[0], octets[1], octets[2], octets[3]);
  }

  // 禁止针对宽泛公共后缀声明通配符（如 *.edu.cn、*.com.cn、*.github.io 等）。
  if (isWildcard && _blockedWildcardPublicSuffixes.contains(normalized)) {
    return false;
  }

  return true;
}

/// 校验目标 URL 为合法 `https://` 且命中指定域名白名单（精确或子域匹配）。
bool isAllowedHttpsUrlForHosts(String rawUrl, Iterable<String> allowedHosts) {
  if (!isValidHttpsUrl(rawUrl)) return false;
  final uri = Uri.tryParse(rawUrl.trim());
  if (uri == null) return false;
  final host = uri.host.trim().toLowerCase();
  if (host.isEmpty) return false;
  for (final rawAllowed in allowedHosts) {
    final pattern = rawAllowed.trim().toLowerCase();
    if (pattern.isEmpty || !isValidHostName(pattern)) continue;
    final base = pattern.startsWith('*.') ? pattern.substring(2) : pattern;
    if (host == base || host.endsWith('.$base')) {
      return true;
    }
  }
  return false;
}

int? _readInt(Object? raw) {
  if (raw is int) return raw;
  if (raw is num && raw.isFinite && raw == raw.toInt()) return raw.toInt();
  if (raw is String) return int.tryParse(raw.trim());
  return null;
}

String _readText(Object? raw, [String fallback = '']) =>
    raw is String ? raw.trim() : (raw?.toString().trim() ?? fallback);

AppLocalizations get _l10n => lookupAppLocalizations(const Locale('zh'));

/// 单节作息时间槽。
class SectionTimeSlot {
  const SectionTimeSlot({
    required this.period,
    required this.startTime,
    required this.endTime,
  });

  factory SectionTimeSlot.fromMap(Object? raw) {
    final parsed = tryParse(raw);
    if (parsed.error != null || parsed.slot == null) {
      throw FormatException(parsed.error ?? 'Invalid SectionTimeSlot');
    }
    return parsed.slot!;
  }

  final int period;
  final String startTime;
  final String endTime;

  int? get startMinutes => parseClockMinutes(startTime);
  int? get endMinutes => parseClockMinutes(endTime);

  bool get isValid {
    if (period < 1) return false;
    final start = startMinutes;
    final end = endMinutes;
    return start != null && end != null && start < end;
  }

  Map<String, dynamic> toJson() => {
    'period': period,
    'startTime': startTime,
    'endTime': endTime,
  };

  static ({SectionTimeSlot? slot, String? error}) tryParse(Object? raw) {
    if (raw is! Map) {
      return (
        slot: null,
        error: _l10n.pluginTimetableSpecPeriodTimeJSONMustBeObject,
      );
    }
    final period = _readInt(raw['period'] ?? raw['section'] ?? raw['node']);
    final startTime = _readText(raw['startTime'] ?? raw['start']);
    final endTime = _readText(raw['endTime'] ?? raw['end']);
    if (period == null || period < 1) {
      return (
        slot: null,
        error: _l10n.pluginTimetableSpecPeriodTimePeriodInvalidRange,
      );
    }
    final startMin = parseClockMinutes(startTime);
    final endMin = parseClockMinutes(endTime);
    if (startMin == null || endMin == null) {
      return (
        slot: null,
        error: _l10n.pluginTimetableSpecPeriodInvalidTimeFormat(
          period,
          startTime,
          endTime,
        ),
      );
    }
    if (startMin >= endMin) {
      return (
        slot: null,
        error: _l10n.pluginTimetableSpecPeriodInvalidTimeRange(
          period,
          startTime,
          endTime,
        ),
      );
    }
    return (
      slot: SectionTimeSlot(
        period: period,
        startTime: startTime,
        endTime: endTime,
      ),
      error: null,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is SectionTimeSlot &&
          other.period == period &&
          other.startTime == startTime &&
          other.endTime == endTime;

  @override
  int get hashCode => Object.hash(period, startTime, endTime);
}

/// 标准化课表课程草稿（校验前载体）。
class TimetableCourseDraft {
  TimetableCourseDraft({
    this.id,
    this.courseId = '',
    required this.name,
    this.teacher = '',
    this.location = '',
    required this.dayOfWeek,
    required Iterable<int> periods,
    Iterable<int> weekNumbers = const [],
    this.teachingWeeks = '',
    this.startTime,
    this.endTime,
  }) : periods = List.unmodifiable(periods),
       weekNumbers = Set.unmodifiable(weekNumbers);

  factory TimetableCourseDraft.fromMap(Object? raw) {
    final parsed = tryParse(raw);
    if (parsed.error != null || parsed.course == null) {
      throw FormatException(parsed.error ?? 'Invalid TimetableCourseDraft');
    }
    return parsed.course!;
  }

  final String? id;
  final String courseId;
  final String name;
  final String teacher;
  final String location;
  final int dayOfWeek;
  final List<int> periods;
  final Set<int> weekNumbers;
  final String teachingWeeks;
  final String? startTime;
  final String? endTime;

  String resolvedId(int fallbackIndex) {
    final trimmed = id?.trim() ?? '';
    if (trimmed.isNotEmpty) return trimmed;
    final sortedPeriods = periods.toSet().toList()..sort();
    return [
      courseId.trim(),
      name.trim(),
      dayOfWeek,
      sortedPeriods.join('-'),
      location.trim(),
      teacher.trim(),
      fallbackIndex,
    ].join('|');
  }

  Map<String, dynamic> toJson() => {
    if (id != null && id!.trim().isNotEmpty) 'id': id!.trim(),
    if (courseId.isNotEmpty) 'courseId': courseId,
    'name': name,
    if (teacher.isNotEmpty) 'teacher': teacher,
    if (location.isNotEmpty) 'location': location,
    'dayOfWeek': dayOfWeek,
    'periods': periods,
    if (weekNumbers.isNotEmpty) 'weekNumbers': (weekNumbers.toList()..sort()),
    if (teachingWeeks.isNotEmpty) 'teachingWeeks': teachingWeeks,
    if (startTime != null && startTime!.trim().isNotEmpty)
      'startTime': startTime!.trim(),
    if (endTime != null && endTime!.trim().isNotEmpty)
      'endTime': endTime!.trim(),
  };

  static ({TimetableCourseDraft? course, String? error}) tryParse(Object? raw) {
    if (raw is! Map) {
      return (
        course: null,
        error: _l10n.pluginTimetableSpecCourseJSONMustBeObject,
      );
    }
    final idRaw = raw['id'];
    final id = idRaw is String && idRaw.trim().isNotEmpty ? idRaw.trim() : null;
    final courseId = _readText(raw['courseId']);
    final name = _readText(raw['name'] ?? raw['courseName']);
    final teacher = _readText(raw['teacher'] ?? raw['teacherName']);
    final location = _readText(
      raw['location'] ?? raw['position'] ?? raw['classroom'] ?? raw['room'],
    );
    final dayOfWeek = _readInt(raw['dayOfWeek'] ?? raw['day']) ?? -1;
    final rawPeriods = raw['periods'] ?? raw['sections'];
    final periods = <int>[];
    if (rawPeriods is List) {
      for (final item in rawPeriods) {
        if (item is Map) {
          final p = _readInt(item['period'] ?? item['section']);
          if (p != null) periods.add(p);
        } else {
          final p = _readInt(item);
          if (p != null) periods.add(p);
        }
      }
    }
    final rawWeeks = raw['weekNumbers'] ?? raw['weeks'];
    final weekNumbers = <int>{};
    if (rawWeeks is List) {
      for (final item in rawWeeks) {
        final w = _readInt(item);
        if (w != null) weekNumbers.add(w);
      }
    }
    final teachingWeeks = _readText(raw['teachingWeeks']);
    final startRaw = raw['startTime'] ?? raw['start'];
    final endRaw = raw['endTime'] ?? raw['end'];
    final startTime = startRaw is String && startRaw.trim().isNotEmpty
        ? startRaw.trim()
        : null;
    final endTime = endRaw is String && endRaw.trim().isNotEmpty
        ? endRaw.trim()
        : null;

    return (
      course: TimetableCourseDraft(
        id: id,
        courseId: courseId,
        name: name,
        teacher: teacher,
        location: location,
        dayOfWeek: dayOfWeek,
        periods: periods,
        weekNumbers: weekNumbers,
        teachingWeeks: teachingWeeks,
        startTime: startTime,
        endTime: endTime,
      ),
      error: null,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is TimetableCourseDraft &&
          other.id == id &&
          other.courseId == courseId &&
          other.name == name &&
          other.teacher == teacher &&
          other.location == location &&
          other.dayOfWeek == dayOfWeek &&
          listEquals(other.periods, periods) &&
          setEquals(other.weekNumbers, weekNumbers) &&
          other.teachingWeeks == teachingWeeks &&
          other.startTime == startTime &&
          other.endTime == endTime;

  @override
  int get hashCode => Object.hash(
    id,
    courseId,
    name,
    teacher,
    location,
    dayOfWeek,
    Object.hashAll(periods),
    Object.hashAllUnordered(weekNumbers),
    teachingWeeks,
    startTime,
    endTime,
  );
}

/// 标准化课表原始载荷。
class TimetableSpecPayload {
  TimetableSpecPayload({
    required this.semesterId,
    this.currentWeek,
    this.maxWeek = 20,
    this.semesterStartMonday,
    Map<int, List<WeekDate>> explicitWeekDates = const {},
    Iterable<SectionTimeSlot> sectionTimes = const [],
    Iterable<int> periods = const [],
    Iterable<TimetableCourseDraft> courses = const [],
    this.notes = '',
  }) : explicitWeekDates = Map.unmodifiable({
         for (final entry in explicitWeekDates.entries)
           entry.key: List<WeekDate>.unmodifiable(entry.value),
       }),
       sectionTimes = List.unmodifiable(sectionTimes),
       periods = List.unmodifiable(periods),
       courses = List.unmodifiable(courses);

  factory TimetableSpecPayload.fromMap(Object? raw) {
    final parsed = tryParse(raw);
    if (parsed.error != null || parsed.payload == null) {
      throw FormatException(parsed.error ?? 'Invalid TimetableSpecPayload');
    }
    return parsed.payload!;
  }

  final String semesterId;
  final int? currentWeek;
  final int maxWeek;
  final String? semesterStartMonday;
  final Map<int, List<WeekDate>> explicitWeekDates;
  final List<SectionTimeSlot> sectionTimes;
  final List<int> periods;
  final List<TimetableCourseDraft> courses;
  final String notes;

  Map<String, dynamic> toJson() => {
    'semesterId': semesterId,
    if (currentWeek != null) 'currentWeek': currentWeek,
    'maxWeek': maxWeek,
    if (semesterStartMonday != null && semesterStartMonday!.trim().isNotEmpty)
      'semesterStartMonday': semesterStartMonday!.trim(),
    if (explicitWeekDates.isNotEmpty)
      'explicitWeekDates': {
        for (final entry in explicitWeekDates.entries)
          '${entry.key}': [for (final d in entry.value) d.date],
      },
    if (sectionTimes.isNotEmpty)
      'sectionTimes': [for (final s in sectionTimes) s.toJson()],
    if (periods.isNotEmpty) 'periods': periods,
    'courses': [for (final c in courses) c.toJson()],
    if (notes.isNotEmpty) 'notes': notes,
  };

  static ({TimetableSpecPayload? payload, String? error}) tryParse(
    Object? raw,
  ) {
    if (raw is! Map) {
      return (payload: null, error: _l10n.pluginTimetableSpecJsonMustBeObject);
    }
    final semesterId = _readText(raw['semesterId']);
    final currentWeek = raw['currentWeek'] == null
        ? null
        : _readInt(raw['currentWeek']);
    final maxWeek = _readInt(raw['maxWeek']) ?? 20;
    final startMondayRaw = raw['semesterStartMonday'];
    final semesterStartMonday =
        startMondayRaw is String && startMondayRaw.trim().isNotEmpty
        ? startMondayRaw.trim()
        : null;

    final explicitDates = <int, List<WeekDate>>{};
    final rawExplicit = raw['explicitWeekDates'];
    if (rawExplicit != null) {
      if (rawExplicit is! Map) {
        return (
          payload: null,
          error: _l10n.pluginTimetableSpecExplicitWeekDatesMustBeMap,
        );
      }
      for (final entry in rawExplicit.entries) {
        final week = _readInt(entry.key);
        if (week == null || entry.value is! List) {
          return (
            payload: null,
            error: _l10n.pluginTimetableSpecExplicitWeekDatesInvalid,
          );
        }
        final list = <WeekDate>[];
        for (final dateRaw in entry.value as List) {
          if (dateRaw is! String) {
            return (
              payload: null,
              error: _l10n.pluginTimetableSpecExplicitWeekDatesDateMustBeString,
            );
          }
          try {
            list.add(WeekDate.parse(dateRaw.trim()));
          } on FormatException {
            return (
              payload: null,
              error: _l10n
                  .pluginTimetableSpecExplicitWeekDatesInvalidDateFormat(
                    dateRaw.trim(),
                  ),
            );
          }
        }
        explicitDates[week] = list;
      }
    }

    final slots = <SectionTimeSlot>[];
    final rawSlots = raw['sectionTimes'];
    if (rawSlots != null) {
      if (rawSlots is! List) {
        return (
          payload: null,
          error: _l10n.pluginTimetableSpecSectionTimesMustBeArray,
        );
      }
      for (final item in rawSlots) {
        final parsedSlot = SectionTimeSlot.tryParse(item);
        if (parsedSlot.error != null || parsedSlot.slot == null) {
          return (payload: null, error: parsedSlot.error);
        }
        slots.add(parsedSlot.slot!);
      }
    }

    final periods = <int>[];
    if (raw['periods'] is List) {
      for (final item in raw['periods'] as List) {
        final p = _readInt(item);
        if (p != null) periods.add(p);
      }
    }

    final courses = <TimetableCourseDraft>[];
    final rawCourses = raw['courses'];
    if (rawCourses != null) {
      if (rawCourses is! List) {
        return (
          payload: null,
          error: _l10n.pluginTimetableSpecCoursesMustBeArray,
        );
      }
      for (final item in rawCourses) {
        final parsedCourse = TimetableCourseDraft.tryParse(item);
        if (parsedCourse.error != null || parsedCourse.course == null) {
          return (payload: null, error: parsedCourse.error);
        }
        courses.add(parsedCourse.course!);
      }
    }

    final notes = _readText(raw['notes']);

    return (
      payload: TimetableSpecPayload(
        semesterId: semesterId,
        currentWeek: currentWeek,
        maxWeek: maxWeek,
        semesterStartMonday: semesterStartMonday,
        explicitWeekDates: explicitDates,
        sectionTimes: slots,
        periods: periods,
        courses: courses,
        notes: notes,
      ),
      error: null,
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    if (other is! TimetableSpecPayload) return false;
    if (other.semesterId != semesterId ||
        other.currentWeek != currentWeek ||
        other.maxWeek != maxWeek ||
        other.semesterStartMonday != semesterStartMonday ||
        other.notes != notes ||
        !listEquals(other.sectionTimes, sectionTimes) ||
        !listEquals(other.periods, periods) ||
        !listEquals(other.courses, courses) ||
        other.explicitWeekDates.length != explicitWeekDates.length) {
      return false;
    }
    for (final entry in explicitWeekDates.entries) {
      final otherDates = other.explicitWeekDates[entry.key];
      if (otherDates == null || !listEquals(entry.value, otherDates)) {
        return false;
      }
    }
    return true;
  }

  @override
  int get hashCode => Object.hash(
    semesterId,
    currentWeek,
    maxWeek,
    semesterStartMonday,
    Object.hashAll(
      explicitWeekDates.entries.map(
        (e) => Object.hash(e.key, Object.hashAll(e.value)),
      ),
    ),
    Object.hashAll(sectionTimes),
    Object.hashAll(periods),
    Object.hashAll(courses),
    notes,
  );
}

/// 课表合规级别：
/// - [rejected]：存在硬性结构错误，拒绝导入；
/// - [staticOnly]：可展示静态课表，但缺少周历日期或作息时刻，静默禁用今日高亮/实时进度/闹钟提醒/ICS导出；
/// - [fullLive]：日期与节次时刻完整，解锁全部实时联动与提醒能力。
enum TimetableComplianceLevel { rejected, staticOnly, fullLive }

/// 课表校验问题码。
enum TimetableIssueCode {
  emptySemesterId,
  invalidMaxWeek,
  emptyCourses,
  invalidCourseName,
  invalidDayOfWeek,
  invalidPeriods,
  invalidCourseTime,
  invalidSemesterStartMonday,
  invalidSectionTime,
  invalidExplicitDates,
  missingCalendarDates,
  missingSectionTimes,
}

/// 课表校验与展开结果。
class TimetableValidationReport {
  TimetableValidationReport({
    required this.level,
    Iterable<String> errors = const [],
    Iterable<String> missingRequirements = const [],
    Iterable<TimetableIssueCode> issueCodes = const [],
    required this.hasCalendarDates,
    required this.hasSectionTimes,
    Map<int, WeekTimetable> tables = const {},
    this.semesterId = '',
    this.currentWeek = 1,
    this.maxWeek = 20,
  }) : errors = List.unmodifiable(errors),
       missingRequirements = List.unmodifiable(missingRequirements),
       issueCodes = List.unmodifiable(issueCodes),
       tables = Map.unmodifiable(tables);

  final TimetableComplianceLevel level;
  final List<String> errors;
  final List<String> missingRequirements;
  final List<TimetableIssueCode> issueCodes;
  final bool hasCalendarDates;
  final bool hasSectionTimes;
  final Map<int, WeekTimetable> tables;
  final String semesterId;
  final int currentWeek;
  final int maxWeek;

  bool get isRejected => level == TimetableComplianceLevel.rejected;
  bool get isStaticOnly => level == TimetableComplianceLevel.staticOnly;
  bool get isFullLive => level == TimetableComplianceLevel.fullLive;
  bool get canScheduleNotifications => isFullLive;
  bool get canExportIcs => isFullLive;
}

/// 套组配置级静态预检结果（在登录拉取前对 [TimetableProviderSpec] 自检）。
class TimetableProviderInspection {
  TimetableProviderInspection({
    required this.predictedLevel,
    required this.hasCalendarSource,
    required this.hasSectionTimes,
    Iterable<String> errors = const [],
    Iterable<String> missingRequirements = const [],
  }) : errors = List.unmodifiable(errors),
       missingRequirements = List.unmodifiable(missingRequirements);

  final TimetableComplianceLevel predictedLevel;
  final bool hasCalendarSource;
  final bool hasSectionTimes;
  final List<String> errors;
  final List<String> missingRequirements;

  bool get isRejected => predictedLevel == TimetableComplianceLevel.rejected;
}

/// 课表标准化校验器与基准展开器。
abstract final class TimetableSpecValidator {
  static TimetableValidationReport validate(
    TimetableSpecPayload payload, {
    DateTime? now,
    bool allowEmptyCourses = false,
    int? syncedAt,
  }) {
    final errors = <String>[];
    final missingRequirements = <String>[];
    final issueCodes = <TimetableIssueCode>[];

    final semesterId = payload.semesterId.trim();
    if (semesterId.isEmpty) {
      errors.add(_l10n.pluginTimetableSpecSemesterIdMissing);
      issueCodes.add(TimetableIssueCode.emptySemesterId);
    }

    if (payload.maxWeek < 1 || payload.maxWeek > 60) {
      errors.add(
        _l10n.pluginTimetableSpecPayloadMaxWeekInvalidRange(payload.maxWeek),
      );
      issueCodes.add(TimetableIssueCode.invalidMaxWeek);
    }

    if (!allowEmptyCourses && payload.courses.isEmpty) {
      errors.add(_l10n.pluginTimetableCoursesEmpty);
      issueCodes.add(TimetableIssueCode.emptyCourses);
    }

    WeekDate? startMonday;
    final rawMonday = payload.semesterStartMonday?.trim() ?? '';
    if (rawMonday.isNotEmpty) {
      try {
        final parsed = WeekDate.parse(rawMonday);
        if (parsed.dayOfWeek != DateTime.monday) {
          errors.add(
            _l10n.pluginTimetableSpecSemesterStartMondayMustBeMonday(rawMonday),
          );
          issueCodes.add(TimetableIssueCode.invalidSemesterStartMonday);
        } else {
          startMonday = parsed;
        }
      } on FormatException {
        errors.add(
          _l10n.pluginTimetableSpecSemesterStartMondayYYYYDDInvalidFormat(
            rawMonday,
          ),
        );
        issueCodes.add(TimetableIssueCode.invalidSemesterStartMonday);
      }
    }

    for (final entry in payload.explicitWeekDates.entries) {
      final week = entry.key;
      final dates = entry.value;
      if (week < 1 || week > payload.maxWeek) {
        errors.add(
          _l10n.pluginTimetableSpecExplicitWeekDatesWeekOutOfRange(
            payload.maxWeek,
            week,
          ),
        );
        issueCodes.add(TimetableIssueCode.invalidExplicitDates);
        continue;
      }
      var validDates =
          dates.length == 7 && dates.first.dayOfWeek == DateTime.monday;
      if (validDates) {
        for (var i = 1; i < 7; i++) {
          if (dates[i] != dates.first.addDays(i)) {
            validDates = false;
            break;
          }
        }
      }
      if (!validDates) {
        errors.add(
          _l10n.pluginTimetableSpecExplicitWeekDatesWeekMustBeMonday(week),
        );
        issueCodes.add(TimetableIssueCode.invalidExplicitDates);
      }
    }

    final slotByPeriod = <int, SectionTimeSlot>{};
    for (final slot in payload.sectionTimes) {
      if (!slot.isValid) {
        errors.add(
          _l10n.pluginTimetableSpecSectionTimesPeriodInvalid(
            slot.period,
            slot.startTime,
            slot.endTime,
          ),
        );
        issueCodes.add(TimetableIssueCode.invalidSectionTime);
        continue;
      }
      final existing = slotByPeriod[slot.period];
      if (existing != null && existing != slot) {
        errors.add(
          _l10n.pluginTimetableSpecSectionTimesPeriodDuplicate(slot.period),
        );
        issueCodes.add(TimetableIssueCode.invalidSectionTime);
        continue;
      }
      slotByPeriod[slot.period] = slot;
    }

    for (var i = 0; i < payload.courses.length; i++) {
      final course = payload.courses[i];
      if (course.name.trim().isEmpty) {
        errors.add(_l10n.pluginTimetableSpecCourseIMissing(i + 1));
        issueCodes.add(TimetableIssueCode.invalidCourseName);
      }
      if (course.dayOfWeek < DateTime.monday ||
          course.dayOfWeek > DateTime.sunday) {
        errors.add(
          _l10n.pluginTimetableSpecCourseDayOfWeekInvalid(
            course.name,
            course.dayOfWeek,
          ),
        );
        issueCodes.add(TimetableIssueCode.invalidDayOfWeek);
      }
      if (course.periods.isEmpty || course.periods.any((p) => p <= 0)) {
        errors.add(_l10n.pluginTimetableSpecCoursePeriodsRequired(course.name));
        issueCodes.add(TimetableIssueCode.invalidPeriods);
      }
      final rawStart = course.startTime?.trim() ?? '';
      final rawEnd = course.endTime?.trim() ?? '';
      final startMin = rawStart.isEmpty ? null : parseClockMinutes(rawStart);
      final endMin = rawEnd.isEmpty ? null : parseClockMinutes(rawEnd);
      if (rawStart.isNotEmpty && startMin == null) {
        errors.add(
          _l10n.pluginTimetableSpecCourseStartTimeInvalidFormat(
            course.name,
            rawStart,
          ),
        );
        issueCodes.add(TimetableIssueCode.invalidCourseTime);
      }
      if (rawEnd.isNotEmpty && endMin == null) {
        errors.add(
          _l10n.pluginTimetableSpecCourseEndTimeInvalidFormat(
            course.name,
            rawEnd,
          ),
        );
        issueCodes.add(TimetableIssueCode.invalidCourseTime);
      }
      if (startMin != null && endMin != null && startMin >= endMin) {
        errors.add(
          _l10n.pluginTimetableSpecCourseInvalidTimeRange(
            course.name,
            rawStart,
            rawEnd,
          ),
        );
        issueCodes.add(TimetableIssueCode.invalidCourseTime);
      }
    }

    if (errors.isNotEmpty) {
      return TimetableValidationReport(
        level: TimetableComplianceLevel.rejected,
        errors: errors,
        missingRequirements: missingRequirements,
        issueCodes: issueCodes.toSet().toList(),
        hasCalendarDates: false,
        hasSectionTimes: false,
        tables: const {},
        semesterId: semesterId,
        currentWeek: 1,
        maxWeek: payload.maxWeek,
      );
    }

    // 基准周历展开（1..maxWeek）。
    final weekDates = <int, List<WeekDate>>{};
    for (var w = 1; w <= payload.maxWeek; w++) {
      if (payload.explicitWeekDates.containsKey(w)) {
        weekDates[w] = payload.explicitWeekDates[w]!;
      } else if (startMonday != null) {
        final offset = (w - 1) * 7;
        weekDates[w] = List<WeekDate>.unmodifiable([
          for (var d = 0; d < 7; d++) startMonday.addDays(offset + d),
        ]);
      } else {
        weekDates[w] = const <WeekDate>[];
      }
    }
    final hasCalendarDates = [for (var w = 1; w <= payload.maxWeek; w++) w]
        .every((w) => weekDates[w]!.length == 7);
    if (!hasCalendarDates) {
      missingRequirements.add(
        _l10n.pluginTimetableSpecSemesterStartMondayMissing,
      );
      issueCodes.add(TimetableIssueCode.missingCalendarDates);
    }

    // 使用东八区墙钟计算当前周。
    final today = WeekDate.today(now);
    int? matchedWeek;
    for (var w = 1; w <= payload.maxWeek; w++) {
      if (weekDates[w]!.contains(today)) {
        matchedWeek = w;
        break;
      }
    }
    final int currentWeek;
    if (matchedWeek != null) {
      currentWeek = matchedWeek;
    } else if (payload.currentWeek != null &&
        payload.currentWeek! >= 1 &&
        payload.currentWeek! <= payload.maxWeek) {
      currentWeek = payload.currentWeek!;
    } else if (startMonday != null) {
      final firstDates = weekDates[1]!;
      if (firstDates.isNotEmpty && today.compareTo(firstDates.first) < 0) {
        currentWeek = 1;
      } else {
        currentWeek = payload.maxWeek;
      }
    } else {
      currentWeek = 1;
    }

    // 解析与补齐作息时间。
    var hasSectionTimes = payload.courses.isNotEmpty || slotByPeriod.isNotEmpty;
    final missingSlotPeriods = <int>{};
    final resolvedCourses = <Course>[];

    for (var i = 0; i < payload.courses.length; i++) {
      final draft = payload.courses[i];
      final sortedPeriods = draft.periods.toSet().toList()..sort();
      final explicitStart = draft.startTime?.trim() ?? '';
      final explicitEnd = draft.endTime?.trim() ?? '';
      final hasExplicitPair =
          explicitStart.isNotEmpty && explicitEnd.isNotEmpty;

      var startTime = '';
      var endTime = '';
      if (hasExplicitPair) {
        startTime = explicitStart;
        endTime = explicitEnd;
      } else {
        final firstSlot = slotByPeriod[sortedPeriods.first];
        final lastSlot = slotByPeriod[sortedPeriods.last];
        final allCovered = sortedPeriods.every(slotByPeriod.containsKey);
        if (allCovered &&
            firstSlot != null &&
            lastSlot != null &&
            firstSlot.startMinutes! < lastSlot.endMinutes!) {
          startTime = firstSlot.startTime;
          endTime = lastSlot.endTime;
        } else {
          hasSectionTimes = false;
          startTime = '';
          endTime = '';
          for (final p in sortedPeriods) {
            if (!slotByPeriod.containsKey(p)) {
              missingSlotPeriods.add(p);
            }
          }
        }
      }

      final weekNumbers = draft.weekNumbers.isNotEmpty
          ? draft.weekNumbers
          : _parseTeachingWeeks(draft.teachingWeeks, payload.maxWeek);
      final teachingWeeks = draft.teachingWeeks.trim().isNotEmpty
          ? draft.teachingWeeks.trim()
          : _formatTeachingWeeks(weekNumbers);

      resolvedCourses.add(
        Course(
          id: draft.resolvedId(i),
          courseId: draft.courseId.trim(),
          name: draft.name.trim(),
          teacher: draft.teacher.trim(),
          location: draft.location.trim(),
          dayOfWeek: draft.dayOfWeek,
          periods: sortedPeriods,
          startTime: startTime,
          endTime: endTime,
          teachingWeeks: teachingWeeks,
          weekNumbers: weekNumbers,
        ),
      );
    }

    if (!hasSectionTimes) {
      issueCodes.add(TimetableIssueCode.missingSectionTimes);
      if (missingSlotPeriods.isNotEmpty) {
        final sortedMissing = missingSlotPeriods.toList()..sort();
        missingRequirements.add(
          _l10n.pluginTimetableSpecSortedMissingMissing(
            sortedMissing.join('、'),
          ),
        );
      } else {
        missingRequirements.add(_l10n.pluginTimetableSpecSectionTimesMissing);
      }
    }

    final unionPeriods = <int>{
      for (final p in payload.periods)
        if (p > 0) p,
      ...slotByPeriod.keys,
      for (final course in resolvedCourses) ...course.periods,
    }.toList()..sort();

    final effectiveSyncedAt =
        syncedAt ?? shanghaiTime(now ?? DateTime.now()).millisecondsSinceEpoch;
    final tables = <int, WeekTimetable>{};
    for (var w = 1; w <= payload.maxWeek; w++) {
      final weekCourses = <Course>[
        for (final course in resolvedCourses)
          if (course.weekNumbers.isEmpty || course.weekNumbers.contains(w))
            course,
      ];
      tables[w] = WeekTimetable(
        semesterId: semesterId,
        week: w,
        currentWeek: currentWeek,
        maxWeek: payload.maxWeek,
        dates: weekDates[w]!,
        periods: unionPeriods,
        courses: weekCourses,
        notes: payload.notes,
        syncedAt: effectiveSyncedAt,
      );
    }

    final level = hasCalendarDates && hasSectionTimes
        ? TimetableComplianceLevel.fullLive
        : TimetableComplianceLevel.staticOnly;

    return TimetableValidationReport(
      level: level,
      errors: const [],
      missingRequirements: missingRequirements,
      issueCodes: issueCodes.toSet().toList(),
      hasCalendarDates: hasCalendarDates,
      hasSectionTimes: hasSectionTimes,
      tables: tables,
      semesterId: semesterId,
      currentWeek: currentWeek,
      maxWeek: payload.maxWeek,
    );
  }

  /// 在登录拉取前对 [TimetableProviderSpec] 做套组配置级合规自检。
  static TimetableProviderInspection inspectProviderSpec(
    TimetableProviderSpec spec,
  ) {
    final errors = <String>[];
    final missing = <String>[];

    if (spec.maxWeek < 1 || spec.maxWeek > 60) {
      errors.add(_l10n.pluginTimetableSpecMaxWeekInvalidRange);
    }

    var hasCalendarSource = false;
    final rawMonday = spec.semesterStartMonday?.trim() ?? '';
    if (rawMonday.isNotEmpty) {
      try {
        final d = WeekDate.parse(rawMonday);
        if (d.dayOfWeek != DateTime.monday) {
          errors.add(
            _l10n.pluginTimetableSpecSemesterStartMondayMustBeMonday(rawMonday),
          );
        } else {
          hasCalendarSource = true;
        }
      } on FormatException {
        errors.add(
          _l10n.pluginTimetableSpecSemesterStartMondayInvalidFormat(rawMonday),
        );
      }
    }

    if (spec.driver == 'qiangzhi_app') {
      hasCalendarSource = true;
    } else if (spec.staticData != null) {
      final staticReport = validate(spec.staticData!, allowEmptyCourses: true);
      if (staticReport.isRejected) {
        errors.addAll(staticReport.errors);
      } else {
        hasCalendarSource = hasCalendarSource || staticReport.hasCalendarDates;
      }
    }

    if (!hasCalendarSource) {
      missing.add(_l10n.pluginTimetableSpecStaticSemesterStartMondayMissing);
    }

    for (final slot in spec.sectionTimes) {
      if (!slot.isValid) {
        errors.add(
          _l10n.pluginTimetableSpecSectionTimeRangeInvalid(
            slot.period,
            slot.startTime,
            slot.endTime,
          ),
        );
      }
    }

    final hasSectionTimes =
        spec.sectionTimes.isNotEmpty ||
        spec.driver == 'qiangzhi_app' ||
        (spec.staticData?.sectionTimes.isNotEmpty ?? false) ||
        (spec.staticData != null &&
            spec.staticData!.courses.isNotEmpty &&
            spec.staticData!.courses.every(
              (c) =>
                  parseClockMinutes(c.startTime) != null &&
                  parseClockMinutes(c.endTime) != null,
            ));

    if (!hasSectionTimes) {
      missing.add(_l10n.pluginTimetableSpecStaticSectionTimesMissing);
    }

    if (errors.isNotEmpty) {
      return TimetableProviderInspection(
        predictedLevel: TimetableComplianceLevel.rejected,
        hasCalendarSource: false,
        hasSectionTimes: false,
        errors: errors,
        missingRequirements: missing,
      );
    }

    return TimetableProviderInspection(
      predictedLevel: hasCalendarSource && hasSectionTimes
          ? TimetableComplianceLevel.fullLive
          : TimetableComplianceLevel.staticOnly,
      hasCalendarSource: hasCalendarSource,
      hasSectionTimes: hasSectionTimes,
      errors: const [],
      missingRequirements: missing,
    );
  }

  static Set<int> _parseTeachingWeeks(String raw, int maxWeek) {
    final result = <int>{};
    for (final part in raw.split(',')) {
      final token = part.trim();
      if (token.isEmpty) continue;
      final single = int.tryParse(token);
      if (single != null) {
        if (single >= 1 && single <= maxWeek) result.add(single);
        continue;
      }
      final match = _weekRangePattern.firstMatch(token);
      if (match == null) continue;
      final start = int.tryParse(match[1]!);
      final end = int.tryParse(match[2]!);
      if (start == null || end == null || start > end) continue;
      for (var w = start; w <= end; w++) {
        if (w >= 1 && w <= maxWeek) result.add(w);
      }
    }
    return result;
  }

  static String _formatTeachingWeeks(Set<int> weeks) {
    if (weeks.isEmpty) return '';
    final sorted = weeks.toList()..sort();
    final parts = <String>[];
    var start = sorted.first;
    var prev = sorted.first;
    for (var i = 1; i < sorted.length; i++) {
      final current = sorted[i];
      if (current == prev + 1) {
        prev = current;
      } else {
        parts.add(start == prev ? '$start' : '$start-$prev');
        start = current;
        prev = current;
      }
    }
    parts.add(start == prev ? '$start' : '$start-$prev');
    return _l10n.pluginTimetableWeekListCompact(parts.join(','));
  }
}

/// 课表顶栏通知铃铛配置。
class TimetableNoticeBellSpec {
  const TimetableNoticeBellSpec({
    this.enabled = true,
    required this.driver,
    String? title,
    this.endpoint,
  }) : // 保持对外形参名 title 且字段保持私有，故不复用初始化形参。
       // ignore: prefer_initializing_formals
       _title = title;

  factory TimetableNoticeBellSpec.fromMap(Object? raw) {
    final parsed = tryParse(raw);
    if (parsed.error != null || parsed.spec == null) {
      throw FormatException(parsed.error ?? 'Invalid TimetableNoticeBellSpec');
    }
    return parsed.spec!;
  }

  static const supportedDrivers = {'qiangzhi_notice', 'declarative'};

  final bool enabled;
  final String driver;
  final String? _title;

  String get title => _title ?? _l10n.pluginTimetableNoticeBellDefaultName;
  final String? endpoint;

  Map<String, dynamic> toJson() => {
    'enabled': enabled,
    'driver': driver,
    'title': title,
    if (endpoint != null && endpoint!.isNotEmpty) 'endpoint': endpoint,
  };

  static ({TimetableNoticeBellSpec? spec, String? error}) tryParse(
    Object? raw, {
    String? apiBaseUrl,
  }) {
    if (raw is! Map) {
      return (
        spec: null,
        error: _l10n.pluginTimetableSpecNoticeBellMustBeObject,
      );
    }
    final enabled = raw['enabled'] is bool ? raw['enabled'] as bool : true;
    final driver = _readText(raw['driver'], 'qiangzhi_notice');
    if (!supportedDrivers.contains(driver)) {
      return (
        spec: null,
        error: _l10n.pluginTimetableSpecNoticeBellDriverQiangzhiNoticeInvalid,
      );
    }
    final title = _readText(
      raw['title'],
      _l10n.pluginTimetableNoticeBellDefaultName,
    );
    final endpointRaw = raw['endpoint'];
    final endpoint = endpointRaw is String && endpointRaw.trim().isNotEmpty
        ? endpointRaw.trim()
        : null;
    if (endpoint != null) {
      final isRelativeWithBase =
          endpoint.startsWith('/') &&
          !endpoint.startsWith('//') &&
          (apiBaseUrl != null && isValidHttpsUrl(apiBaseUrl));
      if (!isRelativeWithBase && !isValidHttpsUrl(endpoint)) {
        return (
          spec: null,
          error: _l10n
              .pluginTimetableSpecNoticeBellEndpointApiBaseUrlInvalidHttpsUrl,
        );
      }
    }
    return (
      spec: TimetableNoticeBellSpec(
        enabled: enabled,
        driver: driver,
        title: title,
        endpoint: endpoint,
      ),
      error: null,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is TimetableNoticeBellSpec &&
          other.enabled == enabled &&
          other.driver == driver &&
          other.title == title &&
          other.endpoint == endpoint;

  @override
  int get hashCode => Object.hash(enabled, driver, title, endpoint);
}

/// 课表与教务提供者规格（套组 `contributes.timetable`）。
class TimetableProviderSpec {
  const TimetableProviderSpec({
    required this.driver,
    required this.schoolName,
    this.webLoginUrl = '',
    this.apiBaseUrl = '',
    this.allowedHosts = const [],
    this.capabilities = const [],
    this.semesterStartMonday,
    this.maxWeek = 20,
    this.sectionTimes = const [],
    this.jsScript,
    this.jsProvider,
    this.jsParser,
    this.jsTimer,
    this.endpoint,
    this.noticeBell,
    this.staticData,
  });

  factory TimetableProviderSpec.fromMap(Object? raw) {
    final parsed = tryParse(raw);
    if (parsed.error != null || parsed.spec == null) {
      throw FormatException(parsed.error ?? 'Invalid TimetableProviderSpec');
    }
    return parsed.spec!;
  }

  static const supportedDrivers = {
    'qiangzhi_app',
    'zfsoft_new',
    'shuwei',
    'aischedule_js',
    'declarative',
    'static',
  };

  final String driver;
  final String schoolName;
  final String webLoginUrl;
  final String apiBaseUrl;
  final List<String> allowedHosts;
  final List<String> capabilities;
  final String? semesterStartMonday;
  final int maxWeek;
  final List<SectionTimeSlot> sectionTimes;
  final String? jsScript;
  final String? jsProvider;
  final String? jsParser;
  final String? jsTimer;
  final String? endpoint;
  final TimetableNoticeBellSpec? noticeBell;
  final TimetableSpecPayload? staticData;

  Map<String, dynamic> toJson() => {
    'driver': driver,
    'schoolName': schoolName,
    if (webLoginUrl.isNotEmpty) 'webLoginUrl': webLoginUrl,
    if (apiBaseUrl.isNotEmpty) 'apiBaseUrl': apiBaseUrl,
    if (allowedHosts.isNotEmpty) 'allowedHosts': allowedHosts,
    if (capabilities.isNotEmpty) 'capabilities': capabilities,
    if (semesterStartMonday != null && semesterStartMonday!.isNotEmpty)
      'semesterStartMonday': semesterStartMonday,
    'maxWeek': maxWeek,
    if (sectionTimes.isNotEmpty)
      'sectionTimes': [for (final slot in sectionTimes) slot.toJson()],
    if (jsScript != null && jsScript!.isNotEmpty) 'jsScript': jsScript,
    if (jsProvider != null && jsProvider!.isNotEmpty) 'jsProvider': jsProvider,
    if (jsParser != null && jsParser!.isNotEmpty) 'jsParser': jsParser,
    if (jsTimer != null && jsTimer!.isNotEmpty) 'jsTimer': jsTimer,
    if (endpoint != null && endpoint!.isNotEmpty) 'endpoint': endpoint,
    if (noticeBell != null) 'noticeBell': noticeBell!.toJson(),
    if (staticData != null) 'staticData': staticData!.toJson(),
  };

  static ({TimetableProviderSpec? spec, String? error}) tryParse(Object? raw) {
    if (raw is! Map) {
      return (
        spec: null,
        error: _l10n.pluginTimetableSpecJsonContributesTimetableMustBeObject,
      );
    }
    final driver = _readText(raw['driver']);
    if (!supportedDrivers.contains(driver)) {
      return (
        spec: null,
        error: _l10n.pluginTimetableSpecTimetableDriverQiangzhiAppInvalid,
      );
    }
    final schoolName = _readText(raw['schoolName']);
    if (schoolName.isEmpty) {
      return (
        spec: null,
        error: _l10n.pluginTimetableSpecTimetableSchoolNameMissing,
      );
    }

    final webLoginUrl = _readText(raw['webLoginUrl']);
    final requiresWebLogin =
        driver == 'qiangzhi_app' || driver == 'declarative';
    if (requiresWebLogin && !isValidHttpsUrl(webLoginUrl)) {
      return (
        spec: null,
        error: _l10n.pluginTimetableSpecTimetableWebLoginUrlInvalidHttpsUrl,
      );
    }
    if (!requiresWebLogin &&
        webLoginUrl.isNotEmpty &&
        !isValidHttpsUrl(webLoginUrl)) {
      return (
        spec: null,
        error: _l10n.pluginTimetableSpecTimetableWebLoginUrlInvalidHttpsUrl,
      );
    }

    final apiBaseUrl = _readText(raw['apiBaseUrl']);
    if (apiBaseUrl.isNotEmpty && !isValidHttpsUrl(apiBaseUrl)) {
      return (
        spec: null,
        error: _l10n.pluginTimetableSpecTimetableApiBaseUrlInvalidHttpsUrl,
      );
    }

    final endpointRaw = raw['endpoint'];
    final endpoint = endpointRaw is String && endpointRaw.trim().isNotEmpty
        ? endpointRaw.trim()
        : null;
    if (endpoint != null) {
      final isRelative =
          endpoint.startsWith('/') &&
          !endpoint.startsWith('//') &&
          isValidHttpsUrl(apiBaseUrl);
      if (!isRelative && !isValidHttpsUrl(endpoint)) {
        return (
          spec: null,
          error: _l10n.pluginTimetableSpecTimetableEndpointInvalidHttpsUrl,
        );
      }
    }

    final hosts = <String>[];
    if (raw['allowedHosts'] is List) {
      for (final item in raw['allowedHosts'] as List) {
        if (item is String && item.trim().isNotEmpty) {
          final host = item.trim().toLowerCase();
          if (!isValidHostName(host)) {
            return (
              spec: null,
              error: _l10n.pluginTimetableSpecTimetableAllowedHostsInvalid(
                host,
              ),
            );
          }
          hosts.add(host);
        }
      }
    }

    final caps = <String>[
      if (raw['capabilities'] is List)
        for (final item in raw['capabilities'] as List)
          if (item is String && item.trim().isNotEmpty) item.trim(),
    ];

    final mondayRaw = raw['semesterStartMonday'];
    String? semesterStartMonday;
    if (mondayRaw is String && mondayRaw.trim().isNotEmpty) {
      final candidate = mondayRaw.trim();
      try {
        final date = WeekDate.parse(candidate);
        if (date.dayOfWeek != DateTime.monday) {
          return (
            spec: null,
            error: _l10n
                .pluginTimetableSpecSemesterStartMondayTimetableMustBeMonday(
                  candidate,
                ),
          );
        }
        semesterStartMonday = candidate;
      } on FormatException {
        return (
          spec: null,
          error: _l10n
              .pluginTimetableSpecSemesterStartMondayTimetableYYYYInvalidFormat(
                candidate,
              ),
        );
      }
    }

    final maxWeek = _readInt(raw['maxWeek']) ?? 20;
    if (maxWeek < 1 || maxWeek > 60) {
      return (
        spec: null,
        error: _l10n.pluginTimetableSpecTimetableMaxWeekInvalidRange,
      );
    }

    final sectionTimes = <SectionTimeSlot>[];
    if (raw['sectionTimes'] != null) {
      if (raw['sectionTimes'] is! List) {
        return (
          spec: null,
          error: _l10n.pluginTimetableSpecSectionTimesTimetableMustBeArray,
        );
      }
      for (final item in raw['sectionTimes'] as List) {
        final parsedSlot = SectionTimeSlot.tryParse(item);
        if (parsedSlot.error != null || parsedSlot.slot == null) {
          return (payload: null, error: parsedSlot.error).toSpecError();
        }
        sectionTimes.add(parsedSlot.slot!);
      }
    }

    TimetableNoticeBellSpec? noticeBell;
    if (raw['noticeBell'] != null) {
      final parsedBell = TimetableNoticeBellSpec.tryParse(
        raw['noticeBell'],
        apiBaseUrl: apiBaseUrl,
      );
      if (parsedBell.error != null) {
        return (spec: null, error: parsedBell.error);
      }
      noticeBell = parsedBell.spec;
    }

    TimetableSpecPayload? staticData;
    if (raw['staticData'] != null) {
      final parsedStatic = TimetableSpecPayload.tryParse(raw['staticData']);
      if (parsedStatic.error != null || parsedStatic.payload == null) {
        return (spec: null, error: parsedStatic.error);
      }
      final report = TimetableSpecValidator.validate(
        parsedStatic.payload!,
        allowEmptyCourses: false,
      );
      if (report.isRejected) {
        return (
          spec: null,
          error: _l10n.pluginTimetableSpecTimetableStaticDataErrorsInvalid(
            report.errors.first,
          ),
        );
      }
      staticData = parsedStatic.payload;
    }

    String? optStr(Object? v) =>
        v is String && v.trim().isNotEmpty ? v.trim() : null;

    return (
      spec: TimetableProviderSpec(
        driver: driver,
        schoolName: schoolName,
        webLoginUrl: webLoginUrl,
        apiBaseUrl: apiBaseUrl,
        allowedHosts: List.unmodifiable(hosts),
        capabilities: List.unmodifiable(caps),
        semesterStartMonday: semesterStartMonday,
        maxWeek: maxWeek,
        sectionTimes: List.unmodifiable(sectionTimes),
        jsScript: optStr(raw['jsScript']),
        jsProvider: optStr(raw['jsProvider']),
        jsParser: optStr(raw['jsParser']),
        jsTimer: optStr(raw['jsTimer']),
        endpoint: endpoint,
        noticeBell: noticeBell,
        staticData: staticData,
      ),
      error: null,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is TimetableProviderSpec &&
          other.driver == driver &&
          other.schoolName == schoolName &&
          other.webLoginUrl == webLoginUrl &&
          other.apiBaseUrl == apiBaseUrl &&
          listEquals(other.allowedHosts, allowedHosts) &&
          listEquals(other.capabilities, capabilities) &&
          other.semesterStartMonday == semesterStartMonday &&
          other.maxWeek == maxWeek &&
          listEquals(other.sectionTimes, sectionTimes) &&
          other.jsScript == jsScript &&
          other.jsProvider == jsProvider &&
          other.jsParser == jsParser &&
          other.jsTimer == jsTimer &&
          other.endpoint == endpoint &&
          other.noticeBell == noticeBell &&
          other.staticData == staticData;

  @override
  int get hashCode => Object.hash(
    driver,
    schoolName,
    webLoginUrl,
    apiBaseUrl,
    Object.hashAll(allowedHosts),
    Object.hashAll(capabilities),
    semesterStartMonday,
    maxWeek,
    Object.hashAll(sectionTimes),
    jsScript,
    jsProvider,
    jsParser,
    jsTimer,
    endpoint,
    noticeBell,
    staticData,
  );
}

extension on ({TimetableSpecPayload? payload, String? error}) {
  ({TimetableProviderSpec? spec, String? error}) toSpecError() =>
      (spec: null, error: error);
}
