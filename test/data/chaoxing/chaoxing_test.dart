import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hatucampushub/data/chaoxing/chaoxing_parser.dart';
import 'package:hatucampushub/data/chaoxing/chaoxing_repository.dart';
import 'package:hatucampushub/data/chaoxing/chaoxing_controller.dart';
import 'package:hatucampushub/data/chaoxing/chaoxing_web_session.dart';
import 'package:hatucampushub/data/homework/homework_time.dart';
import 'package:hatucampushub/data/homework/homework_transport.dart';
import 'package:hatucampushub/data/homework/homework_vault_store.dart';
import 'package:hatucampushub/data/security/password_protection.dart';

import '../homework/homework_fakes.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('封面请求无平台 Cookie，相同 URL 复用成功解码的位图', () async {
    final fixture = FixtureAdapter(
      (_) => ResponseBody.fromBytes(
        base64Decode(
          'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR4nGP4////fwAJ+wP9KobjigAAAABJRU5ErkJggg==',
        ),
        200,
      ),
    );
    final repo = ChaoxingRepository(dio: fixture.client());
    for (var i = 0; i < 2; i++) {
      final image = await repo.cover(
        'https://cover.invalid/image.png',
        CancelToken(),
      );
      expect(image?.width, 1);
      image?.dispose();
    }
    expect(fixture.requests.single.headers.containsKey('Cookie'), isFalse);
    final peeked = repo.peekCover('https://cover.invalid/image.png');
    expect(peeked?.width, 1);
    peeked?.dispose();
  });
  test('并发封面请求合并为单次网络下载，单方取消不打断同 URL 等待方', () async {
    final gate = Completer<ResponseBody>();
    final png = base64Decode(
      'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR4nGP4////fwAJ+wP9KobjigAAAABJRU5ErkJggg==',
    );
    final fixture = FixtureAdapter((_) => gate.future);
    final repo = ChaoxingRepository(dio: fixture.client());
    const url = 'https://cover.invalid/shared.png';
    expect(repo.peekCover(url, targetWidth: 64), isNull);
    final tokenA = CancelToken();
    final tokenB = CancelToken();
    final first = repo.cover(url, tokenA, targetWidth: 64);
    final second = repo.cover(url, tokenB, targetWidth: 64);
    final cancelled = expectLater(first, throwsA(isA<DioException>()));
    tokenA.cancel();
    await cancelled;
    gate.complete(ResponseBody.fromBytes(png, 200));
    final image = await second;
    expect(image, isNotNull);
    image?.dispose();
    expect(fixture.requests, hasLength(1));
    final cached = repo.peekCover(url, targetWidth: 64);
    expect(cached, isNotNull);
    cached?.dispose();
  });
  test(
    'fullDateIsTakenAsIs',
    () => expect(
      parseCxDateTime('2026-12-01 23:59:30', DateTime.utc(2027, 6)),
      DateTime.utc(2026, 12, 1, 23, 59, 30),
    ),
  );
  test(
    'shortDateInEarlyJanuaryBelongsToLastDecember',
    () => expect(
      parseCxDateTime('12-28 23:59', DateTime.utc(2027, 1, 5)),
      DateTime.utc(2026, 12, 28, 23, 59),
    ),
  );
  test(
    'shortDateInLateDecemberRollsIntoNextJanuary',
    () => expect(
      parseCxDateTime('01-05 08:00', DateTime.utc(2026, 12, 20)),
      DateTime.utc(2027, 1, 5, 8),
    ),
  );
  test('shortDateWithinTheYearStaysInTheYear', () {
    final today = DateTime.utc(2026, 11, 24);
    expect(
      parseCxDateTime('11-30 12:00', today),
      DateTime.utc(2026, 11, 30, 12),
    );
    expect(
      parseCxDateTime('10-01 12:00', today),
      DateTime.utc(2026, 10, 1, 12),
    );
  });
  test(
    'leapDayPicksTheNearestYearThatHasIt',
    () => expect(
      parseCxDateTime('02-29 09:00', DateTime.utc(2028, 3)),
      DateTime.utc(2028, 2, 29, 9),
    ),
  );
  test('garbageIsNull', () {
    for (final text in ['截止时间未设置', '13-40 25:00', '2026-02-29 12:00']) {
      expect(parseCxDateTime(text, DateTime.utc(2026)), isNull);
    }
  });
  test('合并捕获、清理范围与重定向边界', () async {
    final web = MemoryWeb();
    web.values[Uri.https(cxHosts.first)] = {'_uid': '1', 'name': 'old'};
    web.values[Uri.https(cxHosts.last)] = {'UID': 'x', 'name': 'new'};
    final session = ChaoxingWebSession(web);
    await session.prepareLogin();
    expect(web.expired.length, 8);
    web.values[Uri.https(cxHosts.first)] = {'_uid': '1', 'name': 'old'};
    web.values[Uri.https(cxHosts.last)] = {'UID': 'x', 'name': 'new'};
    expect(
      await session.waitForLogin(() => Uri.https(cxHosts.last), CancelToken()),
      '_uid=1; name=new; UID=x',
    );
    final fixture = FixtureAdapter(
      (_) => body(
        '',
        status: 302,
        headers: {
          'location': ['https://other.invalid/'],
        },
      ),
    );
    await expectLater(
      ChaoxingRepository(dio: fixture.client())
          .snapshot('_uid=1; UID=x', DateTime.utc(2026), CancelToken()),
      throwsFormatException,
    );
    expect(fixture.requests.length, 1);
  });
  test('清理失败时继续清完其余 Cookie 与域，最后抛受控异常', () async {
    final web = MemoryWeb()
      ..values[Uri.https(cxHosts.first)] = {'_uid': '1'}
      ..values[Uri.https(cxHosts[1])] = {'UID': 'x'}
      ..refused.add('_uid')
      ..failing.add('UID');
    await expectLater(
      ChaoxingWebSession(web).prepareLogin(),
      throwsA(isA<HomeworkCookieExpiryFailed>()),
    );
    expect(web.expired.map((e) => (e.$1.host, e.$2.name, e.$3)), [
      ('chaoxing.com', '_uid', null),
      ('chaoxing.com', '_uid', '.chaoxing.com'),
      ('i.chaoxing.com', 'UID', null),
      ('i.chaoxing.com', 'UID', '.chaoxing.com'),
    ]);
  });
  test('安全前缀 Cookie 过期带 isSecure，__Host- 不带 domain', () async {
    final web = MemoryWeb()
      ..values[Uri.https(cxHosts.first)] = {
        '__Host-sid': 'h',
        '__Secure-x': 's',
        'plain': 'p',
      };
    await ChaoxingWebSession(web).prepareLogin();
    expect(
      web.expired.map((e) => (e.$2.name, e.$3, e.$2.path, e.$2.isSecure)),
      [
        ('__Host-sid', null, '/', true),
        ('__Secure-x', null, '/', true),
        ('__Secure-x', '.chaoxing.com', '/', true),
        ('plain', null, '/', false),
        ('plain', '.chaoxing.com', '/', false),
      ],
    );
  });
  test('关闭登录页后立即结束轮询', () async {
    final token = CancelToken();
    final pending = expectLater(
      ChaoxingWebSession(MemoryWeb())
          .waitForLogin(() => Uri.parse(cxLoginUrl), token),
      throwsA(isA<DioException>()),
    );
    // 先让轮询进入等待，再取消；不等满 600 ms 就应退出。
    await Future<void>.delayed(const Duration(milliseconds: 50));
    final watch = Stopwatch()..start();
    token.cancel();
    await pending;
    expect(watch.elapsedMilliseconds, lessThan(300));
  });
  test('部分失败、截止补全与单课刷新', () async {
    var examFails = false;
    var loginExpired = false;
    final fixture = FixtureAdapter((r) {
      final p = r.uri.path;
      if (p.endsWith('courselistdata')) {
        return body(
          [1, 2]
              .map(
                (i) =>
                    '<li class="course" courseId="$i" clazzId="3"><li>nested</li><a class="course-name" title="C$i">',
              )
              .join(),
        );
      }
      if (p.endsWith('stucoursemiddle')) {
        if (loginExpired) return body('fanyalogin');
        return r.uri.queryParameters['courseid'] == '1'
            ? body('', status: 500)
            : body(
                '<input id="enc" value="s"><input id="workEnc" value="w"><input id="examEnc" value="e">',
              );
      }
      if (p.endsWith('exam-list')) {
        return body('', status: examFails ? 500 : 200);
      }
      if (p.endsWith('work/list')) {
        return body(
          '<li onclick="goTask(this);" data="https://mooc1.chaoxing.com/detail"><p class="overHidden2">W</p><p class="status">待交</p></li>',
        );
      }
      return body('作答时间：<em>起</em> 至 <em>01-02 08:00</em>');
    });
    final c = ChaoxingController(
      storage: MemorySecrets(),
      repository: ChaoxingRepository(dio: fixture.client()),
      clock: () => DateTime.utc(2026),
    );
    await c.refresh(replacement: '_uid=1; UID=x');
    expect(c.failedCount, 1);
    expect(c.todo.single.title, 'W');
    expect(c.dueSoon, isTrue);
    final exam = fixture.requests.singleWhere(
      (r) => r.uri.path.endsWith('exam-list'),
    );
    expect(exam.uri.queryParameters['clazzid'], '3');
    final before = fixture.requests.length;
    await c.refreshCourse(c.courses.last);
    expect(
      fixture.requests
          .skip(before)
          .any((r) => r.uri.path.endsWith('courselistdata')),
      isFalse,
    );
    final previous = c.courses;
    loginExpired = true;
    await c.refreshCourse(c.courses.last);
    expect(c.courses, same(previous));
    loginExpired = false;
    final first = c.courses.first;
    examFails = true;
    await c.refreshCourse(c.courses.last);
    expect(c.courses.first, first);
    expect(c.courses.last.failed, isTrue);
    expect(c.courses.last.works.single.title, 'W');
    expect(c.courses.last.exams, isEmpty);
    expect(c.failedCount, 2);
    expect(c.todo.single.title, 'W');
    final snapshot = c.courses;
    await c.refresh();
    expect(c.courses, same(snapshot));
    expect(c.error, isNotNull);
  });
  test('已替换的请求和登录页不能清除新会话', () async {
    final entered = Completer<void>();
    final lateResponse = Completer<ResponseBody>();
    final adapter = FixtureAdapter((r) {
      if (r.headers['Cookie'] == '_uid=1; UID=a') {
        entered.complete();
        return lateResponse.future;
      }
      return body('');
    });
    final secrets = MemorySecrets();
    final c = ChaoxingController(
      storage: secrets,
      repository: ChaoxingRepository(dio: adapter.client()),
    );
    final callback = c.loginCallback();
    final pending = expectLater(
      c.refresh(replacement: '_uid=1; UID=a'),
      throwsA(isA<DioException>()),
    );
    await entered.future;
    await c.refresh(replacement: '_uid=2; UID=b');
    lateResponse.complete(body('', status: 401));
    await pending;
    await expectLater(callback('_uid=1; UID=a'), throwsA(isA<DioException>()));
    expect(c.needLogin, isFalse);
    expect(secrets.values.values.single, contains('UID=b'));
  });
  test('48 小时使用半开区间', () {
    final now = DateTime.utc(2026);
    expect(dueWithin48(now, now), isTrue);
    expect(dueWithin48(now.add(const Duration(hours: 48)), now), isFalse);
    expect(
      dueWithin48(now.subtract(const Duration(microseconds: 1)), now),
      isFalse,
    );
  });
  test('短日期允许多个空白，隐藏字段取首个', () {
    expect(
      parseCxDateTime('截止 11-30  \t08:00', DateTime.utc(2026, 11, 24)),
      DateTime.utc(2026, 11, 30, 8),
    );
    expect(
      parseCxMeta('<input id="enc" value="a"><input id="enc" value="b">'),
      containsPair('enc', 'a'),
    );
  });
  test('离开登录页后即使落在名单外子域也开始读固定域 Cookie', () async {
    final web = MemoryWeb()
      ..values[Uri.https('i.chaoxing.com')] = {'_uid': '1', 'UID': 'x'};
    final addresses = [
      Uri.parse(cxLoginUrl),
      Uri.https('i.mooc.chaoxing.com', '/space/index'),
    ];
    var reads = 0;
    final raw = await ChaoxingWebSession(web)
        .waitForLogin(() => addresses[min(reads++, 1)], CancelToken());
    expect(raw, '_uid=1; UID=x');
    expect(reads, 2);
  });
  test('存储中的无效 Cookie 转需登录，落盘失败不阻断加载', () async {
    final seeded = MemorySecrets();
    await HomeworkVaultStore(storage: seeded)
        .writeSession('chaoxing', 'invalid-cookie');
    final secrets = _FailingWrites()..values.addAll(seeded.values);
    final c = ChaoxingController(
      storage: secrets,
      repository: ChaoxingRepository(
        dio: FixtureAdapter((_) => body('')).client(),
      ),
    );
    await c.refresh();
    expect(c.needLogin, isTrue);
    expect(c.error, isNull);
    expect(secrets.values, isEmpty);
    await c.refresh(replacement: '_uid=1; UID=x');
    expect(c.loaded, isTrue);
    expect(c.error, isNull);
  });
  test('普通刷新不使登录页回调失效', () async {
    final c = ChaoxingController(
      storage: MemorySecrets(),
      repository: ChaoxingRepository(
        dio: FixtureAdapter((_) => body('')).client(),
      ),
    );
    final callback = c.loginCallback();
    await c.refresh();
    expect(c.needLogin, isTrue);
    await callback('_uid=1; UID=x');
    expect(c.cookie, '_uid=1; UID=x');
    expect(c.loaded, isTrue);
  });
  test('超星换号清除旧姓名，迟到的旧账号结果不能带回旧姓名', () async {
    final repo = _NamedSnapshots();
    final controller = ChaoxingController(
      storage: MemorySecrets(),
      repository: repo,
    );
    addTearDown(controller.dispose);
    await controller.refresh(replacement: '_uid=1; UID=a');
    expect(controller.displayName, '甲');

    final previous = expectLater(
      controller.refresh(),
      throwsA(isA<DioException>()),
    );
    await repo.oldStarted.future;
    await controller.refresh(replacement: '_uid=2; UID=b');
    expect(controller.uid, '2');
    expect(controller.displayName, isNull);

    repo.oldName.complete('迟到的甲');
    await previous;
    expect(controller.uid, '2');
    expect(controller.displayName, isNull);
  });
  test('会话 Cookie 必须有非空的 _uid 与 UID', () async {
    final c = ChaoxingController(storage: MemorySecrets());
    expect(c.validCookie('_uid=1; UID=a=b'), isTrue);
    for (final raw in ['_uid=; UID=x', '_uid=1; UID= ', '_uid; UID=x']) {
      expect(c.validCookie(raw), isFalse, reason: raw);
    }
    await expectLater(
      c.refresh(replacement: '_uid=; UID=x'),
      throwsFormatException,
    );
  });
  test('about:blank 不算离开登录页，空值 Cookie 不算捕获', () async {
    final origin = Uri.https('i.chaoxing.com');
    final values = {'_uid': '1', 'UID': 'x'};
    final web = MemoryWeb()..values[origin] = values;
    final addresses = [
      Uri.parse('about:blank'),
      Uri.parse(cxLoginUrl),
      Uri.https('i.chaoxing.com'),
    ];
    var reads = 0;
    final raw = await ChaoxingWebSession(web).waitForLogin(() {
      final uri = addresses[min(reads++, 2)];
      // 空白页上有残留的有效值；首次到达 HTTPS 页时改为空值。
      if (reads == 3) values['_uid'] = '';
      if (reads == 4) values['_uid'] = '2';
      return uri;
    }, CancelToken());
    expect(raw, '_uid=2; UID=x');
    expect(reads, 4);
  });
  test('解析器缺标题回空串，由界面补文案', () {
    final course = parseCxCourses(
      '<li class="course" courseId="1" clazzId="2"><a class="course-name" title=" ">',
    ).single;
    expect(course.title, '');
    final task = parseCxTasks(
      '<li onclick="goTask(this);" data="https://mooc1.chaoxing.com/d"><p class="status">待交</p></li>',
      course,
      CxKind.work,
    ).single;
    expect(task.title, '');
  });
  test('解析现行课程卡片的隐藏字段、乱序属性与封面', () {
    final courses = parseCxCourses('''
<ul id="courseList">
  <li class="w_couritem">
    <input type="hidden" class="courseId" value="265998423">
    <input type="hidden" class="clazzId" value="98765">
    <div class="course-cover"><img class="cover" src="/images/loading.gif" data-src="//p.ananas.chaoxing.com/star3/270_160c/a.jpg"></div>
    <span class="course-name" title="军事理论课"></span>
    <p class="line2" title="张老师"></p>
    <a href="/mooc-ans/visit/stucoursemiddle?courseid=265998423&clazzid=98765&cpi=166457817">进入</a>
  </li>
  <div class="course">
    <input name="courseId" value="2"><input name="classId" value="3">
    <div class="course-cover"><img src="https://p.cldisk.com/star3/hash/cover.jpg"></div>
    <span class="course-name">英语</span><p class="color3" title="李老师"></p>
  </div>
</ul>
''');

    expect(courses, hasLength(2));
    expect(courses[0].courseId, '265998423');
    expect(courses[0].classId, '98765');
    expect(courses[0].cpi, '166457817');
    expect(courses[0].title, '军事理论课');
    expect(courses[0].teacher, '张老师');
    expect(
      courses[0].coverUrl,
      'https://p.ananas.chaoxing.com/star3/270_160c/a.jpg',
    );
    expect(courses[1].courseId, '2');
    expect(courses[1].classId, '3');
    expect(courses[1].title, '英语');
    expect(courses[1].teacher, '李老师');
    expect(courses[1].coverUrl, 'https://p.cldisk.com/star3/hash/cover.jpg');
  });
  test('ChaoxingController.logout 触发 WebView 清理且异常不阻塞注销', () async {
    var cleared = 0;
    final c = ChaoxingController(
      storage: MemorySecrets(),
      clearWebSession: () async {
        cleared++;
        throw StateError('webview unavailable');
      },
    );
    addTearDown(c.dispose);
    await c.logout();
    expect(cleared, 1);
    expect(c.needLogin, isTrue);
    expect(c.cookie, isNull);
  });
}

class _FailingWrites extends MemorySecrets {
  @override
  Future<void> write(SecretPurpose purpose, String value) =>
      Future.error(StateError('write failed'));
}

class _NamedSnapshots extends ChaoxingRepository {
  final oldStarted = Completer<void>();
  final oldName = Completer<String>();
  bool _first = true;

  @override
  Future<({List<HomeworkCourse> courses, String? displayName})> snapshot(
    String cookie,
    DateTime today,
    CancelToken token,
  ) async {
    if (parseCxCookieUid(cookie) != '1') {
      return (courses: const <HomeworkCourse>[], displayName: null);
    }
    if (_first) {
      _first = false;
      return (courses: const <HomeworkCourse>[], displayName: '甲');
    }
    oldStarted.complete();
    return (
      courses: const <HomeworkCourse>[],
      displayName: await oldName.future,
    );
  }
}
