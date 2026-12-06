import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hatucampushub/data/core/borrow_submission_payload.dart';
import 'package:hatucampushub/data/core/school_api.dart';
import 'package:hatucampushub/data/core/school_endpoints.dart';
import 'package:hatucampushub/data/core/school_errors.dart';
import 'package:hatucampushub/data/core/school_session.dart';
import 'package:hatucampushub/data/core/student_profile.dart';
import 'package:hatucampushub/data/core/week_date.dart';

void main() {
  const session = SchoolSession(
    account: 'synthetic',
    token: 'synthetic',
    profile: StudentProfile(account: 'synthetic'),
  );

  Map<String, String> payload() {
    final date = WeekDate.today().addDays(1).date;
    return {
      'classroomIds': 'synthetic-room',
      'week': '',
      'weekday': '',
      'applyReason': 'synthetic reason',
      'nodeNumber': '12',
      'phone': '13800000000',
      'userIds': 'synthetic-reviewer,',
      'hdrs': '10',
      'jyyt': '8',
      'sfdmt': '0',
      'borrwdata': date,
    };
  }

  test('schoolFormIsJsonInBodyAndNotQueryString', () async {
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    addTearDown(() => server.close(force: true));
    final body = payload();
    validateBorrowSubmissionPayload(body, WeekDate.today());
    final captured = Completer<String>();
    final listener = server.listen((request) async {
      final header = StringBuffer()
        ..write('${request.method} ${request.uri} HTTP/1.1\r\n');
      request.headers.forEach((name, values) {
        header.write('$name: ${values.join(', ')}\r\n');
      });
      final raw = await utf8.decoder.bind(request).join();
      captured.complete('$header\r\n$raw');
      request.response.write('{"code":"1"}');
      await request.response.close();
    });
    addTearDown(listener.cancel);
    final api = SchoolApi(baseUrl: 'http://127.0.0.1:${server.port}');
    final result = await api.submitBorrow(session, body);
    final request = await captured.future;
    expect(result.body['code'], '1');
    expect(
      request,
      startsWith('POST ${SchoolEndpoints.submitBorrow} HTTP/1.1'),
    );
    expect(request, contains('application/json'));
    expect(request.split('\r\n').first, isNot(contains('?')));
    expect(
      jsonDecode(request.split('\r\n\r\n').last)['classroomIds'],
      'synthetic-room',
    );
  });

  test('droppedSubmissionConnectionIsNotRetriedAndIsUnknown', () async {
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    addTearDown(() => server.close(force: true));
    var hits = 0;
    final listener = server.listen((request) async {
      hits++;
      final socket = await request.response.detachSocket();
      socket.destroy();
    });
    addTearDown(listener.cancel);
    final api = SchoolApi(baseUrl: 'http://127.0.0.1:${server.port}');
    await expectLater(
      api.submitBorrow(session, payload()),
      throwsA(isA<BorrowSubmissionUnknownException>()),
    );
    expect(hits, 1);
  });

  test('timeoutDisconnectAndRejectedHtmlStayUnknown', () async {
    final broken = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    addTearDown(() => broken.close(force: true));
    final listener = broken.listen((request) async {
      request.response.write('<html>broken</html>');
      await request.response.close();
    });
    addTearDown(listener.cancel);
    final api = SchoolApi(baseUrl: 'http://127.0.0.1:${broken.port}');
    await expectLater(
      api.submitBorrow(session, payload()),
      throwsA(isA<BorrowSubmissionUnknownException>()),
    );
  });

  test('http401DuringSubmitStaysUnconfirmed', () async {
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    addTearDown(() => server.close(force: true));
    final listener = server.listen((request) async {
      request.response.statusCode = 401;
      await request.response.close();
    });
    addTearDown(listener.cancel);
    final api = SchoolApi(baseUrl: 'http://127.0.0.1:${server.port}');
    await expectLater(
      api.submitBorrow(session, payload()),
      throwsA(isA<BorrowSubmissionUnknownException>()),
    );
  });

  test('aSubmissionThatNeverAnswersIsUnknown', () async {
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    addTearDown(() => server.close(force: true));
    var hits = 0;
    final listener = server.listen((request) {
      hits++;
    });
    addTearDown(listener.cancel);
    final api = SchoolApi(baseUrl: 'http://127.0.0.1:${server.port}');
    await expectLater(
      api.submitBorrow(session, payload()),
      throwsA(isA<BorrowSubmissionUnknownException>()),
    );
    expect(hits, 1);
  });
}
