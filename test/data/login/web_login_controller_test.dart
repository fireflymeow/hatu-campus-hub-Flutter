import 'dart:async';
import 'dart:convert';

import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hatucampushub/data/core/school_endpoints.dart';
import 'package:hatucampushub/data/login/scanned_credentials.dart';
import 'package:hatucampushub/data/login/school_browser_cleaner.dart';
import 'package:hatucampushub/data/login/web_login_controller.dart';
import 'package:hatucampushub/data/login/web_login_ua_store.dart';

const _school = 'https://mjwxt.hatu.edu.cn/sjd/?private=school-query';
const _external = 'https://example.org/?next=https://mjwxt.hatu.edu.cn/';

class _Page {
  String? url = _school;
  Object? credentials = '{"a":"student","p":" test password "}';
  Object? session = true;
  Completer<Object?>? pending;
  Completer<void>? started;
  final scripts = <String>[];
  final opened = <bool>[];
  final imports = <(String, String)>[];
  bool stopped = false;

  WebLoginController controller() => WebLoginController(
    readPageUrl: () async => url,
    evaluateJavascript: (source) async {
      scripts.add(source);
      final scan = pending;
      if (scan != null) {
        pending = null;
        started!.complete();
        return scan.future;
      }
      return source.contains('getElementsByTagName') ? credentials : session;
    },
    stopLoading: () async {
      stopped = true;
    },
    importCredentials: (user, password) async {
      imports.add((user, password));
    },
    setWebLoginOpen: opened.add,
  );
}

void main() {
  test('仅解码一次网页 JSON，局部结果保留此前对应字段', () {
    for (final raw in [
      null,
      '',
      ' ',
      'null',
      '""',
      '[]',
      '{}',
      '{',
      12,
      '{"a":[],"p":17}',
    ]) {
      expect(parseScannedCredentials(raw), isNull);
    }
    expect(parseScannedCredentials(jsonEncode('{"a":"nested"}')), isNull);
    final first = parseScannedCredentials('{"a":"student","p":" first "}')!;
    final partial = parseScannedCredentials('{"a":"  ","p":" second "}')!;
    final merged = first.merge(partial);
    expect(merged.user, 'student');
    expect(merged.password, ' second ');
    expect(merged.isComplete, isTrue);
  });

  test('观察网页会话并确认后才交给原生登录', () async {
    final page = _Page()..session = false;
    final controller = page.controller();
    addTearDown(controller.dispose);
    controller.onLoadFinished(page.url);
    await controller.scanNow();
    expect(await controller.prepareImport(), isNull);
    expect(await controller.confirmImport(), isFalse);
    expect(page.imports, isEmpty);

    page.session = true;
    page.credentials = '{"p":""}';
    await controller.scanNow();
    expect(await controller.prepareImport(), 'student');
    expect(page.imports, isEmpty);
    expect(await controller.confirmImport(), isTrue);
    expect(await controller.confirmImport(), isFalse);
    expect(page.imports, [('student', ' test password ')]);
    expect(page.opened, [true]);
    for (final script in page.scripts) {
      expect(script, contains('window.top !== window'));
      expect(script, contains('https://mjwxt.hatu.edu.cn'));
      expect(script, isNot(contains('school-query')));
      expect(script, isNot(contains('test password')));
    }
  });

  test('外站、跳转回调、换页确认和关闭均受文档生命周期约束', () async {
    final page = _Page()..url = _external;
    final controller = page.controller();
    controller.onLoadFinished(page.url);
    await controller.scanNow();
    expect(page.scripts, isEmpty);

    final stale = Completer<Object?>();
    page
      ..url = _school
      ..started = Completer<void>()
      ..pending = stale;
    controller.onLoadStarted();
    controller.onLoadFinished(page.url);
    final oldScan = controller.scanNow();
    await page.started!.future;
    controller.onLoadStarted();
    page.url = _external;
    controller.onLoadFinished(page.url);
    stale.complete('{"a":"stale","p":"stale"}');
    await oldScan;
    expect(page.scripts, hasLength(1));

    page
      ..url = _school
      ..credentials = '{}';
    controller.onLoadStarted();
    controller.onLoadFinished(page.url);
    await controller.scanNow();
    expect(controller.hasWebSession, isTrue);
    expect(await controller.prepareImport(), isNull);

    page.credentials = '{"a":"fresh","p":"password"}';
    expect(await controller.prepareImport(), 'fresh');
    page.url = _external;
    expect(await controller.confirmImport(), isFalse);
    expect(controller.hasWebSession, isFalse);
    expect(page.imports, isEmpty);
    controller.dispose();
    expect(page.opened, [true, false]);
    expect(page.stopped, isTrue);
    await controller.scanNow();
  });

  test('未知 UA 默认回退钉钉预设，自定义空白回退空值', () {
    expect(WebLoginUserAgent.fromStored(null), WebLoginUserAgent.dingTalk);
    expect(WebLoginUserAgent.fromStored('unknown'), WebLoginUserAgent.dingTalk);
    expect(WebLoginUserAgent.system.resolve('ignored'), isNull);
    expect(WebLoginUserAgent.custom.resolve(' \n '), isNull);
    expect(WebLoginUserAgent.custom.resolve('Custom-UA'), 'Custom-UA');
    expect(WebLoginUserAgent.dingTalk.resolve(''), SchoolEndpoints.userAgent);
    expect(
      WebLoginUserAgent.dingTalk.resolve(''),
      contains('AliApp(DingTalk/7.6.0)'),
    );
  });

  test('关闭页面后丢弃仍在执行的扫描', () async {
    final result = Completer<Object?>();
    final started = Completer<void>();
    final page = _Page()
      ..pending = result
      ..started = started;
    final controller = page.controller();
    controller.onLoadFinished(page.url);
    final scan = controller.scanNow();
    await started.future;

    controller.dispose();
    result.complete('{"a":"stale","p":"stale"}');
    await scan;
    expect(page.scripts, hasLength(1));
    expect(page.opened, [true, false]);
    expect(page.stopped, isTrue);
    expect(controller.hasWebSession, isFalse);
    expect(await controller.prepareImport(), isNull);
  });

  test('cancelImport 同步清空已捕获凭据，缩短明文内存驻留窗口', () async {
    final page = _Page();
    final controller = page.controller();
    addTearDown(controller.dispose);
    controller.onLoadFinished(page.url);
    await controller.scanNow();

    expect(await controller.prepareImport(), 'student');
    controller.cancelImport();
    expect(await controller.confirmImport(), isFalse);

    // 取消导入后，若页面不再返回密码，再次 prepareImport 不得复用取消前的内存明文。
    page.credentials = '{}';
    expect(await controller.prepareImport(), isNull);
    expect(page.imports, isEmpty);
  });

  test('自定义 User-Agent 剥离 CR/LF 与其他控制字符', () {
    expect(
      sanitizeWebLoginUserAgent('  Custom-UA\r\nX-Test: 1\x00\x1f\x7f  '),
      'Custom-UAX-Test: 1',
    );
    expect(
      WebLoginUserAgent.custom.resolve('Mozilla/5.0\r\nInjected: yes\x00'),
      'Mozilla/5.0Injected: yes',
    );
    expect(WebLoginUserAgent.custom.resolve('\r\n\x00\x7f'), isNull);
  });

  test('教务浏览器清理器按源清理默认与活跃套组 Origin，并遵循 __Host- 规则与超时上限', () async {
    final deletedOrigins = <String>[];
    final expired = <(String, String, String, String?)>[];
    final deletedCookies = <String>[];

    final cleaner = InAppWebViewSchoolBrowserCleaner(
      deleteOrigin: (origin) async => deletedOrigins.add(origin),
      getCookies: (url) async => [
        Cookie(name: '__Host-SID', value: 'h', path: '/app'),
        Cookie(
          name: '__Secure-TK',
          value: 's',
          path: '/sjd',
          domain: '.hatu.edu.cn',
        ),
        Cookie(name: 'JSESSIONID', value: 'j'),
        Cookie(name: '   ', value: 'blank'),
      ],
      expireCookie:
          ({required url, required name, required path, domain}) async {
            expired.add((url.toString(), name, path, domain));
            return true;
          },
      deleteCookies: ({required url, required path, domain}) async {
        deletedCookies.add(url.toString());
        return true;
      },
    );

    await cleaner.clearSchoolOrigins(
      extraOrigins: const [
        'https://jw.demo.edu.cn/login?from=app',
        'http://insecure.example.com/',
      ],
    );

    expect(deletedOrigins, [
      'https://mjwxt.hatu.edu.cn',
      'https://jw.demo.edu.cn',
    ]);
    expect(deletedCookies, [
      'https://mjwxt.hatu.edu.cn',
      'https://jw.demo.edu.cn',
    ]);
    expect(expired.where((e) => e.$1 == 'https://mjwxt.hatu.edu.cn').toList(), [
      ('https://mjwxt.hatu.edu.cn', '__Host-SID', '/', null),
      ('https://mjwxt.hatu.edu.cn', '__Secure-TK', '/sjd', '.hatu.edu.cn'),
      ('https://mjwxt.hatu.edu.cn', 'JSESSIONID', '/', null),
      ('https://mjwxt.hatu.edu.cn', 'JSESSIONID', '/', 'mjwxt.hatu.edu.cn'),
      ('https://mjwxt.hatu.edu.cn', 'JSESSIONID', '/', '.mjwxt.hatu.edu.cn'),
      ('https://mjwxt.hatu.edu.cn', 'JSESSIONID', '/', '.hatu.edu.cn'),
    ]);

    final hanging = Completer<List<Cookie>>();
    final timedCleaner = InAppWebViewSchoolBrowserCleaner(
      deleteOrigin: (_) async {},
      getCookies: (_) => hanging.future,
      expireCookie: ({
        required url,
        required name,
        required path,
        domain,
      }) async => true,
      deleteCookies: ({required url, required path, domain}) async => true,
      timeout: const Duration(milliseconds: 50),
    );
    await expectLater(
      timedCleaner.clearSchoolOrigins(),
      throwsA(isA<TimeoutException>()),
    );
    hanging.complete(const []);
  });
}
