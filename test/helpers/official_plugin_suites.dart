import 'dart:convert';
import 'dart:io';

import 'package:hatucampushub/data/app/app_store.dart';
import 'package:hatucampushub/data/homework/homework_registry.dart';
import 'package:hatucampushub/data/plugins/plugin_manager.dart';
import 'package:hatucampushub/data/plugins/plugin_package.dart';

File _resolvePluginFile(String fileName) {
  final direct = File('plugins/$fileName');
  if (direct.existsSync()) return direct;
  final nested = File('worker/hatu-campus-hub/plugins/$fileName');
  if (nested.existsSync()) return nested;
  throw StateError('无法定位官方插件文件: plugins/$fileName');
}

HatuPluginSuite _loadSuiteFile(String fileName) {
  final raw = _resolvePluginFile(fileName).readAsStringSync();
  final parsed = HatuPluginSuite.parseJson(raw);
  if (parsed.error != null || parsed.suite == null) {
    throw StateError('官方插件解析失败 ($fileName): ${parsed.error}');
  }
  return parsed.suite!;
}

final HatuPluginSuite _cachedHatuCampusSuite = _loadSuiteFile(
  '湖应教务.hatuplugin.json',
);
final HatuPluginSuite _cachedChaoxingHomeworkSuite = _loadSuiteFile(
  'chaoxing_homework_suite.hatuplugin.json',
);
final HatuPluginSuite _cachedItyxbHomeworkSuite = _loadSuiteFile(
  'ityxb_homework_suite.hatuplugin.json',
);
final HatuPluginSuite _cachedHomeworkToolsSuite = _loadSuiteFile(
  'homework_tools_suite.hatuplugin.json',
);
final HatuPluginSuite _cachedAiScheduleDemoSuite = _loadSuiteFile(
  'aischedule_demo_suite.hatuplugin.json',
);

/// 湖应教务提供课表、通知、校内查询、图书馆和钉钉校园入口。
HatuPluginSuite loadOfficialHatuCampusSuite() => _cachedHatuCampusSuite;

/// 加载官方「学习通作业套组」(`com.hatu.homework.chaoxing`)。
///
/// 保留旧函数名以维持测试调用签名；传智套组请使用
/// [loadOfficialItyxbHomeworkSuite]，通用作业工具请使用
/// [loadOfficialHomeworkToolsSuite]。
HatuPluginSuite loadOfficialHomeworkSuite() => _cachedChaoxingHomeworkSuite;

/// 加载官方「传智作业套组」(`com.hatu.homework.ityxb`)。
HatuPluginSuite loadOfficialItyxbHomeworkSuite() => _cachedItyxbHomeworkSuite;

/// 加载官方「通用作业工具套组」(`com.hatu.feature.homework_tools`)。
HatuPluginSuite loadOfficialHomeworkToolsSuite() => _cachedHomeworkToolsSuite;

/// 加载官方「WakeUp / AIschedule 课表脚本示范套组」(`org.community.aischedule_demo`)。
HatuPluginSuite loadOfficialAiScheduleDemoSuite() => _cachedAiScheduleDemoSuite;

HatuPluginSuite loadHatuExportSuite() =>
    _loadSuiteFile('hatu_export.hatuplugin.json');
HatuPluginSuite loadDemoExportSuite() =>
    _loadSuiteFile('demo_export.hatuplugin.json');

/// 校园域单包：教务、图书馆与钉钉校园服务全部由校园套组提供。
List<HatuPluginSuite> loadOfficialHatuCampusSuites() => [
  loadOfficialHatuCampusSuite(),
];

/// 作业域三包：学习通、传智、通用作业工具（导出 TXT 与悬浮球）。
List<HatuPluginSuite> loadOfficialHomeworkSuites() => [
  loadOfficialHomeworkSuite(),
  loadOfficialItyxbHomeworkSuite(),
  loadOfficialHomeworkToolsSuite(),
];

/// 根据开关组合构造用于测试预置的 [InstalledPluginsState]。
InstalledPluginsState buildOfficialSuitesState({
  bool hatuCampus = true,
  bool homework = true,
  bool aiScheduleDemo = false,
  String? activeTimetableSuiteId,
  Map<String, SuiteToggleConfig> toggles = const {},
}) {
  final suites = <HatuPluginSuite>[
    if (hatuCampus) ...loadOfficialHatuCampusSuites(),
    if (hatuCampus) loadHatuExportSuite(),
    if (homework) ...loadOfficialHomeworkSuites(),
    if (aiScheduleDemo) ...[
      loadOfficialAiScheduleDemoSuite(),
      loadDemoExportSuite(),
    ],
  ];
  final resolvedActiveTimetable =
      activeTimetableSuiteId ??
      (hatuCampus
          ? _cachedHatuCampusSuite.id
          : (aiScheduleDemo ? _cachedAiScheduleDemoSuite.id : null));
  return InstalledPluginsState(
    suites: suites,
    activeTimetableSuiteId: resolvedActiveTimetable,
    toggles: toggles,
  );
}

/// 将官方套组预置状态编码为 `installedPluginsPreferenceKey` 存储 JSON 字符串。
String encodeOfficialSuitesState({
  bool hatuCampus = true,
  bool homework = true,
  bool aiScheduleDemo = false,
  String? activeTimetableSuiteId,
  Map<String, SuiteToggleConfig> toggles = const {},
}) => jsonEncode(
  buildOfficialSuitesState(
    hatuCampus: hatuCampus,
    homework: homework,
    aiScheduleDemo: aiScheduleDemo,
    activeTimetableSuiteId: activeTimetableSuiteId,
    toggles: toggles,
  ).toJson(),
);

/// 向 [AppStore] 写入官方插件套组配置；如需显式固化启用作业源列表，可传入 [enabledHomeworkIds]。
Future<void> seedOfficialSuites(
  AppStore store, {
  bool hatuCampus = true,
  bool homework = true,
  bool aiScheduleDemo = false,
  String? activeTimetableSuiteId,
  Map<String, SuiteToggleConfig> toggles = const {},
  List<String>? enabledHomeworkIds,
}) async {
  await store.writeDevicePreference(
    installedPluginsPreferenceKey,
    encodeOfficialSuitesState(
      hatuCampus: hatuCampus,
      homework: homework,
      aiScheduleDemo: aiScheduleDemo,
      activeTimetableSuiteId: activeTimetableSuiteId,
      toggles: toggles,
    ),
  );
  if (homework && enabledHomeworkIds != null) {
    await store.writeDevicePreference(
      homeworkEnabledPluginsPreferenceKey,
      jsonEncode(enabledHomeworkIds),
    );
  }
}
