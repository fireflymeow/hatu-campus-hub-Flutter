import 'dart:convert';
import 'dart:ui' show Locale;

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:prism_ui/prism_ui.dart' show ThemeMode;

import '../../app/appearance_preferences.dart';
import '../../app/brand.dart';
import '../../l10n/l10n.dart';
import '../app/app_providers.dart';
import '../core/school_clock.dart';
import '../reminder/reminder_providers.dart';
import 'ai_assistant_models.dart';
import 'ai_conversation_models.dart';
import 'ai_harness_approval.dart';
import 'ai_plugin_bridge.dart';
import 'ai_providers.dart';

/// 按页面读取设置概要，设置值只呈现在本地卡片。
class AiHarnessSettingsData implements AiToolPlugin {
  const AiHarnessSettingsData({DateTime Function()? now}) : _clock = now;

  final DateTime Function()? _clock;
  static const _tool = 'read_app_settings';
  static const _sections = ['all', 'appearance', 'reminders', 'sync', 'ai'];

  @override
  String get id => 'hatu.builtin.settings';

  @override
  bool isEnabled(Ref ref) => true;

  @override
  List<AiToolSpec> buildToolSpecs(Ref ref) => const [
    AiToolSpec(
      name: _tool,
      description: '在本机卡片查看外观、课程提醒、同步或 AI 配置概要。设置字段不会返回给模型。',
      parametersSchema: {
        'type': 'object',
        'properties': {
          'section': {'type': 'string', 'enum': _sections},
        },
        'additionalProperties': false,
      },
    ),
  ];

  @override
  String? buildSystemPromptSection(Ref ref) => null;

  @override
  Future<AiToolExecutionOutcome?> tryExecute(
    Ref ref,
    AiToolCall call, {
    required DateTime Function() now,
    CancelToken? cancelToken,
  }) async {
    if (call.name != _tool) return null;
    AiToolResult result(String status, {bool error = false}) => AiToolResult(
      callId: call.id,
      name: call.name,
      outputJson: jsonEncode({'status': status}),
      isError: error,
    );
    AiToolExecutionOutcome failure(String status) =>
        AiToolExecutionOutcome(result: result(status, error: true));
    bool active() => ref.mounted && cancelToken?.isCancelled != true;
    final args = call.decodeArguments();
    final section = args['section'] ?? 'all';
    if (!_sections.contains(section) ||
        args.keys.any((key) => key != 'section')) {
      return failure('invalid_arguments');
    }

    final l10n = lookupAppLocalizations(const Locale('zh'));
    bool includes(String key) => section == 'all' || section == key;
    String enabled(bool value) =>
        value ? l10n.reminderChannelEnabled : l10n.uiClose;
    final rows = <String>[];
    String? accountScope;

    try {
      if (!active()) return failure('cancelled');
      if (includes('appearance')) {
        final settings = await ref.read(appearancePreferenceProvider.future);
        if (!active()) return failure('cancelled');
        final mode = switch (settings.mode) {
          ThemeMode.system => l10n.settingsAppearanceSystem,
          ThemeMode.light => l10n.settingsAppearanceLight,
          ThemeMode.dark => l10n.settingsAppearanceDark,
        };
        final glass = switch (settings.glass) {
          ThemeGlass.none => l10n.settingsAppearanceGlassNone,
          ThemeGlass.standard => l10n.settingsAppearanceGlassStandard,
          ThemeGlass.ultra => l10n.settingsAppearanceGlassUltra,
        };
        final scale = settings.customTextScale ?? settings.textScale.factor;
        final scaleLabel = scale == null
            ? l10n.settingsAppearanceSystem
            : l10n.settingsAppearanceScalePercent((scale * 100).round());
        rows.addAll([
          '${l10n.settingsAppearanceMode}：$mode',
          '${l10n.settingsAppearancePureBlack}：${enabled(settings.pureBlack)}',
          '${l10n.settingsAppearanceLiquidGlass}：$glass',
          '${l10n.settingsAppearanceTextScale}：$scaleLabel',
        ]);
      }
      if (includes('reminders')) {
        final settings = await ref.read(reminderSettingsProvider.future);
        if (!active()) return failure('cancelled');
        rows.addAll([
          '${l10n.reminderMasterSwitch}：${enabled(settings.enabled)}',
          l10n.reminderNodesSelectedTemplate(
            settings.nodesMinutes
                .map(l10n.scheduleReminderBeforeTemplate)
                .join(l10n.reminderNodesSeparator),
          ),
          '${l10n.reminderLiveUpdates}：${enabled(settings.liveUpdatesEnabled)}',
          '${l10n.reminderHideDetails}：${enabled(settings.hideLockScreenDetails)}',
        ]);
      }
      if (includes('sync')) {
        final app = await ref.read(appControllerProvider.future);
        if (!active() || app.accountTransitioning) return failure('cancelled');
        final account = app.state.account;
        final generation = app.featureGeneration;
        final store = await ref.read(appStoreProvider.future);
        if (!active()) return failure('cancelled');
        final minutes = await store.timetableSyncIntervalMinutes();
        if (!active() ||
            !identical(ref.read(appControllerProvider).value, app) ||
            app.accountTransitioning ||
            app.featureGeneration != generation ||
            app.state.account != account) {
          return failure('cancelled');
        }
        final state = app.state;
        accountScope = account;
        final lastSync = state.lastSuccessAt;
        rows.addAll([
          switch (minutes) {
            < 0 => l10n.aiHarnessSyncManual,
            0 => l10n.aiHarnessSyncOnOpen,
            _ => l10n.aiHarnessSyncIntervalMinutes(minutes),
          },
          if (lastSync <= 0)
            l10n.settingsSyncNever
          else
            l10n.settingsSyncLastTemplate(
              DateFormat(l10n.settingsSyncLastTimePattern).format(
                shanghaiTime(
                  DateTime.fromMillisecondsSinceEpoch(lastSync, isUtc: true),
                ),
              ),
            ),
          l10n.settingsSyncCachedWeeksTemplate(
            state.timetables.length,
            state.availableWeeks.length,
          ),
        ]);
      }
      if (includes('ai')) {
        final settings = await ref.read(aiSettingsProvider.future);
        if (!active()) return failure('cancelled');
        final permission = await ref.read(aiHarnessPermissionProvider.future);
        if (!active()) return failure('cancelled');
        final permissionLabel = switch (permission) {
          AiHarnessPermission.requireApproval => l10n.aiHarnessRequireApproval,
          AiHarnessPermission.autoReview => l10n.aiHarnessAutoReview,
          AiHarnessPermission.fullAccess => l10n.aiHarnessFullAccess,
        };
        rows.addAll([
          if (settings.activeProvider case final provider?)
            '${l10n.aiHubOpenAiSettings}：${provider.protocol.shortLabel}'
          else
            l10n.aiHubNoModelTitle,
          if (settings.activeModel == null) l10n.aiHubNoModelChipLabel,
          '${l10n.aiHarnessPermissionTitle}：$permissionLabel',
        ]);
      }
    } on Object {
      return failure(active() ? 'unavailable' : 'cancelled');
    }

    return AiToolExecutionOutcome(
      result: result('shown_locally'),
      cards: [
        AiHarnessCard(
          cardId: '$_tool-${call.id}',
          kind: AiHarnessCardKind.settings,
          rows: List.unmodifiable(rows),
          fetchedAt: (_clock ?? now)(),
          accountScope: accountScope,
        ),
      ],
    );
  }
}
