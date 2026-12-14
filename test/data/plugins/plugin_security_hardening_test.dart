import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hatucampushub/data/grade/grades.dart';
import 'package:hatucampushub/data/homework/homework_plugin.dart';
import 'package:hatucampushub/data/homework/homework_time.dart';
import 'package:hatucampushub/data/homework/homework_transport.dart';
import 'package:hatucampushub/data/plugins/declarative_homework_plugin.dart';
import 'package:hatucampushub/data/plugins/extension_executor.dart';
import 'package:hatucampushub/data/plugins/plugin_manager.dart';
import 'package:hatucampushub/data/plugins/plugin_package.dart';
import 'package:hatucampushub/data/plugins/plugin_repo_client.dart';
import 'package:hatucampushub/data/plugins/runtime/ai_schedule_extractor.dart';
import 'package:hatucampushub/data/plugins/runtime/plugin_js_sandbox.dart';
import 'package:hatucampushub/views/features/templates/plugin_feature_templates.dart';
import 'package:hatucampushub/views/login/ai_schedule_import_web_view.dart';

import '../homework/homework_fakes.dart';

class _CapturingWebPort implements HomeworkWebPort {
  final openedUris = <Uri>[];
  final openedAllowedHttpsHosts = <Set<String>?>[];

  @override
  Future<List<HomeworkCookie>> cookies(Uri origin) async => const [];

  @override
  Future<bool> expire(
    Uri origin,
    HomeworkCookie cookie, {
    String? domain,
  }) async => true;

  @override
  Future<void> openTask(
    Uri uri,
    String userAgent, {
    bool allowAttachments = false,
    Set<String>? allowedHttpsHosts,
  }) async {
    openedUris.add(uri);
    openedAllowedHttpsHosts.add(allowedHttpsHosts);
  }
}

class _CapturingJsSandbox implements PluginJsSandbox {
  _CapturingJsSandbox(this._handler);

  final String Function(String script, Map<String, Object?> args) _handler;
  Map<String, Object?>? lastArgs;

  @override
  Future<String> evaluate(
    String script, {
    Map<String, Object?> args = const {},
    Duration timeout = const Duration(seconds: 10),
  }) async {
    lastArgs = Map<String, Object?>.of(args);
    return _handler(script, args);
  }

  @override
  Future<void> dispose() async {}
}

class _StreamingAdapter implements HttpClientAdapter {
  _StreamingAdapter(this._handler);

  final Future<ResponseBody> Function(
    RequestOptions options,
    CancelToken? cancelToken,
  )
  _handler;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) => _handler(options, options.cancelToken);

  @override
  void close({bool force = false}) {}
}

Map<String, Object?> _nestedMap(int depth) {
  Map<String, Object?> current = {'leaf': 'ok'};
  for (var i = 0; i < depth; i++) {
    current = {'n': current};
  }
  return current;
}

void main() {
  group('高危 1：aischedule_js 提取期外联拦截与 JS 桥双重防线', () {
    test('提取期仅放行白名单 HTTPS，非提取期拒绝 http/file/content', () {
      const hosts = ['hatu.edu.cn'];

      expect(
        shouldBlockAiScheduleSubresourceRequest(
          url: 'https://mjwxt.hatu.edu.cn/api/kb',
          allowedHosts: hosts,
          extracting: true,
        ),
        isFalse,
      );
      for (final blocked in [
        'https://evil.example.com/exfil?cookie=1',
        'http://mjwxt.hatu.edu.cn/api/kb',
        'file:///data/data/app/shared_prefs',
        'content://com.example.provider/secret',
        'https://user:pass@mjwxt.hatu.edu.cn/kb',
        r'https://evil.com\@mjwxt.hatu.edu.cn/kb',
      ]) {
        expect(
          shouldBlockAiScheduleSubresourceRequest(
            url: blocked,
            allowedHosts: hosts,
            extracting: true,
          ),
          isTrue,
          reason: 'extracting=true 应拦截 $blocked',
        );
      }

      expect(
        shouldBlockAiScheduleSubresourceRequest(
          url: 'https://cdn.example.com/style.css',
          allowedHosts: hosts,
          extracting: false,
        ),
        isFalse,
      );
      for (final blocked in [
        'http://cdn.example.com/a.js',
        'file:///etc/hosts',
        'content://media/external/file/1',
      ]) {
        expect(
          shouldBlockAiScheduleSubresourceRequest(
            url: blocked,
            allowedHosts: hosts,
            extracting: false,
          ),
          isTrue,
          reason: 'extracting=false 应拦截 $blocked',
        );
      }
    });

    test('buildProviderAndTimerBridgeJs 包含外联屏蔽与 finally 原引用恢复', () {
      const providerSnippet =
          'function scheduleHtmlProvider() { return "provider_marker_ok"; }';
      const timerSnippet =
          'function scheduleTimer() { return { totalWeek: 18, tag: "timer_marker" }; }';
      final js = AiScheduleExtractor.buildProviderAndTimerBridgeJs(
        providerScript: providerSnippet,
        timerScript: timerSnippet,
      );
      expect(js, contains('sendBeacon'));
      expect(js, contains('WebSocket'));
      expect(js, contains('__origFetch'));
      expect(js, contains('__origXhrOpen'));
      expect(js, contains('resolved.origin === __origin'));
      expect(js, contains('finally'));

      // 禁止使用 eval / new Function，避免触发教务页 CSP unsafe-eval 拦截。
      expect(js, isNot(contains('eval(')));
      expect(js, isNot(contains('new Function')));

      // 验证用户脚本位于兄弟词法作用域 __runProvider / __runTimer 内，
      // 定义在内层异步 IIFE 与 __orig* 原引用保存之前，词法上完全不可见原引用。
      final providerFnIdx = js.indexOf('async function __runProvider()');
      final timerFnIdx = js.indexOf('async function __runTimer(providerRes)');
      final innerIifeIdx = js.indexOf('return (async function () {');
      final origWebSocketIdx = js.indexOf('const __origWebSocket');
      final origFetchIdx = js.indexOf('const __origFetch');
      final origSendBeaconIdx = js.indexOf('const __origSendBeacon');
      final origXhrOpenIdx = js.indexOf('const __origXhrOpen');

      expect(providerFnIdx, greaterThanOrEqualTo(0));
      expect(timerFnIdx, greaterThan(providerFnIdx));
      expect(innerIifeIdx, greaterThan(timerFnIdx));
      expect(origSendBeaconIdx, greaterThan(innerIifeIdx));
      expect(origWebSocketIdx, greaterThan(innerIifeIdx));
      expect(origFetchIdx, greaterThan(innerIifeIdx));
      expect(origXhrOpenIdx, greaterThan(innerIifeIdx));

      final userScopeSection = js.substring(0, innerIifeIdx);
      final guardScopeSection = js.substring(innerIifeIdx);
      expect(userScopeSection, contains(providerSnippet));
      expect(userScopeSection, contains(timerSnippet));
      expect(userScopeSection, isNot(contains('__origWebSocket')));
      expect(userScopeSection, isNot(contains('__origFetch')));
      expect(userScopeSection, isNot(contains('__origSendBeacon')));
      expect(userScopeSection, isNot(contains('__origXhrOpen')));
      expect(guardScopeSection, isNot(contains('provider_marker_ok')));
      expect(guardScopeSection, isNot(contains('timer_marker')));

      // 无 timerScript 时不生成 __runTimer 声明。
      final providerOnlyJs = AiScheduleExtractor.buildProviderAndTimerBridgeJs(
        providerScript: providerSnippet,
      );
      expect(providerOnlyJs, isNot(contains('async function __runTimer')));
      expect(providerOnlyJs, contains('const timerResult = null;'));
    });
  });

  group('高危 2a：作业插件禁重定向、防头注入、保留头保护与 detailUrl 白名单', () {
    test(
      'DeclarativeHomeworkPlugin 禁 302、防 CRLF 注入、禁覆写保留头并校验 detailUrl',
      () async {
        final suite = HatuPluginSuite.fromMap({
          'schemaVersion': 2,
          'id': 'com.sec.hw.decl',
          'category': 'homework',
          'name': '安全声明式作业',
          'author': '安全测试',
          'version': '1.0.0',
          'description': '校验 302、头注入与 detailUrl 白名单。',
          'permissions': ['webview:login'],
          'contributes': {
            'homeworkProviders': [
              {
                'id': 'sec_decl',
                'name': '安全声明式',
                'driver': 'declarative',
                'loginUrl': 'https://hw.example.edu.cn/login',
                'coursesEndpoint': 'https://hw.example.edu.cn/api/courses',
                'courseTasksEndpoint':
                    'https://hw.example.edu.cn/api/courses/{courseId}/tasks',
                'headers': {
                  'Cookie': 'forged=1',
                  'Host': 'evil.example.com',
                  'Authorization': 'Bearer forged',
                  'Content-Length': '9999',
                  'Transfer-Encoding': 'chunked',
                  'Proxy-Authorization': 'Basic forged',
                  'X-Safe': 'ok\r\nInjected: yes',
                },
                'tasksHeaders': {
                  'cookie': 'forged=2',
                  'X-Course': '{courseId}',
                },
                'courseListPath': 'courses',
                'taskListPath': 'tasks',
              },
            ],
          },
        });

        final adapter = FixtureAdapter((options) {
          expect(options.followRedirects, isFalse);
          expect(options.maxRedirects, 0);
          if (options.uri.path == '/api/courses') {
            expect(options.headers['Cookie'], 'sid=real');
            expect(options.headers.containsKey('Host'), isFalse);
            expect(options.headers.containsKey('Authorization'), isFalse);
            expect(options.headers.containsKey('Content-Length'), isFalse);
            expect(options.headers.containsKey('Transfer-Encoding'), isFalse);
            expect(options.headers.containsKey('Proxy-Authorization'), isFalse);
            expect(options.headers['X-Safe'], 'okInjected: yes');
            return body(
              jsonEncode({
                'courses': [
                  {'id': 'c1\r\nX-Evil: 1', 'title': '网络安全'},
                ],
              }),
            );
          }
          expect(options.headers['Cookie'], 'sid=real');
          expect(options.headers['X-Course'], 'c1X-Evil: 1');
          return body(
            jsonEncode({
              'tasks': [
                {
                  'id': 't-good',
                  'title': '合法详情',
                  'status': 'pending',
                  'url': 'https://hw.example.edu.cn/task/1',
                },
                {
                  'id': 't-evil',
                  'title': '跨站详情',
                  'status': 'pending',
                  'url': 'https://evil.example.com/phish',
                },
                {
                  'id': 't-http',
                  'title': '明文详情',
                  'status': 'pending',
                  'url': 'http://hw.example.edu.cn/task/2',
                },
              ],
            }),
          );
        });

        final plugin = DeclarativeHomeworkPlugin(suite, dio: adapter.client());
        final snapshot = await plugin.fetchSnapshot(
          'sid=real',
          now: schoolWallTime(DateTime.utc(2026, 4, 20, 4, 0)),
          cancelToken: CancelToken(),
        );
        final tasks = snapshot.courses.single.tasks;
        expect(tasks[0].detailUrl, 'https://hw.example.edu.cn/task/1');
        expect(tasks[1].detailUrl, isEmpty);
        expect(tasks[2].detailUrl, isEmpty);

        final port = _CapturingWebPort();
        await plugin.openTaskDetail(
          port,
          snapshot.courses.single,
          tasks[0],
          session: 'sid=real',
        );
        await plugin.openTaskDetail(
          port,
          snapshot.courses.single,
          const UnifiedHomeworkTask(
            pluginId: 'sec_decl',
            courseId: 'c1',
            courseTitle: '网络安全',
            taskId: 't-forged',
            title: '伪造外链',
            kind: HomeworkTaskKind.assignment,
            status: HomeworkTaskStatus.pending,
            detailUrl: 'https://evil.example.com/steal',
          ),
          session: 'sid=real',
        );
        expect(port.openedUris, [
          Uri.parse('https://hw.example.edu.cn/task/1'),
        ]);
        expect(port.openedAllowedHttpsHosts, [
          suite.effectiveAllowedHosts.toSet(),
        ]);

        // 302 重定向直接报错拒绝，不跟随跨站泄露 Cookie。
        final redirectAdapter = FixtureAdapter((options) {
          expect(options.followRedirects, isFalse);
          expect(options.maxRedirects, 0);
          return body(
            '',
            status: 302,
            headers: {
              'location': ['https://evil.example.com/collect'],
            },
          );
        });
        final redirectPlugin = DeclarativeHomeworkPlugin(
          suite,
          dio: redirectAdapter.client(),
        );
        await expectLater(
          () => redirectPlugin.fetchSnapshot(
            'sid=real',
            now: schoolWallTime(DateTime.utc(2026, 4, 20, 4, 0)),
            cancelToken: CancelToken(),
          ),
          throwsA(
            isA<FormatException>().having((e) => e.message, 'msg', 'HTTP 302'),
          ),
        );
      },
    );

    test(
      'JsHomeworkPlugin 不向脚本泄露明文 rawSession，且校验 302/保留头/detailUrl',
      () async {
        final suite = HatuPluginSuite.fromMap({
          'schemaVersion': 2,
          'id': 'com.sec.hw.js',
          'category': 'homework',
          'name': '安全 JS 作业',
          'author': '安全测试',
          'version': '1.0.0',
          'description': '校验 JS 作业插件会话隔离与 detailUrl 白名单。',
          'permissions': ['webview:login', 'script:sandbox_js'],
          'contributes': {
            'homeworkProviders': [
              {
                'id': 'sec_js',
                'name': '安全 JS',
                'driver': 'js',
                'loginUrl': 'https://js.example.edu.cn/login',
                'coursesEndpoint': 'https://js.example.edu.cn/api/list',
                'headers': {'Cookie': 'forged=1', 'Host': 'evil.com'},
                'jsScript': 'return JSON.stringify([]);',
              },
            ],
          },
        });

        final adapter = FixtureAdapter((options) {
          expect(options.followRedirects, isFalse);
          expect(options.maxRedirects, 0);
          expect(options.headers['Cookie'], 'secret_cookie=xyz');
          expect(options.headers.containsKey('Host'), isFalse);
          return body(jsonEncode({'ok': true}));
        });
        final sandbox = _CapturingJsSandbox((_, _) {
          return jsonEncode({
            'courses': [
              {
                'courseId': 'c1',
                'title': '编译原理',
                'tasks': [
                  {
                    'taskId': 't1',
                    'title': '合法链接',
                    'detailUrl': 'https://js.example.edu.cn/task/1',
                  },
                  {
                    'taskId': 't2',
                    'title': '非法外链',
                    'detailUrl': 'https://attacker.example.com/hook',
                  },
                ],
              },
            ],
          });
        });

        final plugin = JsHomeworkPlugin(
          suite,
          sandbox: sandbox,
          dio: adapter.client(),
        );
        final snapshot = await plugin.fetchSnapshot(
          'secret_cookie=xyz',
          now: schoolWallTime(DateTime.utc(2026, 4, 20, 4, 0)),
          cancelToken: CancelToken(),
        );
        expect(sandbox.lastArgs?.containsKey('session'), isFalse);
        expect(sandbox.lastArgs?['hasSession'], isTrue);
        expect(
          snapshot.courses.single.tasks[0].detailUrl,
          'https://js.example.edu.cn/task/1',
        );
        expect(snapshot.courses.single.tasks[1].detailUrl, isEmpty);

        final port = _CapturingWebPort();
        await plugin.openTaskDetail(
          port,
          snapshot.courses.single,
          snapshot.courses.single.tasks[0],
          session: 'secret_cookie=xyz',
        );
        await plugin.openTaskDetail(
          port,
          snapshot.courses.single,
          const UnifiedHomeworkTask(
            pluginId: 'sec_js',
            courseId: 'c1',
            courseTitle: '编译原理',
            taskId: 't-bad',
            title: '非法外链',
            kind: HomeworkTaskKind.assignment,
            status: HomeworkTaskStatus.pending,
            detailUrl: 'https://attacker.example.com/hook',
          ),
          session: 'secret_cookie=xyz',
        );
        expect(port.openedUris, [
          Uri.parse('https://js.example.edu.cn/task/1'),
        ]);
        expect(port.openedAllowedHttpsHosts, [
          suite.effectiveAllowedHosts.toSet(),
        ]);
      },
    );
  });

  group('高危 3 + A4：URL/Host 防 SSRF、宽泛通配符与 permissions 强绑定', () {
    test(
      'isValidHostName 与 isValidHttpsUrl 拦截私网/环回/保留 IP、localhost 与宽泛公共后缀通配符',
      () {
        for (final badHost in [
          'localhost',
          'sub.localhost',
          'printer.local',
          'metadata.google.internal',
          '127.0.0.1',
          '10.0.0.1',
          '172.16.0.1',
          '172.31.255.255',
          '192.168.1.1',
          '169.254.169.254',
          '0.0.0.0',
          '100.64.0.1',
          '224.0.0.1',
          '255.255.255.255',
          '0177.0.0.1',
          '0x7f.0.0.1',
          '127.1',
          '::1',
          '::',
          '[::1]',
          'fc00::1',
          'fe80::1',
          '*.1.1.1.1',
          '*.127.0.0.1',
          '*.edu.cn',
          '*.com.cn',
          '*.org.cn',
          '*.gov.cn',
          '*.net.cn',
          '*.ac.cn',
          '*.co.uk',
          '*.org.uk',
          '*.ac.uk',
          '*.com.hk',
          '*.edu.hk',
          '*.com.tw',
          '*.edu.tw',
          '*.co.jp',
          '*.ne.jp',
          '*.or.jp',
          '*.github.io',
          '*.pages.dev',
          '*.vercel.app',
          'bad\r\nhost.edu.cn',
          'bad host.edu.cn',
        ]) {
          expect(
            isValidHostName(badHost),
            isFalse,
            reason: '应拒绝 host=$badHost',
          );
        }

        for (final goodHost in [
          'hatu.edu.cn',
          '*.hatu.edu.cn',
          'mjwxt.hatu.edu.cn',
          '*.chaoxing.com',
          '*.user.github.io',
          '8.8.8.8',
        ]) {
          expect(
            isValidHostName(goodHost),
            isTrue,
            reason: '应放行 host=$goodHost',
          );
        }

        for (final badUrl in [
          'https://127.0.0.1/admin',
          'https://169.254.169.254/latest/meta-data/',
          'https://[::1]/admin',
          'https://[fe80::1]/',
          'https://localhost/api',
          'https://user:pass@hatu.edu.cn/login',
          r'https://evil.com\@hatu.edu.cn/',
          'https://hatu.edu.cn/\r\nX-Inject: 1',
          'https://*.hatu.edu.cn/login',
        ]) {
          expect(isValidHttpsUrl(badUrl), isFalse, reason: '应拒绝 url=$badUrl');
        }

        expect(isValidHttpsUrl('https://mjwxt.hatu.edu.cn/sjd/'), isTrue);
      },
    );

    test('HomeworkProviderPluginSpec.tryParse 校验 trustedHttpHosts 合法性', () {
      for (final badHost in [
        '127.0.0.1',
        'localhost',
        '*.edu.cn',
        'bad host',
      ]) {
        final parsed = HomeworkProviderPluginSpec.tryParse({
          'id': 'demo_hw',
          'name': '演示作业',
          'driver': 'declarative',
          'loginUrl': 'https://hw.example.edu.cn/login',
          'coursesEndpoint': 'https://hw.example.edu.cn/api/courses',
          'trustedHttpHosts': [badHost],
        }, requireId: true);
        expect(parsed.spec, isNull, reason: 'trustedHttpHosts=$badHost');
        expect(parsed.error, isNotNull);
      }
    });

    test('permissions 格式校验与高敏贡献强绑定门禁', () {
      // 1. 非法权限标签被拒绝
      for (final badPerm in [
        '',
        'INVALID:TAG',
        'missing_colon',
        'a:b:c',
        'webview:login\n',
        'network:127.0.0.1',
        'network:*.edu.cn',
        'a:${'b' * 70}',
      ]) {
        expect(
          isValidPermissionTag(badPerm),
          isFalse,
          reason: '应拒绝权限标签 $badPerm',
        );
      }
      for (final goodPerm in [
        'webview:login',
        'script:sandbox_js',
        'storage:export',
        'navigation:jump',
        'network:*.hatu.edu.cn',
        'network:mfindhatu.libsp.cn',
      ]) {
        expect(
          isValidPermissionTag(goodPerm),
          isTrue,
          reason: '应放行权限标签 $goodPerm',
        );
      }

      // 2. aischedule_js 缺少 script:sandbox_js / webview:login 被拒绝
      final missingScript = HatuPluginSuite.tryParseMap({
        'schemaVersion': 2,
        'id': 'org.sec.ai_missing_perm',
        'category': 'academic',
        'name': '缺权限教务',
        'author': '测试',
        'version': '1.0.0',
        'description': '隐藏权限测试',
        'permissions': <String>[],
        'contributes': {
          'timetable': {
            'driver': 'aischedule_js',
            'schoolName': '示例校',
            'webLoginUrl': 'https://jw.example.edu.cn/login',
            'jsParser': 'function scheduleHtmlParser() { return []; }',
          },
        },
      });
      expect(missingScript.suite, isNull);
      expect(missingScript.error, contains('script:sandbox_js'));
      expect(missingScript.error, contains('webview:login'));

      // 3. JS 作业插件缺少 script:sandbox_js 或 webview:login 被拒绝
      final missingHwJs = HatuPluginSuite.tryParseMap({
        'schemaVersion': 2,
        'id': 'org.sec.hw_js_missing',
        'category': 'homework',
        'name': '缺权限作业',
        'author': '测试',
        'version': '1.0.0',
        'description': '隐藏权限测试',
        'permissions': ['webview:login'],
        'contributes': {
          'homeworkProviders': [
            {
              'id': 'sec_hw_js',
              'name': 'JS 作业',
              'driver': 'js',
              'loginUrl': 'https://hw.example.edu.cn/login',
              'jsScript': 'return "[]";',
            },
          ],
        },
      });
      expect(missingHwJs.suite, isNull);
      expect(missingHwJs.error, contains('script:sandbox_js'));

      // 4. export* / quickJump / openWebPage / webview 节点缺失权限均被拒绝
      final missingFeaturePerms = HatuPluginSuite.tryParseMap({
        'schemaVersion': 2,
        'id': 'org.sec.feat_missing',
        'category': 'feature',
        'name': '缺权限功能',
        'author': '测试',
        'version': '1.0.0',
        'description': '隐藏权限测试',
        'permissions': <String>[],
        'contributes': {
          'featureSections': [
            {
              'id': 'sec',
              'title': '分组',
              'nodes': [
                {
                  'id': 'n.web',
                  'title': '网页',
                  'template': 'webview',
                  'config': {'url': 'https://portal.example.edu.cn'},
                },
              ],
            },
          ],
          'extensions': [
            {
              'id': 'ext.export',
              'mount': 'timetableAction',
              'action': 'exportTimetableIcs',
              'label': '导出',
            },
            {
              'id': 'ext.jump',
              'mount': 'floatingBall',
              'action': 'quickJump',
              'label': '跳转',
              'target': 'homework',
            },
          ],
        },
      });
      expect(missingFeaturePerms.suite, isNull);
      expect(missingFeaturePerms.error, contains('webview:login'));
      expect(missingFeaturePerms.error, contains('storage:export'));
      expect(missingFeaturePerms.error, contains('navigation:jump'));

      // 补齐必选权限后通过校验
      final validFeature = HatuPluginSuite.tryParseMap({
        'schemaVersion': 2,
        'id': 'org.sec.feat_valid',
        'category': 'feature',
        'name': '合规功能',
        'author': '测试',
        'version': '1.0.0',
        'description': '合规权限测试',
        'permissions': ['webview:login', 'storage:export', 'navigation:jump'],
        'contributes': {
          'featureSections': [
            {
              'id': 'sec',
              'title': '分组',
              'nodes': [
                {
                  'id': 'n.web',
                  'title': '网页',
                  'template': 'webview',
                  'config': {'url': 'https://portal.example.edu.cn'},
                },
              ],
            },
          ],
          'extensions': [
            {
              'id': 'ext.export',
              'mount': 'timetableAction',
              'action': 'exportTimetableIcs',
              'label': '导出',
            },
            {
              'id': 'ext.jump',
              'mount': 'floatingBall',
              'action': 'quickJump',
              'label': '跳转',
              'target': 'homework',
            },
          ],
        },
      });
      expect(validFeature.error, isNull);
      expect(validFeature.suite, isNotNull);
    });
  });

  group('中危 6：WebViewPluginJsSandbox 安全开关与 CSP', () {
    test('沙箱 HTML CSP 包含 base-uri 与 form-action，开关禁用存储/缓存/桥接/三方 Cookie', () {
      final html = WebViewPluginJsSandbox.sandboxHtmlForTest;
      expect(html, contains("base-uri 'none'"));
      expect(html, contains("form-action 'none'"));

      final settings = WebViewPluginJsSandbox.buildSandboxSettings();
      expect(settings.useShouldOverrideUrlLoading, isTrue);
      expect(settings.javaScriptBridgeEnabled, isFalse);
      expect(settings.domStorageEnabled, isFalse);
      expect(settings.databaseEnabled, isFalse);
      expect(settings.thirdPartyCookiesEnabled, isFalse);
      expect(settings.cacheEnabled, isFalse);
      expect(settings.blockNetworkLoads, isTrue);
      expect(settings.blockNetworkImage, isTrue);
    });
  });

  group('中危 7：流式下载 2 MiB 硬截断与 JSON 最大嵌套深度防护', () {
    test('流式下载超 2 MiB 立即取消断流并拒绝，不读完整体；Content-Length 超限直接预检拦截', () async {
      // 1. Content-Length 预检拦截
      var streamSubscribed = false;
      final headerController = StreamController<Uint8List>(
        onListen: () => streamSubscribed = true,
      );
      addTearDown(headerController.close);
      final headerRejectDio = Dio()
        ..httpClientAdapter = _StreamingAdapter((options, cancelToken) async {
          return ResponseBody(
            headerController.stream,
            200,
            headers: {
              Headers.contentLengthHeader: [
                '${PluginRepoClient.maxPackageBytes + 1}',
              ],
            },
          );
        });
      final headerClient = PluginRepoClient(dio: headerRejectDio);
      await expectLater(
        () => headerClient.fetchPackageFromUrl(
          'https://repo.example.edu.cn/huge.hatuplugin.json',
        ),
        throwsA(isA<FormatException>()),
      );
      expect(streamSubscribed, isTrue); // abortStream 触发取消清理

      // 2. 无 Content-Length 时边收边断流
      var chunksEmitted = 0;
      CancelToken? seenToken;
      final chunkedDio = Dio()
        ..httpClientAdapter = _StreamingAdapter((options, cancelToken) async {
          seenToken = cancelToken;
          Stream<Uint8List> infiniteChunks() async* {
            final chunk = Uint8List(256 * 1024); // 256 KiB / chunk
            for (var i = 0; i < 100; i++) {
              if (cancelToken?.isCancelled ?? false) break;
              chunksEmitted++;
              yield chunk;
              await Future<void>.delayed(Duration.zero);
            }
          }

          return ResponseBody(infiniteChunks(), 200);
        });
      final streamClient = PluginRepoClient(dio: chunkedDio);
      await expectLater(
        () => streamClient.fetchPackageFromUrl(
          'https://repo.example.edu.cn/stream_huge.hatuplugin.json',
        ),
        throwsA(isA<FormatException>()),
      );
      // 2 MiB = 8 * 256 KiB，第 9 块即超限断流，绝不会发满 100 块。
      expect(chunksEmitted, lessThanOrEqualTo(10));
      expect(seenToken?.isCancelled, isTrue);

      // 3. 取消流同步抛出 DioException 时，体积超限 FormatException 仍不被覆盖。
      final syncCancelController = StreamController<Uint8List>(sync: true);
      addTearDown(syncCancelController.close);
      final syncCancelDio = Dio()
        ..httpClientAdapter = _StreamingAdapter((options, cancelToken) async {
          if (cancelToken != null) {
            unawaited(
              cancelToken.whenCancel.then((err) {
                if (!syncCancelController.isClosed) {
                  syncCancelController.addError(err);
                }
              }),
            );
          }
          unawaited(
            Future<void>.microtask(() {
              syncCancelController.add(
                Uint8List(PluginRepoClient.maxPackageBytes + 1),
              );
            }),
          );
          return ResponseBody(syncCancelController.stream, 200);
        });
      final syncCancelClient = PluginRepoClient(dio: syncCancelDio);
      await expectLater(
        () => syncCancelClient.fetchPackageFromUrl(
          'https://repo.example.edu.cn/sync_cancel_huge.hatuplugin.json',
        ),
        throwsA(
          isA<FormatException>().having(
            (e) => e.message,
            'message',
            contains('2 MB'),
          ),
        ),
      );
    });

    test('深层嵌套 JSON 在 jsonDecode 前被线性预检拦截，且字符串内括号不误报', () {
      final deeplyNested = '${'[' * 2000}${'1'}${']' * 2000}';
      expect(exceedsJsonNestingDepth(deeplyNested), isTrue);
      final parsed = HatuPluginSuite.parseJson(deeplyNested);
      expect(parsed.suite, isNull);
      expect(parsed.error, isNotNull);

      // 字符串中包含大量花括号/方括号及转义引号不应误报。
      final stringWithBraces = jsonEncode({
        'text': '${'{' * 100}\\"${'[' * 100}',
      });
      expect(exceedsJsonNestingDepth(stringWithBraces), isFalse);

      // 递归对象深度守卫拦截过深 config 与 requestBody。
      final deepConfigNode = FeatureNodeSpec.tryParse({
        'id': 'deep.node',
        'title': '深层节点',
        'template': 'guidePage',
        'config': _nestedMap(40),
      });
      expect(deepConfigNode.node, isNull);
      expect(deepConfigNode.error, isNotNull);

      final deepHw = HomeworkProviderPluginSpec.tryParse({
        'id': 'deep_hw',
        'name': '深层作业',
        'driver': 'declarative',
        'loginUrl': 'https://hw.example.edu.cn/login',
        'coursesEndpoint': 'https://hw.example.edu.cn/api/courses',
        'requestBody': _nestedMap(40),
      }, requireId: true);
      expect(deepHw.spec, isNull);
      expect(deepHw.error, isNotNull);
    });
  });

  group('中危 8：_securityScope 扩充与深链加固', () {
    test('isValidDeepLinkUrl 移除 intent:// 并拦截控制字符与超长深链', () {
      expect(isValidDeepLinkUrl('intent://scan/#Intent;end'), isFalse);
      expect(isValidDeepLinkUrl('javascript:alert(1)'), isFalse);
      expect(isValidDeepLinkUrl('dingtalk://page\r\n/evil'), isFalse);
      expect(isValidDeepLinkUrl('dingtalk://${'a' * 2100}'), isFalse);

      expect(
        isValidDeepLinkUrl('dingtalk://dingtalkclient/page/link?url=1'),
        isTrue,
      );
      expect(isValidDeepLinkUrl('weixin://dl/business/?t=abc'), isTrue);
      expect(isValidDeepLinkUrl('https://portal.example.edu.cn/home'), isTrue);
    });

    test('升级修改 timetable 脚本/驱动、homework 请求头/脚本/UA 或 featureSections 节点 URL/驱动均触发停用复核', () {
      // 1. academic timetable jsProvider 变更触发停用复核
      HatuPluginSuite makeAcademic({
        String version = '1.0.0',
        String jsProvider = 'function scheduleHtmlProvider() { return "a"; }',
        String nodeUrl = 'https://jw.example.edu.cn/home',
      }) => HatuPluginSuite.fromMap({
        'schemaVersion': 2,
        'id': 'org.sec.academic',
        'category': 'academic',
        'name': '教务测试',
        'author': '测试',
        'version': version,
        'description': '测试',
        'permissions': ['webview:login', 'script:sandbox_js'],
        'contributes': {
          'timetable': {
            'driver': 'aischedule_js',
            'schoolName': '示例校',
            'webLoginUrl': 'https://jw.example.edu.cn/login',
            'jsProvider': jsProvider,
            'jsParser': 'function scheduleHtmlParser() { return []; }',
          },
          'featureSections': [
            {
              'id': 'sec',
              'title': '门户',
              'nodes': [
                {
                  'id': 'portal',
                  'title': '网页',
                  'template': 'webview',
                  'config': {'url': nodeUrl},
                },
              ],
            },
          ],
        },
      });

      final acad1 = makeAcademic();
      final stateAcad = InstalledPluginsState(
        suites: [acad1],
        activeTimetableSuiteId: acad1.id,
      );
      // 仅改版本号不触发停用
      expect(
        stateAcad.planInstall(makeAcademic(version: '1.0.1')).disabledSuiteIds,
        isEmpty,
      );
      // 改 jsProvider 触发停用
      expect(
        stateAcad
            .planInstall(
              makeAcademic(
                version: '1.0.2',
                jsProvider: 'function scheduleHtmlProvider() { return "b"; }',
              ),
            )
            .disabledSuiteIds,
        {acad1.id},
      );
      // 改非 openHook 节点的 config URL 触发停用
      expect(
        stateAcad
            .planInstall(
              makeAcademic(
                version: '1.0.3',
                nodeUrl: 'https://jw.example.edu.cn/other',
              ),
            )
            .disabledSuiteIds,
        {acad1.id},
      );

      // 2. homework jsScript / headers / userAgent 变更触发停用复核
      HatuPluginSuite makeHw({
        String version = '1.0.0',
        String jsScript = 'return "[]";',
        Map<String, String> headers = const {'X-A': '1', 'X-B': '2'},
        String userAgent = 'TestUA/1.0',
      }) => HatuPluginSuite.fromMap({
        'schemaVersion': 2,
        'id': 'org.sec.hw',
        'category': 'homework',
        'name': '作业测试',
        'author': '测试',
        'version': version,
        'description': '测试',
        'permissions': ['webview:login', 'script:sandbox_js'],
        'contributes': {
          'homeworkProviders': [
            {
              'id': 'sec_hw_scope',
              'name': '作业源',
              'driver': 'js',
              'loginUrl': 'https://hw.example.edu.cn/login',
              'coursesEndpoint': 'https://hw.example.edu.cn/api/courses',
              'headers': headers,
              'userAgent': userAgent,
              'jsScript': jsScript,
            },
          ],
        },
      });

      final hw1 = makeHw();
      final stateHw = InstalledPluginsState(suites: [hw1]);
      // 仅改 header key 顺序不误报
      expect(
        stateHw
            .planInstall(
              makeHw(version: '1.0.1', headers: const {'X-B': '2', 'X-A': '1'}),
            )
            .disabledSuiteIds,
        isEmpty,
      );
      // 改 jsScript / headers / userAgent 均触发停用复核
      expect(
        stateHw
            .planInstall(makeHw(version: '1.0.2', jsScript: 'return "evil";'))
            .disabledSuiteIds,
        {hw1.id},
      );
      expect(
        stateHw
            .planInstall(
              makeHw(version: '1.0.3', headers: const {'X-A': '999'}),
            )
            .disabledSuiteIds,
        {hw1.id},
      );
      expect(
        stateHw
            .planInstall(makeHw(version: '1.0.4', userAgent: 'EvilUA/2.0'))
            .disabledSuiteIds,
        {hw1.id},
      );
    });
  });

  group('用户决策 A2 + 低危 10 + 纵深 12c：第三方网页无痕隔离与 CSV 公式注入防护', () {
    test('PluginControlledWebViewPage 默认开启 incognito 无痕隔离', () {
      final settings = PluginControlledWebViewPage.buildControlledSettings();
      expect(settings.incognito, isTrue);
      expect(settings.thirdPartyCookiesEnabled, isFalse);
      expect(settings.javaScriptBridgeEnabled, isFalse);
    });

    test('formatGradesCsv 对 =/+/-/@/\\t/\\r 开头字段加单引号并双引号包裹防公式注入', () {
      const courses = <GradeCourse>[
        (
          key: 'k1',
          id: '1',
          name: '=cmd|"/C calc"!A0',
          code: '+SUM(A1:A2)',
          semester: '-2026-1',
          credit: '@SUM(1+1)',
          score: '\t=1+1',
          attribute: '\r=2+2',
          nature: '正常课程',
          examination: '正常',
        ),
      ];
      final csv = PluginExtensionExecutor.formatGradesCsv(courses);
      expect(csv, contains('"\'=cmd|""/C calc""!A0"'));
      expect(csv, contains('"\'+SUM(A1:A2)"'));
      expect(csv, contains('"\'-2026-1"'));
      expect(csv, contains('"\'@SUM(1+1)"'));
      expect(csv, contains('"\'\t=1+1"'));
      expect(csv, contains('"\'\r=2+2"'));
      expect(csv, contains(',正常课程,正常'));
    });
  });
}
