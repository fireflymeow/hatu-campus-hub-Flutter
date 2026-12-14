import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hatucampushub/data/app/app_providers.dart';
import 'package:hatucampushub/data/app/app_store.dart';
import 'package:hatucampushub/data/chaoxing/chaoxing_controller.dart';
import 'package:hatucampushub/data/homework/homework_plugin.dart';
import 'package:hatucampushub/data/homework/homework_providers.dart';
import 'package:hatucampushub/data/homework/homework_registry.dart';
import 'package:hatucampushub/data/homework/homework_time.dart';
import 'package:hatucampushub/data/homework/homework_transport.dart';
import 'package:hatucampushub/data/homework/homework_vault_store.dart';
import 'package:hatucampushub/data/ityxb/ityxb_controller.dart';
import 'package:hatucampushub/data/plugins/declarative_homework_plugin.dart';
import 'package:hatucampushub/data/plugins/plugin_manager.dart';
import 'package:hatucampushub/data/plugins/plugin_package.dart';
import 'package:hatucampushub/data/plugins/plugin_repo_client.dart';
import 'package:hatucampushub/data/plugins/runtime/ai_schedule_extractor.dart';
import 'package:hatucampushub/data/plugins/runtime/plugin_js_sandbox.dart';
import 'package:hatucampushub/data/plugins/runtime/plugin_self_tester.dart';

import 'package:hatucampushub/data/reminder/reminder_ports.dart';

import '../../helpers/official_plugin_suites.dart';
import '../homework/homework_fakes.dart';

File _resolveRepoFile(String relativePath) {
  final direct = File(relativePath);
  if (direct.existsSync()) return direct;
  final nested = File('worker/hatu-campus-hub/$relativePath');
  if (nested.existsSync()) return nested;
  throw StateError('无法定位测试资源文件: $relativePath');
}

class _MemoryAppStore implements AppStore {
  final values = <String, String>{};
  final academicCleanupAttempts = <String>[];
  bool failAcademicCleanup = false;

  @override
  Future<void> clearAcademicSuiteData(
    String id,
    ReminderPlatform platform,
  ) async {
    academicCleanupAttempts.add(id);
    if (failAcademicCleanup) throw StateError('模拟清理失败');
  }

  @override
  Future<String?> readDevicePreference(String key) async => values[key];

  @override
  Future<void> writeDevicePreference(String key, String value) async {
    values[key] = value;
  }

  @override
  Future<void> deleteDevicePreference(String key) async {
    values.remove(key);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _RetirementVault extends HomeworkVaultStore {
  _RetirementVault() : super(storage: MemorySecrets(), probe: Hardware());

  Future<void> Function(String)? beforeClear;

  @override
  Future<void> clearPlugin(String pluginId) async {
    await beforeClear?.call(pluginId);
    await super.clearPlugin(pluginId);
  }
}

class _SilentChaoxingController extends ChaoxingController {
  _SilentChaoxingController() : super(storage: MemorySecrets());

  @override
  Future<void> refresh({String? replacement}) async {}
}

class _SilentItyxbController extends ItyxbController {
  _SilentItyxbController() : super(storage: MemorySecrets());

  @override
  Future<void> refresh({String? replacement}) async {}
}

class _FakeJsSandbox implements PluginJsSandbox {
  _FakeJsSandbox(this._handler);

  final FutureOr<String> Function(String script, Map<String, Object?> args)
  _handler;
  bool disposed = false;

  @override
  Future<String> evaluate(
    String script, {
    Map<String, Object?> args = const {},
    Duration timeout = const Duration(seconds: 10),
  }) async => _handler(script, args);

  @override
  Future<void> dispose() async {
    disposed = true;
  }
}

ResponseBody _bytesBody(
  List<int> bytes, {
  int status = 200,
  Map<String, List<String>> headers = const {},
}) =>
    ResponseBody.fromBytes(Uint8List.fromList(bytes), status, headers: headers);

void main() {
  group('声明式接管与插件状态确认', () {
    const host = 'host:schedule:add';
    const node = 'plugin:owner:node:button';
    Map<String, Object?> visual(String target) => {
      'target': target,
      'appearance': {'label': '标题', 'replaceBlock': true},
    };
    Map<String, Object?> click(String target) => {
      'target': target,
      'click': {'action': 'quickJump', 'target': 'schedule'},
    };
    HatuPluginSuite feature(
      String id,
      List<Map<String, Object?>> hooks, {
      bool open = false,
      List<String>? permissions,
    }) {
      final hasClickJump = hooks.any(
        (h) => (h['click'] as Map?)?['action'] == 'quickJump',
      );
      return HatuPluginSuite.fromMap({
        'schemaVersion': 2,
        'id': id,
        'name': id,
        'category': 'feature',
        'description': '测试',
        'author': '测试',
        'version': '1.0.0',
        'permissions': permissions ?? [if (hasClickJump) 'navigation:jump'],
        'contributes': {
          'hooks': hooks,
          if (open)
            'featureSections': [
              {
                'id': 'group',
                'title': '测试',
                'nodes': [
                  {
                    'id': 'button',
                    'title': '测试',
                    'openHook': true,
                    'template': 'guidePage',
                  },
                ],
              },
            ],
        },
      });
    }

    late _MemoryAppStore store;
    late ProviderContainer container;
    late InstalledPluginsNotifier notifier;
    Future<InstalledPluginsState> read() =>
        container.read(installedPluginsProvider.future);
    setUp(() {
      store = _MemoryAppStore();
      container = ProviderContainer(
        overrides: [appStoreProvider.overrideWith((_) async => store)],
      );
      notifier = container.read(installedPluginsProvider.notifier);
    });
    tearDown(() => container.dispose());

    test('双通道共存、冲突级联与确认过期', () async {
      final owner = feature('owner', [visual(host)], open: true);
      final dependent = feature('dependent', [click(node)]);
      final other = feature('other', [click(host)]);
      final replacement = feature('replacement', [visual(host)]);
      for (final suite in [owner, dependent, other, replacement]) {
        await notifier.install(suite);
        expect((await read()).isSuiteEnabled(suite.id), isFalse);
      }
      expect(
        (await read()).planSetSuiteEnabled('dependent', true).missingTargets,
        {node},
      );
      for (final id in ['owner', 'dependent', 'other']) {
        await notifier.setSuiteEnabled(id, true);
      }
      final before = await read();
      expect(before.hookFor(host, HookChannel.appearance)?.suite.id, 'owner');
      expect(before.hookFor(host, HookChannel.click)?.suite.id, 'other');
      final plan = before.planSetSuiteEnabled('replacement', true);
      expect(plan.disabledSuiteIds, {'owner', 'dependent'});
      await expectLater(
        notifier.setSuiteEnabled('replacement', true),
        throwsStateError,
      );
      expect(await read(), same(before));
      await notifier.setSuiteEnabled('other', false);
      await expectLater(notifier.applyPlan(plan), throwsStateError);
      await notifier.applyPlan(
        (await read()).planSetSuiteEnabled('replacement', true),
      );
      final after = await read();
      expect(after.isSuiteEnabled('dependent'), isFalse);
      expect(
        after.hookFor(host, HookChannel.appearance)?.suite.id,
        'replacement',
      );
    });

    test('解除冲突会移除新插件依赖目标时拒绝整次写入', () async {
      await notifier.install(feature('owner', [visual(host)], open: true));
      await notifier.setSuiteEnabled('owner', true);
      await notifier.install(feature('dependent', [visual(host), click(node)]));
      final before = await read();
      final plan = before.planSetSuiteEnabled('dependent', true);
      expect(plan.canApply, isFalse);
      expect(plan.missingTargets, {node});
      await expectLater(notifier.applyPlan(plan), throwsStateError);
      expect(await read(), same(before));
    });

    test('更新变更权限和卸载提供方都列出全部受影响插件', () async {
      final owner = feature('owner', [visual(host)], open: true);
      await notifier.install(owner);
      await notifier.install(feature('dependent', [click(node)]));
      await notifier.setSuiteEnabled('owner', true);
      await notifier.setSuiteEnabled('dependent', true);
      final before = await read();
      expect(before.planUninstall('owner').disabledSuiteIds, {'dependent'});
      expect(
        before
            .planSetFeatureNodeEnabled('owner', 'button', false)
            .disabledSuiteIds,
        {'dependent'},
      );
      final update = HatuPluginSuite.fromMap({
        ...owner.toJson(),
        'version': '1.0.1',
        'permissions': ['navigation:jump'],
      });
      final plan = before.planInstall(update);
      expect(plan.disabledSuiteIds, {'owner', 'dependent'});
      await notifier.applyPlan(plan);
      expect((await read()).isSuiteEnabled('owner'), isFalse);
    });

    test('新装教务直接成为主教务，切换会列出并停用失去目标的插件', () async {
      final base = feature('school', [visual(host)], open: true).toJson();
      HatuPluginSuite school(String id) => HatuPluginSuite.fromMap({
        ...base,
        'id': id,
        'category': 'academic',
        'permissions': ['webview:login'],
        'contributes': {
          ...(Map<String, dynamic>.from(base['contributes'] as Map)
            ..remove('hooks')),
          'timetable': {
            'driver': 'qiangzhi_app',
            'schoolName': '学校',
            'webLoginUrl': 'https://school.example.edu/login',
          },
        },
      });
      final a = school('school');
      final b = school('other_school');
      final target = featureNodeHookTarget(a.id, 'button');
      await notifier.install(a);
      expect((await read()).activeTimetableSuiteId, a.id);
      expect(
        container.read(activeFeatureSectionsProvider).single.suiteId,
        a.id,
      );
      await notifier.install(feature('dependent', [click(target)]));
      await notifier.setSuiteEnabled('dependent', true);
      final switchSchool = (await read()).planInstall(b);
      expect(switchSchool.disabledSuiteIds, {'dependent'});
      await notifier.applyPlan(switchSchool);
      expect((await read()).hookFor(target, HookChannel.click), isNull);
      await notifier.install(a);
      expect((await read()).activeTimetableSuiteId, b.id);
      await notifier.setSuiteEnabled(b.id, false);
      expect((await read()).activeTimetableSuiteId, isNull);
      await notifier.selectTimetableSuite(a.id);
      await notifier.uninstall(a.id);
      expect((await read()).activeTimetableSuiteId, isNull);
    });

    test('卸载清理失败保留停用清单，重启后可重试且不影响其他插件', () async {
      final school = loadOfficialHatuCampusSuite();
      final other = HatuPluginSuite.fromMap({
        ...school.toJson(),
        'id': 'other_school',
      });
      final tools = loadOfficialHomeworkToolsSuite();
      final homework = loadOfficialHomeworkSuite();
      for (final suite in [school, other, tools, homework]) {
        await notifier.install(suite);
      }
      await notifier.selectTimetableSuite(school.id);
      final before = await read();
      store.failAcademicCleanup = true;
      await expectLater(
        notifier.applyPlan(before.planUninstall(school.id)),
        throwsStateError,
      );
      expect((await read()).isSuiteEnabled(school.id), isFalse);
      final restored = ProviderContainer(
        overrides: [appStoreProvider.overrideWith((_) async => store)],
      );
      addTearDown(restored.dispose);
      final disabled = await restored.read(installedPluginsProvider.future);
      expect(disabled.findById(school.id), isNotNull);
      expect(disabled.isSuiteEnabled(school.id), isFalse);
      expect(disabled.activeTimetableSuiteId, isNull);
      store.failAcademicCleanup = false;
      await restored
          .read(installedPluginsProvider.notifier)
          .uninstall(school.id);
      final result = await restored.read(installedPluginsProvider.future);
      expect(result.findById(school.id), isNull);
      expect(store.academicCleanupAttempts, [school.id, school.id]);
      for (final suite in [other, tools, homework]) {
        expect(
          result.findById(suite.id)?.toJson(),
          before.findById(suite.id)?.toJson(),
        );
        expect(result.toggleFor(suite.id), before.toggleFor(suite.id));
      }
    });

    test('即使原插件已停用也保留平台 ID 的唯一归属', () async {
      final first = loadOfficialHomeworkSuite();
      await notifier.install(first);
      await notifier.setSuiteEnabled(first.id, false);
      final duplicate = HatuPluginSuite.fromMap({
        ...first.toJson(),
        'id': 'other_owner',
      });
      expect((await read()).planInstall(duplicate).canApply, isFalse);
      await expectLater(notifier.install(duplicate), throwsStateError);
      expect((await read()).suites.single.id, first.id);
    });

    HatuPluginSuite homeworkSource({
      required String providerId,
      String version = '1.0.0',
      String courses = 'https://homework.example/courses',
    }) => HatuPluginSuite.fromMap({
      'schemaVersion': 2,
      'id': 'homework_suite',
      'name': '作业套组',
      'category': 'homework',
      'description': '测试',
      'author': '测试',
      'version': version,
      'permissions': ['webview:login'],
      'contributes': {
        'homeworkProviders': [
          {
            'id': providerId,
            'name': '作业平台',
            'driver': 'declarative',
            'loginUrl': 'https://homework.example/login',
            'coursesEndpoint': courses,
          },
        ],
      },
    });

    test('更新先停旧作业源，清理失败保留原归属，重试成功才切换', () async {
      const oldId = 'old_homework';
      const newId = 'new_homework';
      final first = homeworkSource(providerId: oldId);
      final update = homeworkSource(providerId: newId, version: '1.1.0');
      final vault = _RetirementVault();
      await notifier.install(first);
      await vault.writeSession(oldId, 'saved-session');
      expect(await vault.writeCredentials(oldId, 'user', 'password'), isTrue);
      vault.beforeClear = (id) async {
        expect(id, oldId);
        final saved = InstalledPluginsState.fromStored(
          store.values[installedPluginsPreferenceKey],
        );
        expect(
          saved.suites.single.contributes.homeworkProviders.single.id,
          oldId,
        );
        expect(saved.toggleFor(first.id).disabledHomeworkIds, {oldId});
        throw StateError('模拟凭据清理失败');
      };

      await expectLater(
        notifier.applyPlan((await read()).planInstall(update), vault: vault),
        throwsStateError,
      );
      expect((await read()).suites.single, first);
      expect(await vault.readBucket(oldId), isNotNull);

      vault.beforeClear = null;
      await notifier.applyPlan(
        (await read()).planInstall(update),
        vault: vault,
      );
      expect((await read()).suites.single, update);
      expect((await read()).toggleFor(first.id).disabledHomeworkIds, isEmpty);
      expect(await vault.readBucket(oldId), isNull);
    });

    test('保留原来源的普通更新授权，地址变更时清理同 ID 的授权', () async {
      const provider = 'homework_source';
      final first = homeworkSource(providerId: provider);
      final vault = _RetirementVault();
      await notifier.install(first);
      await vault.writeSession(provider, 'saved-session');
      final sameOrigin = homeworkSource(providerId: provider, version: '1.1.0');
      await notifier.applyPlan(
        (await read()).planInstall(sameOrigin),
        vault: vault,
      );
      expect((await vault.readBucket(provider))?.session, 'saved-session');

      final newEndpoint = homeworkSource(
        providerId: provider,
        version: '1.2.0',
        courses: 'https://homework.example/new-courses',
      );
      final plan = (await read()).planInstall(newEndpoint);
      expect(plan.disabledSuiteIds, {first.id});
      await notifier.applyPlan(plan, vault: vault);
      expect(await vault.readBucket(provider), isNull);
      expect((await read()).isSuiteEnabled(first.id), isFalse);
    });

    test('拒绝未分类、受保护目标和越类贡献', () {
      final json = feature('owner', [visual(host)]).toJson();
      expect(
        HatuPluginSuite.tryParseMap(Map.of(json)..remove('category')).suite,
        isNull,
      );
      expect(
        HatuPluginSuite.tryParseMap({...json, 'category': 'academic'}).suite,
        isNull,
      );
      expect(
        HatuPluginSuite.tryParseMap({...json, 'category': 'homework'}).suite,
        isNull,
      );
      expect(
        () => feature('owner', [visual('host:settings:permissions')]),
        throwsFormatException,
      );
    });
  });

  group('官方插件仓库索引与插件包完整性校验', () {
    test(
      'plugins/index.json 与 7 个官方 .hatuplugin.json SHA-256、字节数与 Schema 全通过',
      () {
        final indexFile = _resolveRepoFile('plugins/index.json');
        final decoded = jsonDecode(indexFile.readAsStringSync());
        final parsedIndex = PluginRepoIndex.tryParse(
          decoded,
          indexUrl: 'https://example.com/plugins/index.json',
        );
        expect(parsedIndex.error, isNull);
        final index = parsedIndex.index!;
        expect(index.plugins, hasLength(7));

        final expectedIds = {
          'edu.hatu.campus.suite',
          'com.hatu.homework.chaoxing',
          'com.hatu.homework.ityxb',
          'com.hatu.feature.homework_tools',
          'org.community.aischedule_demo',
          'com.hatu.feature.hatu_export',
          'com.hatu.feature.demo_export',
        };
        expect({for (final e in index.plugins) e.id}, expectedIds);

        for (final entry in index.plugins) {
          final fileName = Uri.parse(entry.downloadUrl).pathSegments.last;
          final bundleFile = _resolveRepoFile('plugins/$fileName');
          final bytes = bundleFile.readAsBytesSync();
          expect(entry.sizeBytes, bytes.length, reason: fileName);
          expect(entry.sha256, sha256Hex(bytes), reason: fileName);

          final parsedSuite = HatuPluginSuite.parseJson(utf8.decode(bytes));
          expect(parsedSuite.error, isNull, reason: fileName);
          expect(parsedSuite.suite, isNotNull, reason: fileName);
          expect(parsedSuite.suite!.schemaVersion, hatuPluginSchemaVersion);
          expect(parsedSuite.suite!.id, entry.id);
          expect(parsedSuite.suite!.version, entry.version);
        }
      },
    );

    test('官方校园插件安装即挂载教务、图书馆与钉钉全部入口', () async {
      final store = _MemoryAppStore();
      final container = ProviderContainer(
        overrides: [appStoreProvider.overrideWith((_) async => store)],
      );
      addTearDown(container.dispose);

      final suite = loadOfficialHatuCampusSuite();
      expect(suite.effectiveAllowedHosts, {
        'hatu.edu.cn',
        'mjwxt.hatu.edu.cn',
        'mfindhatu.libsp.cn',
        'zhxg.hatu.edu.cn',
      });
      expect(
        suite.permissions,
        containsAll(const [
          'timetable:read_write',
          'webview:login',
          'navigation:jump',
        ]),
      );

      final notifier = container.read(installedPluginsProvider.notifier);
      await notifier.install(suite);
      expect(suite.contributes.featureSections.map((section) => section.id), [
        'academic',
        'library',
        'dingtalk',
        'academic_exam',
        'academic_plan',
      ]);

      expect(suite.contributes.extensions, isEmpty);
      expect(suite.permissions, isNot(contains('storage:export')));
      final sections = container.read(activeFeatureSectionsProvider);
      expect(sections.map((resolved) => resolved.section.id), [
        'academic',
        'library',
        'dingtalk',
        'academic_exam',
        'academic_plan',
      ]);
      expect(
        sections.every((resolved) => resolved.suiteId == suite.id),
        isTrue,
      );
      expect(
        [
          for (final resolved in sections)
            ...resolved.nodes.map((node) => node.node.id),
        ],
        [
          'hatu.grades',
          'hatu.plan',
          'hatu.classrooms',
          'hatu.lib.personal',
          'hatu.lib.seats',
          'hatu.lib.about',
          'hatu.lib.databases',
          'hatu.dingtalk.night',
          'hatu.dingtalk.affairs',
          'hatu.grade_ranking',
          'hatu.exam_schedule',
          'hatu.level_exam',
          'hatu.resit_relearn',
          'hatu.class_timetable',
          'hatu.lab_timetable',
          'hatu.cultivate_plan',
          'hatu.academic_progress',
          'hatu.syllabus',
          'hatu.textbook',
          'hatu.student_status',
          'hatu.status_alerts',
          'hatu.announcement',
        ],
      );
    });
  });

  group('PluginRepoClient 安全下载、SHA-256 校验与 Semver 比较', () {
    test('仅放行 https://，拒绝 http:// 与 30x 重定向降级', () async {
      final suiteJson = _resolveRepoFile(
        'plugins/chaoxing_homework_suite.hatuplugin.json',
      ).readAsStringSync();
      final bytes = utf8.encode(suiteJson);
      final validSha = sha256Hex(bytes);

      final adapter = FixtureAdapter((options) {
        if (options.uri.path.endsWith('/redirect.json')) {
          return _bytesBody(
            utf8.encode('redirect'),
            status: 302,
            headers: {
              'location': ['http://insecure.example.com/pkg.json'],
            },
          );
        }
        if (options.uri.path.endsWith('/index.json')) {
          return body(
            jsonEncode({
              'schemaVersion': 1,
              'name': '测试仓库',
              'plugins': [
                {
                  'id': 'com.hatu.homework.chaoxing',
                  'name': '作业插件',
                  'author': '官方',
                  'version': '2.1.0',
                  'description': 'desc',
                  'downloadUrl': './chaoxing_homework_suite.hatuplugin.json',
                  'sha256': validSha,
                  'sizeBytes': bytes.length,
                },
              ],
            }),
          );
        }
        return _bytesBody(bytes);
      });
      final client = PluginRepoClient(dio: adapter.client());

      await expectLater(
        () => client.fetchPackageFromUrl('http://example.com/suite.json'),
        throwsA(isA<FormatException>()),
      );
      await expectLater(
        () => client.fetchRepositoryIndex('http://example.com/index.json'),
        throwsA(isA<FormatException>()),
      );
      expect(adapter.requests, isEmpty);

      await expectLater(
        () => client.fetchPackageFromUrl('https://example.com/redirect.json'),
        throwsA(
          isA<FormatException>().having(
            (e) => e.message,
            'message',
            contains('重定向'),
          ),
        ),
      );

      final index = await client.fetchRepositoryIndex(
        'https://example.com/repo/index.json',
      );
      expect(
        index.plugins.single.downloadUrl,
        'https://example.com/repo/chaoxing_homework_suite.hatuplugin.json',
      );

      final fetched = await client.fetchPackageFromUrl(
        index.plugins.single.downloadUrl,
        expectedSha256: validSha,
      );
      expect(fetched.id, 'com.hatu.homework.chaoxing');
      expect(fetched.sha256, validSha);
    });

    test('SHA-256 不一致报错拒绝，且支持语义化版本比较', () async {
      final suiteJson = _resolveRepoFile(
        'plugins/chaoxing_homework_suite.hatuplugin.json',
      ).readAsStringSync();
      final bytes = utf8.encode(suiteJson);
      final adapter = FixtureAdapter((_) => _bytesBody(bytes));
      final client = PluginRepoClient(dio: adapter.client());

      await expectLater(
        () => client.fetchPackageFromUrl(
          'https://example.com/chaoxing_homework_suite.hatuplugin.json',
          expectedSha256: '0' * 64,
        ),
        throwsA(
          isA<FormatException>().having(
            (e) => e.message,
            'message',
            contains('SHA-256'),
          ),
        ),
      );

      expect(PluginRepoClient.compareSemver('2.1.0', '2.0.9'), greaterThan(0));
      expect(PluginRepoClient.hasNewerVersion('2.0.9', '2.1.0'), isTrue);
      expect(PluginRepoClient.hasNewerVersion('2.1.0', '2.1.0'), isFalse);
      expect(PluginRepoClient.hasNewerVersion('2.1.0', '2.0.99'), isFalse);
      expect(PluginRepoClient.hasNewerVersion('2.1.0-beta.1', '2.1.0'), isTrue);
      expect(
        PluginRepoClient.hasNewerVersion('2.1.0-alpha.2', '2.1.0-beta.1'),
        isTrue,
      );
    });

    test('仓库索引收紧：schemaVersion 须为 1、仅认 plugins 键、条目 sha256 必填', () {
      Map<String, Object?> indexEntry({
        Object? sha256 =
            'aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa',
      }) => {
        'id': 'com.demo.suite',
        'name': '演示套组',
        'version': '1.0.0',
        'downloadUrl': 'https://example.com/demo.hatuplugin.json',
        'sha256': ?sha256,
      };
      const indexUrl = 'https://example.com/index.json';

      final validIndex = PluginRepoIndex.tryParse({
        'schemaVersion': 1,
        'plugins': [indexEntry()],
      }, indexUrl: indexUrl);
      expect(validIndex.error, isNull);
      expect(validIndex.index!.plugins.single.sha256, 'a' * 64);

      // 索引 schemaVersion 缺失或不为 1 时拒绝整个索引。
      for (final badVersion in [null, 0, 2, '1']) {
        final parsed = PluginRepoIndex.tryParse({
          'schemaVersion': ?badVersion,
          'plugins': [indexEntry()],
        }, indexUrl: indexUrl);
        expect(parsed.index, isNull, reason: 'schemaVersion=$badVersion');
        expect(parsed.error, isNotNull);
      }

      // 历史别名 suites 不再识别为索引数组。
      final aliasOnly = PluginRepoIndex.tryParse({
        'schemaVersion': 1,
        'suites': [indexEntry()],
      }, indexUrl: indexUrl);
      expect(aliasOnly.index, isNull);
      expect(aliasOnly.error, isNotNull);

      // 条目缺失或非法 sha256 时拒绝整个索引。
      for (final badSha in [null, '', 'not-a-sha']) {
        final parsed = PluginRepoIndex.tryParse({
          'schemaVersion': 1,
          'plugins': [indexEntry(sha256: badSha)],
        }, indexUrl: indexUrl);
        expect(parsed.index, isNull, reason: 'sha256=$badSha');
        expect(parsed.error, isNotNull);
      }
    });
  });

  group('AiScheduleExtractor.extractAndValidate 沙箱提取管线', () {
    test('覆盖 fullLive、staticOnly 与 rejected 三条合规路径', () async {
      final now = DateTime.utc(2026, 9, 15, 2, 0); // 上海 2026-09-15 10:00（第 2 周）

      // 1. fullLive：parser 提取课程 + timer 提供开学期与节次时间。
      final liveSandbox = _FakeJsSandbox((script, _) {
        if (script.contains('scheduleHtmlParser')) {
          return jsonEncode([
            {
              'name': '操作系统',
              'teacher': '王老师',
              'position': '实验楼 401',
              'day': 2,
              'sections': [1, 2],
              'weeks': '1-16',
            },
          ]);
        }
        return jsonEncode({
          'totalWeek': 20,
          'startSemester': '2026-09-07',
          'sections': [
            {'section': 1, 'startTime': '08:00', 'endTime': '08:45'},
            {'section': 2, 'startTime': '08:55', 'endTime': '09:40'},
          ],
        });
      });
      final fullLive = await AiScheduleExtractor.extractAndValidate(
        sandbox: liveSandbox,
        parserScript: 'function scheduleHtmlParser(html) { return []; }',
        timerScript: 'function scheduleTimer() { return {}; }',
        html: '<table></table>',
        semesterId: '2026-2027-1',
        schoolName: '示例大学',
        now: now,
      );
      expect(fullLive.isFullLive, isTrue);
      expect(fullLive.currentWeek, 2);
      expect(fullLive.canScheduleNotifications, isTrue);
      expect(fullLive.canExportIcs, isTrue);
      expect(fullLive.tables[2]!.courses.single.startTime, '08:00');
      expect(fullLive.tables[2]!.courses.single.endTime, '09:40');

      // 2. staticOnly：无学期周一且无作息时刻表。
      final staticSandbox = _FakeJsSandbox((_, _) {
        return jsonEncode([
          {
            'name': '大学英语',
            'day': 3,
            'sections': [3, 4],
            'weeks': [1, 2],
          },
        ]);
      });
      final staticOnly = await AiScheduleExtractor.extractAndValidate(
        sandbox: staticSandbox,
        parserScript: 'function scheduleHtmlParser(html) { return []; }',
        html: '<div></div>',
        semesterId: '2026-2027-1',
        schoolName: '示例大学',
        now: now,
      );
      expect(staticOnly.isStaticOnly, isTrue);
      expect(staticOnly.canScheduleNotifications, isFalse);
      expect(staticOnly.canExportIcs, isFalse);

      // 3. rejected：parser 返回空课程（或仅包含非法 day 被过滤）。
      final emptySandbox = _FakeJsSandbox((_, _) => jsonEncode([]));
      final rejected = await AiScheduleExtractor.extractAndValidate(
        sandbox: emptySandbox,
        parserScript: 'function scheduleHtmlParser(html) { return []; }',
        html: '<div></div>',
        semesterId: '2026-2027-1',
        schoolName: '示例大学',
        now: now,
      );
      expect(rejected.isRejected, isTrue);
      expect(rejected.tables, isEmpty);
    });
  });

  group('DeclarativeHomeworkPlugin & JsHomeworkPlugin', () {
    test('DeclarativeHomeworkPlugin 覆盖一阶段课程内嵌任务拉取与 401 鉴权失败', () async {
      final suite = HatuPluginSuite.parseJson(
        jsonEncode({
          'schemaVersion': 2,
          'category': 'homework',
          'id': 'com.demo.hw_one_stage',
          'name': '一阶段声明式作业',
          'author': '测试',
          'version': '1.0.0',
          'description': '一阶段提取课程及作业。',
          'permissions': ['webview:login'],
          'contributes': {
            'homeworkProviders': [
              {
                'id': 'hw_one',
                'name': '一阶段平台',
                'driver': 'declarative',
                'loginUrl': 'https://hw.example.edu.cn/login',
                'coursesEndpoint': 'https://hw.example.edu.cn/api/courses',
                'sessionCookies': ['sid'],
                'courseListPath': 'data.list',
                'courseIdField': 'cid',
                'courseTitleField': 'cname',
                'courseTeacherField': 'tname',
                'taskListPath': 'items',
                'taskIdField': 'tid',
                'taskTitleField': 'title',
                'taskDeadlineField': 'due',
                'taskStatusField': 'state',
                'taskUrlField': 'link',
              },
            ],
          },
        }),
      ).suite!;

      final adapter = FixtureAdapter((options) {
        if (options.headers['Cookie'] == 'sid=expired') {
          return body('unauthorized', status: 401);
        }
        return body(
          jsonEncode({
            'data': {
              'list': [
                {
                  'cid': 'c1',
                  'cname': '计算机网络',
                  'tname': '赵老师',
                  'items': [
                    {
                      'tid': 't1',
                      'title': 'TCP 抓包实验',
                      'due': '2026-04-25 23:59:00',
                      'state': '待提交',
                      'link': 'https://hw.example.edu.cn/task/1',
                    },
                    {
                      'tid': 't2',
                      'title': 'ARP 分析',
                      'due': '2026-04-10 12:00:00',
                      'state': '已提交',
                      'link': 'https://hw.example.edu.cn/task/2',
                    },
                  ],
                },
              ],
            },
          }),
        );
      });
      final plugin = DeclarativeHomeworkPlugin(suite, dio: adapter.client());
      expect(plugin.isValidSession('sid=ok'), isTrue);
      expect(plugin.isValidSession('other=ok'), isFalse);

      final now = schoolWallTime(DateTime.utc(2026, 4, 20, 4, 0));
      final snapshot = await plugin.fetchSnapshot(
        'sid=ok',
        now: now,
        cancelToken: CancelToken(),
      );
      expect(adapter.requests, hasLength(1));
      expect(snapshot.courses, hasLength(1));
      expect(snapshot.courses.single.title, '计算机网络');
      expect(snapshot.courses.single.tasks, hasLength(2));
      expect(
        snapshot.courses.single.tasks[0].status,
        HomeworkTaskStatus.pending,
      );
      expect(
        snapshot.courses.single.tasks[1].status,
        HomeworkTaskStatus.submitted,
      );

      await expectLater(
        () => plugin.fetchSnapshot(
          'sid=expired',
          now: now,
          cancelToken: CancelToken(),
        ),
        throwsA(isA<HomeworkAuthentication>()),
      );
    });

    test(
      'DeclarativeHomeworkPlugin 覆盖两阶段 courseTasksEndpoint 并发抓取与单课刷新',
      () async {
        final suite = HatuPluginSuite.parseJson(
          jsonEncode({
            'schemaVersion': 2,
            'category': 'homework',
            'id': 'com.demo.hw_two_stage',
            'name': '两阶段声明式作业',
            'author': '测试',
            'version': '1.0.0',
            'description': '两阶段抓取课程与子任务。',
            'permissions': ['webview:login'],
            'contributes': {
              'homeworkProviders': [
                {
                  'id': 'hw_two',
                  'name': '两阶段平台',
                  'driver': 'declarative',
                  'loginUrl': 'https://hw2.example.edu.cn/login',
                  'coursesEndpoint': 'https://hw2.example.edu.cn/api/courses',
                  'courseTasksEndpoint':
                      'https://hw2.example.edu.cn/api/courses/{courseId}/tasks',
                  'tasksHttpMethod': 'POST',
                  'tasksHeaders': {'X-Course': '{courseId}'},
                  'tasksRequestBody': {'cid': '{courseId}', 'page': 1},
                  'courseListPath': 'courses',
                  'taskListPath': 'data.tasks',
                },
              ],
            },
          }),
        ).suite!;

        final adapter = FixtureAdapter((options) {
          if (options.uri.path == '/api/courses') {
            return body(
              jsonEncode({
                'courses': [
                  {'id': 'c-101', 'title': '软件体系结构', 'teacher': '陈老师'},
                  {'id': 'c-202', 'title': '数据库系统', 'teacher': '林老师'},
                ],
              }),
            );
          }
          if (options.uri.path == '/api/courses/c-101/tasks') {
            expect(options.method, 'POST');
            expect(options.headers['X-Course'], 'c-101');
            expect(options.data, {'cid': 'c-101', 'page': 1});
            return body(
              jsonEncode({
                'data': {
                  'tasks': [
                    {
                      'id': 't-a',
                      'title': 'UML 设计文档',
                      'deadline': '2026-05-01 20:00:00',
                      'status': 'pending',
                      'url': 'https://hw2.example.edu.cn/tasks/a',
                    },
                  ],
                },
              }),
            );
          }
          if (options.uri.path == '/api/courses/c-202/tasks') {
            return body(
              jsonEncode({
                'data': {
                  'tasks': [
                    {
                      'id': 't-b',
                      'title': 'ER 图作业',
                      'deadline': '2026-05-02 20:00:00',
                      'status': 'completed',
                      'url': 'https://hw2.example.edu.cn/tasks/b',
                    },
                  ],
                },
              }),
            );
          }
          return body('not found', status: 404);
        });

        final plugin = DeclarativeHomeworkPlugin(suite, dio: adapter.client());
        final now = schoolWallTime(DateTime.utc(2026, 4, 20, 4, 0));
        final snapshot = await plugin.fetchSnapshot(
          'token=1',
          now: now,
          cancelToken: CancelToken(),
        );
        expect(adapter.requests, hasLength(3));
        expect(snapshot.courses, hasLength(2));
        expect(snapshot.courses[0].tasks.single.title, 'UML 设计文档');
        expect(snapshot.courses[0].tasks.single.isPending, isTrue);
        expect(snapshot.courses[1].tasks.single.title, 'ER 图作业');
        expect(snapshot.courses[1].tasks.single.isDone, isTrue);

        final refreshed = await plugin.refreshSingleCourse(
          'token=1',
          snapshot.courses.first,
          now: now,
          cancelToken: CancelToken(),
        );
        expect(refreshed, isNotNull);
        expect(refreshed!.tasks.single.taskId, 't-a');
      },
    );

    test('JsHomeworkPlugin 通过 Fake PluginJsSandbox 执行脚本解析并支持鉴权失败与释放', () async {
      final suite = HatuPluginSuite.parseJson(
        jsonEncode({
          'schemaVersion': 2,
          'category': 'homework',
          'id': 'com.demo.hw_js',
          'name': 'JS 沙箱作业插件',
          'author': '测试',
          'version': '1.0.0',
          'description': 'JS 沙箱解析作业响应。',
          'permissions': ['webview:login', 'script:sandbox_js'],
          'contributes': {
            'homeworkProviders': [
              {
                'id': 'hw_js_provider',
                'name': 'JS 平台',
                'driver': 'js',
                'loginUrl': 'https://js.example.edu.cn/login',
                'coursesEndpoint': 'https://js.example.edu.cn/api/list',
                'jsScript': 'return JSON.stringify(args.responseJson);',
              },
            ],
          },
        }),
      ).suite!;

      final adapter = FixtureAdapter(
        (_) => body(
          jsonEncode({
            'rawItems': ['item1'],
          }),
        ),
      );
      var returnAuthError = false;
      final sandbox = _FakeJsSandbox((_, args) {
        if (returnAuthError) {
          return jsonEncode({'authError': true});
        }
        expect(args.containsKey('session'), isFalse);
        expect(args['hasSession'], isTrue);
        expect((args['responseJson'] as Map)['rawItems'], ['item1']);
        return jsonEncode({
          'courses': [
            {
              'courseId': 'js-c1',
              'title': '人工智能导论',
              'teacher': '周老师',
              'tasks': [
                {
                  'taskId': 'js-t1',
                  'title': 'A* 寻路实验',
                  'deadline': '2026-05-03 18:00:00',
                  'statusLabel': '未提交',
                  'done': false,
                  'detailUrl': 'https://js.example.edu.cn/t/1',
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
      final now = schoolWallTime(DateTime.utc(2026, 4, 20, 4, 0));
      final snapshot = await plugin.fetchSnapshot(
        'js_sess=abc',
        now: now,
        cancelToken: CancelToken(),
      );
      expect(snapshot.courses, hasLength(1));
      expect(snapshot.courses.single.title, '人工智能导论');
      expect(snapshot.courses.single.tasks.single.title, 'A* 寻路实验');
      expect(snapshot.courses.single.tasks.single.isPending, isTrue);

      returnAuthError = true;
      await expectLater(
        () => plugin.fetchSnapshot(
          'js_sess=abc',
          now: now,
          cancelToken: CancelToken(),
        ),
        throwsA(isA<HomeworkAuthentication>()),
      );

      await plugin.dispose();
      expect(sandbox.disposed, isTrue);
    });
  });

  group('PluginSelfTester 五项自检诊断', () {
    test('教务插件在 HTTPS 可达时 4 项全通过，缺失解析或重定向越界时精准报告失败与警告', () async {
      final fullSuite = HatuPluginSuite.parseJson(
        jsonEncode({
          'schemaVersion': 2,
          'category': 'academic',
          'id': 'org.demo.selftest_full',
          'name': '全能力自检插件',
          'author': '测试',
          'version': '1.0.0',
          'description': '覆盖课表、功能、作业、扩展与 HTTPS 探测。',
          'permissions': ['webview:login', 'script:sandbox_js'],
          'allowedHosts': ['school.example.edu.cn'],
          'contributes': {
            'timetable': {
              'driver': 'aischedule_js',
              'schoolName': '示例大学',
              'webLoginUrl': 'https://school.example.edu.cn/login',
              'semesterStartMonday': '2026-09-07',
              'sectionTimes': [
                {'period': 1, 'startTime': '08:00', 'endTime': '08:45'},
              ],
              'jsParser': 'function scheduleHtmlParser(h) { return []; }',
            },
            'featureSections': [
              {
                'id': 'sec1',
                'title': '校内门户',
                'nodes': [
                  {
                    'id': 'node.web',
                    'title': '教务网页',
                    'template': 'webview',
                    'config': {'url': 'https://school.example.edu.cn/portal'},
                  },
                ],
              },
            ],
          },
        }),
      ).suite!;

      final okAdapter = FixtureAdapter((options) {
        if (options.method == 'HEAD') return body('', status: 405);
        return body('ok', status: 200);
      });
      final okTester = PluginSelfTester(dio: okAdapter.client());
      final okReport = await okTester.run(fullSuite);

      expect(okReport.items, hasLength(4));
      expect(okReport.allPassed, isTrue);
      expect(okReport.hasWarnings, isFalse);
      expect(okReport.items.every((item) => item.passed), isTrue);

      // 越界重定向触发 warningOnly。
      final redirectAdapter = FixtureAdapter(
        (_) => body(
          '',
          status: 302,
          headers: {
            'location': ['https://untrusted.other.org/auth'],
          },
        ),
      );
      final warnReport = await PluginSelfTester(dio: redirectAdapter.client())
          .run(fullSuite);
      expect(warnReport.hasWarnings, isTrue);
      expect(warnReport.items.last.warningOnly, isTrue);
      expect(warnReport.items.last.detail, contains('untrusted.other.org'));

      // 缺少 jsParser 的 aischedule_js 触发课表项失败。
      final brokenSuite = HatuPluginSuite.parseJson(
        jsonEncode({
          'schemaVersion': 2,
          'category': 'academic',
          'id': 'org.demo.selftest_broken',
          'name': '缺脚本插件',
          'author': '测试',
          'version': '1.0.0',
          'description': '缺少 jsParser。',
          'permissions': ['script:sandbox_js'],
          'contributes': {
            'timetable': {'driver': 'aischedule_js', 'schoolName': '示例大学'},
          },
        }),
      ).suite!;
      final failReport = await PluginSelfTester().run(
        brokenSuite,
        skipNetworkProbe: true,
      );
      expect(failReport.allPassed, isFalse);
      expect(failReport.items[1].passed, isFalse);
    });
  });

  group('InstalledPluginsNotifier 细粒度开关与作业切片隔离', () {
    test('插件/课表/通知铃/功能节点/作业源/扩展开关与偏好修改均持久化往返', () async {
      final store = _MemoryAppStore();
      final campusSuite = loadOfficialHatuCampusSuite();
      final homeworkSuite = loadOfficialHomeworkSuite();

      final container = ProviderContainer(
        overrides: [
          appStoreProvider.overrideWith((_) async => store),
          homeworkVaultStoreProvider.overrideWithValue(
            HomeworkVaultStore(storage: MemorySecrets(), probe: Hardware()),
          ),
        ],
      );
      addTearDown(container.dispose);

      final notifier = container.read(installedPluginsProvider.notifier);
      await notifier.install(campusSuite);
      await notifier.install(homeworkSuite);
      final tools = loadOfficialHomeworkToolsSuite();
      await notifier.install(tools);

      await notifier.setTimetableEnabled(campusSuite.id, false);
      await notifier.setNoticeBellEnabled(campusSuite.id, false);
      await notifier.setFeatureNodeEnabled(
        campusSuite.id,
        'hatu.grades',
        false,
      );
      await notifier.setHomeworkEnabled(homeworkSuite.id, 'chaoxing', false);
      await notifier.setExtensionEnabled(tools.id, 'hw.ext.export_txt', false);
      final exports = loadHatuExportSuite();
      await notifier.install(exports);
      await notifier.updatePreference(
        exports.id,
        'exportPrefix',
        'custom_hatu',
      );
      await notifier.setSuiteEnabled(campusSuite.id, false);

      // 重建全新容器，从 AppStore 恢复验证全部细粒度配置无损往返。
      final restoredContainer = ProviderContainer(
        overrides: [appStoreProvider.overrideWith((_) async => store)],
      );
      addTearDown(restoredContainer.dispose);

      final restored = await restoredContainer.read(
        installedPluginsProvider.future,
      );
      final campusToggle = restored.toggleFor(campusSuite.id);
      expect(campusToggle.enabled, isFalse);
      expect(campusToggle.timetableEnabled, isFalse);
      expect(campusToggle.noticeBellEnabled, isFalse);
      expect(campusToggle.disabledFeatureNodeIds, {'hatu.grades'});
      expect(
        restored.toggleFor(exports.id).preferences['exportPrefix'],
        'custom_hatu',
      );

      final hwToggle = restored.toggleFor(homeworkSuite.id);
      expect(hwToggle.enabled, isTrue);
      expect(hwToggle.disabledHomeworkIds, {'chaoxing'});
      expect(restored.toggleFor(tools.id).disabledExtensionIds, {
        'hw.ext.export_txt',
      });
    });

    test(
      '开关非作业节点与通知铃铛时 activeHomeworkDriverConfigsProvider 保持等值且不重建作业会话列表',
      () async {
        final store = _MemoryAppStore();
        await seedOfficialSuites(store, hatuCampus: true, homework: true);

        final cx = _SilentChaoxingController();
        final it = _SilentItyxbController();

        final container = ProviderContainer(
          overrides: [
            appStoreProvider.overrideWith((_) async => store),
            chaoxingControllerProvider.overrideWith((_) => cx),
            ityxbControllerProvider.overrideWith((_) => it),
            homeworkVaultStoreProvider.overrideWithValue(
              HomeworkVaultStore(storage: MemorySecrets(), probe: Hardware()),
            ),
          ],
        );
        addTearDown(container.dispose);

        await container.read(installedPluginsProvider.future);
        await container.read(homeworkEnabledPluginIdsProvider.future);

        var driverRebuilds = 0;
        var sessionsRebuilds = 0;
        final driverSub = container.listen(
          activeHomeworkDriverConfigsProvider,
          (_, _) => driverRebuilds++,
          fireImmediately: false,
        );
        final sessionsSub = container.listen(
          homeworkPluginSessionsProvider,
          (_, _) => sessionsRebuilds++,
          fireImmediately: false,
        );
        addTearDown(driverSub.close);
        addTearDown(sessionsSub.close);

        final initialDrivers = container.read(
          activeHomeworkDriverConfigsProvider,
        );
        final initialSessions = container.read(homeworkPluginSessionsProvider);
        expect(initialSessions.map((s) => s.manifest.id).toList(), [
          'chaoxing',
          'ityxb',
        ]);

        final notifier = container.read(installedPluginsProvider.notifier);
        await notifier.setFeatureNodeEnabled(
          'edu.hatu.campus.suite',
          'hatu.grades',
          false,
        );
        await notifier.setNoticeBellEnabled('edu.hatu.campus.suite', false);
        await notifier.setTimetableEnabled('edu.hatu.campus.suite', false);
        await notifier.setSuiteEnabled('edu.hatu.campus.suite', false);
        await notifier.setExtensionEnabled(
          'com.hatu.feature.homework_tools',
          'hw.ext.export_txt',
          false,
        );
        await notifier.updatePreference(
          loadHatuExportSuite().id,
          'exportPrefix',
          'changed_prefix',
        );
        await container.pump();

        expect(driverRebuilds, 0);
        expect(sessionsRebuilds, 0);
        expect(
          container.read(activeHomeworkDriverConfigsProvider),
          equals(initialDrivers),
        );
        expect(
          identical(
            container.read(homeworkPluginSessionsProvider),
            initialSessions,
          ),
          isTrue,
        );

        // 仅当真正停用某个作业供应商时，才重建作业会话列表。
        await notifier.setHomeworkEnabled(
          'com.hatu.homework.chaoxing',
          'chaoxing',
          false,
        );
        await container.pump();
        expect(driverRebuilds, 1);
        expect(sessionsRebuilds, 1);
        expect(
          container
              .read(homeworkPluginSessionsProvider)
              .map((s) => s.manifest.id)
              .toList(),
          ['ityxb'],
        );
      },
    );
  });
}
