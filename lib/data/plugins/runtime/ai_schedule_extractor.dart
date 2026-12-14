import 'dart:convert';

import '../../core/school_clock.dart';
import '../../core/week_date.dart';
import '../specs/timetable_spec.dart';
import 'plugin_js_sandbox.dart';

/// 小爱课程表 JS（`scheduleHtmlProvider` / `scheduleHtmlParser` / `scheduleTimer`）提取与标准化转换管线。
abstract final class AiScheduleExtractor {
  /// 生成在真实教务 WebView 页面上下文内执行的 HTML 采集 + 可选计时器采集脚本。
  ///
  /// 返回 JSON 字符串：`{"html": "...", "timerResult": ...}`。
  static String buildProviderAndTimerBridgeJs({
    String? providerScript,
    String? timerScript,
  }) {
    final providerCode = providerScript?.trim() ?? '';
    final timerCode = timerScript?.trim() ?? '';
    final timerRunnerDecl = timerCode.isEmpty
        ? ''
        : '''
  async function __runTimer(providerRes) {
    try {
      $timerCode
      if (typeof scheduleTimer === 'function') {
        return await Promise.resolve(scheduleTimer({ providerRes }));
      }
      return null;
    } catch (err) {
      return { __timerError: String(err) };
    }
  }
''';
    final timerInvocation = timerCode.isEmpty
        ? 'null'
        : 'await __runTimer(providerRes)';
    return '''
(function () {
  async function __runProvider() {
    let providerRes = '';
    ${providerCode.isEmpty ? '' : '$providerCode\n'}
    if (typeof scheduleHtmlProvider === 'function') {
      providerRes = await Promise.resolve(scheduleHtmlProvider());
    }
    if (typeof providerRes !== 'string' || !providerRes.trim()) {
      providerRes = document.documentElement ? document.documentElement.outerHTML : '';
    }
    return providerRes;
  }
$timerRunnerDecl  return (async function () {
    'use strict';
    const __win = typeof window !== 'undefined' ? window : globalThis;
    const __nav = typeof navigator !== 'undefined' ? navigator : null;
    const __xhrProto = typeof XMLHttpRequest !== 'undefined' ? XMLHttpRequest.prototype : null;
    const __hasOwnSendBeacon = __nav ? Object.prototype.hasOwnProperty.call(__nav, 'sendBeacon') : false;
    const __origSendBeacon = __nav ? __nav.sendBeacon : undefined;
    const __origWebSocket = __win ? __win.WebSocket : undefined;
    const __origFetch = __win ? __win.fetch : undefined;
    const __origXhrOpen = __xhrProto ? __xhrProto.open : undefined;
    const __origin = (typeof location !== 'undefined' && location && location.origin) ? location.origin : '';
    const __baseHref = (typeof location !== 'undefined' && location && location.href) ? location.href : '';
    const __isSafeSameOriginUrl = (rawInput) => {
      try {
        let target = rawInput;
        if (target && typeof target === 'object' && 'url' in target) {
          target = target.url;
        }
        if (typeof target !== 'string') return false;
        const trimmed = target.trim();
        if (!trimmed || trimmed.startsWith('//') || trimmed.includes('\\\\')) return false;
        const resolved = new URL(trimmed, __baseHref);
        if (resolved.protocol !== 'https:' && resolved.protocol !== location.protocol) return false;
        return __origin !== '' && resolved.origin === __origin;
      } catch (_) {
        return false;
      }
    };
    try {
      if (__nav) {
        try {
          Object.defineProperty(__nav, 'sendBeacon', {
            configurable: true,
            writable: true,
            value: function () { return false; },
          });
        } catch (_) {}
      }
      if (__win) {
        try {
          __win.WebSocket = function () {
            throw new Error('WebSocket blocked during timetable extraction');
          };
        } catch (_) {}
        if (typeof __origFetch === 'function') {
          try {
            __win.fetch = function (input, init) {
              if (!__isSafeSameOriginUrl(input)) {
                return Promise.reject(new Error('Cross-origin fetch blocked during timetable extraction'));
              }
              return __origFetch.call(this, input, init);
            };
          } catch (_) {}
        }
      }
      if (__xhrProto && typeof __origXhrOpen === 'function') {
        try {
          __xhrProto.open = function (method, url) {
            if (!__isSafeSameOriginUrl(url)) {
              throw new Error('Cross-origin XHR blocked during timetable extraction');
            }
            return __origXhrOpen.apply(this, arguments);
          };
        } catch (_) {}
      }
      const providerRes = await __runProvider();
      const timerResult = $timerInvocation;
      return JSON.stringify({ html: providerRes, timerResult: timerResult });
    } finally {
      if (__nav) {
        try {
          if (__hasOwnSendBeacon) {
            Object.defineProperty(__nav, 'sendBeacon', {
              configurable: true,
              writable: true,
              value: __origSendBeacon,
            });
          } else {
            delete __nav.sendBeacon;
          }
        } catch (_) {}
      }
      if (__win) {
        try { __win.WebSocket = __origWebSocket; } catch (_) {}
        try { __win.fetch = __origFetch; } catch (_) {}
      }
      if (__xhrProto && typeof __origXhrOpen === 'function') {
        try { __xhrProto.open = __origXhrOpen; } catch (_) {}
      }
    }
  })();
})();
''';
  }

  /// 生成在隔离 JS 沙箱中运行的 `scheduleHtmlParser` 包装脚本。
  static String buildParserBridgeJs({required String parserScript}) {
    final trimmed = parserScript.trim();
    return '''
const __rawInput = args.html ?? args.providerRes ?? '';
$trimmed
if (typeof scheduleHtmlParser === 'function') {
  return await Promise.resolve(scheduleHtmlParser(__rawInput));
}
throw new Error('脚本中未定义 scheduleHtmlParser(html) 函数');
''';
  }

  /// 生成在隔离 JS 沙箱中运行可选 `scheduleTimer` 的包装脚本。
  static String buildTimerBridgeJs({required String timerScript}) {
    final trimmed = timerScript.trim();
    return '''
const __providerRes = args.html ?? args.providerRes ?? '';
const __parserRes = args.parserRes ?? null;
$trimmed
if (typeof scheduleTimer === 'function') {
  return await Promise.resolve(scheduleTimer({ providerRes: __providerRes, parserRes: __parserRes }));
}
return null;
''';
  }

  /// 在 [sandbox] 中执行解析脚本并将结果转换为合规分级的 [TimetableValidationReport]。
  static Future<TimetableValidationReport> extractAndValidate({
    required PluginJsSandbox sandbox,
    required String parserScript,
    required String html,
    String? timerScript,
    Object? precomputedTimerResult,
    required String semesterId,
    required String schoolName,
    String? overrideSemesterStartMonday,
    int? overrideMaxWeek,
    List<SectionTimeSlot> overrideSectionTimes = const [],
    DateTime? now,
  }) async {
    final parserRaw = await sandbox.evaluate(
      buildParserBridgeJs(parserScript: parserScript),
      args: {'html': html, 'providerRes': html},
    );
    final Object? parserDecoded = parserRaw.trim().isEmpty
        ? null
        : jsonDecode(parserRaw);

    var effectiveTimer = precomputedTimerResult;
    if (effectiveTimer == null &&
        timerScript != null &&
        timerScript.trim().isNotEmpty) {
      final timerRaw = await sandbox.evaluate(
        buildTimerBridgeJs(timerScript: timerScript),
        args: {'html': html, 'providerRes': html, 'parserRes': parserDecoded},
      );
      if (timerRaw.trim().isNotEmpty) {
        effectiveTimer = jsonDecode(timerRaw);
      }
    }

    final payload = convertAiScheduleOutput(
      parserResult: parserDecoded,
      timerResult: effectiveTimer,
      semesterId: semesterId,
      schoolName: schoolName,
      overrideSemesterStartMonday: overrideSemesterStartMonday,
      overrideMaxWeek: overrideMaxWeek,
      overrideSectionTimes: overrideSectionTimes,
      now: now,
    );
    return TimetableSpecValidator.validate(payload, now: now);
  }

  /// 将小爱课程表 `parserResult` 与 `timerResult` 转换为标准 [TimetableSpecPayload]。
  static TimetableSpecPayload convertAiScheduleOutput({
    required Object? parserResult,
    Object? timerResult,
    required String semesterId,
    required String schoolName,
    String? overrideSemesterStartMonday,
    int? overrideMaxWeek,
    List<SectionTimeSlot> overrideSectionTimes = const [],
    DateTime? now,
  }) {
    final timerMap = _asMap(timerResult);
    final parserMap = _asMap(parserResult);

    final rawCourses = switch (parserResult) {
      List list => list,
      Map() when parserResult['courseInfos'] is List =>
        parserResult['courseInfos'] as List,
      Map() when parserResult['courses'] is List =>
        parserResult['courses'] as List,
      _ => const [],
    };

    final timerMaxWeek = _readInt(
      timerMap?['totalWeek'] ??
          timerMap?['maxWeek'] ??
          parserMap?['maxWeek'] ??
          parserMap?['totalWeek'],
    );
    final maxWeek =
        overrideMaxWeek ??
        (timerMaxWeek != null && timerMaxWeek >= 1 && timerMaxWeek <= 60
            ? timerMaxWeek
            : 20);

    final semesterStartMonday = _resolveStartMonday(
      overrideSemesterStartMonday,
      timerMap,
      parserMap,
    );

    final sectionTimes = _resolveSectionTimes(
      overrideSectionTimes: overrideSectionTimes,
      timerMap: timerMap,
      parserMap: parserMap,
    );

    final drafts = <TimetableCourseDraft>[];
    for (var i = 0; i < rawCourses.length; i++) {
      final rawItem = rawCourses[i];
      if (rawItem is! Map) continue;
      final parsed = _parseAiCourseItem(rawItem, index: i, maxWeek: maxWeek);
      if (parsed != null) drafts.add(parsed);
    }

    final periods = <int>{
      for (final slot in sectionTimes) slot.period,
      for (final course in drafts) ...course.periods,
    }.toList()..sort();

    final currentWeek = _readInt(
      parserMap?['currentWeek'] ?? timerMap?['currentWeek'],
    );

    final resolvedSemesterId =
        _firstNonEmptyString([
          parserMap?['semesterId'],
          timerMap?['semesterId'],
          semesterId,
        ]) ??
        'default';

    return TimetableSpecPayload(
      semesterId: resolvedSemesterId,
      currentWeek: currentWeek,
      maxWeek: maxWeek,
      semesterStartMonday: semesterStartMonday,
      sectionTimes: sectionTimes,
      periods: periods,
      courses: drafts,
    );
  }

  static Map<dynamic, dynamic>? _asMap(Object? raw) {
    if (raw is Map) return raw;
    if (raw is String && raw.trim().startsWith('{')) {
      try {
        final decoded = jsonDecode(raw);
        if (decoded is Map) return decoded;
      } on FormatException {
        return null;
      }
    }
    return null;
  }

  static String? _resolveStartMonday(
    String? overrideMonday,
    Map<dynamic, dynamic>? timerMap,
    Map<dynamic, dynamic>? parserMap,
  ) {
    final candidates = [
      overrideMonday,
      parserMap?['semesterStartMonday'],
      timerMap?['semesterStartMonday'],
      timerMap?['startSemester'],
      parserMap?['startSemester'],
    ];
    for (final candidate in candidates) {
      final normalized = _normalizeMondayString(candidate);
      if (normalized != null) return normalized;
    }
    return null;
  }

  static String? _normalizeMondayString(Object? raw) {
    if (raw == null) return null;
    if (raw is int && raw > 1000000000) {
      final millis = raw < 100000000000 ? raw * 1000 : raw;
      final dt = shanghaiTime(
        DateTime.fromMillisecondsSinceEpoch(millis, isUtc: true),
      );
      return dt.weekday == DateTime.monday ? WeekDate.today(dt).date : null;
    }
    final trimmed = raw.toString().trim();
    if (trimmed.isEmpty) return null;
    final asInt = int.tryParse(trimmed);
    if (asInt != null && asInt > 1000000000) {
      final millis = asInt < 100000000000 ? asInt * 1000 : asInt;
      final dt = shanghaiTime(
        DateTime.fromMillisecondsSinceEpoch(millis, isUtc: true),
      );
      return dt.weekday == DateTime.monday ? WeekDate.today(dt).date : null;
    }
    try {
      final parsed = WeekDate.parse(trimmed);
      return parsed.dayOfWeek == DateTime.monday ? parsed.date : null;
    } on FormatException {
      return null;
    }
  }

  static List<SectionTimeSlot> _resolveSectionTimes({
    required List<SectionTimeSlot> overrideSectionTimes,
    Map<dynamic, dynamic>? timerMap,
    Map<dynamic, dynamic>? parserMap,
  }) {
    if (overrideSectionTimes.isNotEmpty) {
      return overrideSectionTimes;
    }
    final rawList =
        timerMap?['sections'] ??
        timerMap?['sectionTimes'] ??
        parserMap?['sectionTimes'] ??
        parserMap?['sections'];
    if (rawList is! List) return const [];
    final slots = <SectionTimeSlot>[];
    for (final item in rawList) {
      if (item is! Map) continue;
      final period = _readInt(item['period'] ?? item['section']);
      final start = (item['startTime'] ?? item['start'])?.toString().trim();
      final end = (item['endTime'] ?? item['end'])?.toString().trim();
      if (period == null || period < 1 || start == null || end == null) {
        continue;
      }
      final candidate = SectionTimeSlot(
        period: period,
        startTime: start,
        endTime: end,
      );
      if (candidate.isValid) slots.add(candidate);
    }
    return List.unmodifiable(slots);
  }

  static TimetableCourseDraft? _parseAiCourseItem(
    Map<dynamic, dynamic> raw, {
    required int index,
    required int maxWeek,
  }) {
    final name = _firstNonEmptyString([
      raw['name'],
      raw['courseName'],
      raw['kcmc'],
    ]);
    if (name == null) return null;

    final dayOfWeek = _readInt(raw['day'] ?? raw['dayOfWeek'] ?? raw['xqj']);
    if (dayOfWeek == null || dayOfWeek < 1 || dayOfWeek > 7) return null;

    final periods = _parseSections(
      raw['sections'] ?? raw['periods'] ?? raw['jcs'],
    );
    if (periods.isEmpty) return null;

    final weeks = _parseWeeks(raw['weeks'] ?? raw['weekNumbers'], maxWeek);
    final teacher = _firstNonEmptyString([raw['teacher'], raw['jsxm']]) ?? '';
    final location =
        _firstNonEmptyString([
          raw['position'],
          raw['location'],
          raw['classroom'],
          raw['jxdd'],
        ]) ??
        '';
    final id = _firstNonEmptyString([raw['id']]) ?? 'ai_${dayOfWeek}_$index';
    final courseId = _firstNonEmptyString([raw['courseId'], raw['kch']]) ?? '';
    final teachingWeeks = _firstNonEmptyString([raw['teachingWeeks']]) ?? '';
    final startTime = _firstNonEmptyString([raw['startTime']]);
    final endTime = _firstNonEmptyString([raw['endTime']]);

    return TimetableCourseDraft(
      id: id,
      courseId: courseId,
      name: name,
      teacher: teacher,
      location: location,
      dayOfWeek: dayOfWeek,
      periods: periods,
      weekNumbers: weeks,
      teachingWeeks: teachingWeeks,
      startTime: startTime,
      endTime: endTime,
    );
  }

  static List<int> _parseSections(Object? raw) {
    final result = <int>{};
    if (raw is List) {
      for (final item in raw) {
        if (item is Map) {
          final p = _readInt(item['section'] ?? item['period']);
          if (p != null && p >= 1) result.add(p);
        } else {
          final p = _readInt(item);
          if (p != null && p >= 1) result.add(p);
        }
      }
    } else if (raw is String) {
      for (final part in raw.split(RegExp(r'[,，、]'))) {
        final token = part.trim();
        if (token.isEmpty) continue;
        final single = int.tryParse(token);
        if (single != null && single >= 1) {
          result.add(single);
          continue;
        }
        final match = RegExp(r'^(\d+)\s*-\s*(\d+)$').firstMatch(token);
        if (match != null) {
          final start = int.parse(match[1]!);
          final end = int.parse(match[2]!);
          for (var p = start; p <= end; p++) {
            if (p >= 1) result.add(p);
          }
        }
      }
    }
    return result.toList()..sort();
  }

  static Set<int> _parseWeeks(Object? raw, int maxWeek) {
    final result = <int>{};
    if (raw is List) {
      for (final item in raw) {
        final w = _readInt(item);
        if (w != null && w >= 1 && w <= maxWeek) {
          result.add(w);
        }
      }
    } else if (raw is String) {
      for (final part in raw.replaceAll('周', '').split(RegExp(r'[,，、]'))) {
        final token = part.trim();
        if (token.isEmpty) continue;
        final single = int.tryParse(token);
        if (single != null && single >= 1 && single <= maxWeek) {
          result.add(single);
          continue;
        }
        final match = RegExp(r'^(\d+)\s*-\s*(\d+)$').firstMatch(token);
        if (match != null) {
          final start = int.parse(match[1]!);
          final end = int.parse(match[2]!);
          for (var w = start; w <= end; w++) {
            if (w >= 1 && w <= maxWeek) result.add(w);
          }
        }
      }
    }
    return Set.unmodifiable(result);
  }

  static int? _readInt(Object? raw) {
    if (raw is int) return raw;
    if (raw is num && raw.isFinite && raw == raw.toInt()) return raw.toInt();
    if (raw is String) return int.tryParse(raw.trim());
    return null;
  }

  static String? _firstNonEmptyString(List<Object?> candidates) {
    for (final c in candidates) {
      if (c is String && c.trim().isNotEmpty) return c.trim();
      if (c != null && c is! Map && c is! List) {
        final s = c.toString().trim();
        if (s.isNotEmpty) return s;
      }
    }
    return null;
  }
}
