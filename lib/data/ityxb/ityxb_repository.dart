import 'dart:convert';

import 'package:dio/dio.dart';

import '../homework/homework_cover_fetcher.dart';
import '../homework/homework_time.dart';
import '../homework/homework_transport.dart';

typedef ItyxbCourse = ({
  String id,
  String name,
  bool archived,
  String coverUrl,
});
typedef ItyxbCourseHomework = ({ItyxbCourse course, List<ItyxbTask> tasks});
// 宽松整型解析：数值直接截断取整，数字字符串按浮点解析后取整，其余回退为 0。
int _jsonInt(Object? value) => switch (value) {
  final num n => n.toInt(),
  final String s => switch (double.tryParse(s.trim())) {
    final d? when d.isFinite => d.toInt(),
    _ => 0,
  },
  _ => 0,
};
final _ityxbTimePattern = RegExp(
  r'^(\d{4})-(\d\d)-(\d\d) (\d\d):(\d\d):(\d\d)$',
);

DateTime? parseItyxbTime(Object? value) {
  final text = value.toString().trim();
  if (text.length < 19) return null;
  final m = _ityxbTimePattern.firstMatch(text.substring(0, 19));
  if (m == null) return null;
  int n(int i) => int.parse(m[i]!);
  return checkedTime(n(1), n(2), n(3), n(4), n(5), n(6));
}

class ItyxbTask {
  ItyxbTask(this.course, Map<String, dynamic> item)
    : id = item['busyworkId']?.toString() ?? '',
      title = item['paper_tpl_name']?.toString() ?? '',
      statusText = item['statusText']?.toString() ?? '',
      status = _jsonInt(item['status']),
      score = double.tryParse(item['score'].toString()),
      startAt = parseItyxbTime(item['start_time']),
      endAt = parseItyxbTime(item['end_time']);
  final ItyxbCourse course;
  final String id, title, statusText;
  final int status;
  final double? score;
  final DateTime? startAt, endAt;
  bool get done => status == 3 || status == 4;
  bool expired(DateTime now) => !done && (endAt?.isBefore(now) ?? false);
  Uri get webUrl => Uri(
    scheme: 'https',
    host: ItyxbRepository.host,
    pathSegments: [done ? 'lookPaper' : 'writePaper', 'busywork', id],
    queryParameters: {'courseId': course.id},
  );
}

int compareItyxb(
  ItyxbTask a,
  ItyxbTask b,
  DateTime now, {
  bool global = false,
}) {
  int group(ItyxbTask t) => t.done
      ? 2
      : t.expired(now)
      ? 1
      : 0;
  final category = group(a).compareTo(group(b));
  if (category != 0) return category;
  final date = compareDeadline(a.endAt, b.endAt, descending: group(a) != 0);
  if (date != 0 || !global || group(a) != 0) return date;
  final course = a.course.name.compareTo(b.course.name);
  return course != 0 ? course : a.title.compareTo(b.title);
}

String normalizeItyxbCoverUrl(Object? value) {
  final raw = value?.toString().trim() ?? '';
  if (raw.isEmpty || raw.toLowerCase() == 'null') return '';
  final lower = raw.toLowerCase();
  if (lower.startsWith('data:') || lower.startsWith('javascript:')) return '';
  try {
    final base = Uri.https(ItyxbRepository.host, '/');
    final resolved = base.resolve(raw.startsWith('//') ? 'https:$raw' : raw);
    if (resolved.host.isEmpty || resolved.userInfo.isNotEmpty) return '';
    if (resolved.scheme == 'http') {
      return resolved.replace(scheme: 'https').toString();
    }
    return resolved.scheme == 'https' ? resolved.toString() : '';
  } on FormatException {
    return '';
  }
}

class ItyxbRepository {
  ItyxbRepository({Dio? dio, this.clock = DateTime.now})
    : http = HomeworkTransport(
        dio ??
            Dio(
              BaseOptions(
                connectTimeout: const Duration(seconds: 8),
                receiveTimeout: const Duration(seconds: 15),
              ),
            ),
        const Duration(seconds: 20),
      );

  final DateTime Function() clock;
  final HomeworkTransport http;
  late final HomeworkCoverFetcher coverFetcher = HomeworkCoverFetcher(
    transport: http,
    referer: Uri.https(host, '/Classroom/course/learning'),
  );
  static const host = 'stu.ityxb.com';
  static final cookiePattern = RegExp(r'^ityxb_sss=[^\s;,]+$');
  String? lastUserName;
  Future<Object?> _result(
    String path,
    String cookie,
    CancelToken token, {
    Map<String, String>? query,
    String? form,
  }) async {
    if (!cookiePattern.hasMatch(cookie)) {
      throw const HomeworkAuthentication();
    }
    final uri = Uri.https(
      host,
      '/back/$path',
      form != null
          ? null
          : {...?query, 't': clock().millisecondsSinceEpoch.toString()},
    );
    final response = await http.request(
      uri,
      token,
      form: form,
      headers: {'Cookie': cookie},
    );
    final Object? decoded;
    try {
      decoded = jsonDecode(response.data ?? '');
    } on FormatException {
      throw const FormatException('Invalid Ityxb response');
    }
    if (decoded is! Map<String, dynamic>) {
      throw const FormatException('Invalid Ityxb response');
    }
    final json = decoded;
    final result = json['resultObject'];
    if (result == 'needLogin') throw const HomeworkAuthentication();
    if (json['success'].toString().toLowerCase() != 'true' &&
        !json.containsKey('resultObject')) {
      if (const {'171000', '171001'}.contains(json['code'].toString())) {
        throw const HomeworkAuthentication();
      }
      final message = json['errorMessage']?.toString().trim() ?? '';
      throw FormatException(message.isEmpty ? 'Ityxb request failed' : message);
    }
    return result;
  }

  Future<String?> _sessionUserName(String cookie, CancelToken token) async {
    final user = await _result('bxg_anon/user/loginInfo', cookie, token);
    final name = user is Map ? user['name']?.toString().trim() ?? '' : '';
    return name.isEmpty ? null : name;
  }

  Future<bool> validateSession(String cookie, CancelToken token) async {
    try {
      final name = await _sessionUserName(cookie, token);
      return name != null;
    } on HomeworkAuthentication {
      return false;
    }
  }

  Future<String> login(
    String username,
    String password,
    CancelToken token,
  ) async {
    final response = await http.request(
      Uri.https(host, '/back/bxg_anon/login'),
      token,
      form: Uri(
        queryParameters: {
          'username': username,
          'password': password,
          'automaticLogon': 'true',
        },
      ).query,
    );
    // 取首个非空有效会话值；服务端可能先下发 `ityxb_sss=; Max-Age=0` 再下发新值。
    final cookie = (response.headers['set-cookie'] ?? [])
        .map((line) => line.split(';').first.trim())
        .where(cookiePattern.hasMatch)
        .firstOrNull;
    if (cookie == null) {
      throw const FormatException('Ityxb login returned no session');
    }
    final name = await _sessionUserName(cookie, token);
    if (name == null) {
      throw const HomeworkAuthentication();
    }
    lastUserName = name;
    return cookie;
  }

  List<Map<String, dynamic>> _items(Object? result) {
    final items = result is Map ? result['items'] : null;
    if (items == null) return [];
    if (items is! List || items.any((v) => v is! Map<String, dynamic>)) {
      throw const FormatException('Invalid items');
    }
    return items.cast<Map<String, dynamic>>();
  }

  Future<List<ItyxbCourseHomework>> snapshot(
    String raw,
    CancelToken token,
  ) async {
    final items = _items(
      await _result(
        'bxg/course/getHaveList',
        raw,
        token,
        form: 'type=0&pageNumber=1&pageSize=100',
      ),
    );
    final courses = [
      for (final c in items)
        (
          id: c['id']?.toString() ?? '',
          name: c['name']?.toString() ?? '',
          archived: _jsonInt(c['is_archive']) == 1,
          coverUrl: normalizeItyxbCoverUrl(c['photo']),
        ),
    ];
    return loadCourses(courses, (c, group) => course(raw, c, group), token);
  }

  Future<ItyxbCourseHomework> course(
    String raw,
    ItyxbCourse course,
    CancelToken token,
  ) async {
    if (course.id.isEmpty) throw const FormatException('Missing course id');
    Future<List<Map<String, dynamic>>> fetch(int type) async => _items(
      await _result(
        'bxg/my/busywork/list',
        raw,
        token,
        query: {
          'status': '',
          'name': '',
          'pageNumber': '1',
          'pageSize': '100',
          'courseId': course.id,
          'type': type.toString(),
        },
      ),
    );
    var items = await fetch(course.archived ? 2 : 1);
    if (items.isEmpty) items = await fetch(course.archived ? 1 : 2);
    final now = schoolWallTime(clock());
    return (
      course: course,
      tasks: items.map((i) => ItyxbTask(course, i)).toList()
        ..sort((a, b) => compareItyxb(a, b, now)),
    );
  }
}
