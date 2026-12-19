import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hatucampushub/data/homework/homework_transport.dart';
import 'package:hatucampushub/data/ityxb/ityxb_web_session.dart';

class _Port implements HomeworkWebPort {
  int reads = 0;
  bool ready = false;
  bool fail = false;

  @override
  Future<List<HomeworkCookie>> cookies(Uri origin) async {
    reads++;
    if (fail) throw StateError('读取失败');
    return [if (ready) const HomeworkCookie('ityxb_sss', value: 'fixture')];
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  testWidgets('传智跳转提前唤醒，普通令牌仍在第 600 毫秒检查', (tester) async {
    final old = CancelToken();
    final current = HomeworkLoginToken();
    final ports = [_Port(), _Port()];
    final accepted = <int>[];
    for (final (i, token) in [old, current].indexed) {
      unawaited(
        ItyxbWebSession(ports[i])
            .waitForLogin(
              () => null,
              token,
              validateSession: (_, _) async => true,
            )
            .then((_) => accepted.add(i)),
      );
    }
    await tester.idle();
    await tester.pump(const Duration(milliseconds: 100));
    for (final port in ports) {
      port.ready = true;
    }
    current.pageReady();
    await tester.idle();
    expect(accepted, [1]);
    await tester.pump(const Duration(milliseconds: 499));
    expect(accepted, [1]);
    await tester.pump(const Duration(milliseconds: 1));
    expect(accepted, [1, 0]);
    expect(ports.map((p) => p.reads), [2, 2]);
    current.cancel();
    old.cancel();
  });

  testWidgets('跳转后会话静默生效，保留原第 600 毫秒兜底', (tester) async {
    final token = HomeworkLoginToken();
    final port = _Port();
    final accepted = ItyxbWebSession(port)
        .waitForLogin(() => null, token, validateSession: (_, _) async => true);
    await tester.idle();
    await tester.pump(const Duration(milliseconds: 100));
    token.pageReady();
    await tester.idle();
    expect(port.reads, 2);
    await tester.pump(const Duration(milliseconds: 200));
    port.ready = true;
    await tester.pump(const Duration(milliseconds: 299));
    expect(port.reads, 2);
    await tester.pump(const Duration(milliseconds: 1));
    expect(port.reads, 3);
    expect(await accepted, 'ityxb_sss=fixture');
    token.cancel();
  });

  testWidgets('异常重试无残留，慢验证越过截止点只补查一次', (tester) async {
    final token = HomeworkLoginToken();
    final port = _Port();
    final gate = Completer<bool>();
    var checks = 0;
    Future<String> start() => ItyxbWebSession(port).waitForLogin(
      () => null,
      token,
      validateSession: (_, _) async {
        checks++;
        return gate.future;
      },
    );
    final failed = expectLater(start(), throwsStateError);
    await tester.idle();
    port.fail = true;
    token.pageReady();
    await failed;
    port.fail = false;
    final cancelled = expectLater(start(), throwsA(isA<DioException>()));
    await tester.idle();
    expect(port.reads, 3);
    port.ready = true;
    token.pageReady();
    await tester.idle();
    expect(checks, 1);
    await tester.pump(const Duration(seconds: 2));
    expect(checks, 1);
    gate.complete(false);
    await tester.idle();
    expect(checks, 2);
    await tester.pump(const Duration(milliseconds: 599));
    expect(checks, 2);
    token.cancel();
    await cancelled;
  });

  testWidgets('连续事件合并，验证串行，拒绝后兜底，取消后不再读取', (tester) async {
    final token = HomeworkLoginToken();
    final port = _Port();
    final gate = Completer<bool>();
    var checks = 0;
    final result = ItyxbWebSession(port).waitForLogin(
      () => null,
      token,
      validateSession: (_, _) async {
        checks++;
        return gate.future;
      },
    );
    final cancelled = expectLater(result, throwsA(isA<DioException>()));
    await tester.idle();
    port.ready = true;
    token.pageReady();
    await tester.idle();
    expect(checks, 1);
    for (var i = 0; i < 100; i++) {
      token.pageReady();
    }
    await tester.pump(const Duration(milliseconds: 50));
    expect(checks, 1);
    gate.complete(false);
    await tester.idle();
    await tester.pump(const Duration(milliseconds: 199));
    expect(checks, 1);
    await tester.pump(const Duration(milliseconds: 1));
    expect(checks, 2);
    await tester.pump(const Duration(milliseconds: 600));
    expect(checks, 3);
    token.cancel();
    token.pageReady();
    await tester.idle();
    await cancelled;
    await tester.pump(const Duration(seconds: 1));
    expect(port.reads, 4);
  });
}
