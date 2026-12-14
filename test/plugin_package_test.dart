import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:hatucampushub/data/plugins/plugin_manager.dart';
import 'package:hatucampushub/data/plugins/plugin_package.dart';

/// 构造一份元信息合法的 Schema v2 套组外壳。
///
/// `category` 为 `null` 时省略该字段，用于校验缺失分类门禁；
/// `contributes` 由调用方按目标类别的合法贡献域组合传入。
Map<String, dynamic> _suiteJson({
  Object? schemaVersion = 2,
  Object? id = 'org.demo.feature.campus',
  Object? category = 'feature',
  Object? name = '示例校园功能插件',
  Object? author = '高校开源社区',
  Object? version = '2.1.0',
  Object? description = '演示 Schema v2 功能增强插件。',
  List<String> permissions = const ['network:portal.example.edu.cn'],
  List<String> allowedHosts = const ['portal.example.edu.cn'],
  List<Map<String, dynamic>>? preferences,
  required Map<String, dynamic> contributes,
}) => {
  'schemaVersion': schemaVersion,
  'id': id,
  'category': ?category,
  'name': name,
  'author': author,
  'version': version,
  'description': description,
  'permissions': permissions,
  'allowedHosts': allowedHosts,
  'preferences': ?preferences,
  'contributes': contributes,
};

/// `academic` 类别唯一必填的课表贡献域（声明式教务）。
Map<String, dynamic> _timetableDomain({
  Object? webLoginUrl = 'https://jw.example.edu.cn/login',
  Object? apiBaseUrl = 'https://jw.example.edu.cn/api',
}) => {
  'timetable': {
    'driver': 'declarative',
    'schoolName': '示例大学',
    'webLoginUrl': webLoginUrl,
    'apiBaseUrl': apiBaseUrl,
    'allowedHosts': ['jw.example.edu.cn'],
    'capabilities': ['课表', '成绩'],
    'semesterStartMonday': '2026-09-07',
    'maxWeek': 20,
    'sectionTimes': [
      {'period': 1, 'startTime': '08:00', 'endTime': '08:45'},
    ],
    'noticeBell': {
      'enabled': true,
      'driver': 'declarative',
      'title': '校内公告',
      'endpoint': '/notices',
    },
  },
};

/// 功能空白容器分组与受控节点。
Map<String, dynamic> _featureSectionsDomain() => {
  'featureSections': [
    {
      'id': 'campus_portal',
      'title': '教务门户',
      'order': 10,
      'nodes': [
        {
          'id': 'portal.web',
          'title': '统一门户',
          'glyph': 'web',
          'template': 'webview',
          'config': {
            'url': 'https://portal.example.edu.cn/home',
            'loginUrl': 'https://sso.example.edu.cn/login',
          },
        },
      ],
    },
  ],
};

/// 单条拓展项；`mount` / `action` / `label` 允许传入非法值以校验门禁。
Map<String, dynamic> _extensionEntry({
  Object? id = 'org.demo.feature.campus.export',
  Object? mount = 'homeworkAction',
  Object? action = 'exportHomeworkTxt',
  Object? label = '导出待办作业',
  Object? target,
  Object? webUrl,
  Object? fileNamePrefix = 'demo_hw',
}) => {
  'id': id,
  'mount': mount,
  'action': action,
  'label': label,
  'iconName': 'download',
  'target': ?target,
  'webUrl': ?webUrl,
  'fileNamePrefix': ?fileNamePrefix,
};

Map<String, dynamic> _extensionsDomain({
  List<Map<String, dynamic>>? extensions,
}) => {
  'extensions': extensions ?? [_extensionEntry()],
};

/// `homework` 类别唯一允许的作业供应商贡献域。
Map<String, dynamic> _homeworkDomain({
  Object? id = 'com.demo.yuketang',
  Object? name = '雨课堂演示',
  Object? loginUrl = 'https://www.yuketang.cn/web',
  Object? coursesEndpoint = 'https://www.yuketang.cn/api/v1/courses',
}) => {
  'homeworkProviders': [
    {
      'id': id,
      'name': name,
      'driver': 'declarative',
      'shortName': '雨课堂',
      'loginTitle': '登录雨课堂',
      'loginHint': '扫码完成后点击完成。',
      'loginUrl': loginUrl,
      'coursesEndpoint': coursesEndpoint,
      'trustedHttpHosts': ['yuketang.cn'],
      'sessionCookies': ['sessionid'],
      'courseListPath': 'data.courses',
      'courseIdField': 'cid',
      'courseTitleField': 'name',
      'courseTeacherField': 'teacherName',
      'taskListPath': 'homeworks',
      'taskIdField': 'tid',
      'taskTitleField': 'title',
      'taskDeadlineField': 'dueAt',
      'taskStatusField': 'state',
      'taskUrlField': 'detailUrl',
    },
  ],
};

Map<String, dynamic> _hookDomain() => {
  'hooks': [
    {
      'target': 'host:schedule:add',
      'appearance': {'label': '添加日程', 'iconName': 'plus'},
    },
  ],
};

/// 合法的功能增强套组：功能节点 + 拓展动作 + 设置项。
Map<String, dynamic> _featureSuiteJson({
  List<Map<String, dynamic>>? preferences,
}) => _suiteJson(
  permissions: const [
    'network:portal.example.edu.cn',
    'webview:login',
    'storage:export',
    'navigation:jump',
  ],
  contributes: {
    ..._featureSectionsDomain(),
    ..._extensionsDomain(
      extensions: [
        _extensionEntry(),
        _extensionEntry(
          id: 'org.demo.feature.campus.ball',
          mount: 'floatingBall',
          action: 'quickJump',
          label: '作业',
          target: 'homework',
          fileNamePrefix: null,
        ),
      ],
    ),
  },
  preferences: preferences,
);

/// 合法的教务套组：课表、通知铃、功能节点可同属 `academic`。
Map<String, dynamic> _academicSuiteJson({
  Object? webLoginUrl = 'https://jw.example.edu.cn/login',
  Object? apiBaseUrl = 'https://jw.example.edu.cn/api',
}) => _suiteJson(
  id: 'org.demo.academic.zf',
  category: 'academic',
  name: '示例大学（声明式教务）',
  author: '高校适配组',
  version: '2.0.1-beta.1',
  description: '示例高校教务课表插件。',
  permissions: const ['network:jw.example.edu.cn', 'webview:login'],
  allowedHosts: const ['jw.example.edu.cn'],
  contributes: {
    ..._timetableDomain(webLoginUrl: webLoginUrl, apiBaseUrl: apiBaseUrl),
    ..._featureSectionsDomain(),
  },
);

/// 合法的作业套组：只允许恰好一个作业供应商，不得混入其他贡献域。
Map<String, dynamic> _homeworkSuiteJson({
  Object? loginUrl = 'https://www.yuketang.cn/web',
  Object? coursesEndpoint = 'https://www.yuketang.cn/api/v1/courses',
}) => _suiteJson(
  id: 'org.demo.homework.yuketang',
  category: 'homework',
  name: '作业演示插件',
  permissions: const ['network:*.yuketang.cn', 'webview:login'],
  allowedHosts: const ['www.yuketang.cn'],
  contributes: _homeworkDomain(
    loginUrl: loginUrl,
    coursesEndpoint: coursesEndpoint,
  ),
);

({HatuPluginSuite? suite, String? error}) _parse(Map<String, dynamic> raw) =>
    HatuPluginSuite.parseJson(jsonEncode(raw));

void main() {
  group('Schema v2 类别与贡献域边界', () {
    test('功能增强插件（功能节点 + 拓展 + 设置项）解析与 toJson 往返', () {
      final raw = _featureSuiteJson(
        preferences: [
          {
            'key': 'dueSoonHours',
            'label': '提醒阈值',
            'type': 'number',
            'defaultValue': 24,
          },
          {
            'key': 'exportPrefix',
            'label': '导出的前缀',
            'type': 'text',
            'defaultValue': 'demo_tt',
          },
        ],
      );
      final first = _parse(raw);
      expect(first.error, isNull);
      final suite = first.suite!;
      expect(suite.schemaVersion, hatuPluginSchemaVersion);
      expect(suite.type, HatuPluginType.feature);
      expect(suite.category, 'feature');
      expect(suite.hasFeatures, isTrue);
      expect(suite.hasExtensions, isTrue);
      expect(suite.hasTimetable, isFalse);
      expect(suite.hasHomework, isFalse);
      expect(suite.featureNodeCount, 1);
      expect(suite.contributes.extensions, hasLength(2));
      expect(suite.preferences, hasLength(2));

      final roundTrip = HatuPluginSuite.parseJson(jsonEncode(suite.toJson()));
      expect(roundTrip.error, isNull);
      expect(roundTrip.suite!.toJson(), equals(suite.toJson()));
      expect(roundTrip.suite, equals(suite));
    });

    test('功能增强插件可声明 Hook 接管域并解析挂载通道', () {
      final parsed = _parse(_suiteJson(contributes: _hookDomain()));
      expect(parsed.error, isNull);
      final suite = parsed.suite!;
      expect(suite.type, HatuPluginType.feature);
      final hook = suite.contributes.hooks.single;
      expect(hook.target, 'host:schedule:add');
      expect(hook.appearance?.label, '添加日程');
      expect(hook.claims(HookChannel.appearance), isTrue);
      expect(hook.claims(HookChannel.click), isFalse);

      final roundTrip = HatuPluginSuite.parseJson(jsonEncode(suite.toJson()))
          .suite!;
      expect(roundTrip.toJson(), equals(suite.toJson()));
    });

    test('教务插件（课表 + 功能节点）解析与 toJson 往返', () {
      final parsed = _parse(_academicSuiteJson());
      expect(parsed.error, isNull);
      final suite = parsed.suite!;
      expect(suite.schemaVersion, hatuPluginSchemaVersion);
      expect(suite.type, HatuPluginType.academic);
      expect(suite.category, 'academic');
      expect(suite.hasTimetable, isTrue);
      expect(suite.hasNoticeBell, isTrue);
      expect(suite.hasFeatures, isTrue);
      expect(suite.hasExtensions, isFalse);
      expect(suite.hasHomework, isFalse);
      expect(suite.contributes.timetable!.schoolName, '示例大学');
      expect(suite.contributes.timetable!.driver, 'declarative');
      expect(suite.contributes.timetable!.noticeBell!.endpoint, '/notices');

      final roundTrip = HatuPluginSuite.parseJson(jsonEncode(suite.toJson()));
      expect(roundTrip.error, isNull);
      expect(roundTrip.suite!.toJson(), equals(suite.toJson()));
    });

    test('作业插件仅含单一作业供应商时解析与 toJson 往返', () {
      final parsed = _parse(_homeworkSuiteJson());
      expect(parsed.error, isNull);
      final suite = parsed.suite!;
      expect(suite.schemaVersion, hatuPluginSchemaVersion);
      expect(suite.type, HatuPluginType.homework);
      expect(suite.category, 'homework');
      expect(suite.hasHomework, isTrue);
      expect(suite.hasTimetable, isFalse);
      expect(suite.hasFeatures, isFalse);
      expect(suite.hasExtensions, isFalse);
      expect(suite.contributes.homeworkProviders, hasLength(1));
      expect(
        suite.contributes.homeworkProviders.single.id,
        'com.demo.yuketang',
      );

      final roundTrip = HatuPluginSuite.parseJson(jsonEncode(suite.toJson()));
      expect(roundTrip.error, isNull);
      expect(roundTrip.suite!.toJson(), equals(suite.toJson()));
    });

    test('已下线的旧 type 字段被拒绝，且仅 category 可决定类别', () {
      final legacyHomework = {..._homeworkSuiteJson(), 'type': 'homework'};
      final legacy = _parse(legacyHomework);
      expect(legacy.suite, isNull);
      expect(legacy.error, contains('category'));

      // 对照组：去掉旧 type 字段后同一份 JSON 可正常解析。
      final control = _parse(_homeworkSuiteJson());
      expect(control.error, isNull);
      expect(control.suite!.type, HatuPluginType.homework);

      // 旧版仅声明 type、缺少 category 的套组同样被拒绝。
      final legacyOnlyJson = _homeworkSuiteJson()
        ..remove('category')
        ..['type'] = 'extension';
      final legacyOnly = _parse(legacyOnlyJson);
      expect(legacyOnly.suite, isNull);
      expect(legacyOnly.error, contains('category'));
    });

    test('旧式“全贡献域混合插件”无法归入任何类别，被贡献域边界门禁拒绝', () {
      final mixed = {
        ..._timetableDomain(),
        ..._featureSectionsDomain(),
        ..._homeworkDomain(),
        ..._extensionsDomain(),
      };
      for (final category in ['academic', 'homework', 'feature']) {
        final parsed = _parse(
          _suiteJson(category: category, contributes: mixed),
        );
        expect(parsed.suite, isNull, reason: 'category=$category');
        expect(parsed.error, contains('贡献域与 category 不符'));
      }
    });

    test('类别与贡献域越界组合被贡献域边界门禁拒绝', () {
      final cases = <String, Map<String, dynamic>>{
        'academic 缺少 timetable': _suiteJson(
          category: 'academic',
          contributes: _featureSectionsDomain(),
        ),
        'academic 混入软件扩展': _suiteJson(
          category: 'academic',
          contributes: {..._timetableDomain(), ..._extensionsDomain()},
        ),
        'academic 混入作业供应商': _suiteJson(
          category: 'academic',
          contributes: {..._timetableDomain(), ..._homeworkDomain()},
        ),
        'academic 混入 Hook 接管域': _suiteJson(
          category: 'academic',
          contributes: {..._timetableDomain(), ..._hookDomain()},
        ),
        'homework 声明多个作业供应商': _suiteJson(
          category: 'homework',
          contributes: {
            'homeworkProviders': [
              ...(_homeworkDomain()['homeworkProviders'] as List),
              {
                'id': 'com.demo.other_lms',
                'name': '另一个作业平台',
                'driver': 'declarative',
                'loginUrl': 'https://lms.example.edu.cn/login',
                'coursesEndpoint': 'https://lms.example.edu.cn/api/courses',
              },
            ],
          },
        ),
        'homework 混入功能节点': _suiteJson(
          category: 'homework',
          contributes: {..._homeworkDomain(), ..._featureSectionsDomain()},
        ),
        'homework 混入拓展动作': _suiteJson(
          category: 'homework',
          contributes: {..._homeworkDomain(), ..._extensionsDomain()},
        ),
        'homework 混入 Hook 接管域': _suiteJson(
          category: 'homework',
          contributes: {..._homeworkDomain(), ..._hookDomain()},
        ),
        'feature 混入课表': _suiteJson(
          contributes: {..._timetableDomain(), ..._featureSectionsDomain()},
        ),
        'feature 混入作业供应商': _suiteJson(
          contributes: {..._homeworkDomain(), ..._featureSectionsDomain()},
        ),
      };
      cases.forEach((reason, raw) {
        final parsed = _parse(raw);
        expect(parsed.suite, isNull, reason: reason);
        expect(parsed.error, contains('贡献域与 category 不符'), reason: reason);
      });
    });

    test('缺失或未知 category 被分类门禁拒绝', () {
      final missing = _parse(
        _suiteJson(category: null, contributes: _featureSectionsDomain()),
      );
      expect(missing.suite, isNull);
      expect(missing.error, contains('category 必须是'));

      for (final unknown in ['utility', 'extension', 'timetable', '校园']) {
        final parsed = _parse(
          _suiteJson(category: unknown, contributes: _featureSectionsDomain()),
        );
        expect(parsed.suite, isNull, reason: 'category=$unknown');
        expect(parsed.error, contains('category 必须是'));
      }
    });
  });

  group('白名单域名汇总与安装状态持久化', () {
    test('effectiveAllowedHosts 自动从功能节点与拓展 URL 提取合法 HTTPS 域名', () {
      final suite = _parse(
        _suiteJson(
          permissions: const ['network:portal.example.edu.cn', 'webview:login'],
          allowedHosts: const [],
          contributes: {
            'featureSections': [
              {
                'id': 'links',
                'title': '校园链接',
                'nodes': [
                  {
                    'id': 'node.portal',
                    'title': '信息门户',
                    'template': 'webview',
                    'config': {
                      'url': 'https://Portal.Example.Edu.Cn/index',
                      'loginUrl': 'https://Auth.Example.Edu.Cn/login',
                    },
                  },
                  {
                    'id': 'node.ding',
                    'title': '外部应用',
                    'template': 'externalLink',
                    'config': {
                      'deepLinkUrl': 'dingtalk://dingtalkclient/page/link',
                      'fallbackUrl': 'https://App.Example.Edu.Cn/h5',
                      'endpoint': 'https://Api.Example.Edu.Cn/v1',
                    },
                  },
                ],
              },
            ],
            ..._extensionsDomain(
              extensions: [
                _extensionEntry(
                  action: 'openWebPage',
                  label: '打开工具页',
                  webUrl: 'https://Tool.Example.Edu.Cn/open',
                  fileNamePrefix: null,
                ),
              ],
            ),
          },
        ),
      ).suite!;

      expect(
        suite.effectiveAllowedHosts,
        containsAll([
          'portal.example.edu.cn',
          'auth.example.edu.cn',
          'app.example.edu.cn',
          'api.example.edu.cn',
          'tool.example.edu.cn',
        ]),
      );
    });

    test(
      'InstalledPluginsState 持久化往返与非法 activeTimetableSuiteId 自动回退（零内置空宿主）',
      () {
        final timetableSuite = _parse(_academicSuiteJson()).suite!;
        final homeworkOnlySuite = _parse(_homeworkSuiteJson()).suite!;

        final state = InstalledPluginsState(
          suites: [timetableSuite, homeworkOnlySuite],
          activeTimetableSuiteId: timetableSuite.id,
        );
        final restored = InstalledPluginsState.fromStored(state.toStored());
        expect(restored.activeTimetableSuiteId, timetableSuite.id);
        expect(restored.suites, hasLength(2));
        expect(restored.suites.first.toJson(), timetableSuite.toJson());

        // 不存在的套组 ID 自动回退至 null（空宿主不内置任何默认教务）。
        final missingFallback = InstalledPluginsState.fromStored(
          jsonEncode({'activeTimetableSuiteId': 'non.existent', 'suites': []}),
        );
        expect(missingFallback.activeTimetableSuiteId, isNull);

        // 指向不含 timetable 能力的套组 ID 时，同样自动回退至 null。
        final noTimetableState = InstalledPluginsState(
          suites: [homeworkOnlySuite],
          activeTimetableSuiteId: homeworkOnlySuite.id,
        );
        expect(noTimetableState.activeTimetableSuiteId, isNull);
      },
    );
  });

  group('插件规范非法场景校验', () {
    test('空文本与 JSON 语法错误', () {
      expect(HatuPluginSuite.parseJson('').error, isNotNull);
      expect(HatuPluginSuite.parseJson('   \n\t ').error, isNotNull);
      expect(HatuPluginSuite.parseJson('{invalid json').error, isNotNull);
      expect(HatuPluginSuite.parseJson('[]').error, isNotNull);
    });

    test('非法或旧版 schemaVersion（含 0 / 1 / 3 / 字符串 / null）被拒绝', () {
      for (final badVersion in [0, 1, 3, '2', null]) {
        final parsed = _parse(
          _suiteJson(
            schemaVersion: badVersion,
            contributes: _featureSectionsDomain(),
          ),
        );
        expect(parsed.suite, isNull, reason: 'schemaVersion=$badVersion');
        expect(parsed.error, contains('schemaVersion'));
      }
    });

    test('系统保留 ID 与非法 ID 被拒绝', () {
      for (final reserved in [
        'chaoxing',
        'ityxb',
        'all',
        'hatu.builtin.academic',
        'hatu.builtin.foo',
      ]) {
        final parsed = _parse(
          _suiteJson(id: reserved, contributes: _featureSectionsDomain()),
        );
        expect(parsed.suite, isNull, reason: 'reserved id: $reserved');
        expect(parsed.error, contains('保留'));
      }

      for (final invalid in ['', 'a', '-bad', 'bad id', '中文id']) {
        final parsed = _parse(
          _suiteJson(id: invalid, contributes: _featureSectionsDomain()),
        );
        expect(parsed.suite, isNull, reason: 'invalid id: $invalid');
        expect(parsed.error, isNotNull);
      }
    });

    test('非法 semver 版本号被拒绝', () {
      for (final badVer in ['', '1', '1.0', 'v1.0.0', '1.0.0.0', 'abc']) {
        final parsed = _parse(
          _suiteJson(version: badVer, contributes: _featureSectionsDomain()),
        );
        expect(parsed.suite, isNull, reason: 'bad version: $badVer');
        expect(parsed.error, contains('version'));
      }
    });

    test('PluginPreferenceType.number 合法与非法数值校验', () {
      final validInt = PluginPreferenceField.tryParse({
        'key': 'dueSoonHours',
        'label': '提醒阈值',
        'type': 'number',
        'defaultValue': 48,
      });
      expect(validInt.error, isNull);
      expect(validInt.field!.type, PluginPreferenceType.number);
      expect(validInt.field!.defaultValue, 48);

      // 旧类型别名 int / double / bool 不再映射，按未知类型拒绝。
      for (final aliasType in ['int', 'double', 'bool']) {
        final rejected = PluginPreferenceField.tryParse({
          'key': 'oldPref',
          'label': '旧类型别名',
          'type': aliasType,
        });
        expect(rejected.field, isNull, reason: 'type=$aliasType');
        expect(rejected.error, isNotNull);
      }

      for (final badDefault in ['48', true, []]) {
        final bad = PluginPreferenceField.tryParse({
          'key': 'dueSoonHours',
          'label': '提醒阈值',
          'type': 'number',
          'defaultValue': badDefault,
        });
        expect(bad.field, isNull, reason: 'defaultValue=$badDefault');
        expect(bad.error, contains('数字'));
      }

      final badSuite = _parse(
        _featureSuiteJson(
          preferences: [
            {
              'key': 'badNum',
              'label': '非法数字项',
              'type': 'number',
              'defaultValue': 'not_a_number',
            },
          ],
        ),
      );
      expect(badSuite.suite, isNull);
      expect(badSuite.error, contains('数字'));
    });

    test('contributes 缺失、为空或含未知贡献域被拒绝', () {
      final missingJson = _featureSuiteJson()..remove('contributes');
      final missing = _parse(missingJson);
      expect(missing.suite, isNull);
      expect(missing.error, contains('缺少 contributes'));

      final empty = _parse(_suiteJson(contributes: const {}));
      expect(empty.suite, isNull);
      expect(empty.error, contains('至少需要一个有效贡献'));

      final unknown = _parse(
        _suiteJson(
          contributes: {..._featureSectionsDomain(), 'widgets': const []},
        ),
      );
      expect(unknown.suite, isNull);
      expect(unknown.error, contains('未知贡献域'));
    });

    test('非 https:// 链接在各自分类的合法插件内被对应门禁拒绝', () {
      final badHomeworkLogin = _parse(
        _homeworkSuiteJson(loginUrl: 'http://www.yuketang.cn/web'),
      );
      expect(badHomeworkLogin.suite, isNull);
      expect(badHomeworkLogin.error, contains('loginUrl'));

      final badCoursesEndpoint = _parse(
        _homeworkSuiteJson(coursesEndpoint: 'http://www.yuketang.cn/api'),
      );
      expect(badCoursesEndpoint.suite, isNull);
      expect(badCoursesEndpoint.error, contains('coursesEndpoint'));

      final badWebLogin = _parse(
        _academicSuiteJson(webLoginUrl: 'http://jw.example.edu.cn/login'),
      );
      expect(badWebLogin.suite, isNull);
      expect(badWebLogin.error, contains('webLoginUrl'));

      final badApiBase = _parse(
        _academicSuiteJson(apiBaseUrl: 'javascript:alert(1)'),
      );
      expect(badApiBase.suite, isNull);
      expect(badApiBase.error, contains('apiBaseUrl'));

      final badWebUrl = _parse(
        _suiteJson(
          contributes: _extensionsDomain(
            extensions: [
              _extensionEntry(
                action: 'openWebPage',
                label: '打开网页',
                webUrl: 'http://example.com/tool',
                fileNamePrefix: null,
              ),
            ],
          ),
        ),
      );
      expect(badWebUrl.suite, isNull);
      expect(badWebUrl.error, contains('webUrl'));
    });

    test('未知 mount / action、缺失 webUrl 与非法快捷跳转目标被拒绝', () {
      final badMount = _parse(
        _suiteJson(
          contributes: _extensionsDomain(
            extensions: [_extensionEntry(mount: 'sidebarUnknown')],
          ),
        ),
      );
      expect(badMount.suite, isNull);
      expect(badMount.error, contains('mount'));

      final badAction = _parse(
        _suiteJson(
          contributes: _extensionsDomain(
            extensions: [_extensionEntry(action: 'runArbitraryShell')],
          ),
        ),
      );
      expect(badAction.suite, isNull);
      expect(badAction.error, contains('action'));

      final missingWebUrl = _parse(
        _suiteJson(
          contributes: _extensionsDomain(
            extensions: [
              _extensionEntry(
                action: 'openWebPage',
                label: '打开网页',
                fileNamePrefix: null,
              ),
            ],
          ),
        ),
      );
      expect(missingWebUrl.suite, isNull);
      expect(missingWebUrl.error, contains('openWebPage.webUrl'));

      final badJumpTarget = _parse(
        _suiteJson(
          contributes: _extensionsDomain(
            extensions: [
              _extensionEntry(
                mount: 'floatingBall',
                action: 'quickJump',
                label: '跳转',
                target: 'unknownPage',
                fileNamePrefix: null,
              ),
            ],
          ),
        ),
      );
      expect(badJumpTarget.suite, isNull);
      expect(badJumpTarget.error, contains('quickJump 目标不对'));

      final badLabel = _parse(
        _suiteJson(
          contributes: _extensionsDomain(
            extensions: [_extensionEntry(label: '')],
          ),
        ),
      );
      expect(badLabel.suite, isNull);
      expect(badLabel.error, contains('label'));

      // 缺失 id 不再自动生成 ext_<mount>_<action>，直接拒绝。
      for (final missing in [null, '']) {
        final parsed = _parse(
          _suiteJson(
            contributes: _extensionsDomain(
              extensions: [_extensionEntry(id: missing)],
            ),
          ),
        );
        expect(parsed.suite, isNull, reason: 'id=$missing');
        expect(parsed.error, contains('id'));
      }
    });

    test('重复的功能节点与拓展 id 被拒绝', () {
      final duplicateNodes = _parse(
        _suiteJson(
          contributes: {
            'featureSections': [
              {
                'id': 'group',
                'title': '分组',
                'nodes': [
                  {'id': 'same', 'title': '节点一', 'template': 'guidePage'},
                  {'id': 'same', 'title': '节点二', 'template': 'guidePage'},
                ],
              },
            ],
          },
        ),
      );
      expect(duplicateNodes.suite, isNull);
      expect(duplicateNodes.error, contains('重复节点 id'));

      final duplicateExtensions = _parse(
        _suiteJson(
          contributes: _extensionsDomain(
            extensions: [
              _extensionEntry(),
              _extensionEntry(label: '重复项'),
            ],
          ),
        ),
      );
      expect(duplicateExtensions.suite, isNull);
      expect(duplicateExtensions.error, contains('重复扩展 id'));
    });
  });
}
