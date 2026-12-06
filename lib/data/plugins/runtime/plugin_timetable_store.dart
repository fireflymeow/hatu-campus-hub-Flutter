import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/app_providers.dart';
import '../../core/school_clock.dart';
import '../plugin_manager.dart';
import '../specs/timetable_spec.dart';

/// 插件课表偏好键前缀。
const pluginTimetablePreferencePrefix = 'plugin-timetable:';

String pluginTimetableStorageKey(String suiteId) =>
    '$pluginTimetablePreferencePrefix$suiteId';

/// 经合规引擎校验落盘后的插件课表快照。
class PluginTimetableData {
  const PluginTimetableData({
    required this.suiteId,
    required this.payload,
    required this.report,
    required this.syncedAt,
  });

  final String suiteId;
  final TimetableSpecPayload payload;
  final TimetableValidationReport report;
  final int syncedAt;

  Map<String, dynamic> toJson() => {
    'suiteId': suiteId,
    'syncedAt': syncedAt,
    'payload': payload.toJson(),
  };

  static PluginTimetableData? tryFromJson(String raw, {DateTime? now}) {
    if (raw.trim().isEmpty) return null;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map) return null;
      final suiteId = (decoded['suiteId'] as String?)?.trim() ?? '';
      if (suiteId.isEmpty) return null;
      final parsedPayload = TimetableSpecPayload.tryParse(decoded['payload']);
      if (parsedPayload.error != null || parsedPayload.payload == null) {
        return null;
      }
      final syncedAt = decoded['syncedAt'] is int
          ? decoded['syncedAt'] as int
          : shanghaiTime(now ?? DateTime.now()).millisecondsSinceEpoch;
      final report = TimetableSpecValidator.validate(
        parsedPayload.payload!,
        now: now,
        syncedAt: syncedAt,
      );
      if (report.isRejected) return null;
      return PluginTimetableData(
        suiteId: suiteId,
        payload: parsedPayload.payload!,
        report: report,
        syncedAt: syncedAt,
      );
    } on FormatException {
      return null;
    }
  }
}

/// 持久化管理插件课表（供 `aischedule_js` / `static` / `declarative` 驱动读写）。
class PluginTimetableNotifier extends AsyncNotifier<PluginTimetableData?> {
  @override
  Future<PluginTimetableData?> build() async {
    final activeSuite = ref.watch(activeTimetableSuiteProvider);
    if (activeSuite == null) return null;
    final store = ref.watch(appStoreProvider.select((s) => s.value));
    if (store != null) {
      final raw = await store.readDevicePreference(
        pluginTimetableStorageKey(activeSuite.id),
      );
      if (raw != null && raw.trim().isNotEmpty) {
        final restored = PluginTimetableData.tryFromJson(raw);
        if (restored != null) return restored;
      }
    }

    final ttSpec = activeSuite.contributes.timetable;
    final staticData = ttSpec?.staticData;
    if (ttSpec != null && staticData != null) {
      final merged = TimetableSpecPayload(
        semesterId: staticData.semesterId,
        currentWeek: staticData.currentWeek,
        maxWeek: staticData.maxWeek > 0 ? staticData.maxWeek : ttSpec.maxWeek,
        semesterStartMonday:
            staticData.semesterStartMonday ?? ttSpec.semesterStartMonday,
        explicitWeekDates: staticData.explicitWeekDates,
        sectionTimes: staticData.sectionTimes.isNotEmpty
            ? staticData.sectionTimes
            : ttSpec.sectionTimes,
        periods: staticData.periods,
        courses: staticData.courses,
        notes: staticData.notes,
      );
      final now = shanghaiTime(DateTime.now());
      final report = TimetableSpecValidator.validate(merged, now: now);
      if (!report.isRejected) {
        return PluginTimetableData(
          suiteId: activeSuite.id,
          payload: merged,
          report: report,
          syncedAt: now.millisecondsSinceEpoch,
        );
      }
    }
    return null;
  }

  /// 校验并持久化套组课表载荷；若被合规引擎拒绝则不覆盖旧缓存。
  Future<TimetableValidationReport> savePayload(
    String suiteId,
    TimetableSpecPayload payload, {
    DateTime? now,
  }) async {
    final effectiveNow = shanghaiTime(now ?? DateTime.now());
    final syncedAt = effectiveNow.millisecondsSinceEpoch;
    final report = TimetableSpecValidator.validate(
      payload,
      now: effectiveNow,
      syncedAt: syncedAt,
    );
    if (report.isRejected) {
      return report;
    }

    final data = PluginTimetableData(
      suiteId: suiteId,
      payload: payload,
      report: report,
      syncedAt: syncedAt,
    );
    final store = await ref.read(appStoreProvider.future);
    await store.writeDevicePreference(
      pluginTimetableStorageKey(suiteId),
      jsonEncode(data.toJson()),
    );
    if (!ref.mounted) return report;
    final activeId = ref.read(activeTimetableSuiteProvider)?.id;
    if (activeId == suiteId) {
      state = AsyncData(data);
    }
    return report;
  }

  /// 清理指定套组的已保存课表缓存。
  Future<void> clearSuite(String suiteId) async {
    final store = await ref.read(appStoreProvider.future);
    await store.deleteDevicePreference(pluginTimetableStorageKey(suiteId));
    if (!ref.mounted) return;
    if (state.value?.suiteId == suiteId) {
      state = const AsyncData(null);
    }
  }
}

final pluginTimetableProvider =
    AsyncNotifierProvider<PluginTimetableNotifier, PluginTimetableData?>(
      PluginTimetableNotifier.new,
    );
