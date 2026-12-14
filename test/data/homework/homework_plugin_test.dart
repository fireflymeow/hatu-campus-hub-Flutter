import 'dart:async';
import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hatucampushub/data/app/app_providers.dart';
import 'package:hatucampushub/data/app/app_store.dart';
import 'package:hatucampushub/data/chaoxing/chaoxing_controller.dart';
import 'package:hatucampushub/data/chaoxing/chaoxing_parser.dart';
import 'package:hatucampushub/data/homework/homework_aggregator.dart';
import 'package:hatucampushub/data/homework/homework_platform_runner.dart';
import 'package:hatucampushub/data/homework/homework_plugin.dart';
import 'package:hatucampushub/data/homework/homework_providers.dart';
import 'package:hatucampushub/data/homework/homework_registry.dart';
import 'package:hatucampushub/data/homework/homework_time.dart';
import 'package:hatucampushub/data/homework/homework_transport.dart';
import 'package:hatucampushub/data/homework/homework_vault_store.dart';
import 'package:hatucampushub/data/homework/plugins/chaoxing_plugin.dart';
import 'package:hatucampushub/data/homework/plugins/ityxb_plugin.dart';
import 'package:hatucampushub/data/ityxb/ityxb_controller.dart';
import 'package:hatucampushub/data/ityxb/ityxb_repository.dart';
import 'package:hatucampushub/data/ityxb/ityxb_web_session.dart';
import 'package:hatucampushub/data/plugins/declarative_homework_plugin.dart';
import 'package:hatucampushub/data/plugins/plugin_manager.dart';
import 'package:hatucampushub/data/plugins/plugin_package.dart';
import 'package:hatucampushub/data/security/password_protection.dart';
import 'package:hatucampushub/data/security/secure_secret_store.dart';
import 'package:hatucampushub/views/homework/homework_web_port.dart';
import 'package:hatucampushub/views/homework/homework_web_view.dart';

import '../../helpers/official_plugin_suites.dart';
import 'homework_fakes.dart';

DateTime _fixedClock() => DateTime.utc(2026, 3, 1, 2); // 上海时间 2026-03-01 10:00
final _wallNow = schoolWallTime(_fixedClock());

class _MemoryAppStore implements AppStore {
  final preferences = <String, String>{};

  @override
  Future<String?> readDevicePreference(String key) async => preferences[key];

  @override
  Future<void> writeDevicePreference(String key, String value) async {
    preferences[key] = value;
  }

  @override
  Future<void> deleteDevicePreference(String key) async {
    preferences.remove(key);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _StubChaoxingController extends ChaoxingController {
  _StubChaoxingController()
    : super(storage: MemorySecrets(), probe: Hardware(), clock: _fixedClock);

  final refreshedCourses = <HomeworkCourse>[];

  @override
  Future<void> refresh({String? replacement}) async {
    if (replacement != null) cookie = replacement;
  }

  @override
  Future<void> refreshCourse(HomeworkCourse previous) async {
    refreshedCourses.add(previous);
  }

  void setLoaded(
    List<HomeworkCourse> value, {
    String? activeCookie,
    String? accountUid,
    String? name,
  }) {
    courses = List.unmodifiable(value);
    cookie = activeCookie ?? '_uid=100; UID=100';
    uid = accountUid ?? '100';
    displayName = name ?? '张三';
    loaded = true;
    needLogin = false;
    notifyListeners();
  }
}

class _StubItyxbController extends ItyxbController {
  _StubItyxbController()
    : super(
        storage: MemorySecrets(),
        probe: Hardware(),
        clock: _fixedClock,
        repository: ItyxbRepository(
          dio: FixtureAdapter((_) => body('{"resultObject":{"name":"李四"}}'))
              .client(),
        ),
      );

  final refreshedCourses = <ItyxbCourseHomework>[];

  @override
  Future<void> refresh({String? replacement}) async {
    if (replacement != null) cookie = replacement;
  }

  @override
  Future<void> refreshCourse(ItyxbCourseHomework previous) async {
    refreshedCourses.add(previous);
  }

  void setLoaded(
    List<ItyxbCourseHomework> value, {
    String? activeCookie,
    String? user,
    String? name,
  }) {
    courses = List.unmodifiable(value);
    cookie = activeCookie ?? 'ityxb_sss=token1';
    username = user ?? '20260001';
    displayName = name ?? '李四';
    loaded = true;
    needLogin = false;
    notifyListeners();
  }
}

class _MockYuketangPlugin implements HomeworkPlugin {
  _MockYuketangPlugin({
    String id = 'yuketang_mock',
    bool enabledByDefault = true,
    this.snapshotBuilder,
  }) : manifest = HomeworkPluginManifest(
         id: id,
         name: '雨课堂测试',
         shortName: '雨课堂',
         loginUrl: 'https://www.yuketang.cn/web',
         loginTitle: '登录雨课堂',
         loginHint: '扫码登录雨课堂',
         capabilities: const {
           HomeworkPluginCapability.courseList,
           HomeworkPluginCapability.singleCourseRefresh,
           HomeworkPluginCapability.autoRelogin,
           HomeworkPluginCapability.saveCredentials,
           HomeworkPluginCapability.webviewDetail,
         },
         enabledByDefault: enabledByDefault,
       );

  @override
  final HomeworkPluginManifest manifest;

  final Future<HomeworkPlatformSnapshot> Function(
    String rawSession,
    DateTime now,
  )?
  snapshotBuilder;

  int fetchCount = 0;
  int singleCourseCount = 0;
  int reloginCount = 0;

  @override
  bool isValidSession(String rawSession) =>
      rawSession.startsWith('ykt_session=') && rawSession.length > 12;

  @override
  Future<void> prepareLogin(HomeworkWebPort port) async {}

  @override
  Future<String?> waitForWebLogin(
    HomeworkWebPort port,
    Uri? Function() address,
    CancelToken token,
  ) async => null;

  @override
  Future<String?> captureWebSession(HomeworkWebPort port) async => null;

  @override
  Future<HomeworkPlatformSnapshot> fetchSnapshot(
    String rawSession, {
    required DateTime now,
    required CancelToken cancelToken,
  }) async {
    fetchCount++;
    if (snapshotBuilder != null) {
      return snapshotBuilder!(rawSession, now);
    }
    return HomeworkPlatformSnapshot(
      displayName: '王五',
      accountId: 'ykt-9527',
      courses: [
        UnifiedHomeworkCourse(
          pluginId: manifest.id,
          courseId: 'ykt-c1',
          title: '软件工程',
          teacher: '陈老师',
          tasks: [
            UnifiedHomeworkTask(
              pluginId: manifest.id,
              courseId: 'ykt-c1',
              courseTitle: '软件工程',
              taskId: 'ykt-t1',
              title: '需求规格说明书',
              kind: HomeworkTaskKind.assignment,
              status: HomeworkTaskStatus.pending,
              statusLabel: '待提交',
              deadline: now.add(const Duration(hours: 6)),
              detailUrl: 'https://www.yuketang.cn/v2/web/homework/1',
            ),
            UnifiedHomeworkTask(
              pluginId: manifest.id,
              courseId: 'ykt-c1',
              courseTitle: '软件工程',
              taskId: 'ykt-t2',
              title: '第一次随堂测验',
              kind: HomeworkTaskKind.quiz,
              status: HomeworkTaskStatus.graded,
              statusLabel: '已完成',
              scoreText: '98',
              deadline: now.subtract(const Duration(days: 2)),
              detailUrl: 'https://www.yuketang.cn/v2/web/quiz/2',
            ),
          ],
        ),
      ],
    );
  }

  @override
  Future<UnifiedHomeworkCourse?> refreshSingleCourse(
    String rawSession,
    UnifiedHomeworkCourse previous, {
    required DateTime now,
    required CancelToken cancelToken,
  }) async {
    singleCourseCount++;
    return UnifiedHomeworkCourse(
      pluginId: previous.pluginId,
      courseId: previous.courseId,
      title: previous.title,
      teacher: previous.teacher,
      tasks: const [],
    );
  }

  @override
  Future<HomeworkReloginResult?> reloginWithCredentials(
    String username,
    String password, {
    required CancelToken cancelToken,
  }) async {
    reloginCount++;
    if (username == 'student1' && password == 'secret123') {
      return const HomeworkReloginResult(
        session: 'ykt_session=renewed',
        displayName: '王五',
        accountId: 'ykt-9527',
      );
    }
    throw const HomeworkAuthentication();
  }

  @override
  Future<void> openTaskDetail(
    HomeworkWebPort port,
    UnifiedHomeworkCourse course,
    UnifiedHomeworkTask task, {
    required String? session,
  }) async {
    final uri = Uri.tryParse(task.detailUrl);
    if (uri == null || !uri.hasScheme) return;
    await port.openTask(
      uri,
      manifest.userAgent,
      allowAttachments: task.allowAttachments,
    );
  }

  @override
  HomeworkCoverProvider? get coverProvider => null;
}

class _UnconfirmedSecrets extends MemorySecrets {
  bool failNextWrite = false;

  @override
  Future<void> write(SecretPurpose purpose, String value) async {
    await super.write(purpose, value);
    if (!failNextWrite) return;
    failNextWrite = false;
    throw StateError('写入未确认');
  }
}

void main() {
  group('HomeworkVaultStore', () {
    test('单信封按插件桶隔离会话与凭据，支持独立读写与清理', () async {
      final secrets = MemorySecrets();
      final vault = HomeworkVaultStore(storage: secrets, probe: Hardware());

      await vault.writeSession('yuketang', 'ykt=abc');
      expect(await vault.writeCredentials('yuketang', 'u1', 'p1'), isTrue);
      await vault.writeSession('zhihuishu', 'zhs=xyz');

      // 所有插件数据只落在唯一的 SecretPurpose.homeworkVault 信封里。
      expect(secrets.values.keys, {SecretPurpose.homeworkVault});

      final ykt = await vault.readBucket('yuketang');
      expect(ykt?.session, 'ykt=abc');
      expect(ykt?.username, 'u1');
      expect(ykt?.password, 'p1');
      expect(ykt?.hasCredentials, isTrue);

      final zhs = await vault.readBucket('zhihuishu');
      expect(zhs?.session, 'zhs=xyz');
      expect(zhs?.hasCredentials, isFalse);

      // 清理单个插件凭据不影响其会话和其他插件。
      await vault.clearCredentials('yuketang');
      final yktAfterClearCreds = await vault.readBucket('yuketang');
      expect(yktAfterClearCreds?.session, 'ykt=abc');
      expect(yktAfterClearCreds?.hasCredentials, isFalse);
      expect((await vault.readBucket('zhihuishu'))?.session, 'zhs=xyz');

      // 清理全部插件后底层安全存储信封同步删除。
      await vault.clearPlugin('yuketang');
      expect(await vault.readBucket('yuketang'), isNull);
      expect((await vault.readBucket('zhihuishu'))?.session, 'zhs=xyz');

      await vault.clearPlugin('zhihuishu');
      expect(secrets.values.containsKey(SecretPurpose.homeworkVault), isFalse);
    });

    test('底层写入后确认失败时恢复旧凭据或撤销首次存入', () async {
      final secrets = _UnconfirmedSecrets();
      final vault = HomeworkVaultStore(storage: secrets, probe: Hardware());

      secrets.failNextWrite = true;
      expect(await vault.writeCredentials('yuketang', 'u1', 'p1'), isFalse);
      expect(secrets.values, isEmpty);

      expect(await vault.writeCredentials('yuketang', 'u1', 'p1'), isTrue);
      await vault.writeSession('yuketang', 'ykt=abc');
      await vault.writeSession('zhihuishu', 'zhs=xyz');
      final original = secrets.values[SecretPurpose.homeworkVault];

      secrets.failNextWrite = true;
      expect(await vault.writeCredentials('yuketang', 'u2', 'p2'), isFalse);
      expect(secrets.values[SecretPurpose.homeworkVault], original);
      expect(await vault.readCredentials('yuketang'), ('u1', 'p1'));
      expect((await vault.readBucket('yuketang'))?.session, 'ykt=abc');
      expect((await vault.readBucket('zhihuishu'))?.session, 'zhs=xyz');
    });

    test('会话写入后确认失败或被取消时保留原会话和其他平台数据', () async {
      final secrets = _UnconfirmedSecrets();
      final vault = HomeworkVaultStore(storage: secrets, probe: Hardware());
      await vault.writeSession('yuketang', 'ykt=abc');
      await vault.writeSession('zhihuishu', 'zhs=xyz');
      final original = secrets.values[SecretPurpose.homeworkVault];

      secrets.failNextWrite = true;
      await expectLater(
        vault.writeSession('yuketang', 'ykt=changed'),
        throwsStateError,
      );
      expect(secrets.values[SecretPurpose.homeworkVault], original);

      await vault.writeSession(
        'yuketang',
        'ykt=cancelled',
        shouldRollbackOnCancel: () => true,
      );
      expect(secrets.values[SecretPurpose.homeworkVault], original);
    });

    test('损坏的共享信封可只读降级，读写失败都不会清空密文', () async {
      final secrets = MemorySecrets();
      const purpose = SecretPurpose.homeworkVault;
      final vault = HomeworkVaultStore(storage: secrets, probe: Hardware());
      final raw = SecureSecretStore(purpose, secrets);

      for (final payload in [
        '{',
        '[]',
        '{"zhihuishu":{"session":"zhs=xyz"},"yuketang":{"password":5}}',
      ]) {
        await raw.write('plugins', payload);
        final original = secrets.values[purpose];

        expect(await vault.readBucket('yuketang'), isNull);
        expect(await vault.readCredentials('yuketang'), isNull);
        expect(await vault.writeCredentials('yuketang', 'u1', 'p1'), isFalse);
        await expectLater(
          vault.writeSession('yuketang', 'ykt=abc'),
          throwsFormatException,
        );
        await expectLater(vault.clearPlugin('yuketang'), throwsFormatException);
        expect(secrets.values[purpose], original);
      }
      expect((await vault.readBucket('zhihuishu'))?.session, 'zhs=xyz');
    });

    test('DeclarativeHomeworkPlugin 统一按东八区墙钟解析截止时间', () async {
      final suite = HatuPluginSuite.parseJson(
        jsonEncode({
          'schemaVersion': 2,
          'id': 'com.demo.tz_check',
          'name': '时区校验平台',
          'author': '测试',
          'version': '1.0.0',
          'description': '校验时间戳与字符串截止时间解析为 UTC 字段东八区墙钟。',
          'category': 'homework',
          'permissions': ['webview:login'],
          'contributes': {
            'homeworkProviders': [
              {
                'id': 'tz_check',
                'name': '时区校验平台',
                'driver': 'declarative',
                'loginUrl': 'https://lms.example.edu.cn/login',
                'coursesEndpoint': 'https://lms.example.edu.cn/api/courses',
              },
            ],
          },
        }),
      ).suite!;
      // 2026-01-01 00:00:00Z == 东八区 2026-01-01 08:00:00
      const epochSec = 1767225600;
      final adapter = FixtureAdapter(
        (_) => body(
          jsonEncode({
            'data': [
              {
                'id': 'c1',
                'title': '软件工程',
                'tasks': [
                  {
                    'id': 't-sec',
                    'title': '秒级时间戳',
                    'deadline': epochSec,
                    'status': 'pending',
                  },
                  {
                    'id': 't-ms',
                    'title': '毫秒级时间戳',
                    'deadline': epochSec * 1000,
                    'status': 'pending',
                  },
                  {
                    'id': 't-z',
                    'title': 'UTC带偏移字符串',
                    'deadline': '2026-01-01T00:00:00Z',
                    'status': 'pending',
                  },
                  {
                    'id': 't-wall',
                    'title': '无偏移本地墙钟字符串',
                    'deadline': '2026-01-01 08:00:00',
                    'status': 'pending',
                  },
                ],
              },
            ],
          }),
        ),
      );
      final plugin = DeclarativeHomeworkPlugin(suite, dio: adapter.client());
      final snapshot = await plugin.fetchSnapshot(
        'sid=ok',
        now: _wallNow,
        cancelToken: CancelToken(),
      );
      final tasks = snapshot.courses.single.tasks;
      for (final task in tasks) {
        expect(
          task.deadline,
          DateTime.utc(2026, 1, 1, 8, 0, 0),
          reason: task.title,
        );
      }
    });
  });

  group('GenericHomeworkPlatformRunner', () {
    test('完整生命周期：登录回调、刷新、dueSoon、单课刷新、元信息持久化与登出', () async {
      final secrets = MemorySecrets();
      final vault = HomeworkVaultStore(storage: secrets, probe: Hardware());
      final appStore = _MemoryAppStore();
      final plugin = _MockYuketangPlugin();

      final runner = GenericHomeworkPlatformRunner(
        plugin,
        vault: vault,
        clock: _fixedClock,
        metaStore: appStore,
      );
      addTearDown(runner.dispose);

      // 未登录时刷新触发 needLogin。
      await runner.refresh();
      expect(runner.needLogin, isTrue);
      expect(runner.loaded, isFalse);
      expect(runner.isLoggedIn, isFalse);

      // 非法会话被拒绝。
      final callback = runner.beginLoginCallback();
      await expectLater(
        () => callback('bad_cookie'),
        throwsA(isA<FormatException>()),
      );

      // 合法会话登录回调完成刷新并持久化元信息。
      await callback('ykt_session=valid_1');
      expect(runner.loaded, isTrue);
      expect(runner.needLogin, isFalse);
      expect(runner.isLoggedIn, isTrue);
      expect(runner.courses, hasLength(1));
      expect(runner.todos, hasLength(1));
      expect(runner.todos.single.title, '需求规格说明书');
      expect(runner.dueSoon, isTrue);
      expect(runner.accountInfo.displayName, '王五');
      expect(runner.accountInfo.accountId, 'ykt-9527');
      expect(runner.accountInfo.courseCount, 1);

      // 确认元信息写入了 AppStore，并可被新 Runner 恢复。
      await Future<void>.delayed(Duration.zero);
      expect(
        appStore.preferences['homework-plugin-meta-yuketang_mock'],
        isNotNull,
      );
      final restored = GenericHomeworkPlatformRunner(
        plugin,
        vault: vault,
        clock: _fixedClock,
        metaStore: appStore,
      );
      addTearDown(restored.dispose);
      await Future<void>.delayed(Duration.zero);
      expect(restored.accountInfo.displayName, '王五');
      expect(restored.accountInfo.accountId, 'ykt-9527');

      // 打开任务详情通过 HomeworkWebPort.openTask 转发。
      final web = MemoryWeb();
      await runner.openTaskDetail(
        web,
        runner.courses.single,
        runner.todos.single,
      );
      expect(
        web.opened,
        Uri.parse('https://www.yuketang.cn/v2/web/homework/1'),
      );

      // 单课刷新更新课程列表并刷新 dueSoon。
      await runner.refreshCourse(runner.courses.single);
      expect(plugin.singleCourseCount, 1);
      expect(runner.todos, isEmpty);
      expect(runner.dueSoon, isFalse);

      // 登出清理内存、单信封与元信息缓存。
      await runner.logout();
      expect(runner.needLogin, isTrue);
      expect(runner.loaded, isFalse);
      expect(runner.courses, isEmpty);
      expect(runner.accountInfo.displayName, isNull);
      expect(await vault.readBucket('yuketang_mock'), isNull);
      expect(
        appStore.preferences.containsKey('homework-plugin-meta-yuketang_mock'),
        isFalse,
      );
    });

    test('会话过期抛出 HomeworkAuthentication 时使用已保存凭据自动重登', () async {
      final secrets = MemorySecrets();
      final vault = HomeworkVaultStore(storage: secrets, probe: Hardware());
      var expiredOnce = false;
      final plugin = _MockYuketangPlugin(
        snapshotBuilder: (rawSession, now) async {
          if (rawSession == 'ykt_session=expired' && !expiredOnce) {
            expiredOnce = true;
            throw const HomeworkAuthentication();
          }
          return HomeworkPlatformSnapshot(
            displayName: '王五',
            accountId: 'ykt-9527',
            courses: [
              UnifiedHomeworkCourse(
                pluginId: 'yuketang_mock',
                courseId: 'c1',
                title: '操作系统',
                tasks: [
                  UnifiedHomeworkTask(
                    pluginId: 'yuketang_mock',
                    courseId: 'c1',
                    courseTitle: '操作系统',
                    taskId: 't1',
                    title: '进程调度实验',
                    kind: HomeworkTaskKind.experiment,
                    status: HomeworkTaskStatus.pending,
                    deadline: now.add(const Duration(hours: 12)),
                  ),
                ],
              ),
            ],
          );
        },
      );

      final runner = GenericHomeworkPlatformRunner(
        plugin,
        vault: vault,
        clock: _fixedClock,
      );
      addTearDown(runner.dispose);

      // 先校验并保存凭据。
      expect(await runner.saveCredentials('student1', 'wrong'), isFalse);
      expect(runner.accountNoticeMessage, isNotNull);
      runner.dismissAccountNotice();
      expect(runner.accountNoticeMessage, isNull);

      expect(await runner.saveCredentials('student1', 'secret123'), isTrue);
      expect(runner.accountInfo.hasSavedCredentials, isTrue);
      expect(runner.accountInfo.savedUsername, 'student1');

      // 模拟外部会话失效后刷新，验证自动重登并落盘新会话。
      await vault.writeSession('yuketang_mock', 'ykt_session=expired');
      final freshRunner = GenericHomeworkPlatformRunner(
        plugin,
        vault: vault,
        clock: _fixedClock,
      );
      addTearDown(freshRunner.dispose);

      await freshRunner.refresh();
      expect(expiredOnce, isTrue);
      expect(plugin.reloginCount, 3); // wrong + saveCredentials + autoRelogin
      expect(freshRunner.loaded, isTrue);
      expect(freshRunner.needLogin, isFalse);
      expect(freshRunner.todos.single.title, '进程调度实验');
      expect(
        (await vault.readBucket('yuketang_mock'))?.session,
        'ykt_session=renewed',
      );
    });
  });

  group('ChaoxingPlatformSession & ItyxbPlatformSession', () {
    test(
      'ChaoxingPlatformSession 正确映射课程、作业/考试、账号与单课刷新，且不销毁原 Controller',
      () async {
        const course = (
          courseId: '101',
          classId: '202',
          title: '数据结构',
          teacher: '赵老师',
          coverUrl: 'https://mooc1.chaoxing.com/cover.png',
          cpi: '303',
        );
        final workDone = CxTask(
          course,
          CxKind.work,
          '链表练习',
          '已完成',
          'https://mooc1.chaoxing.com/work/1',
          deadline: _wallNow.add(const Duration(hours: 5)),
        );
        final examPending = CxTask(
          course,
          CxKind.exam,
          '期中测验',
          '待做',
          'https://mooc1.chaoxing.com/exam/2',
          deadline: _wallNow.add(const Duration(hours: 10)),
        );
        final rawCourse = (
          course: course,
          works: [workDone],
          exams: [examPending],
          failed: false,
        );

        final cx = _StubChaoxingController()
          ..setLoaded([rawCourse], accountUid: '8888', name: '张三');
        addTearDown(cx.dispose);

        final session = ChaoxingPlatformSession(cx);
        var notifications = 0;
        session.addListener(() => notifications++);

        expect(session.manifest.id, chaoxingPluginId);
        expect(session.coverProvider, isA<ChaoxingCoverAdapter>());
        expect(session.courses, hasLength(1));
        expect(identical(session.courses, session.courses), isTrue);

        final unifiedCourse = session.courses.single;
        expect(unifiedCourse.courseId, '101::202');
        expect(unifiedCourse.title, '数据结构');
        expect(unifiedCourse.teacher, '赵老师');
        expect(unifiedCourse.coverUrl, 'https://mooc1.chaoxing.com/cover.png');
        expect(unifiedCourse.tasks, hasLength(2));
        expect(unifiedCourse.tasks[0].kind, HomeworkTaskKind.assignment);
        expect(unifiedCourse.tasks[0].status, HomeworkTaskStatus.submitted);
        expect(unifiedCourse.tasks[0].allowAttachments, isTrue);
        expect(unifiedCourse.tasks[1].kind, HomeworkTaskKind.exam);
        expect(unifiedCourse.tasks[1].status, HomeworkTaskStatus.pending);
        expect(unifiedCourse.tasks[1].allowAttachments, isFalse);

        expect(session.todos, hasLength(1));
        expect(session.todos.single.title, '期中测验');
        expect(session.dueSoon, isTrue);
        expect(session.accountInfo.displayName, '张三');
        expect(session.accountInfo.accountId, 'UID 8888');
        expect(session.accountInfo.courseCount, 1);

        await session.refreshCourse(unifiedCourse);
        expect(cx.refreshedCourses, [rawCourse]);

        final web = MemoryWeb();
        await session.openTaskDetail(
          web,
          unifiedCourse,
          unifiedCourse.tasks[1],
        );
        expect(web.opened, Uri.parse('https://mooc1.chaoxing.com/exam/2'));
        expect(web.openedAllowedHttpsHosts, chaoxingTrustedHttpHostSuffixes);

        // 销毁适配器只解绑监听，绝不销毁外部 ChaoxingController。
        session.dispose();
        cx.setLoaded([rawCourse], accountUid: '8888', name: '张三新');
        expect(notifications, 0);
        expect(cx.displayName, '张三新');
      },
    );

    test('ItyxbPlatformSession 正确映射任务状态、分数、提示与 Web 捕获', () async {
      const course = (
        id: 'c-9',
        name: 'Java Web',
        archived: false,
        coverUrl: 'https://attachment-center.boxuegu.com/data/attachment/course/java.jpg',
      );
      final pendingTask = ItyxbTask(course, {
        'busyworkId': 't-1',
        'paper_tpl_name': 'Spring Boot 作业',
        'status': 1,
        'statusText': '进行中',
        'end_time': '2026-03-02 08:00:00',
      });
      final gradedTask = ItyxbTask(course, {
        'busyworkId': 't-2',
        'paper_tpl_name': 'Servlet 测验',
        'status': 4,
        'statusText': '已批阅',
        'score': 96.0,
        'end_time': '2026-02-20 08:00:00',
      });
      final rawCourse = (course: course, tasks: [pendingTask, gradedTask]);

      final ityxb = _StubItyxbController()
        ..setLoaded([rawCourse], user: '20260001', name: '李四')
        ..accountNotice = AccountNotice.invalidCredentials;
      addTearDown(ityxb.dispose);

      final session = ItyxbPlatformSession(ityxb);
      addTearDown(session.dispose);

      expect(
        session.manifest.supports(HomeworkPluginCapability.courseCover),
        isTrue,
      );
      expect(session.coverProvider, same(ityxb.repo.coverFetcher));
      expect(session.manifest.id, ityxbPluginId);
      expect(session.courses, hasLength(1));
      expect(session.courses.single.courseId, 'c-9');
      expect(
        session.courses.single.coverUrl,
        'https://attachment-center.boxuegu.com/data/attachment/course/java.jpg',
      );
      expect(session.courses.single.tasks, hasLength(2));
      expect(
        session.courses.single.tasks[0].status,
        HomeworkTaskStatus.pending,
      );
      expect(session.courses.single.tasks[1].status, HomeworkTaskStatus.graded);
      expect(session.courses.single.tasks[1].scoreText, '96');
      expect(session.todos, hasLength(1));
      expect(session.todos.single.title, 'Spring Boot 作业');
      expect(session.dueSoon, isTrue);
      expect(session.accountInfo.displayName, '李四');
      expect(session.accountInfo.accountId, '20260001');
      expect(session.accountNoticeMessage, isNotNull);

      session.dismissAccountNotice();
      expect(session.accountNoticeMessage, isNull);

      await session.refreshCourse(session.courses.single);
      expect(ityxb.refreshedCourses, [rawCourse]);

      final web = MemoryWeb();
      web.values[Uri.https(ItyxbRepository.host)] = {'ityxb_sss': 'stale'};
      await session.prepareWebLogin(web);
      expect(await session.captureWebSession(web), isNull);
      web.values[Uri.https(ItyxbRepository.host)] = {'ityxb_sss': 'captured'};
      expect(await session.captureWebSession(web), 'ityxb_sss=captured');
      expect(
        await session.waitForWebLogin(
          web,
          () => ItyxbWebSession.loginUri,
          CancelToken(),
        ),
        'ityxb_sss=captured',
      );

      await session.openTaskDetail(
        web,
        session.courses.single,
        session.todos.single,
      );
      expect(web.opened, pendingTask.webUrl);
      expect(web.openedAllowedHttpsHosts, ityxbTrustedHttpHostSuffixes);

      // 无 rawTask 兜底路径同样透传传智白名单。
      web.opened = null;
      web.openedAllowedHttpsHosts = null;
      await session.openTaskDetail(
        web,
        session.courses.single,
        const UnifiedHomeworkTask(
          pluginId: ityxbPluginId,
          courseId: 'c-9',
          courseTitle: 'Java Web',
          taskId: 't-fallback',
          title: '兜底详情',
          kind: HomeworkTaskKind.assignment,
          status: HomeworkTaskStatus.pending,
          detailUrl: 'https://stu.ityxb.com/writePaper/busywork/t-fallback',
        ),
      );
      expect(
        web.opened,
        Uri.parse('https://stu.ityxb.com/writePaper/busywork/t-fallback'),
      );
      expect(web.openedAllowedHttpsHosts, ityxbTrustedHttpHostSuffixes);
    });
  });

  group('HomeworkRegistry & HomeworkAggregator', () {
    test('完全空白 AppStore 下默认不内置任何作业平台，清单与会话均为空', () async {
      final secrets = MemorySecrets();
      final vault = HomeworkVaultStore(storage: secrets, probe: Hardware());
      final appStore = _MemoryAppStore();

      final container = ProviderContainer(
        overrides: [
          appStoreProvider.overrideWith((_) async => appStore),
          homeworkClockProvider.overrideWithValue(_fixedClock),
          homeworkVaultStoreProvider.overrideWithValue(vault),
        ],
      );
      addTearDown(container.dispose);

      await container.read(installedPluginsProvider.future);
      expect(container.read(homeworkPluginManifestsProvider), isEmpty);
      expect(container.read(homeworkPluginSessionsProvider), isEmpty);
      expect(container.read(homeworkEnabledSessionsProvider), isEmpty);
      expect(container.read(homeworkAggregatedTodosProvider), isEmpty);
      expect(container.read(homeworkDueSoonProvider), isFalse);
    });

    test('注入第 3 方插件自动合并排序待办、点亮红点，关闭开关后立即移除并持久化', () async {
      final secrets = MemorySecrets();
      final vault = HomeworkVaultStore(storage: secrets, probe: Hardware());
      await vault.writeSession('yuketang_mock', 'ykt_session=ready');
      final appStore = _MemoryAppStore();
      await seedOfficialSuites(appStore, hatuCampus: false, homework: true);
      // 保留预设双作业源套组但清除已启用列表缓存，让第 3 方 enabledByDefault=true 插件按默认策略启用。
      await appStore.deleteDevicePreference(
        homeworkEnabledPluginsPreferenceKey,
      );

      const cxCourse = (
        courseId: '1',
        classId: '1',
        title: '高等数学',
        teacher: '王老师',
        coverUrl: '',
        cpi: '1',
      );
      final cx = _StubChaoxingController()
        ..setLoaded([
          (
            course: cxCourse,
            works: [
              CxTask(
                cxCourse,
                CxKind.work,
                '微积分练习',
                '待做',
                'https://mooc1.chaoxing.com/w/1',
                // 60 小时后截止 -> 不在 48h 临近窗口
                deadline: _wallNow.add(const Duration(hours: 60)),
              ),
            ],
            exams: const [],
            failed: false,
          ),
        ]);

      const itCourse = (id: '2', name: '数据库原理', archived: false, coverUrl: '');
      final ityxb = _StubItyxbController()
        ..setLoaded([
          (
            course: itCourse,
            tasks: [
              ItyxbTask(itCourse, {
                'busyworkId': 'it-1',
                'paper_tpl_name': 'SQL 查询实验',
                'status': 1,
                // 72 小时后截止 -> 不在 48h 临近窗口
                'end_time': '2026-03-04 10:00:00',
              }),
            ],
          ),
        ]);

      // 第 3 方插件有一条 6 小时后截止的紧急任务，且默认启用。
      final yuketang = _MockYuketangPlugin(id: 'yuketang_mock');
      // 另一个默认禁用的第 4 方插件，验证禁用时绝不发起网络请求。
      final disabledPlugin = _MockYuketangPlugin(
        id: 'zhihuishu_disabled',
        enabledByDefault: false,
      );

      final container = ProviderContainer(
        overrides: [
          appStoreProvider.overrideWith((_) async => appStore),
          homeworkClockProvider.overrideWithValue(_fixedClock),
          homeworkVaultStoreProvider.overrideWithValue(vault),
          chaoxingControllerProvider.overrideWith((_) => cx),
          ityxbControllerProvider.overrideWith((_) => ityxb),
          homeworkExtraPluginsProvider.overrideWithValue([
            yuketang,
            disabledPlugin,
          ]),
        ],
      );
      addTearDown(container.dispose);

      // 等待 AppStore、插件套组与初始启用集合就绪。
      await container.read(appStoreProvider.future);
      await container.read(installedPluginsProvider.future);
      await container.read(homeworkEnabledPluginIdsProvider.future);
      final enabledSessions = container.read(homeworkEnabledSessionsProvider);
      expect(enabledSessions.map((s) => s.manifest.id).toList(), [
        'chaoxing',
        'ityxb',
        'yuketang_mock',
      ]);
      expect(disabledPlugin.fetchCount, 0);

      // 等待异步初始加载完成后校验聚合排序与红点。
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(yuketang.fetchCount, 1);

      final merged = container.read(homeworkAggregatedTodosProvider);
      expect(merged.map((item) => item.task.title).toList(), [
        '需求规格说明书',
        '微积分练习',
        'SQL 查询实验',
      ]);
      expect(merged.first.session.manifest.id, 'yuketang_mock');

      // 只有第 3 方插件临近截止 -> homeworkDueSoonProvider 自动点亮为 true！
      expect(container.read(homeworkDueSoonProvider), isTrue);

      // 关闭第 3 方插件开关 -> 立即从已启用会话、聚合待办和红点移除，并写入偏好。
      await container
          .read(homeworkEnabledPluginIdsProvider.notifier)
          .setEnabled('yuketang_mock', false);

      expect(
        container
            .read(homeworkEnabledSessionsProvider)
            .map((s) => s.manifest.id)
            .toList(),
        ['chaoxing', 'ityxb'],
      );
      expect(
        container
            .read(homeworkAggregatedTodosProvider)
            .map((item) => item.task.title)
            .toList(),
        ['微积分练习', 'SQL 查询实验'],
      );
      expect(container.read(homeworkDueSoonProvider), isFalse);
      expect(
        jsonDecode(appStore.preferences[homeworkEnabledPluginsPreferenceKey]!),
        ['chaoxing', 'ityxb'],
      );
    });
  });

  group('作业 WebView 导航安全与登出按源清理', () {
    test('HomeworkWebView 拒绝 javascript: 伪协议并按白名单隔离任务详情页', () {
      expect(isSilentAllowedHomeworkUrl('about:blank'), isTrue);
      expect(isSilentAllowedHomeworkUrl('ABOUT:BLANK'), isTrue);
      expect(isSilentAllowedHomeworkUrl('javascript:alert(1)'), isFalse);
      expect(isSilentAllowedHomeworkUrl('JAVASCRIPT:void(0)'), isFalse);

      // 显式白名单：仅允许白名单内 HTTPS 域名。
      expect(
        allowedHomeworkHttpsUrl(
          'https://mooc1.chaoxing.com/work/1',
          allowedHttpsHosts: chaoxingTrustedHttpHostSuffixes,
        ),
        isNotNull,
      );
      expect(
        allowedHomeworkHttpsUrl(
          'https://evil.example/phish',
          allowedHttpsHosts: chaoxingTrustedHttpHostSuffixes,
        ),
        isNull,
      );
      expect(
        allowedHomeworkHttpsUrl(
          'https://chaoxing.com.evil.example/work/1',
          allowedHttpsHosts: chaoxingTrustedHttpHostSuffixes,
        ),
        isNull,
      );

      // 登录流保持 null 以不破坏跨站高校 SSO；任务详情页自动锁死平台域名。
      expect(
        resolveEffectiveHomeworkHttpsHosts(
          initialUri: Uri.parse('https://passport2.chaoxing.com/login'),
          explicitAllowedHttpsHosts: null,
          isLoginFlow: true,
        ),
        isNull,
      );
      expect(
        resolveEffectiveHomeworkHttpsHosts(
          initialUri: Uri.parse('https://mooc1.chaoxing.com/work/1'),
          explicitAllowedHttpsHosts: null,
          isLoginFlow: false,
        ),
        chaoxingTrustedHttpHostSuffixes,
      );
      expect(
        resolveEffectiveHomeworkHttpsHosts(
          initialUri: Uri.parse('https://stu.ityxb.com/writePaper/busywork/1'),
          explicitAllowedHttpsHosts: null,
          isLoginFlow: false,
        ),
        ityxbTrustedHttpHostSuffixes,
      );
    });

    test('InAppHomeworkWebPort.openTask 透传 allowedHttpsHosts 至回调', () async {
      Uri? capturedUri;
      Set<String>? capturedHosts;
      bool? capturedAttachments;
      final port = InAppHomeworkWebPort.withAllowedHosts((
        uri,
        userAgent, {
        required allowAttachments,
        allowedHttpsHosts,
      }) async {
        capturedUri = uri;
        capturedAttachments = allowAttachments;
        capturedHosts = allowedHttpsHosts;
      });
      final target = Uri.parse('https://hw.example.edu.cn/task/42');
      await port.openTask(
        target,
        homeworkDesktopUa,
        allowAttachments: true,
        allowedHttpsHosts: const {'hw.example.edu.cn'},
      );
      expect(capturedUri, target);
      expect(capturedAttachments, isTrue);
      expect(capturedHosts, const {'hw.example.edu.cn'});
    });

    test('clearHomeworkWebOrigins 清理 WebStorage 与 Cookie 且超时不阻塞', () async {
      final deletedOrigins = <String>[];
      final expired = <(String, String, String, String?, bool)>[];
      final deletedCookies = <String>[];

      await clearHomeworkWebOrigins(
        const ['https://www.yuketang.cn/web', 'http://ignored.example.com'],
        extraCookieDomains: const ['.yuketang.cn'],
        deleteOrigin: (origin) async => deletedOrigins.add(origin),
        getCookies: (_) async => [
          Cookie(name: '__Host-SID', value: 'h', path: '/v2'),
          Cookie(name: 'ykt_session', value: 's'),
        ],
        expireCookie:
            ({
              required url,
              required name,
              required path,
              domain,
              required isSecure,
            }) async {
              expired.add((url.toString(), name, path, domain, isSecure));
              return true;
            },
        deleteCookies: ({required url, required path, domain}) async {
          deletedCookies.add(url.toString());
          return true;
        },
      );

      expect(deletedOrigins, ['https://www.yuketang.cn']);
      expect(deletedCookies, ['https://www.yuketang.cn']);
      expect(expired, [
        ('https://www.yuketang.cn', '__Host-SID', '/', null, true),
        ('https://www.yuketang.cn', 'ykt_session', '/', null, false),
        (
          'https://www.yuketang.cn',
          'ykt_session',
          '/',
          'www.yuketang.cn',
          false,
        ),
        (
          'https://www.yuketang.cn',
          'ykt_session',
          '/',
          '.www.yuketang.cn',
          false,
        ),
        ('https://www.yuketang.cn', 'ykt_session', '/', '.yuketang.cn', false),
      ]);

      final hanging = Completer<List<Cookie>>();
      await clearHomeworkWebOrigins(
        const ['https://www.yuketang.cn'],
        deleteOrigin: (_) async {},
        getCookies: (_) => hanging.future,
        expireCookie: ({
          required url,
          required name,
          required path,
          domain,
          required isSecure,
        }) async => true,
        deleteCookies: ({required url, required path, domain}) async => true,
        timeout: const Duration(milliseconds: 30),
      );
      hanging.complete(const []);
    });

    test('GenericHomeworkPlatformRunner.logout 触发 Web 会话清理且异常不阻塞注销', () async {
      final secrets = MemorySecrets();
      final vault = HomeworkVaultStore(storage: secrets, probe: Hardware());
      var clearCalls = 0;
      final runner = GenericHomeworkPlatformRunner(
        _MockYuketangPlugin(),
        vault: vault,
        clock: _fixedClock,
        clearWebSession: () async {
          clearCalls++;
          throw StateError('webview unavailable');
        },
      );
      addTearDown(runner.dispose);

      await runner.logout();
      expect(clearCalls, 1);
      expect(runner.needLogin, isTrue);
    });
  });
}
