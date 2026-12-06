import 'dart:isolate';

import 'package:html/dom.dart';
import 'package:html/parser.dart' as html;

import '../homework/homework_time.dart';

typedef CxCourse = ({
  String courseId,
  String classId,
  String title,
  String teacher,
  String coverUrl,
  String cpi,
});

enum CxKind { work, exam }

class CxTask {
  const CxTask(
    this.course,
    this.kind,
    this.title,
    this.status,
    this.url, {
    this.deadline,
    this.startAt,
  });
  final CxCourse course;
  final CxKind kind;
  final String title, status, url;
  final DateTime? deadline, startAt;
  bool get done => const {'已完成', '已互评', '待批阅'}.contains(status);
}

typedef HomeworkCourse = ({
  CxCourse course,
  List<CxTask> works,
  List<CxTask> exams,
  bool failed,
});

final _fullDatePattern = RegExp(
  r'(\d{4})-(\d{1,2})-(\d{1,2})[ T](\d{1,2}):(\d{2})(?::(\d{2}))?',
);
final _shortDatePattern = RegExp(r'(\d{1,2})-(\d{1,2})\s+(\d{1,2}):(\d{2})');
final _htmlTagPattern = RegExp('<[^>]+>');
final _inputTagPattern = RegExp(r'<input\b[^>]*>');
final _taskItemPattern = RegExp(
  r'<li\b([^>]*onclick="goTask\(this\);"[^>]*)>(.*?)</li>',
  dotAll: true,
);
final _taskStatusPattern = RegExp(
  r'<p[^>]*class="status[^"]*"[^>]*>(.*?)</p>',
  dotAll: true,
);
final _taskTitlePattern = RegExp(
  r'<p([^>]*class="overHidden2[^"]*"[^>]*)>(.*?)</p>',
  dotAll: true,
);
final _timingStartPattern = RegExp(
  r'作业未开始，开始时间[：:]\s*(\d{4}-\d{2}-\d{2}[ T]\d{2}:\d{2}(?::\d{2})?)',
  dotAll: true,
);
final _timingEndPattern = RegExp(
  r'作答时间[：:]\s*<em>[^<]*</em>\s*至\s*<em>([^<]*)</em>',
  dotAll: true,
);
final _userNamePatterns = <RegExp>[
  RegExp(
    r'<input[^>]*\b(?:id|name)=["'
    "'"
    r']userName["'
    "'"
    r'][^>]*\bvalue="([^"]+)"',
  ),
  RegExp(
    r'class="[^"]*(?:user-name|personalName|realName)[^"]*"[^>]*>([^<]+)<',
  ),
  RegExp(r'''["'](?:realName|userName)["']\s*[:=]\s*["']([^"']+)["']'''),
];
final _attrPatterns = <String, RegExp>{};

String? parseCxCookieUid(String? raw) {
  if (raw == null || raw.trim().isEmpty) return null;
  String? fallbackUid;
  for (final part in raw.split(';')) {
    final i = part.indexOf('=');
    if (i <= 0) continue;
    final name = part.substring(0, i).trim();
    final value = part.substring(i + 1).trim();
    if (value.isEmpty) continue;
    if (name == '_uid') return value;
    if (name == 'UID') fallbackUid ??= value;
  }
  return fallbackUid;
}

String? parseCxUserName(String html) {
  if (html.trim().isEmpty) return null;
  for (final pattern in _userNamePatterns) {
    final match = pattern.firstMatch(html);
    if (match != null) {
      final candidate = _plain(match[1] ?? '');
      if (candidate.isNotEmpty) return candidate;
    }
  }
  return null;
}

DateTime? parseCxDateTime(String text, DateTime today) {
  final full = _fullDatePattern.firstMatch(text);
  if (full != null) {
    int value(int i) => int.parse(full[i] ?? '0');
    return checkedTime(
      value(1),
      value(2),
      value(3),
      value(4),
      value(5),
      value(6),
    );
  }
  final short = _shortDatePattern.firstMatch(text);
  if (short == null) return null;
  int value(int i) => int.parse(short[i]!);
  DateTime? candidate(int year) =>
      checkedTime(year, value(1), value(2), value(3), value(4), 0);
  final origin = DateTime.utc(today.year, today.month, today.day);
  int distance(DateTime d) =>
      DateTime.utc(d.year, d.month, d.day).difference(origin).inDays.abs();
  final dates = [
    for (var y = today.year - 1; y <= today.year + 1; y++) ?candidate(y),
  ];
  dates.sort((a, b) {
    final cmp = distance(a).compareTo(distance(b));
    return cmp == 0 ? b.compareTo(a) : cmp;
  });
  return dates.firstOrNull;
}

String _decode(String raw) => raw
    .replaceAll('&amp;', '&')
    .replaceAll('&lt;', '<')
    .replaceAll('&gt;', '>')
    .replaceAll('&quot;', '"')
    .replaceAll('&#39;', "'")
    .replaceAll('&nbsp;', ' ');
String _matchGroup(String text, RegExp pattern) =>
    pattern.firstMatch(text)?[1] ?? '';
String _plain(String text) =>
    _decode(text.replaceAll(_htmlTagPattern, '')).trim();
String _attr(String text, String key) {
  final pattern = _attrPatterns.putIfAbsent(
    key,
    () => RegExp('\\b$key="([^"]*)"', dotAll: true),
  );
  return _decode(_matchGroup(text, pattern));
}

const _backgroundParseThreshold = 16 * 1024;

/// 大体积课程列表 HTML 放到后台 isolate 解析，避免卡住 UI 线程。
Future<List<CxCourse>> parseCxCoursesInBackground(String source) {
  if (source.length >= _backgroundParseThreshold) {
    return Isolate.run(() => parseCxCourses(source));
  }
  return Future.value(parseCxCourses(source));
}

String _elementAttr(Element element, String key) {
  final lower = key.toLowerCase();
  for (final entry in element.attributes.entries) {
    if (entry.key.toString().toLowerCase() == lower) {
      return entry.value;
    }
  }
  return '';
}

String _inputValue(Element card, Set<String> names) {
  for (final input in card.querySelectorAll('input')) {
    final identities = <String>{
      _elementAttr(input, 'id').toLowerCase(),
      _elementAttr(input, 'name').toLowerCase(),
      for (final token in _elementAttr(input, 'class').split(RegExp(r'\s+')))
        if (token.isNotEmpty) token.toLowerCase(),
    }..remove('');
    if (identities.any(names.contains)) {
      return _elementAttr(input, 'value').trim();
    }
  }
  return '';
}

Map<String, String> _linkQuery(Element card) {
  for (final anchor in card.querySelectorAll('a')) {
    final href = _elementAttr(anchor, 'href');
    if (href.isEmpty) continue;
    final uri = Uri.tryParse(href);
    if (uri == null) continue;
    final query = <String, String>{
      for (final entry in uri.queryParameters.entries)
        entry.key.toLowerCase(): entry.value,
    };
    if (query.keys.any(
      (key) => const {'courseid', 'clazzid', 'classid', 'cpi'}.contains(key),
    )) {
      return query;
    }
  }
  return const {};
}

String _queryValue(Map<String, String> query, Set<String> names) {
  for (final entry in query.entries) {
    if (names.contains(entry.key)) return entry.value.trim();
  }
  return '';
}

String _firstNonEmpty(Iterable<String> values) {
  for (final value in values) {
    if (value.trim().isNotEmpty) return value.trim();
  }
  return '';
}

String _titleOrText(Element? element) {
  if (element == null) return '';
  final title = _elementAttr(element, 'title').trim();
  return title.isNotEmpty ? title : element.text.trim();
}

String _courseTitle(Element card) {
  for (final selector in const ['.course-name', '.courseName']) {
    final element = card.querySelector(selector);
    final title = _titleOrText(element);
    if (title.isNotEmpty) return title;
  }
  final legacy = card.querySelector('a.color1 span');
  return _titleOrText(legacy);
}

String _courseTeacher(Element card) {
  for (final selector in const ['.line2', '.color3']) {
    final candidates = <String>[];
    for (final element in card.querySelectorAll(selector)) {
      final candidate = _titleOrText(element);
      if (candidate.isNotEmpty) candidates.add(candidate);
    }
    if (candidates.isNotEmpty) return candidates.last;
  }
  return '';
}

String _normalizeCoverUrl(String raw) {
  final value = raw.trim();
  if (value.isEmpty) return '';
  final lower = value.toLowerCase();
  if (lower.startsWith('data:') || lower.startsWith('javascript:')) return '';
  try {
    final base = Uri.https('mooc1-1.chaoxing.com', '/');
    final resolved = base.resolve(
      value.startsWith('//') ? 'https:$value' : value,
    );
    if (resolved.host.isEmpty || resolved.userInfo.isNotEmpty) return '';
    if (resolved.scheme == 'http') {
      return resolved.replace(scheme: 'https').toString();
    }
    return resolved.scheme == 'https' ? resolved.toString() : '';
  } on FormatException {
    return '';
  }
}

bool _placeholderCoverValue(String value) {
  final lower = value.toLowerCase();
  return lower.startsWith('data:') ||
      lower.contains('nofind') ||
      lower.contains('loading') ||
      lower.contains('blank') ||
      lower.contains('transparent');
}

String _imageCoverUrl(Element image) {
  for (final key in const ['src', 'data-src', 'data-original', 'imagedata']) {
    final normalized = _normalizeCoverUrl(_elementAttr(image, key));
    if (normalized.isNotEmpty && !_placeholderCoverValue(normalized)) {
      return normalized;
    }
  }
  return '';
}

String _courseCover(Element card) {
  for (final selector in const ['.course-cover img', '.Mcon1img img']) {
    for (final image in card.querySelectorAll(selector)) {
      final cover = _imageCoverUrl(image);
      if (cover.isNotEmpty) return cover;
    }
  }
  final fallback = card.querySelector('img');
  return fallback == null ? '' : _imageCoverUrl(fallback);
}

List<CxCourse> parseCxCourses(String source) {
  final fragment = html.parseFragment(source);
  final courses = <CxCourse>[];
  final seen = <String>{};
  for (final card in fragment.querySelectorAll(
    'li, div.course, div.courseItem',
  )) {
    final query = _linkQuery(card);
    final courseId = _firstNonEmpty([
      _elementAttr(card, 'courseId'),
      _inputValue(card, const {'courseid'}),
      _queryValue(query, const {'courseid'}),
    ]);
    final classId = _firstNonEmpty([
      _elementAttr(card, 'clazzId'),
      _elementAttr(card, 'classId'),
      _inputValue(card, const {'clazzid', 'classid'}),
      _queryValue(query, const {'clazzid', 'classid'}),
    ]);
    if (courseId.isEmpty || classId.isEmpty) continue;
    if (!seen.add('$courseId\u0000$classId')) continue;
    courses.add((
      courseId: courseId,
      classId: classId,
      cpi: _firstNonEmpty([
        _elementAttr(card, 'personId'),
        _inputValue(card, const {'personid', 'cpi'}),
        _queryValue(query, const {'cpi'}),
      ]),
      title: _courseTitle(card),
      teacher: _courseTeacher(card),
      coverUrl: _courseCover(card),
    ));
  }
  return courses;
}

String _fallback(String text, String fallback) =>
    text.trim().isEmpty ? fallback : text;

Map<String, String> parseCxMeta(String html) {
  final meta = <String, String>{};
  for (final input in _inputTagPattern.allMatches(html)) {
    final tag = input[0]!;
    meta.putIfAbsent(_attr(tag, 'id'), () => _attr(tag, 'value'));
  }
  return meta;
}

List<CxTask> parseCxTasks(String html, CxCourse course, CxKind kind) {
  final tasks = <CxTask>[];
  for (final m in _taskItemPattern.allMatches(html)) {
    final url = _attr(m[1]!, 'data');
    final body = m[2]!;
    final status = _plain(_matchGroup(body, _taskStatusPattern));
    if (url.trim().isEmpty || status.isEmpty) continue;
    final p = _taskTitlePattern.firstMatch(body);
    final title = _fallback(_attr(p?[1] ?? '', 'title'), _plain(p?[2] ?? ''));
    tasks.add(CxTask(course, kind, title, status, url));
  }
  return tasks;
}

CxTask parseCxTiming(CxTask task, String html, DateTime today) {
  final start = _matchGroup(html, _timingStartPattern);
  final end = _matchGroup(html, _timingEndPattern);
  return CxTask(
    task.course,
    task.kind,
    task.title,
    task.status,
    task.url,
    startAt: parseCxDateTime(start, today),
    deadline: start.isEmpty ? parseCxDateTime(end, today) : null,
  );
}
