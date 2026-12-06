import 'package:dio/dio.dart';

import '../ai/ai_client.dart';
import '../ai/ai_config_store.dart';
import '../ai/ai_models.dart';
import '../core/school_clock.dart';
import 'schedule_import_parser.dart';
import 'schedule_models.dart';

enum ImportIssue {
  missingKey,
  invalidEndpoint,
  invalidModel,
  missingContent,
  noTasks,
  rejectedKey,
  quota,
  server,
  http,
  dns,
  timeout,
  network,
}

class ImportFailure implements Exception {
  const ImportFailure(this.issue, [this.detail, this.statusCode]);
  final ImportIssue issue;
  final String? detail;
  final int? statusCode;
}

Future<({AiProviderConfig provider, AiModelConfig model, String apiKey})?>
resolveScheduleModel(AiConfigStore store) =>
    store.readActiveCredentials(forSchedule: true);

typedef ImportResult = ({List<ScheduleTask> tasks, String raw});
typedef ScheduleImporter = Future<ImportResult> Function(
  String text,
  CancelToken token,
);
typedef ScheduleCourseImporter = Future<ImportResult> Function(
  String text,
  CancelToken token, {
  List<String> courseNames,
});

/// 构建公共校园日程整理系统提示词（按东八区墙钟基准解析相对日期）。
String buildScheduleDraftSystemPrompt(
  DateTime now, {
  List<String> courseNames = const [],
}) {
  final local = shanghaiTime(now);
  final today = dayText(local);
  final tomorrow = dayText(calendarDay(local).add(const Duration(days: 1)));
  final courses = courseNames
      .map((name) => name.trim())
      .where((name) => name.isNotEmpty)
      .toSet()
      .take(20)
      .toList();
  final coursePrompt = courses.isEmpty
      ? ''
      : '已知课程列表：${courses.join('、')}，如提及对应课程请填入 courseName 字段，否则填空串。';
  return '你是校园日程录入助手。今天是 $today 周${'一二三四五六日'[local.weekday - 1]}，现在是 ${local.hour.toString().padLeft(2, '0')}:${local.minute.toString().padLeft(2, '0')}。'
      '只输出 JSON 数组。一句话中不同事项拆成多条。title 只写动作，不超过30字。date 用 yyyy-MM-dd 或未明确日期时填 null，time 用 HH:mm 或 null。quadrant 可选重要紧急、重要不紧急、紧急不重要、不重要不紧急，默认重要不紧急。'
      'category 限作业、考试、生活、其他。repeat 限每天、每周、每两周、每月、每年或 null。结束时间和地点如有明确提及，写入 note，并保留用户备注。reminderMinutes 用提前分钟，null 表示不提醒，未提提醒时填 null。$coursePrompt'
      '例：明天下午三点交实验报告 → [{"title":"交实验报告","date":"$tomorrow","time":"15:00","quadrant":"重要紧急","note":"","category":"作业","courseName":"","repeat":null,"reminderMinutes":0}]';
}

/// 构建日程草案整理的用户提示文本。
String buildScheduleDraftUserPrompt(String text) => '把这句话整理成日程：$text';

/// 解析模型返回的日程 JSON 数组，复用公开日程解析规则。
List<ScheduleTask> parseScheduleDraftTasks(
  String raw,
  DateTime now, {
  String Function()? newId,
}) => parseImportedSchedules(raw, now, newId: newId);

class ScheduleImportApi {
  ScheduleImportApi(
    this.aiConfigStore, {
    AiClient? aiClient,
    HttpClientAdapter? adapter,
    DateTime Function()? now,
  }) : _ownsClient = aiClient == null,
       _aiClient = aiClient ?? AiClient(adapter: adapter),
       _now = now ?? DateTime.now;

  final AiConfigStore aiConfigStore;
  final bool _ownsClient;
  final AiClient _aiClient;
  final DateTime Function() _now;

  void close() {
    if (_ownsClient) {
      _aiClient.close();
    }
  }

  Future<({AiProviderConfig provider, AiModelConfig model, String apiKey})>
  _resolveCredentials() async {
    final active = await resolveScheduleModel(aiConfigStore);
    if (active == null) {
      throw const ImportFailure(ImportIssue.missingKey);
    }
    return active;
  }

  Future<ImportResult> call(
    String text,
    CancelToken token, {
    List<String> courseNames = const [],
  }) async {
    final auth = await _resolveCredentials();
    final now = _now();
    final prompt = buildScheduleDraftSystemPrompt(
      now,
      courseNames: courseNames,
    );

    final String raw;
    try {
      raw = await _aiClient.completeText(
        provider: auth.provider,
        model: auth.model,
        apiKey: auth.apiKey,
        systemPrompt: prompt,
        userPrompt: buildScheduleDraftUserPrompt(text),
        temperature: 0.1,
        cancelToken: token,
      );
    } on AiClientException catch (e) {
      throw _mapClientError(e);
    }
    final tasks = parseScheduleDraftTasks(raw, now);
    if (tasks.isEmpty) throw const ImportFailure(ImportIssue.noTasks);
    return (tasks: tasks, raw: raw);
  }

  ImportFailure _mapClientError(AiClientException error) {
    final issue = switch (error.kind) {
      AiClientErrorKind.missingKey => ImportIssue.missingKey,
      AiClientErrorKind.invalidEndpoint => ImportIssue.invalidEndpoint,
      AiClientErrorKind.invalidModel => ImportIssue.invalidModel,
      AiClientErrorKind.rejectedKey => ImportIssue.rejectedKey,
      AiClientErrorKind.quota => ImportIssue.quota,
      AiClientErrorKind.server => ImportIssue.server,
      AiClientErrorKind.http => ImportIssue.http,
      AiClientErrorKind.dns => ImportIssue.dns,
      AiClientErrorKind.timeout => ImportIssue.timeout,
      AiClientErrorKind.network => ImportIssue.network,
      AiClientErrorKind.invalidResponse => ImportIssue.missingContent,
    };
    final detail = error.message?.trim();
    return ImportFailure(
      issue,
      issue == ImportIssue.http && detail != null && detail.isNotEmpty
          ? detail
          : null,
      error.statusCode,
    );
  }
}
