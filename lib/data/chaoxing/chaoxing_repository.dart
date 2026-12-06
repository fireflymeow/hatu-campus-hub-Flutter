import 'dart:async';
import 'dart:math' show min;
import 'dart:ui' as ui;

import 'package:dio/dio.dart';

import '../homework/homework_cover_fetcher.dart';
import '../homework/homework_transport.dart';
import 'chaoxing_parser.dart';
import 'chaoxing_web_session.dart';

class ChaoxingRepository {
  ChaoxingRepository({Dio? dio})
    : http = HomeworkTransport(
        dio ??
            Dio(
              BaseOptions(
                connectTimeout: const Duration(seconds: 5),
                receiveTimeout: const Duration(seconds: 12),
              ),
            ),
        const Duration(seconds: 15),
      );

  final HomeworkTransport http;
  late final HomeworkCoverFetcher coverFetcher = HomeworkCoverFetcher(
    transport: http,
    referer: Uri.https(_visit, '/'),
  );
  static const _visit = 'mooc1-1.chaoxing.com';
  static final _loginPattern = RegExp('passport2-static|fanyalogin|用户登录');
  String? lastUserName;

  /// 同步命中已解码的封面缓存，返回的图像句柄由调用方负责 dispose。
  ui.Image? peekCover(String url, {int? targetWidth}) =>
      coverFetcher.peekCover(url, targetWidth: targetWidth);

  /// 返回调用方持有的图像句柄，使用完后需 dispose。
  Future<ui.Image?> cover(String url, CancelToken token, {int? targetWidth}) =>
      coverFetcher.cover(url, token, targetWidth: targetWidth);

  Future<String> _page(
    Uri uri,
    String cookie,
    CancelToken token, {
    String? form,
    bool checkLogin = true,
  }) async {
    for (var hops = 0; hops <= 5; hops++) {
      if (!trustedCx(uri)) {
        throw const FormatException('Untrusted Chaoxing origin');
      }
      final r = await http.request(
        uri,
        token,
        form: form,
        headers: {
          'Cookie': cookie,
          'Accept-Language': 'zh-CN,zh;q=0.9',
          'User-Agent': homeworkDesktopUa,
        },
      );
      final status = r.statusCode!;
      if (const {300, 301, 302, 303, 307, 308}.contains(status)) {
        final location = r.headers.value('location');
        if (location == null || location.isEmpty) break;
        uri = uri.resolve(location);
        form = null;
        continue;
      }
      if (status < 200 || status >= 300) {
        throw const FormatException('Chaoxing page unavailable');
      }
      final html = r.data ?? '';
      if (checkLogin && _loginPattern.hasMatch(html)) {
        throw const HomeworkAuthentication();
      }
      return html;
    }
    throw const FormatException('Invalid Chaoxing redirect');
  }

  Future<List<HomeworkCourse>> snapshot(
    String cookie,
    DateTime today,
    CancelToken token,
  ) async {
    final html = await _page(
      Uri.https(_visit, '/mooc-ans/visit/courselistdata'),
      cookie,
      token,
      form: 'courseType=1&courseFolderId=0&baseEducation=0&superstarClass=&courseFolderSize=0',
      checkLogin: false,
    );
    final parsedCourses = await parseCxCoursesInBackground(html);
    if (parsedCourses.isEmpty && _loginPattern.hasMatch(html)) {
      throw const HomeworkAuthentication();
    }
    final parsedName = parseCxUserName(html);
    if (parsedName != null) lastUserName = parsedName;
    final courses = await loadCourses(
      parsedCourses,
      (c, group) => course(cookie, c, today, group),
      token,
    );
    if (courses.isNotEmpty && courses.every((c) => c.failed)) {
      throw const FormatException('All Chaoxing courses failed');
    }
    return courses;
  }

  Future<HomeworkCourse> course(
    String cookie,
    CxCourse c,
    DateTime today,
    CancelToken token,
  ) async {
    var failed = false;
    Future<T> attempt<T>(
      Future<T> Function() action,
      T fallback, {
      bool required = true,
    }) async {
      try {
        return await action();
      } on HomeworkAuthentication {
        rethrow;
      } on Exception {
        checkActive(token);
        if (required) failed = true;
        return fallback;
      }
    }

    final meta = await attempt(
      () => _page(
        Uri.https(_visit, '/mooc-ans/visit/stucoursemiddle', {
          'courseid': c.courseId,
          'clazzid': c.classId,
          'vc': '1',
          'cpi': c.cpi,
          'ismooc2': '1',
          'v': '2',
        }),
        cookie,
        token,
      ).then(parseCxMeta),
      <String, String>{},
    );
    Future<List<CxTask>> tasks(CxKind kind) async {
      final exam = kind == CxKind.exam;
      final enc = meta[exam ? 'examEnc' : 'workEnc'] ?? '';
      if (enc.isEmpty || (meta['enc'] ?? '').isEmpty) return [];
      final uri = Uri.https(
        'mooc1.chaoxing.com',
        exam ? '/exam-ans/mooc2/exam/exam-list' : '/mooc2/work/list',
        {
          (exam ? 'courseid' : 'courseId'): c.courseId,
          (exam ? 'clazzid' : 'classId'): c.classId,
          'cpi': (meta['cpi'] ?? '').isEmpty ? c.cpi : meta['cpi']!,
          'ut': 's',
          't': meta['t'] ?? '',
          'stuenc': meta['enc']!,
          'enc': enc,
          if (exam) 'openc': meta['openc'] ?? '',
        },
      );
      return parseCxTasks(await _page(uri, cookie, token), c, kind);
    }

    final lists = await Future.wait([
      attempt(() => tasks(CxKind.work), <CxTask>[]),
      attempt(() => tasks(CxKind.exam), <CxTask>[]),
    ], eagerError: true);
    final works = lists[0];
    final exams = lists[1];
    final timedWorks = List<CxTask>.of(works);
    final pendingIndices = [
      for (var i = 0; i < works.length; i++)
        if (!works[i].done) i,
    ];
    if (pendingIndices.isNotEmpty) {
      final group = CancelToken();
      final subscription = token.whenCancel.asStream().listen(
        (_) => group.cancel(),
      );
      var cursor = 0;
      Future<void> worker() async {
        while (cursor < pendingIndices.length) {
          checkActive(token);
          checkActive(group);
          final idx = pendingIndices[cursor++];
          final task = works[idx];
          timedWorks[idx] = await attempt(
            () async => parseCxTiming(
              task,
              await _page(Uri.parse(task.url), cookie, group),
              today,
            ),
            task,
            required: false,
          );
        }
      }

      try {
        await Future.wait(
          List.generate(min(3, pendingIndices.length), (_) => worker()),
          eagerError: true,
        );
      } finally {
        group.cancel();
        await subscription.cancel();
      }
    }
    return (
      course: c,
      works: timedWorks,
      exams: exams.where((t) => !t.done).toList(),
      failed: failed,
    );
  }
}
