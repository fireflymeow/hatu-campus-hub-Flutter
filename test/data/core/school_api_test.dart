import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hatucampushub/data/core/school_api.dart';
import 'package:hatucampushub/data/core/school_endpoints.dart';
import 'package:hatucampushub/data/core/school_errors.dart';
import 'package:hatucampushub/data/core/school_session.dart';
import 'package:hatucampushub/data/core/student_profile.dart';
import 'package:hatucampushub/data/core/week_date.dart';

const _session = SchoolSession(
  account: 'synthetic',
  token: 'synthetic-token',
  profile: StudentProfile(account: 'synthetic'),
);

class _ObserveHeaders extends HttpOverrides {
  _ObserveHeaders(this.headers);

  final Completer<void> headers;

  @override
  HttpClient createHttpClient(SecurityContext? context) =>
      _ObservedClient(super.createHttpClient(context), headers);
}

class _ObservedClient implements HttpClient {
  _ObservedClient(this.client, this.headers);

  final HttpClient client;
  final Completer<void> headers;

  @override
  set idleTimeout(Duration value) => client.idleTimeout = value;

  @override
  set connectionTimeout(Duration? value) => client.connectionTimeout = value;

  @override
  Future<HttpClientRequest> openUrl(String method, Uri url) async {
    final request = await client.openUrl(method, url);
    headers.complete(request.done.then<void>((_) {}));
    return request;
  }

  @override
  void close({bool force = false}) => client.close(force: force);

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  test('cancellationClosesHttpCallEvenAfterHeadersArrive', () async {
    final server = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
    addTearDown(server.close);
    final sent = Completer<void>();
    final headers = Completer<void>();
    final closed = Completer<void>();
    final listener = server.listen((socket) {
      addTearDown(socket.destroy);
      final request = StringBuffer();
      final subscription = socket.listen((chunk) {
        request.write(ascii.decode(chunk));
        if (!sent.isCompleted && request.toString().contains('\r\n\r\n')) {
          socket.add(
            ascii.encode('HTTP/1.1 200 OK\r\nContent-Length: 10000\r\n\r\n'),
          );
          sent.complete(socket.flush());
        }
      }, onDone: closed.complete);
      addTearDown(subscription.cancel);
    });
    addTearDown(listener.cancel);
    final token = CancelToken();
    final api = SchoolApi(baseUrl: 'http://127.0.0.1:${server.port}');
    final request = HttpOverrides.runWithHttpOverrides(
      () => api.weeks(_session, cancelToken: token),
      _ObserveHeaders(headers),
    );
    final cancelled = expectLater(
      request,
      throwsA(isA<SchoolRequestCancelled>()),
    );
    await sent.future;
    await headers.future;
    token.cancel();
    await cancelled;
    await closed.future;
  });

  test('postsLoginAndReadQueriesWithExactHeaders', () async {
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    addTearDown(() => server.close(force: true));
    final requests =
        <
          ({
            Uri uri,
            String method,
            String? token,
            String? agent,
            String? accept,
            String? cacheControl,
            String? contentType,
            String body,
          })
        >[];
    final listener = server.listen((request) async {
      requests.add((
        uri: request.uri,
        method: request.method,
        token: request.headers.value('token'),
        agent: request.headers.value('user-agent'),
        accept: request.headers.value('accept'),
        cacheControl: request.headers.value('cache-control'),
        contentType: request.headers.value('content-type'),
        body: await utf8.decoder.bind(request).join(),
      ));
      request.response.write(
        request.uri.path == '/login'
            ? '{"code":1,"data":{"token":"synthetic-token","userType":2}}'
            : '{"code":"1","data":[{"week":"第 02 周"},{"week":"第 1 周"}]}',
      );
      await request.response.close();
    });
    addTearDown(listener.cancel);
    final api = SchoolApi(baseUrl: 'http://127.0.0.1:${server.port}');
    final session = await api.login('synthetic+query', 'synthetic-password');
    expect(session.profile, const StudentProfile(account: 'synthetic+query'));
    expect(await api.weeks(session), [1, 2]);
    expect(requests.map((r) => r.method), everyElement('POST'));
    expect(
      requests.map((r) => r.agent),
      everyElement(SchoolEndpoints.userAgent),
    );
    expect(requests.map((r) => r.accept), everyElement('application/json'));
    expect(requests.map((r) => r.cacheControl), everyElement('no-cache'));
    expect(
      requests.map((r) => r.contentType),
      everyElement('application/x-www-form-urlencoded'),
    );
    expect(requests.map((r) => r.body), everyElement(isEmpty));
    expect(requests.first.uri.queryParameters, {
      'userNo': 'synthetic+query',
      'pwd': 'TG9sZWdya3NhVnYvVmpPK0VHWkdmazg0aXRpZVhwT2dhT3M0MHZnMVFRQT0=',
      'encode': '1',
      'captchaData': '',
      'codeVal': '',
    });
    expect(requests.first.token, isNull);
    expect(requests.last.uri.queryParameters, {'semester': ''});
    expect(requests.last.token, 'synthetic-token');
  });

  test('classifiesRedirectsAndRateLimitsWithoutFollowingRedirect', () async {
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    addTearDown(() => server.close(force: true));
    var nextStatus = 200;
    String? nextTarget;
    final listener = server.listen((request) async {
      request.response.statusCode = nextStatus;
      request.response.headers.set('Location', nextTarget ?? '/');
      request.response.headers.set('Retry-After', '9');
      await request.response.close();
    });
    addTearDown(listener.cancel);
    final api = SchoolApi(baseUrl: 'http://127.0.0.1:${server.port}');
    Future<void> read(int status, [String? target]) {
      nextStatus = status;
      nextTarget = target;
      return api.readFeature('/semesterList', _session);
    }

    await expectLater(
      read(302, 'login'),
      throwsA(isA<SchoolAuthenticationException>()),
    );
    await expectLater(
      read(302, 'https://example.invalid/login'),
      throwsA(isA<SchoolNetworkException>()),
    );
    await expectLater(
      read(503),
      throwsA(
        isA<SchoolRateLimitException>().having(
          (error) => error.retryAfterMillis,
          'retryAfterMillis',
          2000,
        ),
      ),
    );
  });

  test('submitsBorrowOnceAndDistinguishesUnknownFromRejection', () async {
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    addTearDown(() => server.close(force: true));
    final payload = {
      'classroomIds': 'synthetic-room',
      'week': '',
      'weekday': '',
      'applyReason': 'synthetic-reason',
      'nodeNumber': '12',
      'phone': '13800000000',
      'userIds': 'synthetic-reviewer,',
      'hdrs': '',
      'jyyt': '8',
      'sfdmt': '0',
      'borrwdata': WeekDate.today().addDays(1).date,
    };
    var requests = 0;
    final listener = server.listen((request) async {
      requests++;
      expect(request.method, 'POST');
      expect(request.uri.path, SchoolEndpoints.submitBorrow);
      expect(request.uri.hasQuery, isFalse);
      expect(request.headers.value('token'), _session.token);
      expect(request.headers.value('cache-control'), isNull);
      expect(
        request.headers.value('content-type'),
        'application/json; charset=utf-8',
      );
      expect(jsonDecode(await utf8.decoder.bind(request).join()), payload);
      request.response.write(switch (requests) {
        1 => '{"code":"1"}',
        2 => '{"code":0,"Msg":"已拒绝"}',
        3 => '{"code":"0","Msg":"未授权访问：/teacher/saveborrowingClassrooms"}',
        _ => '<html>broken</html>',
      });
      await request.response.close();
    });
    addTearDown(listener.cancel);
    final api = SchoolApi(baseUrl: 'http://127.0.0.1:${server.port}');
    expect((await api.submitBorrow(_session, payload)).body, {'code': '1'});
    expect(requests, 1);
    await expectLater(
      api.submitBorrow(_session, payload),
      throwsA(
        isA<BorrowRejectedException>()
            .having((error) => error.authentication, 'authentication', isFalse)
            .having((error) => error.reason, 'reason', '已拒绝'),
      ),
    );
    expect(requests, 2);
    await expectLater(
      api.submitBorrow(_session, payload),
      throwsA(
        isA<BorrowRejectedException>()
            .having((error) => error.authentication, 'authentication', isFalse)
            .having(
              (error) => error.reason,
              'reason',
              '未授权访问：/teacher/saveborrowingClassrooms',
            ),
      ),
    );
    expect(requests, 3);
    await expectLater(
      api.submitBorrow(_session, payload),
      throwsA(isA<BorrowSubmissionUnknownException>()),
    );
    expect(requests, 4);
  });

  test('parsesLargePayloadOverIsolateThreshold', () async {
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    addTearDown(() => server.close(force: true));
    final rows = List.generate(400, (i) => {'msgTitle': '通知-$i-${'x' * 60}'});
    final payload = jsonEncode({'code': '1', 'data': rows});
    expect(utf8.encode(payload).length, greaterThan(16 * 1024));
    final listener = server.listen((request) async {
      request.response.write(payload);
      await request.response.close();
    });
    addTearDown(listener.cancel);
    final api = SchoolApi(baseUrl: 'http://127.0.0.1:${server.port}');
    final response = await api.readFeature('/noticeList', _session);
    expect((response.body['data'] as List), hasLength(400));
  });
}
