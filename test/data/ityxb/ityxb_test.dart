import 'dart:async';
import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hatucampushub/data/homework/homework_transport.dart';
import 'package:hatucampushub/data/ityxb/ityxb_controller.dart';
import 'package:hatucampushub/data/ityxb/ityxb_repository.dart';
import 'package:hatucampushub/data/ityxb/ityxb_web_session.dart';
import 'package:hatucampushub/data/security/password_protection.dart';

import '../homework/homework_fakes.dart';

ResponseBody items(List<Object?> values) => body(
  jsonEncode({
    'resultObject': {'items': values},
  }),
);

Future<bool> _acceptItyxbSession(String cookie, CancelToken token) async =>
    true;

class _DelayedPasswordStorage extends MemorySecrets {
  final entered = Completer<void>();
  final release = Completer<void>();
  @override
  Future<void> write(SecretPurpose purpose, String value) async {
    if (purpose == SecretPurpose.homeworkVault && !entered.isCompleted) {
      final envelope = jsonDecode(value);
      if (envelope is Map<String, dynamic> && envelope['value'] is String) {
        final inner = jsonDecode(envelope['value'] as String);
        if (inner is Map<String, dynamic> &&
            inner['ityxb'] is Map<String, dynamic> &&
            (inner['ityxb'] as Map<String, dynamic>)['password'] != null) {
          entered.complete();
          await release.future;
        }
      }
    }
    await super.write(purpose, value);
  }
}

class _FailingPasswordStorage extends MemorySecrets {
  bool failNextWrite = false;
  final writes = <Map<String, dynamic>>[];

  @override
  Future<void> write(SecretPurpose purpose, String value) async {
    await super.write(purpose, value);
    final envelope = jsonDecode(value) as Map<String, dynamic>;
    final payload =
        jsonDecode(envelope['value'] as String) as Map<String, dynamic>;
    writes.add(payload['ityxb'] as Map<String, dynamic>);
    if (failNextWrite) {
      failNextWrite = false;
      throw StateError('confirmation failed after write');
    }
  }
}

void main() {
  test('红点按上海时间判断截止时刻和 48 小时边界', () async {
    var now = DateTime.utc(2026, 1, 1, 2);
    final adapter = FixtureAdapter(
      (r) => r.uri.path.endsWith('getHaveList')
          ? items([
              {'id': '1'},
            ])
          : items([
              {'busyworkId': 'W', 'end_time': '2026-01-03 10:00:00'},
            ]),
    );
    final c = ItyxbController(
      storage: MemorySecrets(),
      repository: ItyxbRepository(dio: adapter.client()),
      clock: () => now,
    );
    await c.refresh(replacement: 'ityxb_sss=a');
    expect(c.todo.single.id, 'W');
    expect(c.dueSoon, isFalse);
    now = DateTime.utc(2026, 1, 1, 2, 0, 1);
    expect(c.dueSoon, isTrue);
    now = DateTime.utc(2026, 1, 3, 2);
    expect(c.dueSoon, isTrue);
    now = now.add(const Duration(seconds: 1));
    expect(c.dueSoon, isFalse);
  });

  test('网页登录换号会取消旧账号的复验与保存', () async {
    final entered = Completer<void>();
    final response = Completer<ResponseBody>();
    final adapter = FixtureAdapter((request) {
      if (request.uri.path.endsWith('/login')) {
        return body(
          '',
          headers: {
            'set-cookie': ['ityxb_sss=old'],
          },
        );
      }
      if (request.uri.path.endsWith('loginInfo')) {
        entered.complete();
        return response.future;
      }
      return items([]);
    });
    final storage = MemorySecrets();
    final controller = ItyxbController(
      storage: storage,
      probe: Hardware(),
      repository: ItyxbRepository(dio: adapter.client()),
    );
    final old = expectLater(
      controller.saveAccount('old', 'p'),
      throwsA(isA<DioException>()),
    );
    await entered.future;
    await controller.loginCallback()('ityxb_sss=new');
    response.complete(body('{"resultObject":{"name":"old"}}'));
    await old;
    expect(controller.cookie, 'ityxb_sss=new');
    expect(storage.values.keys, [SecretPurpose.homeworkVault]);
    expect(storage.values.values.single, contains('ityxb_sss=new'));
  });

  test('写入中的账密晚于登出完成也无法恢复旧会话', () async {
    final storage = _DelayedPasswordStorage();
    final http = FixtureAdapter(
      (r) => r.uri.path.endsWith('/login')
          ? body(
              '',
              headers: {
                'set-cookie': ['ityxb_sss=old'],
              },
            )
          : body('{"resultObject":{"name":"a"}}'),
    );
    final c = ItyxbController(
      storage: storage,
      probe: Hardware(),
      repository: ItyxbRepository(dio: http.client()),
    );
    final old = expectLater(
      c.saveAccount('old', 'p'),
      throwsA(isA<DioException>()),
    );
    await storage.entered.future;
    final logout = c.logout();
    final reload = c.refresh();
    storage.release.complete();
    await Future.wait([old, logout, reload]);
    expect(storage.values, isEmpty);
    expect(c.needLogin, isTrue);
    expect(c.canRelogin, isFalse);
  });
  test('单课回调晚于换号不得覆盖新快照', () async {
    final entered = Completer<void>();
    final lateResponse = Completer<ResponseBody>();
    var delay = false;
    final http = FixtureAdapter((r) {
      if (r.uri.path.endsWith('getHaveList')) {
        return items([
          {'id': 'shared'},
        ]);
      }
      if (delay && r.headers['Cookie'] == 'ityxb_sss=a') {
        entered.complete();
        return lateResponse.future;
      }
      return items([
        {'busyworkId': r.headers['Cookie']},
      ]);
    });
    final c = ItyxbController(
      storage: MemorySecrets(),
      repository: ItyxbRepository(dio: http.client()),
    );
    await c.refresh(replacement: 'ityxb_sss=a');
    delay = true;
    final old = expectLater(
      c.refreshCourse(c.courses.single),
      throwsA(isA<DioException>()),
    );
    await entered.future;
    await c.refresh(replacement: 'ityxb_sss=b');
    lateResponse.complete(
      items([
        {'busyworkId': 'late'},
      ]),
    );
    await old;
    expect(c.todo.single.id, 'ityxb_sss=b');
  });
  test('网页只取传智会话，作答与查分按状态切换', () async {
    final web = MemoryWeb()
      ..values[Uri.https(ItyxbRepository.host)] = {
        'ityxb_sss': '123',
        'other': 'unused',
      };
    final session = ItyxbWebSession(web);
    expect(await session.capture(), 'ityxb_sss=123');
    for (final status in [0, 1, 3, 4, 5]) {
      final t = ItyxbTask(
        (id: 'a', name: 'A', archived: false, coverUrl: ''),
        {'busyworkId': 'b', 'status': status},
      );
      await session.openTask(t);
      expect(
        web.opened!.path,
        '/${[3, 4].contains(status) ? 'lookPaper' : 'writePaper'}/busywork/b',
      );
      expect(web.opened!.queryParameters, {'courseId': 'a'});
    }
  });

  test('进登录页前清理残留传智 Cookie', () async {
    final origin = Uri.https(ItyxbRepository.host);
    final web = MemoryWeb()
      ..values[origin] = {
        'ityxb_sss': 'stale',
        '__Secure-x': 's',
        '__Host-sid': 'h',
      };
    final session = ItyxbWebSession(web);
    await session.prepareLogin();
    expect(await session.capture(), isNull);
    expect(
      web.expired.map((e) => (e.$2.name, e.$3, e.$2.path, e.$2.isSecure)),
      [
        ('ityxb_sss', null, '/', false),
        ('ityxb_sss', '.stu.ityxb.com', '/', false),
        ('__Secure-x', null, '/', true),
        ('__Secure-x', '.stu.ityxb.com', '/', true),
        ('__Host-sid', null, '/', true),
      ],
    );
  });

  test('清理失败时继续清完其余传智 Cookie，最后抛受控异常', () async {
    final origin = Uri.https(ItyxbRepository.host);
    final web = MemoryWeb()
      ..values[origin] = {'ityxb_sss': 'stale', 'other': 'x'}
      ..refused.add('ityxb_sss')
      ..failing.add('other');
    await expectLater(
      ItyxbWebSession(web).prepareLogin(),
      throwsA(isA<HomeworkCookieExpiryFailed>()),
    );
    expect(web.expired.map((e) => (e.$2.name, e.$3)), [
      ('ityxb_sss', null),
      ('ityxb_sss', '.stu.ityxb.com'),
      ('other', null),
      ('other', '.stu.ityxb.com'),
    ]);
  });

  test('扫码写入会话后自动捕获，格式与手动一致', () async {
    final web = MemoryWeb();
    Timer(const Duration(milliseconds: 100), () {
      web.values[Uri.https(ItyxbRepository.host)] = {'ityxb_sss': 'scan=ok'};
    });
    final raw = await ItyxbWebSession(web).waitForLogin(
      () => ItyxbWebSession.loginUri,
      CancelToken(),
      validateSession: _acceptItyxbSession,
    );
    expect(raw, 'ityxb_sss=scan=ok');
  });

  test('打开登录页时已存在有效会话会立即自动捕获', () async {
    final web = MemoryWeb()
      ..values[Uri.https(ItyxbRepository.host)] = {'ityxb_sss': 'ready'};
    final watch = Stopwatch()..start();
    final raw = await ItyxbWebSession(web).waitForLogin(
      () => ItyxbWebSession.loginUri,
      CancelToken(),
      validateSession: _acceptItyxbSession,
    );
    expect(raw, 'ityxb_sss=ready');
    expect(watch.elapsedMilliseconds, lessThan(300));
  });

  test('服务端复验仅认可返回非空姓名的传智会话', () async {
    var response = '{"resultObject":"needLogin"}';
    final fixture = FixtureAdapter((_) => body(response));
    final repo = ItyxbRepository(dio: fixture.client());
    expect(
      await repo.validateSession('ityxb_sss=scan', CancelToken()),
      isFalse,
    );
    response = '{"resultObject":{"name":""}}';
    expect(
      await repo.validateSession('ityxb_sss=scan', CancelToken()),
      isFalse,
    );
    response = '{"resultObject":{"name":"A"}}';
    expect(await repo.validateSession('ityxb_sss=scan', CancelToken()), isTrue);
    expect(fixture.requests.length, 3);
    expect(
      fixture.requests.every(
        (r) =>
            r.uri.path.endsWith('loginInfo') &&
            r.headers['Cookie'] == 'ityxb_sss=scan',
      ),
      isTrue,
    );
  });

  test('候选会话未通过服务端验证时继续轮询，验证通过后捕获', () async {
    final origin = Uri.https(ItyxbRepository.host);
    final web = MemoryWeb()..values[origin] = {'ityxb_sss': 'intermediate'};
    final rejected = Completer<void>();
    final waiting = ItyxbWebSession(web).waitForLogin(
      () => ItyxbWebSession.loginUri,
      CancelToken(),
      validateSession: (raw, _) async {
        if (raw == 'ityxb_sss=intermediate') {
          if (!rejected.isCompleted) rejected.complete();
          return false;
        }
        return raw == 'ityxb_sss=valid';
      },
    );
    var returned = false;
    unawaited(
      waiting.then<void>((_) {
        returned = true;
      }),
    );
    await rejected.future;
    await Future<void>.delayed(const Duration(milliseconds: 30));
    expect(returned, isFalse);
    web.values[origin] = {'ityxb_sss': 'valid'};
    expect(await waiting, 'ityxb_sss=valid');
    expect(returned, isTrue);
  });

  test('同名传智会话跳过空墓碑并逐一验证到有效值', () async {
    final origin = Uri.https(ItyxbRepository.host);
    final web = MemoryWeb()
      ..extraCookies[origin] = const [
        HomeworkCookie('ityxb_sss'),
        HomeworkCookie('ityxb_sss', value: 'stale'),
        HomeworkCookie('ityxb_sss', value: 'valid'),
        HomeworkCookie('ityxb_sss', value: 'valid'),
      ];
    final session = ItyxbWebSession(web);
    expect(await session.captureCandidates(), [
      'ityxb_sss=stale',
      'ityxb_sss=valid',
    ]);
    final validated = <String>[];
    final raw = await session.waitForLogin(
      () => ItyxbWebSession.loginUri,
      CancelToken(),
      validateSession: (candidate, _) async {
        validated.add(candidate);
        if (candidate == 'ityxb_sss=stale') {
          throw const FormatException('expired');
        }
        return candidate == 'ityxb_sss=valid';
      },
    );
    expect(raw, 'ityxb_sss=valid');
    expect(validated, ['ityxb_sss=stale', 'ityxb_sss=valid']);
  });

  test('关闭登录页后立即结束传智轮询', () async {
    final token = CancelToken();
    final pending = expectLater(
      ItyxbWebSession(MemoryWeb()).waitForLogin(
        () => ItyxbWebSession.loginUri,
        token,
        validateSession: _acceptItyxbSession,
      ),
      throwsA(isA<DioException>()),
    );
    await Future<void>.delayed(const Duration(milliseconds: 50));
    final watch = Stopwatch()..start();
    token.cancel();
    await pending;
    expect(watch.elapsedMilliseconds, lessThan(300));
  });

  test('格式非法的传智会话不会被自动捕获放行', () async {
    final web = MemoryWeb()
      ..values[Uri.https(ItyxbRepository.host)] = {'ityxb_sss': 'bad value'};
    final token = CancelToken();
    final pending = expectLater(
      ItyxbWebSession(web).waitForLogin(
        () => ItyxbWebSession.loginUri,
        token,
        validateSession: _acceptItyxbSession,
      ),
      throwsA(isA<DioException>()),
    );
    await Future<void>.delayed(const Duration(milliseconds: 700));
    token.cancel();
    await pending;
  });
  test('复验失败不写入，保存失败有独立结果', () async {
    var valid = false;
    final fixture = FixtureAdapter((r) {
      if (r.uri.path.endsWith('/login')) {
        return body(
          '',
          headers: {
            'set-cookie': ['other=x', 'ityxb_sss=new; HttpOnly'],
          },
        );
      }
      if (r.uri.path.endsWith('loginInfo')) {
        return body(
          valid
              ? '{"resultObject":{"name":"A"}}'
              : '{"resultObject":"needLogin"}',
        );
      }
      return items([]);
    });
    final secrets = MemorySecrets();
    final c = ItyxbController(
      storage: secrets,
      repository: ItyxbRepository(dio: fixture.client()),
    );
    await c.saveAccount('a+b', 'p &?');
    expect(c.accountNotice, AccountNotice.invalidCredentials);
    expect(secrets.values, isEmpty);
    expect(
      Uri.splitQueryString(fixture.requests.first.data as String)['password'],
      'p &?',
    );
    expect(fixture.requests.first.headers['Cookie'], isNull);
    expect(fixture.requests[1].headers['Cookie'], 'ityxb_sss=new');
    valid = true;
    await c.saveAccount('a+b', 'p &?');
    expect(c.accountNotice, AccountNotice.saveFailed);
    expect(c.loaded, isTrue);
    expect(secrets.values.keys, [SecretPurpose.homeworkVault]);
  });

  test('新密码复验失败时返回失败并保留已有账密', () async {
    var valid = true;
    final adapter = FixtureAdapter((request) {
      if (request.uri.path.endsWith('/login')) {
        return body(
          '',
          headers: {
            'set-cookie': ['ityxb_sss=session'],
          },
        );
      }
      if (request.uri.path.endsWith('loginInfo')) {
        return body(
          valid
              ? '{"resultObject":{"name":"A"}}'
              : '{"resultObject":"needLogin"}',
        );
      }
      return items([]);
    });
    final controller = ItyxbController(
      storage: MemorySecrets(),
      probe: Hardware(),
      repository: ItyxbRepository(dio: adapter.client()),
    );
    addTearDown(controller.dispose);
    expect(await controller.saveCredentials('user', 'old'), isTrue);

    valid = false;
    expect(await controller.saveCredentials('user', 'new'), isFalse);
    expect(controller.accountNotice, AccountNotice.invalidCredentials);
    expect(controller.canRelogin, isTrue);
    expect(await controller.vault.readCredentials('ityxb'), ('user', 'old'));
  });

  test('切换传智账号时新凭据落盘失败，保留旧会话并以旧账号续期', () async {
    final loginUsers = <String>[];
    final storage = _FailingPasswordStorage();
    var expireFirstSession = false;
    final adapter = FixtureAdapter((request) {
      final cookie = request.headers['Cookie'] as String?;
      if (request.uri.path.endsWith('/login')) {
        final user = Uri.splitQueryString(request.data as String)['username']!;
        loginUsers.add(user);
        return body(
          '',
          headers: {
            'set-cookie': ['ityxb_sss=$user-${loginUsers.length}'],
          },
        );
      }
      if (request.uri.path.endsWith('loginInfo')) {
        final name = cookie?.startsWith('ityxb_sss=new-') == true ? 'B' : 'A';
        return body(
          jsonEncode({
            'resultObject': {'name': name},
          }),
        );
      }
      if (expireFirstSession && cookie == 'ityxb_sss=old-1') {
        return body('', status: 401);
      }
      return items([]);
    });
    final controller = ItyxbController(
      storage: storage,
      probe: Hardware(),
      repository: ItyxbRepository(dio: adapter.client()),
    );
    addTearDown(controller.dispose);

    expect(await controller.saveCredentials('old', 'original'), isTrue);
    storage.failNextWrite = true;
    expect(await controller.saveCredentials('new', 'verified'), isFalse);
    expect(controller.accountNotice, AccountNotice.saveFailed);
    expect(controller.username, 'old');
    expect(controller.displayName, 'A');
    expect(controller.cookie, 'ityxb_sss=old-1');
    expect(controller.canRelogin, isTrue);
    expect(await controller.vault.readCredentials('ityxb'), (
      'old',
      'original',
    ));

    expect(
      (await controller.vault.readBucket('ityxb'))?.session,
      'ityxb_sss=old-1',
    );
    expireFirstSession = true;
    await controller.refresh();
    expect(loginUsers, ['old', 'new', 'old']);
    expect(controller.cookie, 'ityxb_sss=old-3');
    expect(controller.loaded, isTrue);

    storage.writes.clear();
    expect(await controller.saveCredentials('new', 'verified'), isTrue);
    expect(controller.cookie, 'ityxb_sss=new-4');
    expect(controller.username, 'new');
    expect(await controller.vault.readCredentials('ityxb'), (
      'new',
      'verified',
    ));
    expect(storage.writes, [
      {'session': 'ityxb_sss=new-4', 'username': 'new', 'password': 'verified'},
    ]);
  });

  test('过期仅重登一次，清 Cookie 保留硬件保护账密', () async {
    var reject = false;
    var logins = 0;
    final fixture = FixtureAdapter((r) {
      if (r.uri.path.endsWith('/login')) {
        logins++;
        return body(
          '',
          headers: {
            'set-cookie': ['ityxb_sss=v$logins'],
          },
        );
      }
      if (r.uri.path.endsWith('loginInfo')) {
        return body('{"resultObject":{"name":"a"}}');
      }
      return reject ? body('', status: 401) : items([]);
    });
    final secrets = MemorySecrets();
    final c = ItyxbController(
      storage: secrets,
      probe: Hardware(),
      repository: ItyxbRepository(dio: fixture.client()),
    );
    await c.saveAccount('a', 'p');
    expect(c.canRelogin, isTrue);
    reject = true;
    await c.refresh();
    expect(logins, 2);
    expect(c.needLogin, isTrue);
    expect(c.courses, isEmpty);
    expect(secrets.values.keys, [SecretPurpose.homeworkVault]);
    final bucket = await c.vault.readBucket('ityxb');
    expect(bucket?.session, isNull);
    expect(bucket?.hasCredentials, isTrue);
    await c.logout();
    expect(secrets.values, isEmpty);
  });
  test('归档先查 type 2，仅合法空结果回查', () async {
    var invalid = false;
    final fixture = FixtureAdapter((r) {
      if (r.uri.path.endsWith('getHaveList')) {
        return items([
          {'id': '1', 'name': 'A', 'is_archive': 1},
        ]);
      }
      if (invalid) return body('{"success":false,"code":171001}');
      return r.uri.queryParameters['type'] == '2'
          ? items([])
          : items([
              {
                'status': '1',
                'busyworkId': 'W',
                'end_time': '2026-01-01 10:00:00.0',
              },
            ]);
    });
    final repo = ItyxbRepository(dio: fixture.client());
    final result = await repo.snapshot('ityxb_sss=a', CancelToken());
    expect(result.single.tasks.single.endAt, DateTime.utc(2026, 1, 1, 10));
    expect(fixture.requests.skip(1).map((r) => r.uri.queryParameters['type']), [
      '2',
      '1',
    ]);
    invalid = true;
    await expectLater(
      repo.course('ityxb_sss=a', result.single.course, CancelToken()),
      throwsA(isA<HomeworkAuthentication>()),
    );
    expect(fixture.requests.length, 4);
  });
  test('登出取消在途复验，迟到 Cookie 和密码无法写回', () async {
    final entered = Completer<void>();
    final lateResponse = Completer<ResponseBody>();
    final fixture = FixtureAdapter((r) {
      if (r.uri.path.endsWith('/login')) {
        return body(
          '',
          headers: {
            'set-cookie': ['ityxb_sss=x'],
          },
        );
      }
      entered.complete();
      return lateResponse.future;
    });
    final secrets = MemorySecrets();
    final c = ItyxbController(
      storage: secrets,
      probe: Hardware(),
      repository: ItyxbRepository(dio: fixture.client()),
    );
    final pending = expectLater(
      c.saveAccount('a', 'p'),
      throwsA(isA<DioException>()),
    );
    await entered.future;
    await c.logout();
    lateResponse.complete(body('{"resultObject":{"name":"a"}}'));
    await pending;
    expect(secrets.values, isEmpty);
    expect(c.needLogin, isTrue);
  });
  test('复验失败不打断进行中的刷新，缺少会话 Cookie 报无法验证', () async {
    final entered = Completer<void>();
    final release = Completer<void>();
    final fixture = FixtureAdapter((r) async {
      if (r.uri.path.endsWith('/login')) return body('');
      entered.complete();
      await release.future;
      return items([]);
    });
    final c = ItyxbController(
      storage: MemorySecrets(),
      repository: ItyxbRepository(dio: fixture.client()),
    );
    final loading = c.refresh(replacement: 'ityxb_sss=web');
    await entered.future;
    await c.saveAccount('a', 'p');
    expect(c.accountNotice, AccountNotice.verificationUnavailable);
    release.complete();
    await loading;
    expect(c.loaded, isTrue);
    expect(c.loading, isFalse);
  });
  test('账密记录损坏不拖垮已有 Cookie 的刷新，并清掉坏记录', () async {
    for (final saved in [
      '{broken',
      jsonEncode({
        'ityxb': {'username': '', 'password': 'p'},
      }),
      jsonEncode({
        'ityxb': {'username': 'a'},
      }),
    ]) {
      final storage = MemorySecrets()
        ..values[SecretPurpose.homeworkVault] = saved.startsWith('{broken')
            ? saved
            : jsonEncode({
                'version': 1,
                'purpose': SecretPurpose.homeworkVault.namespace,
                'account': 'plugins',
                'value': saved,
              });
      final c = ItyxbController(
        storage: storage,
        probe: Hardware(),
        repository: ItyxbRepository(
          dio: FixtureAdapter((_) => items([])).client(),
        ),
      );
      await c.refresh(replacement: 'ityxb_sss=a');
      expect(c.error, isNull, reason: saved);
      expect(c.loaded, isTrue, reason: saved);
      expect(c.canRelogin, isFalse, reason: saved);
      expect(storage.values.keys, [SecretPurpose.homeworkVault], reason: saved);
      expect(
        (await c.vault.readBucket('ityxb'))?.hasCredentials ?? false,
        isFalse,
        reason: saved,
      );
    }
  });
  test('账密登录跳过空的 ityxb_sss，只有空值时报无法验证', () async {
    var cookies = ['ityxb_sss=; Max-Age=0', 'ityxb_sss=good; HttpOnly'];
    final fixture = FixtureAdapter(
      (r) => r.uri.path.endsWith('/login')
          ? body('', headers: {'set-cookie': cookies})
          : body('{"resultObject":{"name":"A"}}'),
    );
    final repo = ItyxbRepository(dio: fixture.client());
    expect(await repo.login('a', 'p', CancelToken()), 'ityxb_sss=good');
    expect(fixture.requests.last.headers['Cookie'], 'ityxb_sss=good');
    cookies = ['ityxb_sss=; Max-Age=0'];
    await expectLater(
      repo.login('a', 'p', CancelToken()),
      throwsFormatException,
    );
  });
  // 显式 null 的 resultObject 按空结果处理；待真机样本进一步收紧。
  test('失败响应带显式 resultObject null 时视为空结果', () async {
    final fixture = FixtureAdapter(
      (r) => r.uri.path.endsWith('getHaveList')
          ? items([
              {'id': '1'},
            ])
          : body('{"success":false,"code":171001,"resultObject":null}'),
    );
    final result = await ItyxbRepository(dio: fixture.client())
        .snapshot('ityxb_sss=a', CancelToken());
    expect(result.single.tasks, isEmpty);
    expect(fixture.requests.skip(1).map((r) => r.uri.queryParameters['type']), [
      '1',
      '2',
    ]);
  });
  test('课程列表读取 photo 封面并统一升级为安全 HTTPS 地址', () async {
    final fixture = FixtureAdapter(
      (r) => r.uri.path.endsWith('getHaveList')
          ? items([
              {
                'id': '1',
                'name': 'A',
                'photo': '//attachment-center.boxuegu.com/data/attachment/course/a.jpg',
              },
            ])
          : items([]),
    );
    final result = await ItyxbRepository(dio: fixture.client())
        .snapshot('ityxb_sss=a', CancelToken());

    expect(
      result.single.course.coverUrl,
      'https://attachment-center.boxuegu.com/data/attachment/course/a.jpg',
    );
    expect(
      normalizeItyxbCoverUrl(
        'http://attachment-center.boxuegu.com/data/attachment/course/a.jpg',
      ),
      'https://attachment-center.boxuegu.com/data/attachment/course/a.jpg',
    );
    expect(
      normalizeItyxbCoverUrl('/data/attachment/course/a.jpg'),
      'https://stu.ityxb.com/data/attachment/course/a.jpg',
    );
    expect(normalizeItyxbCoverUrl('data:image/png;base64,xx'), isEmpty);
  });
  test('ItyxbController.logout 触发 WebView 清理且异常不阻塞注销', () async {
    var cleared = 0;
    final c = ItyxbController(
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
