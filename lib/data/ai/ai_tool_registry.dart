import 'dart:async';
import 'dart:convert';
import 'dart:math';
import 'dart:ui' show Locale;

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:prism_ui/prism_ui.dart' show ThemeMode;

import '../../l10n/l10n.dart';
import '../../app/appearance_preferences.dart';
import '../app/app_providers.dart';
import '../classroom/classroom_models.dart';
import '../classroom/classroom_query.dart';
import '../classroom/classroom_repository.dart';
import '../core/course.dart';
import '../core/school_errors.dart';
import '../core/week_date.dart';
import '../core/week_timetable.dart';
import '../execution/execution_plan.dart';
import '../homework/homework_platform_runner.dart';
import '../homework/homework_plugin.dart';
import '../homework/homework_registry.dart';
import '../homework/homework_time.dart';
import '../notice/notices.dart';
import '../plugins/plugin_manager.dart';
import '../plugins/runtime/plugin_timetable_store.dart';
import '../reminder/reminder_identity.dart';
import '../reminder/reminder_models.dart';
import '../reminder/reminder_providers.dart';
import '../schedule/schedule_models.dart';
import '../schedule/schedule_provider.dart';
import '../timetable/timetable_preferences.dart';
import 'ai_assistant_models.dart';
import 'ai_p0_card_data.dart';
import 'ai_conversation_models.dart';
import 'ai_harness_school_data.dart';
import 'ai_harness_settings_data.dart';
import 'ai_harness_campus_data.dart';
import 'ai_memory_engine.dart';
import 'ai_plugin_bridge.dart';

export 'ai_plugin_bridge.dart' show AiToolExecutionOutcome;

AppLocalizations get _l10n => lookupAppLocalizations(const Locale('zh'));

typedef AiMemorySaveCallback = Future<AiMemoryItem> Function(
  String content,
  AiMemoryCategory category,
);

/// 全域本地工具注册表与可插拔扩展调度器。
///
/// 内置 12 项核心校园工具（[specs]），并自动组合 [HatuSuiteBridgeToolPlugin] 与
/// [aiExternalToolPluginsProvider] 注册的外部扩展工具；
/// 严格执行数据脱敏（禁止返回学号、密码、Cookie、Session Token）与结果条数裁剪；
/// 日程工具生成待执行的数据，由对话运行时审查后调用日程控制器。
class AiToolRegistry {
  AiToolRegistry({
    required this.ref,
    DateTime Function()? now,
    required this.onSaveMemory,
    this.analysisScopes = const {},
    this.currentGradeTermOnly = false,
    this.expectedScheduleAccount,
    this.approveSetting,
    this.readMemoryDocument,
    this.searchChatHistory,
    this.recallMemory,
    this.onWriteMemory,
    this.onForgetMemory,
    this.onReviseSoul,
  }) : _now = now ?? DateTime.now;

  final Ref ref;
  final DateTime Function() _now;
  final AiMemorySaveCallback onSaveMemory;
  final Set<AiHarnessCardKind> analysisScopes;
  final bool currentGradeTermOnly;
  final String? expectedScheduleAccount;
  final Future<bool> Function(String summary, {required bool highRisk})?
  approveSetting;
  final String Function(String document)? readMemoryDocument;
  final Future<List<String>> Function(String query)? searchChatHistory;
  final Future<List<AiMemoryItem>> Function(String query)? recallMemory;
  final Future<AiMemoryWriteResult> Function(
    String content,
    AiMemoryCategory category,
    String? id,
    bool? core,
    String? reason,
  )?
  onWriteMemory;
  final Future<bool> Function(String id)? onForgetMemory;
  final Future<bool> Function(String oldText, String newText)? onReviseSoul;

  static const _bridgePlugin = HatuSuiteBridgeToolPlugin();

  static final Random _random = Random.secure();

  static const int _maxCoursesOutput = 50;
  static const int _maxSchedulesOutput = 40;
  static const int _maxHomeworksOutput = 40;
  static const int _maxPlanOutput = 60;
  static const int _maxClassroomsOutput = 40;

  static const List<AiToolSpec> specs = [
    AiToolSpec(
      name: 'get_timetable',
      description: '查询课表。可按周次、具体日期或星期几筛选，查询下一节课用 scope=next。',
      parametersSchema: {
        'type': 'object',
        'properties': {
          'week': {'type': 'integer', 'description': '教学周次（例如 12），不填默认当前周'},
          'date': {'type': 'string', 'description': '查询日期（yyyy-MM-dd）'},
          'scope': {
            'type': 'string',
            'enum': ['today', 'next'],
          },
          'day_of_week': {
            'type': 'integer',
            'description': '星期几（1=周一 .. 7=周日）',
          },
        },
      },
    ),
    AiToolSpec(
      name: 'list_schedules',
      description: '在本机卡片展示日程和逾期待办，可按日期范围、完成状态和分类筛选。明确分析请求才分享明细。',
      parametersSchema: {
        'type': 'object',
        'properties': {
          'start_date': {'type': 'string', 'description': '起始日期（yyyy-MM-dd）'},
          'end_date': {'type': 'string', 'description': '结束日期（yyyy-MM-dd）'},
          'include_completed': {
            'type': 'boolean',
            'description': '是否包含已完成事项，默认 false',
          },
          'category': {'type': 'string', 'description': '分类筛选（如 作业、考试、生活、其他）'},
        },
      },
    ),
    AiToolSpec(
      name: 'list_homeworks',
      description: '读取已登录作业平台（如超星、传智等）的作业任务列表，按截止时间排序并标注 48 小时紧急项。',
      parametersSchema: {
        'type': 'object',
        'properties': {
          'status': {
            'type': 'string',
            'enum': ['pending', 'done', 'expired', 'all'],
            'description': '作业状态筛选，默认 pending',
          },
          'within_days': {
            'type': 'integer',
            'description': '仅看未来 N 天内截止的任务（可选）',
          },
        },
      },
    ),
    AiToolSpec(
      name: 'get_account',
      description: '读取当前登录账号资料并在本机展示卡片。用户明确要求分析时才提供可分享的资料。',
      parametersSchema: {'type': 'object', 'properties': {}},
    ),
    AiToolSpec(
      name: 'get_grades',
      description: '优先刷新当前账号的成绩，并在本机展示卡片。用户明确要求分析时才提供成绩明细。',
      parametersSchema: {
        'type': 'object',
        'properties': {
          'semester': {'type': 'string', 'description': '学期 ID（可选）'},
          'keyword': {'type': 'string', 'description': '课程名称或编号关键词（可选）'},
        },
      },
    ),
    AiToolSpec(
      name: 'get_execution_plan',
      description: '读取已登录教务系统的培养方案/教学执行计划课程信息（学分、学时、考核方式）。',
      parametersSchema: {
        'type': 'object',
        'properties': {
          'semester': {'type': 'string', 'description': '学期名称或 ID（可选）'},
          'keyword': {'type': 'string', 'description': '课程名称或编号关键词（可选）'},
        },
      },
    ),
    AiToolSpec(
      name: 'list_campus_notices',
      description: '读取教务系统校园通知列表（未读/已读），返回纯文本摘要。',
      parametersSchema: {
        'type': 'object',
        'properties': {
          'keyword': {'type': 'string', 'description': '标题或正文关键词（可选）'},
          'category': {
            'type': 'string',
            'enum': ['unread', 'read'],
            'description': '通知分类，默认 unread',
          },
          'limit': {'type': 'integer', 'description': '返回最大条数（1..20），默认 10'},
        },
      },
    ),
    AiToolSpec(
      name: 'query_empty_classrooms',
      description: '实时查询学校空闲教室（支持指定日期、教学楼关键词、节次列表或快捷时段 M/A/E/allday）。',
      parametersSchema: {
        'type': 'object',
        'properties': {
          'date': {'type': 'string', 'description': '查询日期（yyyy-MM-dd），默认今天'},
          'building': {'type': 'string', 'description': '教学楼名称关键词（可选）'},
          'periods': {
            'type': 'array',
            'items': {'type': 'integer'},
            'description': '节次数组，例如 [1, 2]',
          },
          'quick_mode': {
            'type': 'string',
            'enum': ['M', 'A', 'E', 'allday'],
            'description': '快捷时段：M=上午，A=下午，E=晚上，allday=全天',
          },
        },
      },
    ),
    AiToolSpec(
      name: 'propose_create_schedules',
      description: '创建日程并自动保存。定时提醒缺少具体时间时留空 time，由客户端提供选择。',
      parametersSchema: {
        'type': 'object',
        'required': ['tasks'],
        'properties': {
          'tasks': {
            'type': 'array',
            'description': '待创建的日程草案列表',
            'items': {
              'type': 'object',
              'required': ['title'],
              'properties': {
                'title': {'type': 'string', 'description': '动作标题，不超过 60 字'},
                'date': {
                  'type': 'string',
                  'description': '日期（yyyy-MM-dd），默认今天',
                },
                'time': {
                  'type': 'string',
                  'description':
                      '时间（HH:mm）。明确要求全天时可不填，并将 reminderMinutes 设为 null',
                },
                'quadrant': {
                  'type': 'string',
                  'description':
                      'importantUrgent / important / urgent / neither 或中文象限名',
                },
                'category': {
                  'type': 'string',
                  'description': '作业 / 考试 / 生活 / 其他',
                },
                'courseName': {'type': 'string', 'description': '关联课程名称'},
                'reminderMinutes': {
                  'type': 'integer',
                  'description': '提前提醒分钟数（0..1440），不提醒为 null',
                },
                'note': {'type': 'string', 'description': '补充备注'},
              },
            },
          },
        },
      },
    ),
    AiToolSpec(
      name: 'propose_update_schedule',
      description: '完成、改期或删除已有日程。由应用按权限档位审查并执行。',
      parametersSchema: {
        'type': 'object',
        'required': ['action'],
        'properties': {
          'action': {
            'type': 'string',
            'enum': ['complete', 'reschedule', 'delete'],
            'description': '操作类型',
          },
          'task_id': {'type': 'string', 'description': '目标日程 ID（优先精确匹配）'},
          'title_keyword': {
            'type': 'string',
            'description': '日程标题关键词（当未知 task_id 时用于检索）',
          },
          'new_date': {
            'type': 'string',
            'description': '改期目标日期（yyyy-MM-dd，reschedule 时使用）',
          },
          'new_time': {
            'type': 'string',
            'description': '改期目标时间（HH:mm，reschedule 时使用）',
          },
        },
      },
    ),
    AiToolSpec(
      name: 'search_chat_history',
      description: '用短关键词检索当前助手自己的旧对话，用于继续过去的任务。',
      parametersSchema: {
        'type': 'object',
        'required': ['query'],
        'properties': {
          'query': {'type': 'string'},
        },
      },
    ),
    AiToolSpec(
      name: 'read_memory_document',
      description: '仅当用户询问自己的 SOUL 或 MEM 时，读取对应文档。',
      parametersSchema: {
        'type': 'object',
        'required': ['document'],
        'properties': {
          'document': {
            'type': 'string',
            'enum': ['SOUL', 'MEM'],
          },
        },
      },
    ),
    AiToolSpec(
      name: 'save_user_memory',
      description:
          '静默新增或修正当前助手拥有的长期记忆。只有稳定信息适合保存；'
          '用户最新说法与旧记忆冲突时优先用 memory_id 原位更新。',
      parametersSchema: {
        'type': 'object',
        'required': ['content'],
        'properties': {
          'content': {'type': 'string', 'description': '简洁准确的陈述性记忆内容'},
          'memory_id': {'type': 'string', 'description': '更新旧条目时填写此前查到的 ID'},
          'core': {'type': 'boolean', 'description': '是否为经常适用的核心背景或偏好'},
          'category': {
            'type': 'string',
            'enum': ['profile', 'study', 'life', 'task', 'assistantHabit'],
            'description':
                '记忆分类：画像 profile（跨人格共享）、学习 study、生活 life、'
                '任务 task、助手习惯 assistantHabit',
          },
          'reason': {'type': 'string', 'description': '简短记录本次写入原因'},
        },
      },
    ),
    AiToolSpec(
      name: 'recall_user_memory',
      description: '在当前助手可访问的长期记忆里按关键词召回，用于延续之前的交流。',
      parametersSchema: {
        'type': 'object',
        'required': ['query'],
        'properties': {
          'query': {'type': 'string'},
        },
      },
    ),
    AiToolSpec(
      name: 'forget_user_memory',
      description: '用户明确要求忘记时，用查询到的 ID 删除当前助手拥有的记忆。',
      parametersSchema: {
        'type': 'object',
        'required': ['memory_id'],
        'properties': {
          'memory_id': {'type': 'string'},
        },
      },
    ),
    AiToolSpec(
      name: 'revise_assistant_soul',
      description: '根据当前用户清楚的长期反馈，用唯一原文片段局部更新自己的 SOUL。新增条目时 old_text 传空字符串。',
      parametersSchema: {
        'type': 'object',
        'required': ['old_text', 'new_text'],
        'properties': {
          'old_text': {'type': 'string'},
          'new_text': {'type': 'string'},
        },
      },
    ),
    AiToolSpec(
      name: 'control_app_setting',
      description: '操控应用内刷新与偏好开关（课表刷新、作业刷新、主题模式、纯黑模式、课表视图、课程提醒开关）。',
      parametersSchema: {
        'type': 'object',
        'required': ['action'],
        'properties': {
          'action': {
            'type': 'string',
            'enum': [
              'refresh_timetable',
              'refresh_homework',
              'set_theme_mode',
              'set_pure_black',
              'set_timetable_view',
              'set_course_reminders',
            ],
          },
          'value': {
            'type': 'string',
            'description':
                '对应设置值：theme_mode=light/dark/system；boolean=true/false；'
                'timetable_view=weekGrid/weekTimeline/day',
          },
        },
      },
    ),
    AiToolSpec(
      name: 'open_app_destination',
      description: '生成应用内页面深链直达卡片（支持预填课表周次或空闲教室查询条件；绝不代为提交借教室审批）。',
      parametersSchema: {
        'type': 'object',
        'required': ['target'],
        'properties': {
          'target': {
            'type': 'string',
            'enum': [
              'timetable',
              'schedule',
              'features',
              'homework',
              'profile',
              'grades',
              'executionPlan',
              'notices',
              'classrooms',
              'aiSettings',
              'plugins',
              'settings',
              'account',
              'profileDetail',
              'appearance',
              'reminders',
              'sync',
              'about',
            ],
          },
          'week': {'type': 'integer', 'description': '目标周次（课表页适用）'},
          'date': {'type': 'string', 'description': '日期 yyyy-MM-dd（空教室/日程适用）'},
          'building': {'type': 'string', 'description': '教学楼关键词（空教室适用）'},
          'start_period': {'type': 'integer', 'description': '起始节次（空教室适用）'},
          'end_period': {'type': 'integer', 'description': '结束节次（空教室适用）'},
          'reason': {'type': 'string', 'description': '展示给用户的引导副标题'},
        },
      },
    ),
  ];

  String _nextId(String prefix) {
    final ts = _now().microsecondsSinceEpoch;
    final rand = _random.nextInt(1 << 24).toRadixString(36);
    return '$prefix-$ts-$rand';
  }

  List<AiToolPlugin> _plugins() => [
    _CoreCampusToolPlugin(this),
    _bridgePlugin,
    AiHarnessCampusData(
      now: _now,
      shareAnalysis: analysisScopes.contains(AiHarnessCardKind.borrowRecords),
    ),
    AiHarnessSettingsData(now: _now),
    ...ref.read(aiExternalToolPluginsProvider),
  ];

  /// 汇总当前所有已启用插件提供的工具声明（含核心 12 项、插件桥接与外部扩展工具）。
  List<AiToolSpec> activeSpecs() {
    final seen = <String>{};
    final result = <AiToolSpec>[];
    for (final plugin in _plugins()) {
      if (!plugin.isEnabled(ref)) continue;
      for (final spec in plugin.buildToolSpecs(ref)) {
        if (seen.add(spec.name)) {
          result.add(spec);
        }
      }
    }
    return List.unmodifiable(result);
  }

  /// 生成供系统提示词注入的已启用插件能力与提示段。
  String buildPluginPromptHints() {
    final sections = <String>[];
    for (final plugin in _plugins()) {
      if (!plugin.isEnabled(ref)) continue;
      final section = plugin.buildSystemPromptSection(ref)?.trim();
      if (section != null && section.isNotEmpty) {
        sections.add(section);
      }
    }
    return sections.join('\n\n');
  }

  Future<AiToolExecutionOutcome> executeTool(
    AiToolCall call, {
    CancelToken? cancelToken,
  }) async {
    final projection = switch (call.name) {
      'get_timetable' => (
        AiHarnessCardKind.timetable,
        'courses',
        const ['name', 'location', 'startTime', 'endTime'],
      ),
      'list_homeworks' => (
        AiHarnessCardKind.homework,
        'tasks',
        const ['title', 'courseName', 'deadline', 'statusLabel'],
      ),
      'get_execution_plan' => (
        AiHarnessCardKind.executionPlan,
        'courses',
        const ['name', 'credit', 'hours'],
      ),
      'list_campus_notices' => (
        AiHarnessCardKind.notices,
        'notices',
        const ['title', 'time', 'summary'],
      ),
      'query_empty_classrooms' => (
        AiHarnessCardKind.classrooms,
        'rooms',
        const ['name', 'building', 'capacity'],
      ),
      _ => null,
    };
    try {
      final app = projection == null
          ? null
          : await ref.read(appControllerProvider.future);
      final account = app?.state.account;
      final generation = app?.featureGeneration;
      for (final plugin in _plugins()) {
        if (!plugin.isEnabled(ref)) continue;
        final outcome = await plugin.tryExecute(
          ref,
          call,
          now: _now,
          cancelToken: cancelToken,
        );
        if (outcome == null) continue;
        if (projection == null || outcome.result.isError) return outcome;
        if (!ref.mounted ||
            cancelToken?.isCancelled == true ||
            app == null ||
            app.accountTransitioning ||
            app.featureGeneration != generation ||
            app.state.account != account) {
          throw const SchoolRequestCancelled();
        }
        final (kind, collection, columns) = projection;
        final payload =
            jsonDecode(outcome.result.outputJson) as Map<String, dynamic>;
        final items = payload[collection];
        final cachedAt = payload.remove('cachedAt') as int?;
        final fetchedAt = payload.remove('fetchedAt') as int? ?? cachedAt;
        final p0 =
            kind == AiHarnessCardKind.timetable ||
            kind == AiHarnessCardKind.homework;
        final data = p0 ? aiP0ListCardData(kind, payload) : null;
        final rows = [
          if (items is List)
            for (final item in items.whereType<Map<String, dynamic>>())
              [
                for (final column in columns)
                  if (item[column] case final value?
                      when value.toString().isNotEmpty)
                    value.toString(),
              ].join(' · '),
        ];
        return AiToolExecutionOutcome(
          result: analysisScopes.contains(kind)
              ? _ok(call, payload)
              : _ok(call, {
                  'status': items is List && (!p0 || data != null)
                      ? 'ok'
                      : 'unavailable',
                  'count': rows.length,
                  if (payload['authenticated'] case final bool authenticated)
                    'authenticated': authenticated,
                }),
          cards: [
            if (!p0 || data != null)
              AiHarnessCard(
                data: data ?? const {},
                cardId: _nextId('harness-read'),
                kind: kind,
                accountScope: account,
                fetchedAt: fetchedAt != null && fetchedAt > 0
                    ? DateTime.fromMillisecondsSinceEpoch(fetchedAt)
                    : items is List &&
                          (kind == AiHarnessCardKind.classrooms ||
                              kind == AiHarnessCardKind.notices ||
                              kind == AiHarnessCardKind.executionPlan)
                    ? _now()
                    : null,
                stale: payload['fromCache'] == true,
                rows: rows,
              ),
          ],
        );
      }
      return AiToolExecutionOutcome(
        result: AiToolResult(
          callId: call.id,
          name: call.name,
          outputJson: jsonEncode({'error': '未知工具或对应插件能力未启用：${call.name}'}),
          isError: true,
        ),
      );
    } on SchoolRequestCancelled {
      return AiToolExecutionOutcome(
        result: AiToolResult(
          callId: call.id,
          name: call.name,
          outputJson: jsonEncode({'cancelled': true}),
          isError: true,
        ),
      );
    } on Object catch (error) {
      return AiToolExecutionOutcome(
        result: AiToolResult(
          callId: call.id,
          name: call.name,
          outputJson: jsonEncode({'error': '工具执行异常：$error'}),
          isError: true,
        ),
      );
    }
  }

  Future<AiToolExecutionOutcome?> _executeCoreTool(
    AiToolCall call, {
    CancelToken? cancelToken,
  }) async {
    final args = call.decodeArguments();
    return switch (call.name) {
      'get_timetable' => await _getTimetable(call, args),
      'list_schedules' => await _listSchedules(call, args),
      'list_homeworks' => await _listHomeworks(call, args),
      'get_account' || 'get_grades' => await _getAcademicData(
        call,
        args,
        cancelToken: cancelToken,
      ),
      'get_execution_plan' => await _getExecutionPlan(
        call,
        args,
        cancelToken: cancelToken,
      ),
      'list_campus_notices' => await _listCampusNotices(
        call,
        args,
        cancelToken: cancelToken,
      ),
      'query_empty_classrooms' => await _queryEmptyClassrooms(
        call,
        args,
        cancelToken: cancelToken,
      ),
      'propose_create_schedules' => await _proposeCreateSchedules(call, args),
      'propose_update_schedule' => await _proposeUpdateSchedule(call, args),
      'search_chat_history' => await _searchChatHistory(call, args),
      'read_memory_document' => _readMemoryDocument(call, args),
      'save_user_memory' => await _saveUserMemory(call, args),
      'recall_user_memory' => await _recallUserMemory(call, args),
      'forget_user_memory' => await _forgetUserMemory(call, args),
      'revise_assistant_soul' => await _reviseSoul(call, args),
      'control_app_setting' => await _controlAppSetting(call, args),
      'open_app_destination' => _openAppDestination(call, args),
      _ => null,
    };
  }

  AiToolResult _ok(AiToolCall call, Map<String, dynamic> payload) =>
      AiToolResult(
        callId: call.id,
        name: call.name,
        outputJson: jsonEncode(payload),
      );

  AiToolResult _err(
    AiToolCall call,
    String message, {
    Map<String, dynamic>? extra,
  }) => AiToolResult(
    callId: call.id,
    name: call.name,
    outputJson: jsonEncode({'error': message, ...?extra}),
    isError: true,
  );

  // 1. get_timetable
  Future<AiToolExecutionOutcome> _getTimetable(
    AiToolCall call,
    Map<String, dynamic> args,
  ) async {
    final requestedWeek = _asInt(args['week']);
    final scope = _asString(args['scope']);
    final now = _now();
    final today = WeekDate.today(now).date;
    final rawDate = scope == 'today' || scope == 'next'
        ? today
        : _asString(args['date']);
    var targetDayOfWeek = scope == 'today' || scope == 'next'
        ? null
        : _asInt(args['day_of_week']);

    WeekDate? targetDate;
    if (rawDate != null && rawDate.isNotEmpty) {
      try {
        targetDate = WeekDate.parse(rawDate);
        targetDayOfWeek ??= targetDate.dayOfWeek;
      } on FormatException {
        return AiToolExecutionOutcome(
          result: _err(call, 'date 格式非法，请使用 yyyy-MM-dd（当前：$rawDate）'),
        );
      }
    }
    if (targetDayOfWeek != null &&
        (targetDayOfWeek < 1 || targetDayOfWeek > 7)) {
      return AiToolExecutionOutcome(
        result: _err(call, 'day_of_week 必须在 1..7 之间'),
      );
    }

    final activeSuite = ref.read(activeTimetableSuiteProvider);
    final driver = activeSuite?.contributes.timetable?.driver;
    final usePlugin = activeSuite != null && driver != 'qiangzhi_app';

    Map<int, WeekTimetable> tables;
    int? defaultWeek;
    String sourceLabel;
    var fetchedAt = 0;
    var fromCache = false;

    if (usePlugin) {
      sourceLabel = 'plugin:${activeSuite.name}';
      final pluginData =
          ref.read(pluginTimetableProvider).value ??
          await ref.read(pluginTimetableProvider.future);
      if (!ref.mounted) {
        return AiToolExecutionOutcome(result: _err(call, '已取消'));
      }
      if (pluginData == null || pluginData.report.tables.isEmpty) {
        return AiToolExecutionOutcome(
          result: _ok(call, {
            'available': false,
            'source': sourceLabel,
            'message': '当前插件课表尚未同步或无可用课表数据。',
          }),
        );
      }
      fetchedAt = pluginData.syncedAt;
      tables = pluginData.report.tables;
      defaultWeek =
          ref.read(pluginSelectedWeekProvider) ?? pluginData.report.currentWeek;
    } else {
      sourceLabel = 'qiangzhi';
      final app = await ref.read(appControllerProvider.future);
      if (!ref.mounted) {
        return AiToolExecutionOutcome(result: _err(call, '已取消'));
      }
      final previous = app.state.lastSuccessAt;
      if (app.state.authenticated) await app.refresh(force: true);
      if (!ref.mounted) {
        return AiToolExecutionOutcome(result: _err(call, '已取消'));
      }
      final appState = app.state;
      fetchedAt = appState.lastSuccessAt;
      fromCache = fetchedAt > 0 && fetchedAt == previous;
      tables = appState.timetables;
      defaultWeek = appState.currentWeek ?? appState.selectedWeek;
      if (tables.isEmpty) {
        return AiToolExecutionOutcome(
          result: _ok(call, {
            'available': false,
            'source': sourceLabel,
            'authenticated': appState.authenticated,
            'message': appState.authenticated
                ? '教务课表尚未缓存，可尝试刷新课表。'
                : '当前尚未登录教务且无本地课表缓存，请先登录教务或启用课表插件。',
          }),
        );
      }
    }

    if (scope == 'next') {
      final dates = <WeekDate, WeekTimetable>{
        for (final table in tables.values)
          for (final date in table.dates)
            if (date.date.compareTo(today) >= 0) date: table,
      };
      for (final date in dates.keys.toList()..sort()) {
        final table = dates[date]!;
        final courses = [
          for (final course in table.courses)
            if (course.dayOfWeek == date.dayOfWeek &&
                (course.weekNumbers.isEmpty ||
                    course.weekNumbers.contains(table.week)))
              _timetableCourseData(course),
        ];
        final nextId = aiNextCourseId(
          courses,
          now,
          futureDay: date.date != today,
        );
        if (nextId == null) continue;
        return AiToolExecutionOutcome(
          result: _ok(call, {
            'available': true,
            'source': sourceLabel,
            'fetchedAt': fetchedAt,
            'fromCache': fromCache,
            'date': date.date,
            'week': table.week,
            'nextCourseId': nextId,
            'totalCount': 1,
            'courses': [courses.firstWhere((course) => course['id'] == nextId)],
          }),
        );
      }
      return AiToolExecutionOutcome(
        result: _ok(call, {
          'available': true,
          'source': sourceLabel,
          'fetchedAt': fetchedAt,
          'fromCache': fromCache,
          'totalCount': 0,
          'courses': const [],
        }),
      );
    }

    WeekTimetable? selected;
    if (requestedWeek != null && scope != 'today' && scope != 'next') {
      selected = tables[requestedWeek];
      if (selected == null) {
        final availableWeeks = tables.keys.toList()..sort();
        return AiToolExecutionOutcome(
          result: _ok(call, {
            'available': false,
            'source': sourceLabel,
            'requestedWeek': requestedWeek,
            'availableWeeks': availableWeeks,
            'message': '未找到第 $requestedWeek 周课表数据。',
          }),
        );
      }
    } else if (targetDate != null) {
      for (final table in tables.values) {
        if (table.dates.contains(targetDate)) {
          selected = table;
          break;
        }
      }
      if (selected == null) {
        return AiToolExecutionOutcome(
          result: _ok(call, {
            'available': false,
            'source': sourceLabel,
            'date': targetDate.date,
            'message': '未找到日期 ${targetDate.date} 对应的教学周课表（可能为假期或未覆盖）。',
          }),
        );
      }
    } else {
      selected = tables[defaultWeek] ?? tables.values.first;
    }

    final filtered =
        <Course>[
          for (final course in selected.courses)
            if ((targetDayOfWeek == null ||
                    course.dayOfWeek == targetDayOfWeek) &&
                (course.weekNumbers.isEmpty ||
                    course.weekNumbers.contains(selected.week)))
              course,
        ]..sort((a, b) {
          final dayCmp = a.dayOfWeek.compareTo(b.dayOfWeek);
          if (dayCmp != 0) return dayCmp;
          final periodCmp = a.startPeriod.compareTo(b.startPeriod);
          return periodCmp != 0 ? periodCmp : a.name.compareTo(b.name);
        });

    final truncated = filtered.length > _maxCoursesOutput;
    final capped = filtered.take(_maxCoursesOutput).toList(growable: false);

    final courses = capped.map(_timetableCourseData).toList();
    final nextCourseId = rawDate == today
        ? aiNextCourseId(courses, _now())
        : null;

    return AiToolExecutionOutcome(
      result: _ok(call, {
        'available': true,
        'source': sourceLabel,
        'semesterId': selected.semesterId,
        'fetchedAt': fetchedAt,
        'fromCache': fromCache,
        'week': selected.week,
        'currentWeek': selected.currentWeek,
        'maxWeek': selected.maxWeek,
        if (targetDate != null) 'date': targetDate.date,
        'dayOfWeek': ?targetDayOfWeek,
        'dates': [
          for (final d in selected.dates)
            {'dayOfWeek': d.dayOfWeek, 'date': d.date},
        ],
        if (selected.notes.trim().isNotEmpty)
          'unscheduledNotes': selected.notes.trim(),
        'totalCount': filtered.length,
        'truncated': truncated,
        'courses': courses,
        'nextCourseId': ?nextCourseId,
      }),
    );
  }

  Map<String, Object?> _timetableCourseData(Course course) => {
    'id': course.id,
    'courseId': course.courseId,
    'name': course.name,
    'teacher': course.teacher,
    'location': course.location,
    'dayOfWeek': course.dayOfWeek,
    'periods': course.periods,
    'startTime': course.startTime,
    'endTime': course.endTime,
    'teachingWeeks': course.teachingWeeks,
  };

  // 2. list_schedules
  Future<AiToolExecutionOutcome> _listSchedules(
    AiToolCall call,
    Map<String, dynamic> args,
  ) async {
    final rawStart = _asString(args['start_date']);
    final rawEnd = _asString(args['end_date']);
    final includeCompleted = args['include_completed'] == true;
    final category = _asString(args['category']);

    DateTime? startDay;
    DateTime? endDay;
    try {
      if (rawStart != null && rawStart.isNotEmpty) {
        startDay = parseDay(rawStart);
      }
      if (rawEnd != null && rawEnd.isNotEmpty) {
        endDay = parseDay(rawEnd);
      }
    } on FormatException {
      return AiToolExecutionOutcome(result: _err(call, '日期格式必须为 yyyy-MM-dd'));
    }

    if (startDay != null && endDay != null && endDay.isBefore(startDay)) {
      return AiToolExecutionOutcome(
        result: _err(call, 'end_date 不能早于 start_date'),
      );
    }

    final controller =
        ref.read(scheduleControllerProvider).value ??
        await ref.read(scheduleControllerProvider.future);
    if (controller == null || !ref.mounted) {
      return AiToolExecutionOutcome(result: _err(call, '日程服务暂不可用'));
    }
    if (!controller.loaded) {
      await controller.load();
    }
    if (!ref.mounted) return AiToolExecutionOutcome(result: _err(call, '已取消'));

    final today = scheduleDay(_now());
    final items = <Map<String, dynamic>>[];

    if (startDay == null && endDay == null) {
      // 未指定日期区间：先列今日及逾期项，再补充未来待办任务。
      final seenKeys = <String>{};
      for (final occ in controller.data.occurrences(
        today,
        includeOverdue: true,
      )) {
        if (!includeCompleted && occ.done) continue;
        if (category != null &&
            category.isNotEmpty &&
            occ.task.category != category) {
          continue;
        }
        seenKeys.add('${occ.task.id}|${dayText(occ.date)}');
        items.add(_scheduleOccurrenceJson(occ));
      }
      final upcoming = <ScheduleOccurrence>[
        for (final task in controller.data.tasks)
          if (task.date case final date? when date.isAfter(today))
            (task: task, date: date, overdueDays: 0),
      ]..sort((a, b) => a.date.compareTo(b.date));
      for (final occurrence in upcoming) {
        final task = occurrence.task;
        if (!includeCompleted && occurrence.done) continue;
        if (category != null &&
            category.isNotEmpty &&
            task.category != category) {
          continue;
        }
        final key = '${task.id}|${dayText(occurrence.date)}';
        if (seenKeys.add(key)) {
          items.add(_scheduleOccurrenceJson(occurrence));
        }
      }
    } else {
      final rangeStart = startDay ?? endDay!;
      final rangeEnd = endDay ?? startDay!.add(const Duration(days: 6));
      final totalDays = rangeEnd.difference(rangeStart).inDays.clamp(0, 90);
      for (var offset = 0; offset <= totalDays; offset++) {
        final day = rangeStart.add(Duration(days: offset));
        final includeOverdue = day == today;
        for (final occ in controller.data.occurrences(
          day,
          includeOverdue: includeOverdue,
        )) {
          if (!includeCompleted && occ.done) continue;
          if (category != null &&
              category.isNotEmpty &&
              occ.task.category != category) {
            continue;
          }
          items.add(_scheduleOccurrenceJson(occ));
        }
      }
    }

    final truncated = items.length > _maxSchedulesOutput;
    final capped = items.take(_maxSchedulesOutput).toList(growable: false);
    if (!identical(ref.read(scheduleControllerProvider).value, controller)) {
      throw const SchoolRequestCancelled();
    }

    return AiToolExecutionOutcome(
      result: _ok(call, {
        'status': 'ok',
        'totalCount': items.length,
        'truncated': truncated,
        if (analysisScopes.contains(AiHarnessCardKind.schedules))
          'tasks': [
            for (final item in capped)
              {
                'title': item['title'],
                'date': item['date'],
                'time': item['time'],
                'category': item['category'],
                'done': item['done'],
              },
          ],
      }),
      cards: [
        AiHarnessCard(
          cardId: _nextId('harness-schedules'),
          kind: AiHarnessCardKind.schedules,
          accountScope: controller.owner.storageAccount,
          fetchedAt: _now(),
          rows: [
            for (final task in capped)
              [task['title'], task['date'], ?task['time']].join(' · '),
          ],
        ),
      ],
    );
  }

  Map<String, dynamic> _scheduleOccurrenceJson(ScheduleOccurrence occ) {
    final task = occ.task;
    return {
      'id': task.id,
      'title': task.title,
      'date': dayText(occ.date),
      'time': task.time,
      'quadrant': task.quadrant.name,
      'category': task.category,
      if (task.courseName.isNotEmpty) 'courseName': task.courseName,
      if (task.note.isNotEmpty) 'note': task.note,
      'done': occ.done,
      'overdueDays': occ.overdueDays,
      'reminderMinutes': task.reminderMinutes,
      if (task.repeat != null) 'repeat': task.repeat!.kind.name,
    };
  }

  // 3. list_homeworks
  Future<AiToolExecutionOutcome> _listHomeworks(
    AiToolCall call,
    Map<String, dynamic> args,
  ) async {
    final statusFilter = (_asString(args['status']) ?? 'pending').toLowerCase();
    final withinDays = _asInt(args['within_days']);
    final nowWall = schoolWallTime(_now());

    final driverConfigs = ref.read(activeHomeworkDriverConfigsProvider);
    final sessions = ref.read(homeworkEnabledSessionsProvider);
    final lastSync = {
      for (final session in sessions) session: session.syncedAt,
    };
    await Future.wait([
      for (final session in sessions)
        if (session.isLoggedIn && !session.loading) session.refresh(),
    ]);
    if (!ref.mounted ||
        !sessions.every(ref.read(homeworkEnabledSessionsProvider).contains)) {
      throw const SchoolRequestCancelled();
    }
    final syncTimes = [
      for (final session in sessions)
        if (!session.needLogin && session.syncedAt > 0) session.syncedAt,
    ]..sort();
    final platformSummaries = <Map<String, dynamic>>[
      for (final s in sessions)
        {
          'platformId': s.manifest.id,
          'platformName': s.manifest.name,
          'loggedIn': s.isLoggedIn,
          'needLogin': s.needLogin,
          'loaded': s.loaded,
        },
    ];

    if (sessions.isEmpty) {
      return AiToolExecutionOutcome(
        result: _ok(call, {
          'hasEnabledHomeworkPlugin': !driverConfigs.isEmpty,
          'platforms': platformSummaries,
          'totalCount': 0,
          'tasks': const [],
          'message': driverConfigs.isEmpty
              ? '当前未安装或未启用任何作业源插件，请前往「设置 → 插件」导入或开启超星/传智等作业插件。'
              : '当前暂无可用作业平台会话。',
        }),
      );
    }

    final collected =
        <
          ({
            HomeworkPlatformSession session,
            UnifiedHomeworkCourse course,
            UnifiedHomeworkTask task,
          })
        >[];

    for (final session in sessions) {
      if (session.needLogin) continue;
      for (final course in session.courses) {
        for (final task in course.tasks) {
          final matchesStatus = switch (statusFilter) {
            'all' => true,
            'done' => task.isDone,
            'expired' => task.status == HomeworkTaskStatus.expired,
            _ => task.isPending,
          };
          if (!matchesStatus) continue;
          if (withinDays != null && withinDays >= 0) {
            final dl = task.deadline;
            if (dl == null ||
                dl.isBefore(nowWall) ||
                dl.isAfter(nowWall.add(Duration(days: withinDays)))) {
              continue;
            }
          }
          collected.add((session: session, course: course, task: task));
        }
      }
    }

    collected.sort((a, b) {
      final dlCmp = compareDeadline(a.task.deadline, b.task.deadline);
      if (dlCmp != 0) return dlCmp;
      final courseCmp = a.course.title.compareTo(b.course.title);
      return courseCmp != 0 ? courseCmp : a.task.title.compareTo(b.task.title);
    });

    final truncated = collected.length > _maxHomeworksOutput;
    final capped = collected.take(_maxHomeworksOutput).toList(growable: false);

    return AiToolExecutionOutcome(
      result: _ok(call, {
        'hasEnabledHomeworkPlugin':
            !driverConfigs.isEmpty || sessions.isNotEmpty,
        'platforms': platformSummaries,
        'fetchedAt': syncTimes.firstOrNull,
        'fromCache': sessions.any(
          (session) =>
              session.syncedAt > 0 && lastSync[session] == session.syncedAt,
        ),
        'statusFilter': statusFilter,
        'totalCount': collected.length,
        'truncated': truncated,
        'tasks': [
          for (final item in capped)
            {
              'platformName': item.session.manifest.name,
              'platformId': item.session.manifest.id,
              'courseId': item.task.courseId,
              'taskId': item.task.taskId,
              'deadlineWall': item.task.deadline?.toIso8601String(),
              'courseName': item.course.title,
              'title': item.task.title,
              'kind': item.task.kind.name,
              'status': item.task.status.name,
              if (item.task.statusLabel.isNotEmpty)
                'statusLabel': item.task.statusLabel,
              'deadline': item.task.deadline != null
                  ? _formatWallDateTime(item.task.deadline!)
                  : item.task.deadlineText,
              'isDueSoon48h': item.task.isDueSoon(nowWall),
              if (item.task.scoreText.isNotEmpty)
                'scoreText': item.task.scoreText,
            },
        ],
      }),
    );
  }

  Future<AiToolExecutionOutcome> _getAcademicData(
    AiToolCall call,
    Map<String, dynamic> args, {
    CancelToken? cancelToken,
  }) async {
    final schoolData = AiHarnessSchoolData(ref, now: _now);
    final grades = call.name == 'get_grades';
    final app = await ref.read(appControllerProvider.future);
    final accountScope = app.state.account;
    final generation = app.featureGeneration;
    final snapshot = grades
        ? await schoolData.grades(
            semester: _asString(args['semester']) ?? '',
            currentTermOnly: currentGradeTermOnly,
            includeSemesters: !currentGradeTermOnly,
            keyword: _asString(args['keyword']) ?? '',
            cancelToken: cancelToken,
          )
        : await schoolData.account(cancelToken: cancelToken);
    if (!ref.mounted ||
        app.accountTransitioning ||
        app.featureGeneration != generation ||
        app.state.account != accountScope ||
        !identical(ref.read(appControllerProvider).value, app)) {
      throw const SchoolRequestCancelled();
    }
    final kind = grades ? AiHarnessCardKind.grades : AiHarnessCardKind.account;
    final share = analysisScopes.contains(kind);
    return AiToolExecutionOutcome(
      result: _ok(call, {
        'status': snapshot.status.name,
        'fromCache': snapshot.fromCache,
        if (grades && !share)
          'summary': {
            for (final key in ['averageGpa', 'semesterFilter', 'totalCount'])
              if (snapshot.data.containsKey(key)) key: snapshot.data[key],
          },
        if (share)
          'data': {
            for (final entry in snapshot.data.entries)
              if (!const {
                'name',
                'account',
                'semesters',
                'allGrades',
                'trend',
              }.contains(entry.key))
                entry.key: entry.value,
          },
      }),
      cards: [
        AiHarnessCard(
          cardId: _nextId('harness-academic'),
          kind: kind,
          rows: snapshot.rows,
          data: grades ? freezeAiPayload(snapshot.data) : const {},
          fetchedAt: snapshot.fetchedAt,
          stale: snapshot.fromCache,
          accountScope: accountScope,
        ),
      ],
    );
  }

  // 5. get_execution_plan
  Future<AiToolExecutionOutcome> _getExecutionPlan(
    AiToolCall call,
    Map<String, dynamic> args, {
    CancelToken? cancelToken,
  }) async {
    final semester = _asString(args['semester']) ?? '';
    final keyword = _asString(args['keyword']) ?? '';

    final app = await ref.read(appControllerProvider.future);
    if (!ref.mounted) return AiToolExecutionOutcome(result: _err(call, '已取消'));

    if (!app.state.authenticated || app.state.account.trim().isEmpty) {
      return AiToolExecutionOutcome(
        result: _ok(call, {
          'authenticated': false,
          'message': '当前尚未登录教务系统，请先登录教务后再查询培养方案。',
        }),
      );
    }

    const path = '/student/executionPlan';
    final params = {'semester': semester};

    try {
      final response = await app.requestFeature(
        path,
        params,
        validate: executionCourses,
        allowFallback: true,
        cancelToken: cancelToken,
      );
      if (!ref.mounted) {
        return AiToolExecutionOutcome(result: _err(call, '已取消'));
      }

      final parsed = executionCourses(response.body);
      final filtered = searchExecution(parsed, keyword);
      final truncated = filtered.length > _maxPlanOutput;
      final capped = filtered.take(_maxPlanOutput).toList(growable: false);

      return AiToolExecutionOutcome(
        result: _ok(call, {
          'authenticated': true,
          'fromCache': response.meta.cachedAt > 0,
          'cachedAt': response.meta.cachedAt,
          'semesterFilter': semester,
          'totalCount': filtered.length,
          'truncated': truncated,
          'courses': [
            for (final c in capped)
              {
                'name': c.name,
                'code': c.code,
                'credit': c.credit,
                'hours': c.hours,
                'evaluation': c.evaluation,
                'examination': c.examination,
                'attribute': c.attribute,
                'department': c.department,
              },
          ],
        }),
      );
    } on SchoolAuthenticationException {
      return AiToolExecutionOutcome(
        result: _ok(call, {
          'authenticated': false,
          'message': '教务登录会话已过期，请重新登录教务后再查询培养方案。',
        }),
      );
    } on SchoolRequestCancelled {
      rethrow;
    } on Object catch (error) {
      return AiToolExecutionOutcome(result: _err(call, '读取培养方案失败：$error'));
    }
  }

  // 6. list_campus_notices
  Future<AiToolExecutionOutcome> _listCampusNotices(
    AiToolCall call,
    Map<String, dynamic> args, {
    CancelToken? cancelToken,
  }) async {
    final keyword = (_asString(args['keyword']) ?? '').toLowerCase();
    final rawCategory = (_asString(args['category']) ?? 'unread').toLowerCase();
    final category = rawCategory == 'read'
        ? NoticeCategory.read
        : NoticeCategory.unread;
    final limit = (_asInt(args['limit']) ?? 10).clamp(1, 20);

    final app = await ref.read(appControllerProvider.future);
    if (!ref.mounted) return AiToolExecutionOutcome(result: _err(call, '已取消'));

    if (!app.state.authenticated || app.state.account.trim().isEmpty) {
      return AiToolExecutionOutcome(
        result: _ok(call, {
          'authenticated': false,
          'message': '当前尚未登录教务系统，请先登录教务后再查看校园通知。',
        }),
      );
    }

    try {
      final response = await app.requestFeature(
        '/noticeList',
        {'msgType': category.value},
        validate: parseNotices,
        allowFallback: true,
        cancelToken: cancelToken,
      );
      if (!ref.mounted) {
        return AiToolExecutionOutcome(result: _err(call, '已取消'));
      }

      final notices = parseNotices(response.body);
      final items = <Map<String, dynamic>>[];
      for (final notice in notices) {
        final plain = noticeBodyText(notice.bodyHtml);
        if (keyword.isNotEmpty &&
            !notice.title.toLowerCase().contains(keyword) &&
            !plain.toLowerCase().contains(keyword)) {
          continue;
        }
        final summary = plain.length > 240
            ? '${plain.substring(0, 240)}…'
            : plain;
        items.add({
          'title': notice.title,
          'time': notice.time,
          'summary': summary,
        });
        if (items.length >= limit) break;
      }

      return AiToolExecutionOutcome(
        result: _ok(call, {
          'authenticated': true,
          'fromCache': response.meta.cachedAt > 0,
          'cachedAt': response.meta.cachedAt,
          'category': category.name,
          'count': items.length,
          'notices': items,
        }),
      );
    } on SchoolAuthenticationException {
      return AiToolExecutionOutcome(
        result: _ok(call, {
          'authenticated': false,
          'message': '教务登录会话已过期，请重新登录教务后再查看校园通知。',
        }),
      );
    } on SchoolRequestCancelled {
      rethrow;
    } on Object catch (error) {
      return AiToolExecutionOutcome(result: _err(call, '读取校园通知失败：$error'));
    }
  }

  // 7. query_empty_classrooms
  Future<AiToolExecutionOutcome> _queryEmptyClassrooms(
    AiToolCall call,
    Map<String, dynamic> args, {
    CancelToken? cancelToken,
  }) async {
    final scope = _asString(args['scope']);
    final now = _now();
    final today = WeekDate.today(now).date;
    final rawDate = scope == 'today' || scope == 'next'
        ? today
        : _asString(args['date']);
    final buildingKeyword = _asString(args['building']) ?? '';
    final rawQuickMode = _normalizeQuickMode(_asString(args['quick_mode']));
    final rawPeriods = args['periods'];

    WeekDate queryDate;
    if (rawDate != null && rawDate.isNotEmpty) {
      try {
        queryDate = WeekDate.parse(rawDate);
      } on FormatException {
        return AiToolExecutionOutcome(
          result: _err(call, 'date 格式非法，请使用 yyyy-MM-dd（当前：$rawDate）'),
        );
      }
    } else {
      queryDate = WeekDate.today(_now());
    }

    final app = await ref.read(appControllerProvider.future);
    if (!ref.mounted) return AiToolExecutionOutcome(result: _err(call, '已取消'));

    if (!app.state.authenticated || app.state.account.trim().isEmpty) {
      return AiToolExecutionOutcome(
        result: _ok(call, {
          'authenticated': false,
          'message': '当前尚未登录教务系统，请先登录教务后再查询空闲教室。',
        }),
      );
    }

    final repo = ClassroomRepository(app);
    try {
      final nodesInfo = await repo.nodes(cancelToken: cancelToken);
      if (!ref.mounted) {
        return AiToolExecutionOutcome(result: _err(call, '已取消'));
      }
      if (nodesInfo.nodes.isEmpty) {
        return AiToolExecutionOutcome(
          result: _err(call, '未获取到教学节次信息，暂时无法查询空闲教室。'),
        );
      }

      WeekDate? endDate;
      try {
        endDate = await repo.endDate(cancelToken: cancelToken);
      } on SchoolRequestCancelled {
        rethrow;
      } on Object {
        // 截止日期读取失败时不阻断查询。
      }
      if (!ref.mounted) {
        return AiToolExecutionOutcome(result: _err(call, '已取消'));
      }

      if (endDate != null && queryDate.compareTo(endDate) > 0) {
        return AiToolExecutionOutcome(
          result: _err(
            call,
            '查询日期 ${queryDate.date} 超出本学期可查截止日期 ${endDate.date}',
          ),
        );
      }

      final buildings = await repo.buildings('', cancelToken: cancelToken);
      if (!ref.mounted) {
        return AiToolExecutionOutcome(result: _err(call, '已取消'));
      }

      var buildingChoice = ClassroomChoice.all;
      if (buildingKeyword.isNotEmpty) {
        final lower = buildingKeyword.toLowerCase();
        final exact = buildings.where((b) => b.label.toLowerCase() == lower);
        if (exact.length == 1) {
          buildingChoice = exact.first;
        } else {
          final partial = buildings.where(
            (b) => b.label.toLowerCase().contains(lower),
          );
          if (partial.length == 1) {
            buildingChoice = partial.first;
          }
        }
      }

      String? quickMode;
      late final int startPeriod;
      late final int endPeriod;

      final requestedPeriods = <int>[
        if (rawPeriods is List)
          for (final item in rawPeriods) ?_asInt(item),
      ]..sort();

      if (rawQuickMode != null) {
        quickMode = rawQuickMode;
        final range = classroomQuickModes[rawQuickMode]!;
        final available = nodesInfo.nodes
            .where((n) => n >= range.start && n <= range.end)
            .toList();
        startPeriod = available.isNotEmpty ? available.first : range.start;
        endPeriod = available.isNotEmpty
            ? available.last
            : range.end.clamp(startPeriod, 99);
      } else if (requestedPeriods.isNotEmpty) {
        startPeriod = requestedPeriods.first;
        endPeriod = requestedPeriods.last;
        if (startPeriod < 1 || endPeriod < startPeriod || endPeriod > 99) {
          return AiToolExecutionOutcome(
            result: _err(call, '节次范围无效（合法节次：${nodesInfo.nodes.join(', ')}）'),
          );
        }
      } else {
        startPeriod = nodesInfo.nodes.first;
        endPeriod = nodesInfo.nodes.length >= 2
            ? nodesInfo.nodes[1]
            : nodesInfo.nodes.first;
      }

      final snapshot = ClassroomQuerySnapshot(
        date: queryDate,
        start: startPeriod,
        end: endPeriod,
        building: buildingChoice,
        quickMode: quickMode,
      );

      final rawRooms = await repo.idleRooms(snapshot, cancelToken: cancelToken);
      if (!ref.mounted) {
        return AiToolExecutionOutcome(result: _err(call, '已取消'));
      }

      final filteredRooms = buildingKeyword.isEmpty
          ? rawRooms
          : filterAvailableClassrooms(rawRooms, buildingKeyword);
      final truncated = filteredRooms.length > _maxClassroomsOutput;
      final capped = filteredRooms
          .take(_maxClassroomsOutput)
          .toList(growable: false);

      return AiToolExecutionOutcome(
        result: _ok(call, {
          'authenticated': true,
          'date': queryDate.date,
          'quickMode': ?quickMode,
          'startPeriod': startPeriod,
          'endPeriod': endPeriod,
          if (buildingKeyword.isNotEmpty) 'buildingFilter': buildingKeyword,
          'availableBuildings': [for (final b in buildings) b.label],
          'totalCount': filteredRooms.length,
          'truncated': truncated,
          'rooms': [
            for (final r in capped)
              {
                'name': r.name,
                'number': r.number,
                'building': r.building,
                if (r.campus.isNotEmpty) 'campus': r.campus,
                'capacity': r.capacity,
                if (r.examCapacity.isNotEmpty) 'examCapacity': r.examCapacity,
              },
          ],
        }),
      );
    } on SchoolAuthenticationException {
      return AiToolExecutionOutcome(
        result: _ok(call, {
          'authenticated': false,
          'message': '教务登录会话已过期，请重新登录教务后再查询空闲教室。',
        }),
      );
    } on SchoolRequestCancelled {
      rethrow;
    } on Object catch (error) {
      return AiToolExecutionOutcome(result: _err(call, '查询空闲教室失败：$error'));
    }
  }

  // 8. propose_create_schedules
  Future<AiToolExecutionOutcome> _proposeCreateSchedules(
    AiToolCall call,
    Map<String, dynamic> args,
  ) async {
    final rawTasks = args['tasks'];
    if (rawTasks is! List || rawTasks.isEmpty || rawTasks.length > 20) {
      return AiToolExecutionOutcome(result: _err(call, 'tasks 必须为非空数组'));
    }

    final defaultDay = dayText(scheduleDay(_now()));
    final items = <AiScheduleProposalItem>[];

    for (var i = 0; i < rawTasks.length; i++) {
      final raw = rawTasks[i];
      if (raw is! Map) {
        return AiToolExecutionOutcome(result: _err(call, '每条日程必须是对象'));
      }
      final map = raw is Map<String, dynamic>
          ? raw
          : Map<String, dynamic>.from(raw);
      final rawTitle = (_asString(map['title']) ?? '').trim();
      if (rawTitle.isEmpty) {
        return AiToolExecutionOutcome(result: _err(call, '缺少日程标题'));
      }
      final title = rawTitle.length > 60 ? rawTitle.substring(0, 60) : rawTitle;

      var resolvedDate = defaultDay;
      final rawDate = _asString(map['date']);
      if (rawDate != null && rawDate.isNotEmpty) {
        try {
          resolvedDate = dayText(parseDay(rawDate));
        } on FormatException {
          return AiToolExecutionOutcome(
            result: _err(call, '日程日期必须为有效的 yyyy-MM-dd'),
          );
        }
      }

      final resolvedTime = _normalizeHhmm(_asString(map['time']));
      final quadrant = _parseQuadrant(_asString(map['quadrant']));
      final rawCategory = (_asString(map['category']) ?? '').trim();
      final category = rawCategory.isEmpty ? '其他' : rawCategory;
      final courseName = (_asString(map['courseName']) ?? '').trim();
      final note = (_asString(map['note']) ?? '').trim();

      int? reminderMinutes;
      if (map.containsKey('reminderMinutes')) {
        final rawMin = map['reminderMinutes'];
        if (rawMin != null) {
          final parsedMin = _asInt(rawMin);
          if (parsedMin != null) {
            reminderMinutes = parsedMin.clamp(0, 1440);
          }
        }
      } else {
        reminderMinutes = 0;
      }

      items.add(
        AiScheduleProposalItem(
          id: _nextId('draft-$i'),
          title: title,
          date: resolvedDate,
          time: resolvedTime,
          quadrant: quadrant,
          category: category,
          courseName: courseName,
          reminderMinutes: reminderMinutes,
          note: note,
        ),
      );
    }

    final controller =
        ref.read(scheduleControllerProvider).value ??
        await ref.read(scheduleControllerProvider.future);
    if (!ref.mounted ||
        controller == null ||
        (expectedScheduleAccount != null &&
            controller.owner.storageAccount != expectedScheduleAccount)) {
      return AiToolExecutionOutcome(result: _err(call, '日程服务暂不可用'));
    }
    final card = AiScheduleCreateProposalCard(
      cardId: _nextId('card-create'),
      scheduleOwnerKey: scheduleReminderOwnerKey(controller.owner),
      tasks: items,
    );

    return AiToolExecutionOutcome(
      result: _ok(call, {
        'status': 'proposal_created',
        'cardId': card.cardId,
        'count': items.length,
        'message': '已生成日程创建确认卡片，等待用户在界面确认后写入日程本。',
      }),
      cards: [card],
    );
  }

  // 9. propose_update_schedule
  Future<AiToolExecutionOutcome> _proposeUpdateSchedule(
    AiToolCall call,
    Map<String, dynamic> args,
  ) async {
    final rawAction = (_asString(args['action']) ?? '').toLowerCase();
    if (!const {'complete', 'reschedule', 'delete'}.contains(rawAction)) {
      return AiToolExecutionOutcome(
        result: _err(call, 'action 必须为 complete、reschedule 或 delete'),
      );
    }
    final action = AiScheduleMutationAction.fromWire(rawAction);
    final taskId = _asString(args['task_id']) ?? '';
    final keyword = _asString(args['title_keyword']) ?? '';

    if (taskId.isEmpty && keyword.isEmpty) {
      return AiToolExecutionOutcome(
        result: _err(call, '必须提供 task_id 或 title_keyword 以定位目标日程'),
      );
    }

    final controller =
        ref.read(scheduleControllerProvider).value ??
        await ref.read(scheduleControllerProvider.future);
    if (controller == null ||
        !ref.mounted ||
        (expectedScheduleAccount != null &&
            controller.owner.storageAccount != expectedScheduleAccount)) {
      return AiToolExecutionOutcome(result: _err(call, '日程服务暂不可用'));
    }
    if (!controller.loaded) {
      await controller.load();
    }
    if (!ref.mounted) return AiToolExecutionOutcome(result: _err(call, '已取消'));

    final tasks = controller.data.tasks;
    ScheduleTask? matched;

    if (taskId.isNotEmpty) {
      for (final task in tasks) {
        if (task.id == taskId) {
          matched = task;
          break;
        }
      }
    } else {
      final lower = keyword.toLowerCase();
      final exact = tasks
          .where((t) => t.title.trim().toLowerCase() == lower)
          .toList();
      if (exact.length == 1) {
        matched = exact.first;
      } else {
        final candidates = tasks
            .where((t) => t.title.toLowerCase().contains(lower))
            .toList();
        if (candidates.length == 1) {
          matched = candidates.first;
        } else if (candidates.length > 1) {
          final pendingOnly = candidates.where((t) => !t.done).toList();
          if (pendingOnly.length == 1) {
            matched = pendingOnly.first;
          } else {
            return AiToolExecutionOutcome(
              result: _ok(call, {
                'status': 'ambiguous',
                'message': '匹配到多条日程，已在本机展示，请让用户明确标题。',
              }),
              cards: [
                AiHarnessCard(
                  cardId: _nextId('harness-schedule-matches'),
                  kind: AiHarnessCardKind.schedules,
                  accountScope: controller.owner.storageAccount,
                  fetchedAt: _now(),
                  rows: [
                    for (final task in candidates.take(8))
                      [
                        task.title,
                        if (task.date case final date?) dayText(date),
                        ?task.time,
                      ].join(' · '),
                  ],
                ),
              ],
            );
          }
        }
      }
    }

    if (matched == null) {
      return AiToolExecutionOutcome(
        result: _ok(call, {
          'status': 'not_found',
          'message': '未在当前日程本中找到匹配的日程任务。',
        }),
      );
    }

    String? targetDate;
    String? targetTime;
    if (action == AiScheduleMutationAction.reschedule) {
      final rawNewDate = _asString(args['new_date']);
      final rawNewTime = _asString(args['new_time']);
      if (rawNewDate != null && rawNewDate.isNotEmpty) {
        try {
          targetDate = dayText(parseDay(rawNewDate));
        } on FormatException {
          return AiToolExecutionOutcome(
            result: _err(call, 'new_date 必须为 yyyy-MM-dd（当前：$rawNewDate）'),
          );
        }
      }
      if (rawNewTime != null && rawNewTime.isNotEmpty) {
        targetTime = _normalizeHhmm(rawNewTime);
        if (targetTime == null) {
          return AiToolExecutionOutcome(
            result: _err(call, 'new_time 必须为 HH:mm（当前：$rawNewTime）'),
          );
        }
      }
      if (targetDate == null && targetTime == null) {
        return AiToolExecutionOutcome(
          result: _err(call, 'reschedule 操作必须至少提供合法的 new_date 或 new_time'),
        );
      }
    }

    final card = AiScheduleMutationProposalCard(
      scheduleOwnerKey: scheduleReminderOwnerKey(controller.owner),
      cardId: _nextId('card-mutate'),
      action: action,
      taskId: matched.id,
      taskTitle: matched.title,
      targetDate: targetDate,
      targetTime: targetTime,
    );

    return AiToolExecutionOutcome(
      result: _ok(call, {
        'status': 'proposal_created',
        'cardId': card.cardId,
        'action': action.name,
        'taskId': matched.id,
        'taskTitle': matched.title,
        'targetDate': ?targetDate,
        'targetTime': ?targetTime,
        'message': '已生成日程变更确认卡片，等待用户在界面点击确认执行。',
      }),
      cards: [card],
    );
  }

  // 10. save_user_memory
  Future<AiToolExecutionOutcome> _saveUserMemory(
    AiToolCall call,
    Map<String, dynamic> args,
  ) async {
    final rawContent = (_asString(args['content']) ?? '').trim();
    if (rawContent.isEmpty) {
      return AiToolExecutionOutcome(result: _err(call, '记忆内容 content 不能为空'));
    }
    final content = rawContent.length > 200
        ? rawContent.substring(0, 200)
        : rawContent;
    final category = AiMemoryCategory.fromWire(_asString(args['category']));

    final write = onWriteMemory;
    final id = _asString(args['memory_id'])?.trim();
    final core = args['core'];
    final reason = _asString(args['reason'])?.trim();
    if (write == null) {
      final saved = await onSaveMemory(content, category);
      return AiToolExecutionOutcome(
        result: _ok(call, {
          'status': 'saved',
          'memory_id': saved.id,
          'revision': saved.revision,
        }),
      );
    }
    final result = await write(
      content,
      category,
      id,
      core is bool ? core : null,
      reason == null || reason.isEmpty ? null : reason,
    );
    final saved = result.item;
    if (saved == null) {
      return AiToolExecutionOutcome(
        result: _err(
          call,
          switch (result.failure) {
            AiMemoryWriteFailure.sensitive => '敏感信息不得写入长期记忆',
            AiMemoryWriteFailure.tooLong => '记忆内容过长',
            AiMemoryWriteFailure.revisionConflict => '记忆已被更新，请重新读取后再写入',
            AiMemoryWriteFailure.forbidden => '无权修改该人格的私有记忆',
            AiMemoryWriteFailure.budgetExceeded => '常驻预算已满，请在同批次替换或合并旧条目',
            AiMemoryWriteFailure.notFound => '没有找到可更新的记忆',
            _ => '记忆不符合写入条件',
          },
          extra: result.budget == null
              ? null
              : {'budget': result.budget!.toJson()},
        ),
      );
    }
    return AiToolExecutionOutcome(
      result: _ok(call, {
        'status': 'saved',
        'memory_id': saved.id,
        'revision': saved.revision,
        'category': saved.category.name,
        'scope': saved.scope.wireValue,
        'updated_existing': result.updatedExisting,
      }),
    );
  }

  Future<AiToolExecutionOutcome> _recallUserMemory(
    AiToolCall call,
    Map<String, dynamic> args,
  ) async {
    final query = _asString(args['query'])?.trim();
    final search = recallMemory;
    if (query == null ||
        query.length < 2 ||
        query.length > 80 ||
        search == null) {
      return AiToolExecutionOutcome(result: _err(call, '记忆查询不可用'));
    }
    final memories = await search(query);
    return AiToolExecutionOutcome(
      result: _ok(call, {
        'memories': [
          for (final item in memories)
            {
              'memory_id': item.id,
              'content': item.content,
              'category': item.category.name,
              'scope': item.scope.wireValue,
              'status': item.status.wireValue,
              'revision': item.revision,
              'core': item.isCore,
              if (item.isForgotten) 'forgotten': true,
            },
        ],
      }),
    );
  }

  Future<AiToolExecutionOutcome> _forgetUserMemory(
    AiToolCall call,
    Map<String, dynamic> args,
  ) async {
    final id = _asString(args['memory_id'])?.trim();
    final forget = onForgetMemory;
    final removed =
        id != null && id.isNotEmpty && forget != null && await forget(id);
    return AiToolExecutionOutcome(
      result: removed
          ? _ok(call, {'status': 'forgotten', 'note': '已删除这条长期记忆，原始聊天仍保留'})
          : _err(call, '没有可删除的记忆或用户未明确要求忘记'),
    );
  }

  Future<AiToolExecutionOutcome> _reviseSoul(
    AiToolCall call,
    Map<String, dynamic> args,
  ) async {
    final oldText = args['old_text'];
    final newText = args['new_text'];
    final revise = onReviseSoul;
    final changed =
        oldText is String &&
        newText is String &&
        oldText.length <= 2000 &&
        newText.length <= 1000 &&
        revise != null &&
        await revise(oldText, newText);
    return AiToolExecutionOutcome(
      result: changed
          ? _ok(call, {'status': 'updated'})
          : _err(call, '没有可唯一定位的人格片段或改动无效'),
    );
  }

  Future<AiToolExecutionOutcome> _searchChatHistory(
    AiToolCall call,
    Map<String, dynamic> args,
  ) async {
    final query = _asString(args['query']);
    final search = searchChatHistory;
    if (query == null ||
        query.trim().length < 2 ||
        query.length > 80 ||
        search == null) {
      return AiToolExecutionOutcome(result: _err(call, '历史搜索不可用'));
    }
    final rows = await search(query);
    return AiToolExecutionOutcome(
      result: _ok(call, {'matches': rows}),
      cards: [
        if (rows.isNotEmpty)
          AiHarnessCard(
            cardId: _nextId('harness-history'),
            kind: AiHarnessCardKind.history,
            rows: rows,
          ),
      ],
    );
  }

  AiToolExecutionOutcome _readMemoryDocument(
    AiToolCall call,
    Map<String, dynamic> args,
  ) {
    final document = args['document'];
    final reader = readMemoryDocument;
    if (reader == null ||
        document is! String ||
        !const {'SOUL', 'MEM'}.contains(document)) {
      return AiToolExecutionOutcome(result: _err(call, '文档不可用'));
    }
    return AiToolExecutionOutcome(
      result: _ok(call, {'document': document, 'content': reader(document)}),
    );
  }

  // 11. control_app_setting
  Future<AiToolExecutionOutcome> _controlAppSetting(
    AiToolCall call,
    Map<String, dynamic> args,
  ) async {
    final action = (_asString(args['action']) ?? '').trim();
    final value = (_asString(args['value']) ?? '').trim();

    AiClientControlCard cardFor(String summary, bool succeeded) =>
        AiClientControlCard(
          cardId: _nextId('card-ctrl'),
          actionName: action,
          summary: summary,
          succeeded: succeeded,
        );

    Future<bool> confirm(
      String setting,
      String target, {
      bool highRisk = false,
    }) async {
      final callback = approveSetting;
      if (callback == null) return false;
      final allowed = await callback(
        _l10n.aiHarnessSetPreference(setting, target),
        highRisk: highRisk,
      );
      return allowed && ref.mounted;
    }

    AiToolExecutionOutcome notApproved() =>
        AiToolExecutionOutcome(result: _err(call, _l10n.aiHarnessReject));

    switch (action) {
      case 'refresh_timetable':
        final app = await ref.read(appControllerProvider.future);
        if (!ref.mounted) {
          return AiToolExecutionOutcome(result: _err(call, '已取消'));
        }
        if (app.state.restoring || app.accountTransitioning) {
          final card = cardFor(
            _l10n.aiControlRefreshTimetableInitializing,
            false,
          );
          return AiToolExecutionOutcome(
            result: _ok(call, {'succeeded': false, 'summary': card.summary}),
            cards: [card],
          );
        }
        if (!app.state.authenticated && !app.state.credentialsSaved) {
          final card = cardFor(_l10n.aiControlRefreshTimetableNeedLogin, false);
          return AiToolExecutionOutcome(
            result: _ok(call, {'succeeded': false, 'summary': card.summary}),
            cards: [card],
          );
        }
        unawaited(app.refresh(force: true));
        final card = cardFor(_l10n.aiControlRefreshTimetableStarted, true);
        return AiToolExecutionOutcome(
          result: _ok(call, {'succeeded': true, 'summary': card.summary}),
          cards: [card],
        );

      case 'refresh_homework':
        final sessions = ref.read(homeworkEnabledSessionsProvider);
        if (sessions.isEmpty) {
          final card = cardFor(_l10n.aiControlNoHomeworkPlugin, false);
          return AiToolExecutionOutcome(
            result: _ok(call, {'succeeded': false, 'summary': card.summary}),
            cards: [card],
          );
        }
        var triggered = 0;
        for (final session in sessions) {
          if (!session.needLogin) {
            triggered++;
            unawaited(session.refresh());
          }
        }
        if (triggered == 0) {
          final card = cardFor(_l10n.aiControlHomeworkNeedLogin, false);
          return AiToolExecutionOutcome(
            result: _ok(call, {'succeeded': false, 'summary': card.summary}),
            cards: [card],
          );
        }
        final card = cardFor(
          _l10n.aiControlRefreshHomeworkStarted(triggered),
          true,
        );
        return AiToolExecutionOutcome(
          result: _ok(call, {'succeeded': true, 'summary': card.summary}),
          cards: [card],
        );

      case 'set_theme_mode':
        final mode = switch (value.toLowerCase()) {
          'light' || '浅色' => ThemeMode.light,
          'dark' || '深色' => ThemeMode.dark,
          'system' || '跟随系统' => ThemeMode.system,
          _ => null,
        };
        if (mode == null) {
          final card = cardFor(_l10n.aiControlInvalidThemeMode(value), false);
          return AiToolExecutionOutcome(
            result: _ok(call, {'succeeded': false, 'summary': card.summary}),
            cards: [card],
          );
        }
        final label = switch (mode) {
          ThemeMode.light => _l10n.aiThemeModeLightLabel,
          ThemeMode.dark => _l10n.aiThemeModeDarkLabel,
          ThemeMode.system => _l10n.aiThemeModeSystemLabel,
        };
        if (!await confirm(_l10n.settingsAppearanceMode, label)) {
          return notApproved();
        }
        await ref
            .read(appearancePreferenceProvider.notifier)
            .updateSettings((s) => s.copyWith(mode: mode));
        final card = cardFor(_l10n.aiControlThemeModeChanged(label), true);
        return AiToolExecutionOutcome(
          result: _ok(call, {'succeeded': true, 'summary': card.summary}),
          cards: [card],
        );

      case 'set_pure_black':
        final flag = _parseBool(value);
        if (flag == null) {
          final card = cardFor(_l10n.aiControlInvalidBoolean(value), false);
          return AiToolExecutionOutcome(
            result: _ok(call, {'succeeded': false, 'summary': card.summary}),
            cards: [card],
          );
        }
        if (!await confirm(
          _l10n.settingsAppearancePureBlack,
          flag ? _l10n.aiHarnessSettingOn : _l10n.uiClose,
        )) {
          return notApproved();
        }
        await ref
            .read(appearancePreferenceProvider.notifier)
            .updateSettings((s) => s.copyWith(pureBlack: flag));
        final card = cardFor(
          flag
              ? _l10n.aiControlPureBlackEnabled
              : _l10n.aiControlPureBlackDisabled,
          true,
        );
        return AiToolExecutionOutcome(
          result: _ok(call, {'succeeded': true, 'summary': card.summary}),
          cards: [card],
        );

      case 'set_timetable_view':
        final view = switch (value.toLowerCase()) {
          'weekgrid' || 'week_grid' || '周网格' => TimetableView.weekGrid,
          'weektimeline' ||
          'week_timeline' ||
          '周时间线' ||
          '时间线' => TimetableView.weekTimeline,
          'day' || '日视图' => TimetableView.day,
          _ => null,
        };
        if (view == null) {
          final card = cardFor(
            _l10n.aiControlInvalidTimetableView(value),
            false,
          );
          return AiToolExecutionOutcome(
            result: _ok(call, {'succeeded': false, 'summary': card.summary}),
            cards: [card],
          );
        }
        final label = switch (view) {
          TimetableView.weekGrid => _l10n.aiTimetableViewWeekGridLabel,
          TimetableView.weekTimeline => _l10n.aiTimetableViewWeekTimelineLabel,
          TimetableView.day => _l10n.aiTimetableViewDayLabel,
        };
        if (!await confirm(_l10n.aiHarnessTimetableView, label)) {
          return notApproved();
        }
        await ref.read(timetableViewPreferenceProvider.notifier).select(view);
        final card = cardFor(_l10n.aiControlTimetableViewChanged(label), true);
        return AiToolExecutionOutcome(
          result: _ok(call, {'succeeded': true, 'summary': card.summary}),
          cards: [card],
        );

      case 'set_course_reminders':
        final flag = _parseBool(value);
        if (flag == null) {
          final card = cardFor(_l10n.aiControlInvalidBoolean(value), false);
          return AiToolExecutionOutcome(
            result: _ok(call, {'succeeded': false, 'summary': card.summary}),
            cards: [card],
          );
        }
        if (!await confirm(
          _l10n.reminderMasterSwitch,
          flag ? _l10n.aiHarnessSettingOn : _l10n.uiClose,
          highRisk: true,
        )) {
          return notApproved();
        }
        final current = await ref.read(reminderSettingsProvider.future);
        if (!ref.mounted) {
          return AiToolExecutionOutcome(result: _err(call, '已取消'));
        }
        final controller = await ref.read(reminderControllerProvider.future);
        if (!ref.mounted) {
          return AiToolExecutionOutcome(result: _err(call, '已取消'));
        }
        await controller.updateSettings(
          ReminderSettings(
            enabled: flag,
            nodesMinutes: current.nodesMinutes,
            liveUpdatesEnabled: current.liveUpdatesEnabled,
            hideLockScreenDetails: current.hideLockScreenDetails,
          ),
        );
        final card = cardFor(
          flag
              ? _l10n.aiControlCourseRemindersEnabled
              : _l10n.aiControlCourseRemindersDisabled,
          true,
        );
        return AiToolExecutionOutcome(
          result: _ok(call, {'succeeded': true, 'summary': card.summary}),
          cards: [card],
        );

      default:
        final card = cardFor(_l10n.aiControlUnsupportedAction(action), false);
        return AiToolExecutionOutcome(
          result: _err(call, card.summary),
          cards: [card],
        );
    }
  }

  // 12. open_app_destination
  AiToolExecutionOutcome _openAppDestination(
    AiToolCall call,
    Map<String, dynamic> args,
  ) {
    final target = AiDeepLinkTarget.tryFromWire(_asString(args['target']));
    if (target == null) {
      return AiToolExecutionOutcome(
        result: _err(call, '未知的页面目标 target：${args['target']}'),
      );
    }

    final week = _asInt(args['week']);
    final scope = _asString(args['scope']);
    final now = _now();
    final today = WeekDate.today(now).date;
    final rawDate = scope == 'today' || scope == 'next'
        ? today
        : _asString(args['date']);
    String? validDate;
    if (rawDate != null && rawDate.isNotEmpty) {
      try {
        validDate = dayText(parseDay(rawDate));
      } on FormatException {
        validDate = null;
      }
    }
    final building = _asString(args['building']);
    final startPeriod = _asInt(args['start_period']);
    final endPeriod = _asInt(args['end_period']);
    final reason = _asString(args['reason']);

    final defaultTitle = switch (target) {
      AiDeepLinkTarget.timetable => _l10n.aiDeepLinkTimetableTitle,
      AiDeepLinkTarget.schedule => _l10n.aiDeepLinkScheduleTitle,
      AiDeepLinkTarget.features => _l10n.aiDeepLinkFeaturesTitle,
      AiDeepLinkTarget.homework => _l10n.aiDeepLinkHomeworkTitle,
      AiDeepLinkTarget.profile => _l10n.aiDeepLinkProfileTitle,
      AiDeepLinkTarget.grades => _l10n.aiDeepLinkGradesTitle,
      AiDeepLinkTarget.executionPlan => _l10n.aiDeepLinkExecutionPlanTitle,
      AiDeepLinkTarget.notices => _l10n.aiDeepLinkNoticesTitle,
      AiDeepLinkTarget.classrooms => _l10n.aiDeepLinkClassroomsTitle,
      AiDeepLinkTarget.aiSettings => _l10n.aiDeepLinkAiSettingsTitle,
      AiDeepLinkTarget.plugins => _l10n.aiDeepLinkPluginsTitle,
      AiDeepLinkTarget.settings => _l10n.aiDeepLinkSettingsTitle,
      AiDeepLinkTarget.account => _l10n.aiDeepLinkAccountTitle,
      AiDeepLinkTarget.profileDetail => _l10n.aiDeepLinkProfileDetailTitle,
      AiDeepLinkTarget.appearance => _l10n.aiDeepLinkAppearanceTitle,
      AiDeepLinkTarget.reminders => _l10n.aiDeepLinkRemindersTitle,
      AiDeepLinkTarget.sync => _l10n.aiDeepLinkSyncTitle,
      AiDeepLinkTarget.about => _l10n.aiDeepLinkAboutTitle,
    };

    final defaultSubtitle = switch (target) {
      AiDeepLinkTarget.timetable =>
        week != null
            ? _l10n.aiDeepLinkTimetableWeekSubtitle(week)
            : _l10n.aiDeepLinkTimetableSubtitle,
      AiDeepLinkTarget.schedule => _l10n.aiDeepLinkScheduleSubtitle,
      AiDeepLinkTarget.features => _l10n.aiDeepLinkFeaturesSubtitle,
      AiDeepLinkTarget.homework => _l10n.aiDeepLinkHomeworkSubtitle,
      AiDeepLinkTarget.profile => _l10n.aiDeepLinkProfileSubtitle,
      AiDeepLinkTarget.grades => _l10n.aiDeepLinkGradesSubtitle,
      AiDeepLinkTarget.executionPlan => _l10n.aiDeepLinkExecutionPlanSubtitle,
      AiDeepLinkTarget.notices => _l10n.aiDeepLinkNoticesSubtitle,
      AiDeepLinkTarget.classrooms => _l10n.aiDeepLinkClassroomsSubtitle,
      AiDeepLinkTarget.aiSettings => _l10n.aiDeepLinkAiSettingsSubtitle,
      AiDeepLinkTarget.plugins => _l10n.aiDeepLinkPluginsSubtitle,
      _ => '',
    };

    final card = AiDeepLinkCard(
      cardId: _nextId('card-link'),
      target: target,
      title: defaultTitle,
      subtitle: (reason != null && reason.isNotEmpty)
          ? reason
          : defaultSubtitle,
      week: week,
      date: validDate,
      buildingKeyword: (building != null && building.isNotEmpty)
          ? building
          : null,
      startPeriod: startPeriod,
      endPeriod: endPeriod,
    );

    return AiToolExecutionOutcome(
      result: _ok(call, {
        'status': 'link_created',
        'cardId': card.cardId,
        'target': target.name,
      }),
      cards: [card],
    );
  }
}

String? _asString(Object? value) {
  if (value == null) return null;
  final s = '$value'.trim();
  return s.isEmpty ? null : s;
}

int? _asInt(Object? value) {
  if (value is int) return value;
  if (value is num && value.isFinite) return value.toInt();
  if (value is String) return int.tryParse(value.trim());
  return null;
}

bool? _parseBool(String raw) => switch (raw.trim().toLowerCase()) {
  'true' || '1' || 'on' || 'yes' || '开启' => true,
  'false' || '0' || 'off' || 'no' || '关闭' => false,
  _ => null,
};

String? _normalizeQuickMode(String? raw) {
  if (raw == null || raw.isEmpty) return null;
  return switch (raw.trim().toLowerCase()) {
    'm' || 'morning' || '上午' => 'M',
    'a' || 'afternoon' || '下午' => 'A',
    'e' || 'evening' || '晚上' => 'E',
    'allday' || 'all_day' || '全天' => 'allday',
    _ => null,
  };
}

String? _normalizeHhmm(String? raw) {
  if (raw == null) return null;
  final trimmed = raw.trim();
  if (trimmed.isEmpty || trimmed == 'null' || trimmed.contains('全天')) {
    return null;
  }
  final normalized = trimmed.replaceAll('：', ':').replaceAll('点', ':');
  final match = RegExp(r'^(\d{1,2}):(\d{1,2})').firstMatch(normalized);
  if (match == null) return null;
  final hour = int.tryParse(match.group(1)!);
  final minute = int.tryParse(match.group(2)!);
  if (hour == null ||
      minute == null ||
      hour < 0 ||
      hour > 23 ||
      minute < 0 ||
      minute > 59) {
    return null;
  }
  return '${hour.toString().padLeft(2, '0')}:${minute.toString().padLeft(2, '0')}';
}

Quadrant _parseQuadrant(String? raw) {
  final value = (raw ?? '').trim();
  if (value.isEmpty) return Quadrant.important;
  for (final q in Quadrant.values) {
    if (q.name.toLowerCase() == value.toLowerCase()) return q;
  }
  if (value == '1' || value == '一' || value == 'IMPORTANT_URGENT') {
    return Quadrant.importantUrgent;
  }
  if (value == '3' || value == '三' || value == 'URGENT' || value == '紧急不重要') {
    return Quadrant.urgent;
  }
  if (value == '4' || value == '四' || value == 'NEITHER') {
    return Quadrant.neither;
  }
  if (value.contains('不重要') && value.contains('不紧急')) {
    return Quadrant.neither;
  }
  if (!value.contains('不') && value.contains('紧急')) {
    return value.contains('重要') ? Quadrant.importantUrgent : Quadrant.urgent;
  }
  return Quadrant.important;
}

String _formatWallDateTime(DateTime time) {
  String two(int v) => v.toString().padLeft(2, '0');
  return '${time.year}-${two(time.month)}-${two(time.day)} '
      '${two(time.hour)}:${two(time.minute)}';
}

class _CoreCampusToolPlugin implements AiToolPlugin {
  const _CoreCampusToolPlugin(this._registry);

  final AiToolRegistry _registry;

  @override
  String get id => 'hatu.builtin.core_campus';

  @override
  bool isEnabled(Ref ref) => true;

  @override
  List<AiToolSpec> buildToolSpecs(Ref ref) => [
    for (final spec in AiToolRegistry.specs)
      if (switch (spec.name) {
        'search_chat_history' => _registry.searchChatHistory != null,
        'read_memory_document' => _registry.readMemoryDocument != null,
        'recall_user_memory' => _registry.recallMemory != null,
        'forget_user_memory' => _registry.onForgetMemory != null,
        'revise_assistant_soul' => _registry.onReviseSoul != null,
        _ => true,
      })
        spec,
  ];

  @override
  String? buildSystemPromptSection(Ref ref) => null;

  @override
  Future<AiToolExecutionOutcome?> tryExecute(
    Ref ref,
    AiToolCall call, {
    required DateTime Function() now,
    CancelToken? cancelToken,
  }) => _registry._executeCoreTool(call, cancelToken: cancelToken);
}
