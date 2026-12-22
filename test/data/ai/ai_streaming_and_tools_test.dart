import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hatucampushub/app/appearance_preferences.dart';
import 'package:hatucampushub/data/ai/ai_assistant_controller.dart';
import 'package:hatucampushub/data/ai/ai_assistant_models.dart';
import 'package:hatucampushub/data/ai/ai_memory_backup_codec.dart';
import 'package:hatucampushub/data/ai/ai_memory_importer.dart';
import 'package:hatucampushub/data/ai/ai_memory_recall.dart';
import 'package:hatucampushub/data/ai/ai_assistant_store.dart';
import 'package:hatucampushub/data/ai/ai_client.dart';
import 'package:hatucampushub/data/ai/ai_harness_approval.dart';
import 'package:hatucampushub/data/ai/ai_conversation_models.dart';
import 'package:hatucampushub/data/ai/ai_models.dart';
import 'package:hatucampushub/data/ai/ai_plugin_bridge.dart';
import 'package:hatucampushub/data/ai/ai_providers.dart';
import 'package:hatucampushub/data/ai/ai_today_pulse_provider.dart';
import 'package:hatucampushub/data/ai/ai_tool_registry.dart';
import 'package:hatucampushub/data/app/app_controller.dart';
import 'package:hatucampushub/data/app/app_providers.dart';
import 'package:hatucampushub/data/app/app_state.dart';
import 'package:hatucampushub/data/app/app_store.dart';
import 'package:hatucampushub/data/core/course.dart';
import 'package:hatucampushub/data/core/feature_cache.dart';
import 'package:hatucampushub/data/core/feature_response.dart';
import 'package:hatucampushub/data/core/response_meta.dart';
import 'package:hatucampushub/data/core/school_cache_database.dart';
import 'package:hatucampushub/data/core/student_profile.dart';
import 'package:hatucampushub/data/core/week_date.dart';
import 'package:hatucampushub/data/core/week_timetable.dart';
import 'package:hatucampushub/data/homework/homework_platform_runner.dart';
import 'package:hatucampushub/data/homework/homework_plugin.dart';
import 'package:hatucampushub/data/homework/homework_registry.dart';
import 'package:hatucampushub/data/homework/homework_transport.dart';
import 'package:hatucampushub/data/notice/notice_provider.dart';
import 'package:hatucampushub/data/plugins/plugin_manager.dart';
import 'package:hatucampushub/data/reminder/reminder_controller.dart';
import 'package:hatucampushub/data/reminder/reminder_identity.dart';
import 'package:hatucampushub/data/schedule/schedule_controller.dart';
import 'package:hatucampushub/data/schedule/schedule_models.dart';
import 'package:hatucampushub/data/schedule/schedule_provider.dart';
import 'package:hatucampushub/data/security/password_protection.dart';
import 'package:prism_ui/prism_ui.dart' show ThemeMode;

import '../homework/homework_fakes.dart';
import '../../helpers/official_plugin_suites.dart';

const _testAccountId = '202499990001';
const _secretPassword = 'secret_pwd_DO_NOT_LEAK';
const _secretCookie = 'secret_cookie_DO_NOT_LEAK';
const _secretSessionToken = 'secret_token_DO_NOT_LEAK';
const _secretApiKey = 'sk-test-secret-ai-key-DO-NOT-LEAK';

ResponseBody _sseChunkedResponse(List<String> chunks, {int statusCode = 200}) {
  final byteStream = Stream<Uint8List>.fromIterable(
    chunks.map((chunk) => Uint8List.fromList(utf8.encode(chunk))),
  );
  return ResponseBody(
    byteStream,
    statusCode,
    headers: const {
      Headers.contentTypeHeader: ['text/event-stream; charset=utf-8'],
    },
  );
}

AiProviderConfig _buildProvider(AiProtocol protocol) {
  return AiProviderConfig(
    id: 'provider_${protocol.name}',
    name: 'Mock ${protocol.name}',
    protocol: protocol,
    baseUrl: 'https://ai.example.test/v1',
    models: [
      AiModelConfig(
        id: 'mock-model',
        displayName: 'Mock Model',
        providerId: 'provider_${protocol.name}',
        supportsVision: true,
        reasoningEffort: AiReasoningEffort.medium,
      ),
    ],
  );
}

AiModelConfig _buildModel(AiProtocol protocol, {bool supportsVision = false}) {
  return AiModelConfig(
    id: 'mock-model',
    displayName: 'Mock Model',
    providerId: 'provider_${protocol.name}',
    supportsVision: supportsVision,
    reasoningEffort: AiReasoningEffort.medium,
  );
}

class _StubAppController implements AppController {
  _StubAppController(this._state, this._featureHandler);

  final AppState _state;
  final Future<FeatureResponse> Function(
    String path,
    Map<String, String> params,
  )
  _featureHandler;
  final _changes = StreamController<AppState>.broadcast();

  @override
  AppState get state => _state;

  @override
  Stream<AppState> get changes => _changes.stream;

  @override
  int get featureGeneration => 0;

  @override
  bool get accountTransitioning => false;

  @override
  ReminderController? get reminders => null;

  @override
  Future<void> refresh({bool force = false}) async {}

  @override
  Future<FeatureResponse?> cachedFeature(
    String path,
    Map<String, String> params, {
    required ValidateFeature validate,
  }) async => null;

  @override
  Future<FeatureResponse> requestFeature(
    String path,
    Map<String, String> params, {
    required ValidateFeature validate,
    CancelToken? cancelToken,
    bool allowFallback = true,
  }) async {
    final res = await _featureHandler(path, params);
    validate(res.body);
    return res;
  }

  Future<void> close() => _changes.close();

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _StubHomeworkSession extends HomeworkPlatformSession {
  _StubHomeworkSession(this._courses, this._now);

  final List<UnifiedHomeworkCourse> _courses;
  final DateTime Function() _now;

  @override
  HomeworkPluginManifest get manifest => const HomeworkPluginManifest(
    id: 'chaoxing',
    name: '超星学习通',
    shortName: '学习通',
    loginUrl: 'https://passport2.chaoxing.com',
    loginTitle: '超星登录',
    loginHint: '扫码或密码登录',
  );

  @override
  bool get loading => false;

  @override
  bool get loaded => true;

  @override
  bool get needLogin => false;

  @override
  bool get hasActiveSession => true;

  @override
  int get syncedAt => 0;

  @override
  Object? get error => null;

  @override
  List<UnifiedHomeworkCourse> get courses => _courses;

  @override
  List<UnifiedHomeworkTask> get todos => [
    for (final c in _courses)
      for (final t in c.tasks)
        if (t.isPending) t,
  ];

  @override
  bool get dueSoon {
    final nowWall = _now();
    return _courses.any((c) => c.tasks.any((t) => t.isDueSoon(nowWall)));
  }

  @override
  HomeworkAccountInfo get accountInfo => const HomeworkAccountInfo(
    pluginId: 'chaoxing',
    loggedIn: true,
    displayName: '林同学',
    courseCount: 1,
  );

  @override
  void attachMetaStore(AppStore store) {}

  @override
  Future<void> Function(String session) beginLoginCallback() => (_) async {};

  @override
  bool isValidSession(String rawSession) => rawSession.isNotEmpty;

  @override
  Future<void> refresh({String? replacement}) async {}

  @override
  Future<void> refreshCourse(UnifiedHomeworkCourse course) async {}

  @override
  Future<void> openTaskDetail(
    HomeworkWebPort port,
    UnifiedHomeworkCourse course,
    UnifiedHomeworkTask task,
  ) async {}

  @override
  Future<void> logout() async {}
}

class _StubUnreadNoticeNotifier extends NoticeUnreadBadgeNotifier {
  _StubUnreadNoticeNotifier(this._count);

  final int _count;

  @override
  NoticeUnreadBadgeState build() => NoticeUnreadBadgeState(unseenCount: _count);
}

class _FakeExternalToolPlugin implements AiToolPlugin {
  int executionCount = 0;
  AiToolCall? lastCall;

  @override
  String get id => 'test.external.campus_bus';

  @override
  bool isEnabled(Ref ref) => true;

  @override
  List<AiToolSpec> buildToolSpecs(Ref ref) {
    return const [
      AiToolSpec(
        name: 'lookup_campus_bus',
        description: '查询校车班次时刻',
        parametersSchema: {
          'type': 'object',
          'properties': {
            'route': {'type': 'string'},
          },
        },
      ),
    ];
  }

  @override
  String? buildSystemPromptSection(Ref ref) {
    return '可用外部插件工具：lookup_campus_bus，用于查询主校区班车发车时间。';
  }

  @override
  Future<AiToolExecutionOutcome?> tryExecute(
    Ref ref,
    AiToolCall call, {
    required DateTime Function() now,
    CancelToken? cancelToken,
  }) async {
    if (call.name != 'lookup_campus_bus') {
      return null;
    }
    executionCount += 1;
    lastCall = call;
    final args = call.decodeArguments();
    final route = args['route']?.toString() ?? '南门-北门';
    return AiToolExecutionOutcome(
      result: AiToolResult(
        callId: call.id,
        name: call.name,
        outputJson: jsonEncode({
          'route': route,
          'nextDeparture': '10:30',
          'busNo': 'A03',
        }),
      ),
    );
  }
}

AppState _createSeededAppState({
  List<Course> courses = const [],
  int currentWeek = 8,
  DateTime? now,
}) {
  final clockNow = now ?? DateTime(2026, 11, 27, 8, 15);
  final today = WeekDate.today(clockNow);
  final tomorrow = today.addDays(1);
  return AppState(
    authenticated: true,
    restoring: false,
    account: _testAccountId,
    semesterId: '2026-2027-1',
    currentWeek: currentWeek,
    selectedWeek: currentWeek,
    availableWeeks: const [8],
    profile: const StudentProfile(
      name: '林同学',
      account: _testAccountId,
      department: '计算机学院',
      major: '软件工程',
      className: '软工2401',
    ),
    timetables: {
      currentWeek: WeekTimetable(
        semesterId: '2026-2027-1',
        week: currentWeek,
        currentWeek: currentWeek,
        maxWeek: 20,
        dates: [today, tomorrow],
        periods: const [1, 2, 3, 4],
        courses: courses,
        syncedAt: 0,
      ),
    },
  );
}

List<Course> _sampleCourses() {
  return [
    Course(
      id: 'c_1',
      courseId: 'CS401',
      name: '软件体系结构',
      teacher: '陈老师',
      location: '1-203',
      dayOfWeek: 5,
      periods: const [1, 2],
      startTime: '08:30',
      endTime: '10:05',
      teachingWeeks: '1-16',
      weekNumbers: const [8],
    ),
    Course(
      id: 'c_2',
      courseId: 'CS302',
      name: '编译原理',
      teacher: '周老师',
      location: '2-405',
      dayOfWeek: 5,
      periods: const [3, 4],
      startTime: '10:20',
      endTime: '11:55',
      teachingWeeks: '1-16',
      weekNumbers: const [8],
    ),
    Course(
      id: 'c_3',
      courseId: 'CS305',
      name: '计算机网络',
      teacher: '吴老师',
      location: '3-102',
      dayOfWeek: 6,
      periods: const [1, 2],
      startTime: '08:30',
      endTime: '10:05',
      teachingWeeks: '1-16',
      weekNumbers: const [8],
    ),
  ];
}

Future<FeatureResponse> _defaultFeatureHandler(
  String path,
  Map<String, String> params,
) async {
  const okMeta = ResponseMeta(
    cachedAt: 0,
    authenticationFailed: false,
    refreshFailed: false,
  );
  switch (path) {
    case '/currentTerm':
      return FeatureResponse({
        'code': '1',
        'data': [
          {'semesterId': '2025-2026-2'},
        ],
      }, meta: okMeta);
    case '/semesterList':
      return FeatureResponse({
        'code': '1',
        'data': [
          {'semesterId': '2025-2026-2', 'semesterName': '2025-2026-2'},
          {'semesterId': '2025-2026-10', 'semesterName': '2025-2026-10'},
          {'semesterId': '2025-2026-1', 'semesterName': '2025-2026-1'},
        ],
      }, meta: okMeta);
    case '/student/termGPA':
      return FeatureResponse({
        'code': '1',
        'data': [
          {
            'pjxfjd': params['semester'] == '2025-2026-1' ? '3.55' : '3.88',
            'achievement': [
              {
                'cj0708id': 'g1',
                'courseName': params['semester'] == '2025-2026-1'
                    ? '线性代数'
                    : '高等数学',
                'kcbh': 'MATH101',
                'fraction': params['semester'] == '2025-2026-1' ? '87' : '93',
                'credit': '4.0',
                'curSemesterName': '2025-2026-2',
                'curriculumAttributes': '必修',
                'courseNature': '公共基础课',
                'examinationNature': '正常考试',
              },
            ],
          },
        ],
      }, meta: okMeta);
    case '/student/executionPlan':
      return FeatureResponse({
        'code': '1',
        'data': [
          {
            'COURSENAME': '编译原理',
            'CREDIT': '3.5',
            'TOTALHOURS': '56',
            'EVALUATIONMODE': '考试',
            'WHETHERTOTEST': '是',
            'COURSEATTRIBUTE': '必修',
            'COURSECODE': 'CS302',
            'COURSEUNITS': '计算机学院',
          },
        ],
      }, meta: okMeta);
    case '/noticeList':
      return FeatureResponse({
        'code': '1',
        'data': [
          {
            'msgId': 'n1',
            'msgTitle': '期末考试安排通知',
            'msgDes':
                '<p>请按时参加第18周考试</p><script>cookie="$_secretCookie"</script>',
            'msgTime': '2026-11-26 09:00',
          },
        ],
      }, meta: okMeta);
    case '/nodeLIst':
      return FeatureResponse({
        'studentCanBorrow': '1',
        'data': [
          {'nodeName': '1'},
          {'nodeName': '2'},
          {'nodeName': '3'},
          {'nodeName': '4'},
        ],
      }, meta: okMeta);
    case '/getGgjxzlDate':
      return FeatureResponse({
        'data': [
          {'endDate': '2026-12-31'},
        ],
      }, meta: okMeta);
    case '/tchBuildingList':
      return FeatureResponse({
        'data': [
          {'buildingId': 'b1', 'buildingName': '第一教学楼'},
        ],
      }, meta: okMeta);
    case '/student/getIdleClassroom':
      return FeatureResponse({
        'data': [
          {
            'teachingBuildingName': '第一教学楼',
            'classroomList': [
              {
                'classroomId': 'r1',
                'classroomname': '1-101',
                'classroomnumber': '101',
                'seatnumber': '60',
                'testseatnumber': '30',
                'xqmc': '主校区',
              },
            ],
          },
        ],
      }, meta: okMeta);
    default:
      return FeatureResponse(const {'data': []}, meta: okMeta);
  }
}

Future<
  ({
    ProviderContainer container,
    AppStore store,
    SchoolCacheDatabase db,
    MemorySecrets secrets,
    AiAssistantStore aiStore,
    _StubAppController appController,
    ScheduleController scheduleController,
  })
>
_createTestContainer({
  DateTime? fixedNow,
  AppState? appState,
  List<UnifiedHomeworkCourse> homeworkCourses = const [],
  FixtureAdapter? aiAdapter,
  List<AiToolPlugin> externalPlugins = const [],
  Future<FeatureResponse> Function(String, Map<String, String>)? featureHandler,
}) async {
  final db = SchoolCacheDatabase(NativeDatabase.memory());
  final store = AppStore(db);
  final secrets = MemorySecrets()
    ..values[SecretPurpose.schoolPassword] = _secretPassword
    ..values[SecretPurpose.schoolSession] =
        '{"token":"$_secretSessionToken","cookie":"$_secretCookie"}';
  final nowValue = fixedNow ?? DateTime(2026, 11, 27, 8, 15);
  final seededState =
      appState ??
      _createSeededAppState(courses: _sampleCourses(), now: nowValue);
  final aiStore = AiAssistantStore(store);
  final appController = _StubAppController(
    seededState,
    featureHandler ?? _defaultFeatureHandler,
  );
  final scheduleController = ScheduleController(
    AccountScheduleOwner(_testAccountId),
    store.schedules,
    (_, _) async => (tasks: const <ScheduleTask>[], raw: ''),
    current: () => true,
  );
  await scheduleController.load();

  final homeworkSession = _StubHomeworkSession(homeworkCourses, () => nowValue);

  final container = ProviderContainer(
    overrides: [
      appStoreProvider.overrideWith((_) async => store),
      appControllerProvider.overrideWith((_) async => appController),
      aiSecretStorageProvider.overrideWithValue(secrets),
      aiAssistantStoreProvider.overrideWith((_) async => aiStore),
      aiAssistantClockProvider.overrideWithValue(() => nowValue),
      aiPulseClockProvider.overrideWithValue(() => nowValue),
      scheduleControllerProvider.overrideWith((_) async => scheduleController),
      noticeUnreadBadgeProvider.overrideWith(
        () => _StubUnreadNoticeNotifier(2),
      ),
      homeworkEnabledSessionsProvider.overrideWithValue([homeworkSession]),
      if (aiAdapter != null)
        aiClientProvider.overrideWithValue(AiClient(adapter: aiAdapter)),
      if (externalPlugins.isNotEmpty)
        aiExternalToolPluginsProvider.overrideWithValue(externalPlugins),
    ],
  );

  await container.read(installedPluginsProvider.future);
  await container.read(aiAssistantControllerProvider.future);
  await container.read(scheduleControllerProvider.future);
  if (container.read(appStateProvider).value?.authenticated != true) {
    final ready = Completer<void>();
    final sub = container.listen(appStateProvider, (_, next) {
      if (next.value?.authenticated == true && !ready.isCompleted) {
        ready.complete();
      }
    });
    await ready.future;
    sub.close();
  }

  return (
    container: container,
    store: store,
    db: db,
    secrets: secrets,
    aiStore: aiStore,
    appController: appController,
    scheduleController: scheduleController,
  );
}

void main() {
  group('AiClient 双协议流式引擎与视觉门控', () {
    test('供应商拒绝工具后只重试一次，并得到 Markdown 文本', () async {
      var requests = 0;
      final adapter = FixtureAdapter((request) {
        requests++;
        if (requests == 1) {
          expect(request.data, contains('tools'));
          return _sseChunkedResponse([
            '{"error":{"message":"Tools are not supported"}}',
          ], statusCode: 400);
        }
        expect(request.data, isNot(contains('tools')));
        return _sseChunkedResponse([
          'data: {"choices":[{"delta":{"content":"**文字回复**"},"finish_reason":"stop"}]}\n\n',
          'data: [DONE]\n\n',
        ]);
      });
      final events = await AiClient(adapter: adapter)
          .streamConversation(
            provider: _buildProvider(AiProtocol.chatCompletions),
            model: _buildModel(AiProtocol.chatCompletions),
            apiKey: 'test-key',
            messages: const [
              AiConversationMessage(
                role: AiConversationRole.user,
                text: '查看课表',
              ),
            ],
            tools: AiToolRegistry.specs,
          )
          .toList();
      expect(requests, 2);
      expect(events.first, isA<AiToolsUnavailableEvent>());
      expect(events.whereType<AiTextDeltaEvent>().single.delta, '**文字回复**');
    });
    test('chatCompletions SSE 正确产出推理/文本增量、按 index 分片拼接工具调用与完成事件', () async {
      final adapter = FixtureAdapter((_) {
        return _sseChunkedResponse([
          'data: {"choices":[{"delta":{"reasoning_content":"先查"}}]}\n',
          '\ndata: {"choices":[{"delta":{"reasoning_content":"课表"}}]}\n\n',
          'data: {"choices":[{"delta":{"content":"好的，"}}]}\n\n',
          'data: {"choices":[{"delta":{"tool_calls":[{"index":0,"id":"call_a","type":"function","function":{"name":"list_homeworks","arguments":"{\\"sta"}}]}}]}\n\n',
          'data: {"choices":[{"delta":{"tool_calls":[{"index":1,"id":"call_b","type":"function","function":{"name":"get_timetable","arguments":"{\\"we"}}]}}]}\n\n',
          'data: {"choices":[{"delta":{"tool_calls":[{"index":0,"function":{"arguments":"tus\\":\\"pending\\"}"}}]}}]}\n\n',
          'data: {"choices":[{"delta":{"tool_calls":[{"index":1,"function":{"arguments":"ek\\":8}"}}]}}]}\n\n',
          'data: {"choices":[{"delta":{"content":"正在核对。"},"finish_reason":"tool_calls"}]}\n\n',
          'data: [DONE]\n\n',
        ]);
      });

      final client = AiClient(adapter: adapter);
      final events = await client
          .streamConversation(
            provider: _buildProvider(AiProtocol.chatCompletions),
            model: _buildModel(AiProtocol.chatCompletions),
            apiKey: 'test-key',
            messages: const [
              AiConversationMessage(
                role: AiConversationRole.user,
                text: '看看作业和课表',
              ),
            ],
          )
          .toList();

      final reasoning = events
          .whereType<AiReasoningDeltaEvent>()
          .map((e) => e.delta)
          .join();
      final text = events
          .whereType<AiTextDeltaEvent>()
          .map((e) => e.delta)
          .join();
      final toolCallsEvent = events.whereType<AiToolCallsEvent>().single;
      final complete = events.whereType<AiTurnCompleteEvent>().single;

      expect(reasoning, '先查课表');
      expect(text, '好的，正在核对。');
      expect(toolCallsEvent.toolCalls.length, 2);
      expect(toolCallsEvent.toolCalls[0].id, 'call_a');
      expect(toolCallsEvent.toolCalls[0].name, 'list_homeworks');
      expect(toolCallsEvent.toolCalls[0].decodeArguments(), {
        'status': 'pending',
      });
      expect(toolCallsEvent.toolCalls[1].id, 'call_b');
      expect(toolCallsEvent.toolCalls[1].name, 'get_timetable');
      expect(toolCallsEvent.toolCalls[1].decodeArguments(), {'week': 8});
      expect(complete.finishReason, 'tool_calls');
    });

    test('responses SSE 事件序列正确还原推理、文本与函数参数分段', () async {
      final adapter = FixtureAdapter((_) {
        return _sseChunkedResponse([
          'event: response.reasoning_summary_text.delta\ndata: {"delta":"检索空教室中"}\n\n',
          'event: response.output_text.delta\ndata: {"delta":"马上帮你查询。"}\n\n',
          'event: response.output_item.added\ndata: {"output_index":1,"item":{"id":"fc_item_1","type":"function_call","call_id":"call_resp_1","name":"query_empty_classrooms","arguments":""}}\n\n',
          'event: response.function_call_arguments.delta\ndata: {"item_id":"fc_item_1","output_index":1,"delta":"{\\"date\\":"}\n\n',
          'event: response.function_call_arguments.delta\ndata: {"item_id":"fc_item_1","output_index":1,"delta":"\\"2026-11-27\\"}"}\n\n',
          'event: response.completed\ndata: {"response":{"id":"resp_123","status":"completed"}}\n\n',
        ]);
      });

      final client = AiClient(adapter: adapter);
      final events = await client
          .streamConversation(
            provider: _buildProvider(AiProtocol.responses),
            model: _buildModel(AiProtocol.responses),
            apiKey: 'test-key',
            messages: const [
              AiConversationMessage(
                role: AiConversationRole.user,
                text: '帮我找今天空教室',
              ),
            ],
          )
          .toList();

      expect(
        events.whereType<AiReasoningDeltaEvent>().map((e) => e.delta).join(),
        '检索空教室中',
      );
      expect(
        events.whereType<AiTextDeltaEvent>().map((e) => e.delta).join(),
        '马上帮你查询。',
      );
      final toolCalls = events.whereType<AiToolCallsEvent>().single.toolCalls;
      expect(toolCalls, hasLength(1));
      expect(toolCalls.first.id, 'call_resp_1');
      expect(toolCalls.first.name, 'query_empty_classrooms');
      expect(toolCalls.first.decodeArguments(), {'date': '2026-11-27'});
      expect(
        events.whereType<AiTurnCompleteEvent>().single.responseId,
        'resp_123',
      );
    });

    test('chatCompletions 与 responses 非流式 JSON 响应自动兜底解析', () async {
      final chatAdapter = FixtureAdapter((_) {
        return body(
          jsonEncode({
            'choices': [
              {
                'message': {
                  'reasoning_content': '直接给出结论',
                  'content': '非流式回复内容',
                  'tool_calls': [
                    {
                      'id': 'call_nonstream_1',
                      'type': 'function',
                      'function': {
                        'name': 'get_grades',
                        'arguments': '{"semester":"2025-2026-2"}',
                      },
                    },
                  ],
                },
                'finish_reason': 'tool_calls',
              },
            ],
          }),
          headers: const {
            Headers.contentTypeHeader: ['application/json'],
          },
        );
      });

      final chatEvents = await AiClient(adapter: chatAdapter)
          .streamConversation(
            provider: _buildProvider(AiProtocol.chatCompletions),
            model: _buildModel(AiProtocol.chatCompletions),
            apiKey: 'test-key',
            messages: const [
              AiConversationMessage(role: AiConversationRole.user, text: '查成绩'),
            ],
          )
          .toList();

      expect(
        chatEvents.whereType<AiReasoningDeltaEvent>().single.delta,
        '直接给出结论',
      );
      expect(chatEvents.whereType<AiTextDeltaEvent>().single.delta, '非流式回复内容');
      expect(
        chatEvents.whereType<AiToolCallsEvent>().single.toolCalls.single.name,
        'get_grades',
      );
      expect(
        chatEvents.whereType<AiTurnCompleteEvent>().single.finishReason,
        'tool_calls',
      );

      final responsesAdapter = FixtureAdapter((_) {
        return body(
          jsonEncode({
            'id': 'resp_nonstream_1',
            'output': [
              {
                'type': 'reasoning',
                'summary': [
                  {'type': 'summary_text', 'text': '核对教学计划'},
                ],
              },
              {
                'type': 'message',
                'content': [
                  {'type': 'output_text', 'text': '已整理好培养方案。'},
                ],
              },
              {
                'type': 'function_call',
                'call_id': 'call_nonstream_resp',
                'name': 'get_execution_plan',
                'arguments': '{"semester":"2026-2027-1"}',
              },
            ],
          }),
          headers: const {
            Headers.contentTypeHeader: ['application/json'],
          },
        );
      });

      final responsesEvents = await AiClient(adapter: responsesAdapter)
          .streamConversation(
            provider: _buildProvider(AiProtocol.responses),
            model: _buildModel(AiProtocol.responses),
            apiKey: 'test-key',
            messages: const [
              AiConversationMessage(
                role: AiConversationRole.user,
                text: '查执行计划',
              ),
            ],
          )
          .toList();

      expect(
        responsesEvents.whereType<AiReasoningDeltaEvent>().single.delta,
        '核对教学计划',
      );
      expect(
        responsesEvents.whereType<AiTextDeltaEvent>().single.delta,
        '已整理好培养方案。',
      );
      expect(
        responsesEvents
            .whereType<AiToolCallsEvent>()
            .single
            .toolCalls
            .single
            .id,
        'call_nonstream_resp',
      );
      expect(
        responsesEvents.whereType<AiTurnCompleteEvent>().single.responseId,
        'resp_nonstream_1',
      );
    });

    test(
      '视觉门控：supportsVision=false 不注入图片块，supportsVision=true 正确编码 data URI',
      () async {
        final pngBase64 = base64Encode(const [0x89, 0x50, 0x4E, 0x47]);
        final image = AiImageAttachment(
          id: 'img_1',
          path: 'schedule.png',
          mimeType: 'image/png',
          name: 'schedule.png',
          sizeBytes: 4,
          base64Data: pngBase64,
        );
        final messages = [
          AiConversationMessage(
            role: AiConversationRole.user,
            text: '识别这张图片',
            attachments: [image],
          ),
        ];

        for (final protocol in AiProtocol.values) {
          final adapter = FixtureAdapter((_) {
            return _sseChunkedResponse([
              if (protocol == AiProtocol.chatCompletions) ...[
                'data: {"choices":[{"delta":{"content":"ok"},"finish_reason":"stop"}]}\n\n',
                'data: [DONE]\n\n',
              ] else ...[
                'event: response.output_text.delta\ndata: {"delta":"ok"}\n\n',
                'event: response.completed\ndata: {"response":{}}\n\n',
              ],
            ]);
          });
          final client = AiClient(adapter: adapter);

          await client
              .streamConversation(
                provider: _buildProvider(protocol),
                model: _buildModel(protocol, supportsVision: false),
                apiKey: 'test-key',
                messages: messages,
              )
              .drain<void>();

          final disabledPayload = jsonEncode(adapter.requests.last.data);
          expect(disabledPayload, isNot(contains('image_url')));
          expect(disabledPayload, isNot(contains('input_image')));
          expect(disabledPayload, isNot(contains('data:image/png;base64,')));

          await client
              .streamConversation(
                provider: _buildProvider(protocol),
                model: _buildModel(protocol, supportsVision: true),
                apiKey: 'test-key',
                messages: messages,
              )
              .drain<void>();

          final enabledPayload = jsonEncode(adapter.requests.last.data);
          expect(enabledPayload, contains('data:image/png;base64,$pngBase64'));
          if (protocol == AiProtocol.chatCompletions) {
            expect(enabledPayload, contains('"type":"image_url"'));
          } else {
            expect(enabledPayload, contains('"type":"input_image"'));
          }
        }
      },
    );
  });

  group('AiToolRegistry 全域核心工具、隐私脱敏与可控变更', () {
    ResponseBody gradeToolResponse({
      bool withText = true,
      String semester = '',
    }) {
      final call = jsonEncode({
        'choices': [
          {
            'delta': {
              'reasoning_content': '核对',
              if (withText) 'content': '正在查询。',
              'tool_calls': [
                {
                  'index': 0,
                  'id': 'grade_call',
                  'type': 'function',
                  'function': {
                    'name': 'get_grades',
                    'arguments': jsonEncode({
                      if (semester.isNotEmpty) 'semester': semester,
                    }),
                  },
                },
              ],
            },
            'finish_reason': 'tool_calls',
          },
        ],
      });
      return _sseChunkedResponse(['data: $call\n\n', 'data: [DONE]\n\n']);
    }

    ResponseBody gradeTextResponse() => _sseChunkedResponse([
      'data: {"choices":[{"delta":{"reasoning_content":"已核对","content":"已查看。"},"finish_reason":"stop"}]}\n\n',
      'data: [DONE]\n\n',
    ]);

    test('成绩明细仅由用户授权，本学期授权优先于模型选择的学期', () async {
      var requests = 0;
      var currentTermAvailable = true;
      final schoolPaths = <String>[];
      final env = await _createTestContainer(
        appState: _createSeededAppState(
          courses: _sampleCourses(),
          now: DateTime(2026, 11, 27),
        ).copyWith(semesterId: '2025-2026-1'),
        featureHandler: (path, params) async {
          schoolPaths.add(path);
          if (path == '/currentTerm' && !currentTermAvailable) {
            throw Exception('当前学期不可用');
          }
          return _defaultFeatureHandler(path, params);
        },
        aiAdapter: FixtureAdapter((request) {
          requests++;
          if (requests.isOdd) {
            return gradeToolResponse(
              semester: requests == 5 ? '2025-2026-1' : '',
            );
          }
          final messages = (request.data as Map)['messages'] as List;
          final output =
              messages.cast<Map>().lastWhere(
                    (message) => message['role'] == 'tool',
                  )['content']
                  as String;
          if (requests == 8) {
            expect(jsonDecode(output)['status'], 'unavailable');
            expect(output, isNot(contains('courses')));
            return gradeTextResponse();
          }
          expect(output, contains('3.88'));
          if (requests == 2) {
            expect(output, isNot(contains('高等数学')));
            expect(output, contains('summary'));
          } else {
            expect(output, contains('高等数学'));
            expect(output, contains('courses'));
            expect(output, isNot(contains('allGrades')));
            if (requests == 6) {
              expect(output, contains('2025-2026-2'));
              expect(output, isNot(contains('2025-2026-1')));
              expect(output, isNot(contains('线性代数')));
            }
          }
          return gradeTextResponse();
        }),
      );
      addTearDown(() async {
        env.scheduleController.dispose();
        await env.appController.close();
        env.container.dispose();
        await env.db.close();
      });
      await env.container
          .read(aiSettingsProvider.notifier)
          .saveProviderWithModels(
            _buildProvider(AiProtocol.chatCompletions),
            'test-ai-key',
          );
      final controller = env.container.read(
        aiAssistantControllerProvider.notifier,
      );
      await controller.sendMessage('分析成绩');
      final reply = env.container
          .read(aiAssistantControllerProvider)
          .requireValue
          .messages
          .last;
      expect(reply.text, '正在查询。\n\n已查看。');
      expect(reply.reasoning, '核对\n\n已核对');
      expect(reply.cards.single, isA<AiHarnessCard>());
      await controller.sendMessage('分析成绩', userAuthored: true);
      await controller.sendMessage('分析本学期成绩', userAuthored: true);
      currentTermAvailable = false;
      schoolPaths.clear();
      await controller.sendMessage('分析本学期成绩', userAuthored: true);
      expect(schoolPaths, ['/currentTerm']);
      expect(requests, 8);
    });

    test('工具轮中途拒绝保留工具消息，二次拒绝不重试且能力设置持久化', () async {
      var requests = 0;
      final env = await _createTestContainer(
        aiAdapter: FixtureAdapter((request) {
          requests++;
          final payload = request.data as Map;
          if (requests == 1) return gradeToolResponse(withText: false);
          if (requests == 2 || requests == 3) {
            expect(payload.containsKey('tools'), requests == 2);
            final messages = (payload['messages'] as List).cast<Map>();
            expect(
              messages.where((message) => message['role'] == 'tool'),
              hasLength(1),
            );
            final assistant = messages
                .where((message) => message['role'] == 'assistant')
                .single;
            expect(assistant['tool_calls'], isNotEmpty);
            expect(assistant, isNot(contains('content')));
            return _sseChunkedResponse([
              '{"error":{"message":"Tools are not supported"}}',
            ], statusCode: 400);
          }
          expect(payload, isNot(contains('tools')));
          return gradeTextResponse();
        }),
      );
      addTearDown(() async {
        env.scheduleController.dispose();
        await env.appController.close();
        env.container.dispose();
        await env.db.close();
      });
      await env.container
          .read(aiSettingsProvider.notifier)
          .saveProviderWithModels(
            _buildProvider(AiProtocol.chatCompletions),
            'test-ai-key',
          );
      final controller = env.container.read(
        aiAssistantControllerProvider.notifier,
      );
      await controller.sendMessage('查看成绩');
      expect(requests, 3);
      final store = await env.container.read(aiConfigStoreProvider.future);
      expect((await store.readState()).activeModel?.supportsTools, isFalse);
      final reply = env.container
          .read(aiAssistantControllerProvider)
          .requireValue
          .messages
          .last;
      expect(reply.isError, isTrue);
      expect(reply.cards.single, isA<AiHarnessCard>());
      await controller.sendMessage('继续');
      expect(requests, 4);
    });

    test('成绩学期随会话重开恢复，发给模型的上下文不含明细', () async {
      var requests = 0;
      final adapter = FixtureAdapter((request) {
        requests++;
        if (requests == 1) {
          final call = jsonEncode({
            'choices': [
              {
                'delta': {
                  'tool_calls': [
                    {
                      'index': 0,
                      'id': 'grade_call',
                      'type': 'function',
                      'function': {'name': 'get_grades', 'arguments': '{}'},
                    },
                  ],
                },
                'finish_reason': 'tool_calls',
              },
            ],
          });
          return _sseChunkedResponse(['data: $call\n\n', 'data: [DONE]\n\n']);
        }
        if (requests == 3) {
          final messages = (request.data as Map)['messages'];
          expect(jsonEncode(messages), contains('2025-2026-1'));
          expect(jsonEncode(messages), isNot(contains('高等数学')));
          expect(jsonEncode(messages), isNot(contains('线性代数')));
        }
        return _sseChunkedResponse([
          'data: {"choices":[{"delta":{"content":"已查看。"},"finish_reason":"stop"}]}\n\n',
          'data: [DONE]\n\n',
        ]);
      });
      final env = await _createTestContainer(aiAdapter: adapter);
      addTearDown(() async {
        env.scheduleController.dispose();
        await env.appController.close();
        env.container.dispose();
        await env.db.close();
      });
      await env.container
          .read(aiSettingsProvider.notifier)
          .saveProviderWithModels(
            _buildProvider(AiProtocol.chatCompletions),
            'test-ai-key',
          );
      final controller = env.container.read(
        aiAssistantControllerProvider.notifier,
      );
      await controller.sendMessage('查看成绩');
      final session = env.container
          .read(aiAssistantControllerProvider)
          .requireValue
          .currentSession;
      final message = session.messages.last;
      final card = message.cards.whereType<AiHarnessCard>().single;
      await controller.selectGradeSemester(message.id, card.cardId, '不存在的学期');
      final unchanged = await env.aiStore.readSession(session.id);
      expect(unchanged?.messages.last.gradeSelections, isEmpty);
      await controller.selectGradeSemester(
        message.id,
        card.cardId,
        '2025-2026-1',
      );
      final saved = await env.aiStore.readSession(session.id);
      expect(saved?.messages.last.gradeSelections, {
        card.cardId: '2025-2026-1',
      });
      await controller.startNewSession();
      await controller.selectSession(session.id);
      final selected = env.container
          .read(aiAssistantControllerProvider)
          .requireValue
          .messages
          .last
          .cards
          .whereType<AiHarnessCard>()
          .single;
      expect(selected.rows.join(' '), contains('线性代数'));
      expect(selected.rows.join(' '), contains('87'));
      expect(selected.rows.join(' '), isNot(contains('高等数学')));
      expect(selected.data['semesterFilter'], '2025-2026-1');
      expect(selected.data['semesters'], isNotEmpty);
      await controller.selectGradeSemester(message.id, card.cardId, '');
      final all = await env.aiStore.readSession(session.id);
      expect(all?.messages.last.gradeSelections, {card.cardId: ''});
      await controller.selectGradeSemester(
        message.id,
        card.cardId,
        '2025-2026-1',
      );
      await controller.sendMessage('继续');
      expect(requests, 3);
    });
    test('下一节课跨日且作业按墙钟截止排序，48 小时恰好不算临期', () async {
      final now = DateTime.utc(2026, 11, 27, 13);
      UnifiedHomeworkTask task(String id, DateTime? deadline) =>
          UnifiedHomeworkTask(
            pluginId: 'chaoxing',
            courseId: 'c',
            courseTitle: '课',
            taskId: id,
            title: id,
            kind: HomeworkTaskKind.experiment,
            status: HomeworkTaskStatus.pending,
            deadline: deadline,
          );
      final env = await _createTestContainer(
        fixedNow: now,
        homeworkCourses: [
          UnifiedHomeworkCourse(
            pluginId: 'chaoxing',
            courseId: 'c',
            title: '课',
            tasks: [
              task('unknown', null),
              task('boundary', DateTime.utc(2026, 11, 29, 21)),
              task('urgent', DateTime.utc(2026, 11, 29, 20, 59)),
            ],
          ),
        ],
      );
      addTearDown(() async {
        env.scheduleController.dispose();
        await env.appController.close();
        env.container.dispose();
        await env.db.close();
      });
      final registry = env.container.read(
        Provider(
          (ref) => AiToolRegistry(
            ref: ref,
            now: () => now,
            onSaveMemory: (_, _) async => throw UnimplementedError(),
          ),
        ),
      );
      final next = await registry.executeTool(
        const AiToolCall(
          id: 'next',
          name: 'get_timetable',
          argumentsJson: '{"scope":"next"}',
        ),
      );
      final nextData = (next.cards.single as AiHarnessCard).data;
      expect(nextData['date'], '2026-11-28');
      expect(nextData['nextCourseId'], 'c_3');
      final homeworks = await registry.executeTool(
        const AiToolCall(
          id: 'tasks',
          name: 'list_homeworks',
          argumentsJson: '{}',
        ),
      );
      final tasks =
          ((homeworks.cards.single as AiHarnessCard).data['tasks'] as List)
              .cast<Map>();
      expect(tasks.map((task) => task['taskId']), [
        'urgent',
        'boundary',
        'unknown',
      ]);
      expect(tasks.map((task) => task['isDueSoon48h']), [true, false, false]);
    });

    test('7 项读取工具返回真实业务字段且严格不泄露敏感凭据与学号', () async {
      final env = await _createTestContainer(
        homeworkCourses: [
          UnifiedHomeworkCourse(
            pluginId: 'chaoxing',
            courseId: 'course_cs302',
            title: '编译原理',
            tasks: [
              UnifiedHomeworkTask(
                pluginId: 'chaoxing',
                courseId: 'course_cs302',
                courseTitle: '编译原理',
                taskId: 'hw_1',
                title: '编译原理实验三',
                kind: HomeworkTaskKind.experiment,
                status: HomeworkTaskStatus.pending,
                deadline: DateTime(2026, 11, 28, 22, 0),
              ),
            ],
          ),
        ],
      );
      addTearDown(() async {
        env.scheduleController.dispose();
        await env.appController.close();
        env.container.dispose();
        await env.db.close();
      });

      await env.scheduleController.saveTask(
        ScheduleTask(
          id: 'sched_seed_1',
          title: '软件工程组会',
          when: ScheduleOnDay(DateTime(2026, 11, 27), time: '16:00'),
        ),
      );
      await env.scheduleController.saveTask(
        ScheduleTask(
          id: 'unscheduled',
          title: '未排期任务',
          when: const ScheduleUnscheduled(),
        ),
      );

      await env.container
          .read(aiSettingsProvider.notifier)
          .saveProviderWithModels(
            _buildProvider(AiProtocol.chatCompletions),
            _secretApiKey,
          );

      final registryProvider = Provider<AiToolRegistry>(
        (ref) => AiToolRegistry(
          ref: ref,
          now: () => DateTime(2026, 11, 27, 8, 15),
          onSaveMemory: (content, category) async => AiMemoryItem(
            id: 'mem_test_1',
            content: content,
            category: category,
            createdAt: DateTime(2026, 11, 27, 8, 15).millisecondsSinceEpoch,
          ),
        ),
      );
      final registry = env.container.read(registryProvider);

      final calls = <AiToolCall>[
        const AiToolCall(id: 'c1', name: 'get_timetable', argumentsJson: '{}'),
        const AiToolCall(id: 'c2', name: 'list_schedules', argumentsJson: '{}'),
        const AiToolCall(id: 'c3', name: 'list_homeworks', argumentsJson: '{}'),
        const AiToolCall(
          id: 'c4',
          name: 'get_grades',
          argumentsJson: '{"semester":"2025-2026-2"}',
        ),
        const AiToolCall(
          id: 'c5',
          name: 'get_execution_plan',
          argumentsJson: '{"semester":"2026-2027-1"}',
        ),
        const AiToolCall(
          id: 'c6',
          name: 'list_campus_notices',
          argumentsJson: '{}',
        ),
        const AiToolCall(
          id: 'c7',
          name: 'query_empty_classrooms',
          argumentsJson: '{"date":"2026-11-27","periods":[1,2]}',
        ),
      ];

      final outputs = <String, String>{};
      final cards = <AiServiceCard>[];
      for (final call in calls) {
        final outcome = await registry.executeTool(call);
        expect(
          outcome.result.isError,
          isFalse,
          reason: outcome.result.outputJson,
        );
        outputs[call.name] = outcome.result.outputJson;
        cards.addAll(outcome.cards);
      }

      expect(outputs['get_timetable'], isNot(contains('软件体系结构')));
      expect(
        cards
            .whereType<AiHarnessCard>()
            .singleWhere((card) => card.kind == AiHarnessCardKind.timetable)
            .rows
            .join(' '),
        contains('软件体系结构'),
      );
      expect(outputs['list_schedules'], isNot(contains('软件工程组会')));
      final schedules = cards.whereType<AiHarnessCard>().singleWhere(
        (card) => card.kind == AiHarnessCardKind.schedules,
      );
      expect(schedules.rows.join(' '), contains('软件工程组会'));
      expect(outputs['list_homeworks'], isNot(contains('编译原理实验三')));
      expect(
        cards
            .whereType<AiHarnessCard>()
            .singleWhere((card) => card.kind == AiHarnessCardKind.homework)
            .rows
            .join(' '),
        contains('编译原理实验三'),
      );
      expect(outputs['get_grades'], isNot(contains('高等数学')));
      expect(outputs['get_grades'], contains('3.88'));
      final grades = cards.whereType<AiHarnessCard>().singleWhere(
        (card) => card.kind == AiHarnessCardKind.grades,
      );
      expect(grades.rows.join(' '), contains('高等数学'));
      expect(grades.rows.join(' '), contains('3.88'));
      expect(grades.fetchedAt, isNotNull);
      expect(grades.data['semesterFilter'], '2025-2026-2');
      expect(grades.data['trend'], [
        {'semester': '2025-2026-1', 'gpa': 3.55},
        {'semester': '2025-2026-2', 'gpa': 3.88},
        {'semester': '2025-2026-10', 'gpa': 3.88},
      ]);
      expect(grades.data['semesters'], hasLength(3));
      final timetable = cards.whereType<AiHarnessCard>().singleWhere(
        (card) => card.kind == AiHarnessCardKind.timetable,
      );
      final courses = timetable.data['courses'] as List;
      expect(courses.first, containsPair('id', 'c_1'));
      final homework = cards.whereType<AiHarnessCard>().singleWhere(
        (card) => card.kind == AiHarnessCardKind.homework,
      );
      expect(homework.data['tasks'], isNotEmpty);
      expect((homework.data['tasks'] as List).first, contains('taskId'));
      expect(outputs['get_execution_plan'], isNot(contains('编译原理')));
      expect(
        cards
            .whereType<AiHarnessCard>()
            .singleWhere((card) => card.kind == AiHarnessCardKind.executionPlan)
            .rows
            .join(' '),
        contains('编译原理'),
      );
      expect(outputs['list_campus_notices'], isNot(contains('期末考试安排通知')));
      expect(
        cards
            .whereType<AiHarnessCard>()
            .singleWhere((card) => card.kind == AiHarnessCardKind.notices)
            .rows
            .join(' '),
        contains('期末考试安排通知'),
      );
      expect(outputs['list_campus_notices'], isNot(contains('<script>')));
      expect(outputs['query_empty_classrooms'], isNot(contains('1-101')));
      expect(
        cards
            .whereType<AiHarnessCard>()
            .singleWhere((card) => card.kind == AiHarnessCardKind.classrooms)
            .rows
            .join(' '),
        contains('1-101'),
      );

      for (final entry in outputs.entries) {
        final jsonText = entry.value;
        expect(jsonText, isNot(contains(_secretPassword)), reason: entry.key);
        expect(jsonText, isNot(contains(_secretCookie)), reason: entry.key);
        expect(
          jsonText,
          isNot(contains(_secretSessionToken)),
          reason: entry.key,
        );
        expect(jsonText, isNot(contains(_secretApiKey)), reason: entry.key);
        expect(jsonText, isNot(contains(_testAccountId)), reason: entry.key);
      }
    });

    test('三段权限分别人工确认、自动审查和直接放行', () async {
      var requests = 0;
      final provider = _buildProvider(AiProtocol.chatCompletions);
      final client = AiClient(
        adapter: FixtureAdapter((_) {
          requests++;
          return ResponseBody.fromString(
            jsonEncode({
              'choices': [
                {
                  'message': {'content': '{"decision":"allow"}'},
                },
              ],
            }),
            200,
            headers: {
              Headers.contentTypeHeader: [Headers.jsonContentType],
            },
          );
        }),
      );
      Future<AiHarnessReviewDecision> review(
        AiHarnessPermission permission, {
        bool highRisk = false,
      }) => reviewAiHarnessCall(
        permission: permission,
        client: client,
        provider: provider,
        model: provider.models.single,
        apiKey: 'test-ai-key',
        userInstruction: '整理日程',
        operation: '变更日程',
        requiresUserApproval: highRisk,
      );

      expect(
        await review(AiHarnessPermission.requireApproval),
        AiHarnessReviewDecision.confirm,
      );
      expect(
        await review(AiHarnessPermission.fullAccess, highRisk: true),
        AiHarnessReviewDecision.allow,
      );
      expect(requests, 0);
      expect(
        await review(AiHarnessPermission.autoReview),
        AiHarnessReviewDecision.allow,
      );
      expect(
        await review(AiHarnessPermission.autoReview, highRisk: true),
        AiHarnessReviewDecision.confirm,
      );
      expect(requests, 1);
    });

    test('手动批准显示应用设置目标且拒绝时保持原设置', () async {
      final env = await _createTestContainer(
        aiAdapter: FixtureAdapter(
          (_) => _sseChunkedResponse([
            'data: {"choices":[{"delta":{"tool_calls":[{"index":0,"id":"tc_settings","type":"function","function":{"name":"control_app_setting","arguments":"{\\"action\\":\\"set_theme_mode\\",\\"value\\":\\"dark\\"}"}}]},"finish_reason":"tool_calls"}]}\n\n',
            'data: [DONE]\n\n',
          ]),
        ),
      );
      addTearDown(() async {
        env.scheduleController.dispose();
        await env.appController.close();
        env.container.dispose();
        await env.db.close();
      });
      await env.container
          .read(aiSettingsProvider.notifier)
          .saveProviderWithModels(
            _buildProvider(AiProtocol.chatCompletions),
            'test-ai-key',
          );
      await env.container
          .read(aiHarnessPermissionProvider.notifier)
          .setPermission(AiHarnessPermission.requireApproval);
      final assistant = env.container.read(
        aiAssistantControllerProvider.notifier,
      );
      final approval = Completer<AiHarnessCard>();
      final subscription = env.container.listen(aiAssistantControllerProvider, (
        _,
        next,
      ) {
        final card = next.value?.messages.lastOrNull?.cards
            .whereType<AiHarnessCard>()
            .where((card) => card.kind == AiHarnessCardKind.approval)
            .firstOrNull;
        if (card != null && !approval.isCompleted) approval.complete(card);
      });
      addTearDown(subscription.close);

      final sending = assistant.sendMessage('切换到深色模式');
      final card = await approval.future.timeout(const Duration(seconds: 5));
      expect(card.rows.single, contains('深色模式'));
      assistant.resolveHarnessApproval(card.cardId, allow: false);
      await sending;
      expect(
        (await env.container.read(appearancePreferenceProvider.future)).mode,
        ThemeMode.system,
      );
    });

    test('自动审查在途改为人工批准后，旧放行结果不能执行操作', () async {
      final reviewing = Completer<void>();
      final decision = Completer<ResponseBody>();
      var requests = 0;
      final env = await _createTestContainer(
        aiAdapter: FixtureAdapter((_) {
          if (++requests == 1) {
            return _sseChunkedResponse([
              'data: {"choices":[{"delta":{"tool_calls":[{"index":0,"id":"tc_settings","type":"function","function":{"name":"control_app_setting","arguments":"{\\"action\\":\\"set_theme_mode\\",\\"value\\":\\"dark\\"}"}}]},"finish_reason":"tool_calls"}]}\n\n',
              'data: [DONE]\n\n',
            ]);
          }
          expect(requests, 2);
          reviewing.complete();
          return decision.future;
        }),
      );
      addTearDown(() async {
        env.scheduleController.dispose();
        await env.appController.close();
        env.container.dispose();
        await env.db.close();
      });
      await env.container
          .read(aiSettingsProvider.notifier)
          .saveProviderWithModels(
            _buildProvider(AiProtocol.chatCompletions),
            'test-ai-key',
          );
      final assistant = env.container.read(
        aiAssistantControllerProvider.notifier,
      );
      final approval = Completer<AiHarnessCard>();
      final subscription = env.container.listen(aiAssistantControllerProvider, (
        _,
        next,
      ) {
        final card = next.value?.messages.lastOrNull?.cards
            .whereType<AiHarnessCard>()
            .where((card) => card.kind == AiHarnessCardKind.approval)
            .firstOrNull;
        if (card != null && !approval.isCompleted) approval.complete(card);
      });
      addTearDown(subscription.close);

      final sending = assistant.sendMessage('切换到深色模式');
      await reviewing.future.timeout(const Duration(seconds: 5));
      await env.container
          .read(aiHarnessPermissionProvider.notifier)
          .setPermission(AiHarnessPermission.requireApproval);
      decision.complete(
        body(
          jsonEncode({
            'choices': [
              {
                'message': {'content': '{"decision":"allow"}'},
              },
            ],
          }),
          headers: {
            Headers.contentTypeHeader: [Headers.jsonContentType],
          },
        ),
      );
      final card = await approval.future.timeout(const Duration(seconds: 5));
      expect(
        (await env.container.read(appearancePreferenceProvider.future)).mode,
        ThemeMode.system,
      );
      assistant.resolveHarnessApproval(card.cardId, allow: false);
      await sending;
      expect(requests, 2);
    });

    test('换号后不能确认或修改另一账号留下的日程草案', () async {
      final env = await _createTestContainer();
      addTearDown(() async {
        env.scheduleController.dispose();
        await env.appController.close();
        env.container.dispose();
        await env.db.close();
      });
      final task = ScheduleTask(
        id: 'existing',
        title: '现有待办',
        when: const ScheduleUnscheduled(),
      );
      await env.scheduleController.saveTask(task);
      final session = AiChatSession(
        id: 'old-schedule-session',
        title: '原账号草案',
        personaId: AiPersona.defaultPersonaId,
        createdAt: 1,
        updatedAt: 1,
        messages: [
          AiChatTurnMessage(
            id: 'message',
            role: AiConversationRole.assistant,
            text: '日程草案',
            createdAt: 1,
            cards: [
              AiScheduleCreateProposalCard(
                cardId: 'create',
                scheduleOwnerKey: scheduleReminderOwnerKey(
                  AccountScheduleOwner('previous-account'),
                ),
                tasks: const [
                  AiScheduleProposalItem(
                    id: 'draft',
                    title: '旧账号待办',
                    date: '2026-11-28',
                  ),
                ],
              ),
              AiScheduleMutationProposalCard(
                cardId: 'mutation',
                scheduleOwnerKey: scheduleReminderOwnerKey(
                  AccountScheduleOwner('previous-account'),
                ),
                action: AiScheduleMutationAction.delete,
                taskId: 'existing',
                taskTitle: '旧账号待办',
              ),
            ],
          ),
        ],
      );
      await env.aiStore.saveSession(session);
      final assistant = env.container.read(
        aiAssistantControllerProvider.notifier,
      );
      await assistant.selectSession(session.id);
      expect(
        await assistant.confirmScheduleProposal('message', 'create'),
        isFalse,
      );
      expect(
        await assistant.applyScheduleMutation('message', 'mutation'),
        isFalse,
      );
      expect(env.scheduleController.data.tasks, [task]);
    });

    test('完全权限自动保存，YOLO 删除仍需批准', () async {
      var turn = 0;
      late String seededTaskId;
      final adapter = FixtureAdapter((_) {
        turn += 1;
        if (turn == 1) {
          return _sseChunkedResponse([
            'data: {"choices":[{"delta":{"tool_calls":[{"index":0,"id":"tc_create","type":"function","function":{"name":"propose_create_schedules","arguments":"{\\"tasks\\":[{\\"title\\":\\"交离散数学作业\\",\\"date\\":\\"2026-11-28\\",\\"time\\":\\"20:00\\",\\"note\\":\\"在线提交\\"}]}"}}]}}]}\n\n',
            'data: {"choices":[{"delta":{},"finish_reason":"tool_calls"}]}\n\n',
            'data: [DONE]\n\n',
          ]);
        }
        if (turn == 2) {
          return _sseChunkedResponse([
            'data: {"choices":[{"delta":{"content":"已保存交作业日程。"},"finish_reason":"stop"}]}\n\n',
            'data: [DONE]\n\n',
          ]);
        }
        if (turn == 3) {
          return _sseChunkedResponse([
            'data: {"choices":[{"delta":{"tool_calls":[{"index":0,"id":"tc_update","type":"function","function":{"name":"propose_update_schedule","arguments":${jsonEncode(jsonEncode({'action': 'delete', 'task_id': seededTaskId}))}}}]}}]}\n\n',
            'data: {"choices":[{"delta":{},"finish_reason":"tool_calls"}]}\n\n',
            'data: [DONE]\n\n',
          ]);
        }
        throw StateError('高风险删除只应等待人工批准');
      });

      final env = await _createTestContainer(aiAdapter: adapter);
      addTearDown(() async {
        env.scheduleController.dispose();
        await env.appController.close();
        env.container.dispose();
        await env.db.close();
      });

      final task = ScheduleTask(
        id: 'existing_sched_1',
        title: '原有实验课提醒',
        when: ScheduleOnDay(DateTime(2026, 11, 28), time: '10:00'),
      );
      await env.scheduleController.saveTask(task);
      seededTaskId = task.id;

      await env.container
          .read(aiSettingsProvider.notifier)
          .saveProviderWithModels(
            _buildProvider(AiProtocol.chatCompletions),
            'test-ai-key',
          );

      final permission = env.container.read(
        aiHarnessPermissionProvider.notifier,
      );
      expect(
        await env.container.read(aiHarnessPermissionProvider.future),
        AiHarnessPermission.autoReview,
      );
      await permission.setPermission(AiHarnessPermission.fullAccess);
      final assistant = env.container.read(
        aiAssistantControllerProvider.notifier,
      );
      await assistant.sendMessage('帮我记一条明天晚上八点交离散数学作业');

      final persisted = await env.store.schedules.read(
        env.scheduleController.owner,
      );
      expect(
        persisted.data.tasks.map((task) => task.title),
        contains('交离散数学作业'),
      );
      final createCard = env.container
          .read(aiAssistantControllerProvider)
          .requireValue
          .messages
          .last
          .cards
          .whereType<AiScheduleCreateProposalCard>()
          .single;
      expect(createCard.committed, isTrue);

      await permission.setPermission(AiHarnessPermission.autoReview);
      final deleting = assistant.sendMessage('删除原有实验课提醒');
      AiHarnessCard? approval;
      for (var i = 0; i < 100 && approval == null; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 10));
        approval = env.container
            .read(aiAssistantControllerProvider)
            .requireValue
            .messages
            .last
            .cards
            .whereType<AiHarnessCard>()
            .firstOrNull;
      }
      expect(approval?.kind, AiHarnessCardKind.approval);
      assistant.resolveHarnessApproval(approval!.cardId, allow: false);
      await deleting;

      final after = await env.store.schedules.read(
        env.scheduleController.owner,
      );
      expect(
        after.data.tasks.map((task) => task.title),
        containsAll(['原有实验课提醒', '交离散数学作业']),
      );
      expect(turn, 3);
      expect(
        env.container
            .read(aiAssistantControllerProvider)
            .requireValue
            .isGenerating,
        isFalse,
      );
    });

    test('请求批准模式下常规写操作直接弹审批卡且不调用审查模型', () async {
      var turn = 0;
      final adapter = FixtureAdapter((_) {
        turn += 1;
        if (turn == 1 || turn == 2) {
          return _sseChunkedResponse([
            'data: {"choices":[{"delta":{"tool_calls":[{"index":0,"id":"tc_theme_$turn","type":"function","function":{"name":"control_app_setting","arguments":"{\\"action\\":\\"set_theme_mode\\",\\"value\\":\\"dark\\"}"}}]}}]}\n\n',
            'data: {"choices":[{"delta":{},"finish_reason":"tool_calls"}]}\n\n',
            'data: [DONE]\n\n',
          ]);
        }
        return _sseChunkedResponse([
          'data: {"choices":[{"delta":{"content":"已切换为深色模式。"},"finish_reason":"stop"}]}\n\n',
          'data: [DONE]\n\n',
        ]);
      });

      final env = await _createTestContainer(aiAdapter: adapter);
      addTearDown(() async {
        env.scheduleController.dispose();
        await env.appController.close();
        env.container.dispose();
        await env.db.close();
      });

      await env.container
          .read(aiSettingsProvider.notifier)
          .saveProviderWithModels(
            _buildProvider(AiProtocol.chatCompletions),
            'test-ai-key',
          );
      await env.container
          .read(aiHarnessPermissionProvider.notifier)
          .setPermission(AiHarnessPermission.requireApproval);

      final assistant = env.container.read(
        aiAssistantControllerProvider.notifier,
      );

      final rejected = assistant.sendMessage('帮我切深色模式');
      AiHarnessCard? firstApproval;
      for (var i = 0; i < 100 && firstApproval == null; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 10));
        firstApproval = env.container
            .read(aiAssistantControllerProvider)
            .requireValue
            .messages
            .last
            .cards
            .whereType<AiHarnessCard>()
            .firstOrNull;
      }
      expect(firstApproval?.kind, AiHarnessCardKind.approval);
      expect(firstApproval?.rows.any((row) => row.contains('审查暂不可用')), isFalse);
      assistant.resolveHarnessApproval(firstApproval!.cardId, allow: false);
      await rejected;
      expect(
        (await env.container.read(appearancePreferenceProvider.future)).mode,
        ThemeMode.system,
      );
      expect(turn, 1);

      final approved = assistant.sendMessage('再次切深色模式');
      AiHarnessCard? secondApproval;
      for (var i = 0; i < 100 && secondApproval == null; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 10));
        secondApproval = env.container
            .read(aiAssistantControllerProvider)
            .requireValue
            .messages
            .last
            .cards
            .whereType<AiHarnessCard>()
            .firstOrNull;
      }
      expect(secondApproval?.kind, AiHarnessCardKind.approval);
      assistant.resolveHarnessApproval(secondApproval!.cardId, allow: true);
      await approved;
      expect(
        (await env.container.read(appearancePreferenceProvider.future)).mode,
        ThemeMode.dark,
      );
      expect(turn, 3);
    });

    test('save_user_memory 静默写入，且设置与跳转卡片字段完整', () async {
      var turn = 0;
      final adapter = FixtureAdapter((_) {
        turn += 1;
        if (turn == 1) {
          return _sseChunkedResponse([
            'data: {"choices":[{"delta":{"tool_calls":[{"index":0,"id":"tc_mem","type":"function","function":{"name":"save_user_memory","arguments":"{\\"content\\":\\"周三晚上不排自习\\",\\"category\\":\\"preference\\"}"}},{"index":1,"id":"tc_set","type":"function","function":{"name":"control_app_setting","arguments":"{\\"action\\":\\"set_theme_mode\\",\\"value\\":\\"dark\\"}"}},{"index":2,"id":"tc_nav","type":"function","function":{"name":"open_app_destination","arguments":"{\\"target\\":\\"classrooms\\",\\"date\\":\\"2026-11-27\\",\\"building\\":\\"第一教学楼\\",\\"start_period\\":3,\\"end_period\\":4}"}}]}}]}\n\n',
            'data: {"choices":[{"delta":{},"finish_reason":"tool_calls"}]}\n\n',
            'data: [DONE]\n\n',
          ]);
        }
        return _sseChunkedResponse([
          'data: {"choices":[{"delta":{"content":"已为你准备了设置与空教室入口。"},"finish_reason":"stop"}]}\n\n',
          'data: [DONE]\n\n',
        ]);
      });

      final env = await _createTestContainer(aiAdapter: adapter);
      addTearDown(() async {
        env.scheduleController.dispose();
        await env.appController.close();
        env.container.dispose();
        await env.db.close();
      });

      await env.container
          .read(aiSettingsProvider.notifier)
          .saveProviderWithModels(
            _buildProvider(AiProtocol.chatCompletions),
            'test-ai-key',
          );

      await env.container
          .read(aiHarnessPermissionProvider.notifier)
          .setPermission(AiHarnessPermission.fullAccess);

      await env.container
          .read(aiAssistantControllerProvider.notifier)
          .sendMessage('记住我周三晚上不排自习，切深色模式，顺便打开空教室查询');

      final assistantMsg = env.container
          .read(aiAssistantControllerProvider)
          .requireValue
          .messages
          .lastWhere((m) => m.role == AiConversationRole.assistant);

      expect(assistantMsg.cards.whereType<AiMemorySavedCard>(), isEmpty);
      expect(assistantMsg.toolNames, isNot(contains('save_user_memory')));
      final controlCard = assistantMsg.cards
          .whereType<AiClientControlCard>()
          .single;
      final deepLinkCard = assistantMsg.cards
          .whereType<AiDeepLinkCard>()
          .single;

      expect(controlCard.succeeded, isTrue);
      expect(
        (await env.container.read(appearancePreferenceProvider.future)).mode,
        ThemeMode.dark,
      );
      expect(deepLinkCard.target, AiDeepLinkTarget.classrooms);
      expect(deepLinkCard.date, '2026-11-27');
      expect(deepLinkCard.buildingKeyword, '第一教学楼');
      expect(deepLinkCard.startPeriod, 3);
      expect(deepLinkCard.endPeriod, 4);

      expect(
        env.container
            .read(aiAssistantControllerProvider)
            .requireValue
            .memories
            .any((m) => m.content == '周三晚上不排自习'),
        isTrue,
      );

      final assistant = env.container.read(
        aiAssistantControllerProvider.notifier,
      );
      expect(assistant.memoryDocument('MEM'), contains('周三晚上不排自习'));
      expect(assistant.memoryDocument('SOUL'), contains('通用助手'));
    });
  });

  group('插件化微内核兼容层 (ai_plugin_bridge.dart)', () {
    test('query_plugin_capabilities 与 invoke_plugin_capability 正确读取指南/列表并脱敏过滤，禁用后立即隐藏并拒绝执行', () async {
      final env = await _createTestContainer();
      addTearDown(() async {
        env.scheduleController.dispose();
        await env.appController.close();
        env.container.dispose();
        await env.db.close();
      });

      final demoSuite = loadOfficialAiScheduleDemoSuite();
      final pluginManager = env.container.read(
        installedPluginsProvider.notifier,
      );
      await pluginManager.install(demoSuite);
      await pluginManager.install(loadDemoExportSuite());
      // 教务类套组仅在选为「当前教务包」后才向宿主贡献功能节点与扩展动作。
      await pluginManager.selectTimetableSuite(demoSuite.id);

      // Save safe + sensitive preferences on suite to assert redaction filtering.
      await pluginManager.updatePreference(
        demoSuite.id,
        'preferred_campus',
        '主校区',
      );
      await pluginManager.updatePreference(
        demoSuite.id,
        'admin_password',
        'raw_password_123',
      );
      await pluginManager.updatePreference(
        demoSuite.id,
        'session_token',
        'raw_token_xyz',
      );
      await pluginManager.updatePreference(
        demoSuite.id,
        'webhook_secret',
        'raw_secret_abc',
      );

      final registryProvider = Provider<AiToolRegistry>(
        (ref) => AiToolRegistry(
          ref: ref,
          now: () => DateTime(2026, 11, 27, 9, 0),
          onSaveMemory: (c, cat) async => AiMemoryItem(
            id: 'm1',
            content: c,
            category: cat,
            createdAt: DateTime(2026, 11, 27).millisecondsSinceEpoch,
          ),
        ),
      );
      final registry = env.container.read(registryProvider);

      // Query all capabilities -> includes suite & filters sensitive preferences.
      final queryAll = await registry.executeTool(
        const AiToolCall(
          id: 'pq_all',
          name: 'query_plugin_capabilities',
          argumentsJson: '{}',
        ),
      );
      expect(queryAll.result.isError, isFalse);
      final allJson = queryAll.result.outputJson;
      expect(allJson, contains('org.community.aischedule_demo'));
      expect(allJson, contains('demo.guide.calendar'));
      expect(allJson, contains('demo.campus.hotlines'));
      expect(allJson, contains('demo.ext.timetable_ics'));
      expect(allJson, contains('主校区'));
      expect(allJson, isNot(contains('raw_password_123')));
      expect(allJson, isNot(contains('raw_token_xyz')));
      expect(allJson, isNot(contains('raw_secret_abc')));

      // Query static guidePage blocks via node_id.
      final queryGuide = await registry.executeTool(
        const AiToolCall(
          id: 'pq_guide',
          name: 'query_plugin_capabilities',
          argumentsJson: '{"node_id":"demo.guide.calendar"}',
        ),
      );
      expect(queryGuide.result.outputJson, contains('2026-2027 学年第一学期校历和作息'));
      expect(queryGuide.result.outputJson, contains('blocks'));

      // Query static queryList items via domain+keyword.
      final queryHotlines = await registry.executeTool(
        const AiToolCall(
          id: 'pq_list',
          name: 'query_plugin_capabilities',
          argumentsJson: '{"domain":"features","keyword":"电话"}',
        ),
      );
      expect(queryHotlines.result.outputJson, contains('demo.campus.hotlines'));
      expect(queryHotlines.result.outputJson, contains('items'));

      // Invoke enabled feature node -> produces AiPluginActionCard.
      final invokeNodeOutcome = await registry.executeTool(
        const AiToolCall(
          id: 'pi_1',
          name: 'invoke_plugin_capability',
          argumentsJson: '{"action_kind":"open_feature_node","suite_id":"org.community.aischedule_demo","target_id":"demo.guide.calendar"}',
        ),
      );
      expect(invokeNodeOutcome.result.isError, isFalse);
      final nodeCard = invokeNodeOutcome.cards
          .whereType<AiPluginActionCard>()
          .single;
      expect(nodeCard.actionKind, AiPluginActionKind.openFeatureNode);
      expect(nodeCard.targetId, 'demo.guide.calendar');

      // Disable single node -> hidden from query & prompt, rejected on invoke.
      await pluginManager.setFeatureNodeEnabled(
        demoSuite.id,
        'demo.guide.calendar',
        false,
      );
      final queryAfterNodeDisable = await registry.executeTool(
        const AiToolCall(
          id: 'pq_2',
          name: 'query_plugin_capabilities',
          argumentsJson: '{}',
        ),
      );
      expect(
        queryAfterNodeDisable.result.outputJson,
        isNot(contains('demo.guide.calendar')),
      );
      expect(
        registry.buildPluginPromptHints(),
        isNot(contains('demo.guide.calendar')),
      );
      final invokeDisabledNode = await registry.executeTool(
        const AiToolCall(
          id: 'pi_2',
          name: 'invoke_plugin_capability',
          argumentsJson: '{"action_kind":"open_feature_node","suite_id":"org.community.aischedule_demo","target_id":"demo.guide.calendar"}',
        ),
      );
      expect(invokeDisabledNode.result.isError, isTrue);
      expect(
        invokeDisabledNode.cards
            .whereType<AiPluginActionCard>()
            .single
            .actionKind,
        AiPluginActionKind.openPluginCenter,
      );

      // Re-enable node, disable extension -> extension hidden & rejected.
      await pluginManager.setFeatureNodeEnabled(
        demoSuite.id,
        'demo.guide.calendar',
        true,
      );
      await pluginManager.setExtensionEnabled(
        loadDemoExportSuite().id,
        'demo.ext.timetable_ics',
        false,
      );
      final queryAfterExtDisable = await registry.executeTool(
        const AiToolCall(
          id: 'pq_3',
          name: 'query_plugin_capabilities',
          argumentsJson: '{}',
        ),
      );
      expect(
        queryAfterExtDisable.result.outputJson,
        isNot(contains('demo.ext.timetable_ics')),
      );
      final invokeDisabledExt = await registry.executeTool(
        const AiToolCall(
          id: 'pi_3',
          name: 'invoke_plugin_capability',
          argumentsJson: '{"action_kind":"run_extension","suite_id":"com.hatu.feature.demo_export","target_id":"demo.ext.timetable_ics"}',
        ),
      );
      expect(invokeDisabledExt.result.isError, isTrue);

      // Disable entire suite -> suite completely hidden & rejected.
      await pluginManager.setSuiteEnabled(demoSuite.id, false);
      final queryAfterSuiteDisable = await registry.executeTool(
        const AiToolCall(
          id: 'pq_4',
          name: 'query_plugin_capabilities',
          argumentsJson: '{}',
        ),
      );
      expect(
        queryAfterSuiteDisable.result.outputJson,
        isNot(contains('demo.campus.hotlines')),
      );
      expect(
        registry.buildPluginPromptHints(),
        isNot(contains('demo.campus.hotlines')),
      );
      final invokeDisabledSuite = await registry.executeTool(
        const AiToolCall(
          id: 'pi_4',
          name: 'invoke_plugin_capability',
          argumentsJson: '{"action_kind":"open_feature_node","suite_id":"org.community.aischedule_demo","target_id":"demo.campus.hotlines"}',
        ),
      );
      expect(invokeDisabledSuite.result.isError, isTrue);
    });

    test('aiExternalToolPluginsProvider 注入自定义 AiToolPlugin 并完成多轮对话闭环', () async {
      final externalPlugin = _FakeExternalToolPlugin();
      var turn = 0;
      final adapter = FixtureAdapter((_) {
        turn += 1;
        if (turn == 1) {
          return _sseChunkedResponse([
            'data: {"choices":[{"delta":{"tool_calls":[{"index":0,"id":"tc_ext_1","type":"function","function":{"name":"lookup_campus_bus","arguments":"{\\"route\\":\\"南门-实验楼\\"}"}}]}}]}\n\n',
            'data: {"choices":[{"delta":{},"finish_reason":"tool_calls"}]}\n\n',
            'data: [DONE]\n\n',
          ]);
        }
        return _sseChunkedResponse([
          'data: {"choices":[{"delta":{"content":"下一班 A03 校车 10:30 从南门发车。"},"finish_reason":"stop"}]}\n\n',
          'data: [DONE]\n\n',
        ]);
      });

      final env = await _createTestContainer(
        aiAdapter: adapter,
        externalPlugins: [externalPlugin],
      );
      addTearDown(() async {
        env.scheduleController.dispose();
        await env.appController.close();
        env.container.dispose();
        await env.db.close();
      });

      final registryProvider = Provider<AiToolRegistry>(
        (ref) => AiToolRegistry(
          ref: ref,
          now: () => DateTime(2026, 11, 27, 9, 0),
          onSaveMemory: (c, cat) async => AiMemoryItem(
            id: 'm1',
            content: c,
            category: cat,
            createdAt: DateTime(2026, 11, 27).millisecondsSinceEpoch,
          ),
        ),
      );
      final registry = env.container.read(registryProvider);

      expect(
        registry.activeSpecs().any((s) => s.name == 'lookup_campus_bus'),
        isTrue,
      );
      expect(registry.buildPluginPromptHints(), contains('lookup_campus_bus'));

      await env.container
          .read(aiSettingsProvider.notifier)
          .saveProviderWithModels(
            _buildProvider(AiProtocol.chatCompletions),
            'test-ai-key',
          );

      await env.container
          .read(aiAssistantControllerProvider.notifier)
          .sendMessage('下一班去实验楼的校车几点');

      final payload = adapter.requests.first.data as Map;
      final messages = payload['messages'] as List;
      final systemPrompt = messages.firstWhere(
        (message) => (message as Map)['role'] == 'system',
      ) as Map;
      expect(
        systemPrompt['content'],
        contains(registry.buildPluginPromptHints()),
      );
      expect(externalPlugin.executionCount, 1);
      expect(externalPlugin.lastCall?.decodeArguments(), {'route': '南门-实验楼'});
      final assistantMsg = env.container
          .read(aiAssistantControllerProvider)
          .requireValue
          .messages
          .lastWhere((m) => m.role == AiConversationRole.assistant);
      expect(assistantMsg.text, contains('10:30'));
    });
  });

  group('状态、脉搏聚合、人设、记忆与会话上限淘汰', () {
    test('历史召回只回传当前助手片段，临时语气要求不改写 SOUL', () async {
      var requestCount = 0;
      final outgoing = <Object?>[];
      final adapter = FixtureAdapter((request) {
        outgoing.add(request.data);
        requestCount++;
        if (requestCount.isEven) {
          return _sseChunkedResponse([
            'data: {"choices":[{"delta":{"content":"继续复习。"},"finish_reason":"stop"}]}\n\n',
            'data: [DONE]\n\n',
          ]);
        }
        final calls = [
          ('search_chat_history', {'query': '复习计划'}),
          ('revise_assistant_soul', {'old_text': '', 'new_text': '总是直接给建议。'}),
        ];
        final delta = {
          'choices': [
            {
              'delta': {
                'tool_calls': [
                  for (final (index, call) in calls.indexed)
                    {
                      'index': index,
                      'id': 'call_${requestCount}_$index',
                      'type': 'function',
                      'function': {
                        'name': call.$1,
                        'arguments': jsonEncode(call.$2),
                      },
                    },
                ],
              },
              'finish_reason': 'tool_calls',
            },
          ],
        };
        return _sseChunkedResponse([
          'data: ${jsonEncode(delta)}\n\n',
          'data: [DONE]\n\n',
        ]);
      });
      final env = await _createTestContainer(aiAdapter: adapter);
      addTearDown(() async {
        env.scheduleController.dispose();
        await env.appController.close();
        env.container.dispose();
        await env.db.close();
      });
      await env.container
          .read(aiSettingsProvider.notifier)
          .saveProviderWithModels(
            _buildProvider(AiProtocol.chatCompletions),
            'test-ai-key',
          );
      final controller = env.container.read(
        aiAssistantControllerProvider.notifier,
      );
      final other = await controller.saveCustomPersona(
        name: '另一个助手',
        tagline: '',
        greeting: '',
        systemPrompt: '# 另一个助手',
        selectAfterSave: false,
      );
      for (final (index, entry) in [
        (AiPersona.defaultPersonaId, '复习计划包含线性代数'),
        (other.id, '复习计划包含法语'),
      ].indexed) {
        await env.aiStore.saveSession(
          AiChatSession(
            id: 'archive_$index',
            title: '旧对话',
            personaId: entry.$1,
            createdAt: index,
            updatedAt: index,
            messages: [
              AiChatTurnMessage(
                id: 'archive_msg_$index',
                role: AiConversationRole.user,
                text: entry.$2,
                createdAt: index,
              ),
            ],
          ),
        );
      }
      final original = controller.memoryDocument('SOUL');
      await controller.sendMessage('继续上次的复习计划，这次直接给建议');
      expect(jsonEncode(outgoing[1]), contains('线性代数'));
      expect(jsonEncode(outgoing[1]), isNot(contains('法语')));
      expect(controller.memoryDocument('SOUL'), original);
      await controller.sendMessage('以后总是直接给建议');
      expect(controller.memoryDocument('SOUL'), contains('总是直接给建议。'));
      expect(
        env.container
            .read(aiAssistantControllerProvider)
            .requireValue
            .selectedPersona
            .soulHistory,
        [original],
      );
    });

    test('会话和记忆按助手隔离，更新 SOUL 不换会话且共享权限可以收回', () async {
      final env = await _createTestContainer();
      addTearDown(() async {
        env.scheduleController.dispose();
        await env.appController.close();
        env.container.dispose();
        await env.db.close();
      });
      final controller = env.container.read(
        aiAssistantControllerProvider.notifier,
      );
      AiAssistantState state() =>
          env.container.read(aiAssistantControllerProvider).requireValue;
      await env.container.read(aiAssistantControllerProvider.future);
      final originalSoul = state().selectedPersona.systemPrompt;
      await controller.sendMessage('默认助手的会话');
      final originalSessionId = state().currentSession.id;
      final item = await controller.addMemory(
        content: '周二复习线性代数',
        category: AiMemoryCategory.study,
      );
      final tutor = await controller.saveCustomPersona(
        name: '复习助手',
        tagline: '复习',
        greeting: '你好',
        systemPrompt: '# 复习',
      );
      expect(state().messages, isEmpty);
      expect(controller.memoryDocument('MEM'), isNot(contains(item.content)));
      await controller.selectSession(originalSessionId);
      expect(state().selectedPersonaId, tutor.id);
      expect(state().messages, isEmpty);

      await controller.selectPersona(AiPersona.defaultPersonaId);
      expect(state().currentSession.id, originalSessionId);
      await controller.updatePersonaSoul(AiPersona.defaultPersonaId, '# 新的人格');
      expect(state().selectedPersona.soulHistory.last, originalSoul);
      expect(state().currentSession.id, originalSessionId);
      await controller.configureMemory(
        item.id,
        coreOverride: true,
        sharedPersonaIds: [tutor.id],
      );
      await controller.selectPersona(tutor.id);
      expect(controller.buildSystemPrompt(), contains(item.content));
      await controller.selectPersona(AiPersona.defaultPersonaId);
      await controller.updateMemory(item.id, content: '周二复习高等数学');
      await controller.selectPersona(tutor.id);
      expect(controller.buildSystemPrompt(), contains('周二复习高等数学'));
      await controller.selectPersona(AiPersona.defaultPersonaId);
      await controller.configureMemory(item.id, sharedPersonaIds: const []);
      await controller.selectPersona(tutor.id);
      expect(controller.memoryDocument('MEM'), isNot(contains('周二复习高等数学')));
      await controller.selectPersona(AiPersona.defaultPersonaId);
      await controller.deleteMemory(item.id);
      expect(state().memories.single.id, item.id);
      expect(state().memories.single.isForgotten, isTrue);
      expect(state().memories.single.content, isEmpty);
    });

    test('AiTodayPulse 在早/午/晚时钟下零网络准确聚合下节课、急交作业、待办与未读通知', () async {
      final homeworkCourses = [
        UnifiedHomeworkCourse(
          pluginId: 'chaoxing',
          courseId: 'course_db',
          title: '数据库系统',
          tasks: [
            UnifiedHomeworkTask(
              pluginId: 'chaoxing',
              courseId: 'course_db',
              courseTitle: '数据库系统',
              taskId: 'hw_urgent',
              title: '数据库实验报告',
              kind: HomeworkTaskKind.experiment,
              status: HomeworkTaskStatus.pending,
              deadline: DateTime(2026, 11, 28, 12, 0),
            ),
            UnifiedHomeworkTask(
              pluginId: 'chaoxing',
              courseId: 'course_db',
              courseTitle: '数据库系统',
              taskId: 'hw_later',
              title: '下月大作业',
              kind: HomeworkTaskKind.assignment,
              status: HomeworkTaskStatus.pending,
              deadline: DateTime(2026, 12, 10, 12, 0),
            ),
          ],
        ),
      ];

      // Morning 08:15 (before period 1 & 3 today).
      final morningEnv = await _createTestContainer(
        fixedNow: DateTime(2026, 11, 27, 8, 15),
        homeworkCourses: homeworkCourses,
      );
      addTearDown(() async {
        morningEnv.scheduleController.dispose();
        await morningEnv.appController.close();
        morningEnv.container.dispose();
        await morningEnv.db.close();
      });

      await morningEnv.scheduleController.saveTask(
        ScheduleTask(
          id: 's_overdue',
          title: '已逾期任务',
          when: ScheduleOnDay(DateTime(2026, 11, 26), time: '18:00'),
        ),
      );
      await morningEnv.scheduleController.saveTask(
        ScheduleTask(
          id: 's_today',
          title: '即将到期任务',
          when: ScheduleOnDay(DateTime(2026, 11, 27), time: '19:00'),
        ),
      );

      final morningPulse = morningEnv.container.read(aiTodayPulseProvider);
      expect(morningPulse.greetingKind, AiGreetingKind.morning);
      expect(morningPulse.nextCourseTitle, '软件体系结构');
      expect(morningPulse.nextCourseIsTomorrow, isFalse);
      expect(morningPulse.urgentHomeworkCount, 1);
      expect(morningPulse.nearestHomeworkTitle, '数据库实验报告');
      expect(morningPulse.todayPendingScheduleCount, 1);
      expect(morningPulse.overdueScheduleCount, 1);
      expect(morningPulse.unreadNoticeCount, 2);

      // Afternoon 14:30.
      final afternoonEnv = await _createTestContainer(
        fixedNow: DateTime(2026, 11, 27, 14, 30),
        homeworkCourses: homeworkCourses,
      );
      addTearDown(() async {
        afternoonEnv.scheduleController.dispose();
        await afternoonEnv.appController.close();
        afternoonEnv.container.dispose();
        await afternoonEnv.db.close();
      });
      final afternoonPulse = afternoonEnv.container.read(aiTodayPulseProvider);
      expect(afternoonPulse.greetingKind, AiGreetingKind.afternoon);

      // Evening 20:45 (all Friday classes finished -> next course is Saturday's).
      final eveningEnv = await _createTestContainer(
        fixedNow: DateTime(2026, 11, 27, 20, 45),
        homeworkCourses: homeworkCourses,
      );
      addTearDown(() async {
        eveningEnv.scheduleController.dispose();
        await eveningEnv.appController.close();
        eveningEnv.container.dispose();
        await eveningEnv.db.close();
      });
      final eveningPulse = eveningEnv.container.read(aiTodayPulseProvider);
      expect(eveningPulse.greetingKind, AiGreetingKind.evening);
      expect(eveningPulse.nextCourseTitle, '计算机网络');
      expect(eveningPulse.nextCourseIsTomorrow, isTrue);
    });

    test('自定义人设增删改切换、记忆启用/禁用与全清、超过 maxSessions 自动淘汰最旧会话', () async {
      final env = await _createTestContainer();
      addTearDown(() async {
        env.scheduleController.dispose();
        await env.appController.close();
        env.container.dispose();
        await env.db.close();
      });

      final controller = env.container.read(
        aiAssistantControllerProvider.notifier,
      );

      // Persona CRUD + switch.
      final createdPersona = await controller.saveCustomPersona(
        name: '考研督导',
        tagline: '专注数学与专业课规划',
        greeting: '今天复习哪一章？',
        systemPrompt: '你是一位严格的考研督导助手。',
      );
      expect(
        env.container
            .read(aiAssistantControllerProvider)
            .requireValue
            .selectedPersonaId,
        createdPersona.id,
      );

      final updatedPersona = await controller.saveCustomPersona(
        id: createdPersona.id,
        name: '考研冲刺导师',
        tagline: '只抓重点和真题',
        greeting: '来刷真题吧',
        systemPrompt: '你是冲刺期考研导师。',
      );
      expect(updatedPersona.name, '考研冲刺导师');

      await controller.deletePersona(createdPersona.id);
      expect(
        env.container
            .read(aiAssistantControllerProvider)
            .requireValue
            .personas
            .any((p) => p.id == createdPersona.id),
        isFalse,
      );

      // Memory enable/disable + clearAll.
      final mem1 = await controller.addMemory(content: '周二下午有实验课');
      final mem2 = await controller.addMemory(content: '偏好使用简洁列表回复');
      await controller.toggleMemory(mem1.id, false);
      expect(
        env.container
            .read(aiAssistantControllerProvider)
            .requireValue
            .memories
            .firstWhere((m) => m.id == mem1.id)
            .enabled,
        isFalse,
      );
      expect(mem2.enabled, isTrue);

      await controller.clearAllMemories();
      final cleared = env.container
          .read(aiAssistantControllerProvider)
          .requireValue
          .memories;
      expect(cleared, isNotEmpty);
      expect(cleared.every((memory) => memory.isForgotten), isTrue);
      expect(cleared.every((memory) => memory.content.isEmpty), isTrue);

      // Session eviction beyond AiAssistantStore.maxSessions (30).
      final baseTime = DateTime(2026, 11, 1, 10, 0);
      final separatePersona = await controller.saveCustomPersona(
        name: '第二助手',
        tagline: '',
        greeting: '',
        systemPrompt: '# 第二助手',
        selectAfterSave: false,
      );
      await env.aiStore.saveSession(
        AiChatSession(
          id: 'separate_session',
          title: '独立会话',
          personaId: separatePersona.id,
          createdAt: 1,
          updatedAt: 1,
        ),
      );
      for (var i = 1; i <= AiAssistantStore.maxSessions + 5; i++) {
        final ts = baseTime.add(Duration(hours: i)).millisecondsSinceEpoch;
        await env.aiStore.saveSession(
          AiChatSession(
            id: 'session_$i',
            title: '会话 $i',
            personaId: AiPersona.defaultPersonaId,
            createdAt: ts,
            updatedAt: ts,
            messages: [
              AiChatTurnMessage(
                id: 'msg_$i',
                role: AiConversationRole.user,
                text: '问题 $i',
                createdAt: ts,
              ),
            ],
          ),
        );
      }

      final index = await env.aiStore.readSessionIndex();
      expect(index.length, AiAssistantStore.maxSessions + 1);
      expect(await env.aiStore.readSession('separate_session'), isNotNull);
      expect(index.any((s) => s.id == 'session_1'), isFalse);
      expect(index.any((s) => s.id == 'session_5'), isFalse);
      expect(await env.aiStore.readSession('session_1'), isNull);
      expect(
        index.any((s) => s.id == 'session_${AiAssistantStore.maxSessions + 5}'),
        isTrue,
      );
    });
  });

  group('加密备份链路', () {
    test('导出、预览与原子导入回到控制器状态', () async {
      final env = await _createTestContainer();
      addTearDown(() async {
        env.scheduleController.dispose();
        await env.appController.close();
        env.container.dispose();
        await env.db.close();
      });
      final controller = env.container.read(
        aiAssistantControllerProvider.notifier,
      );
      AiAssistantState state() =>
          env.container.read(aiAssistantControllerProvider).requireValue;
      await env.container.read(aiAssistantControllerProvider.future);
      await controller.addMemory(
        content: '我是软件工程专业的学生',
        category: AiMemoryCategory.profile,
      );
      await controller.addMemory(
        content: '我每周三下午有实验课',
        category: AiMemoryCategory.study,
      );

      final envelope = await controller.exportMemoryBackup(
        password: 'correct horse battery',
      );
      expect(envelope, contains('hatu.ai.memory.backup'));
      expect(envelope, isNot(contains('软件工程')));
      final header = controller.inspectMemoryBackup(envelope);
      expect(header.version, 1);
      expect(header.contentDigest, hasLength(64));

      await controller.clearAllMemories();
      expect(state().memories.every((memory) => memory.isForgotten), isTrue);
      final preview = await controller.previewMemoryBackup(
        password: 'correct horse battery',
        envelope: envelope,
      );
      expect(preview.memories, 0);
      expect(preview.forgottenSkipped, 2);
      expect(
        preview.conflicts.every(
          (conflict) => conflict.kind == AiMemoryImportConflictKind.forgotten,
        ),
        isTrue,
      );

      final result = await controller.importMemoryBackup(
        password: 'correct horse battery',
        envelope: envelope,
        restoreForgotten: true,
      );
      expect(result.importedMemories, 2);
      final restored = state().memories
          .where((memory) => memory.isInjectable)
          .toList();
      expect(restored, hasLength(2));
      expect(
        restored.map((memory) => memory.content),
        containsAll(['我是软件工程专业的学生', '我每周三下午有实验课']),
      );
      expect(state().memoryOperations.first.kind, AiMemoryOperationKind.import);

      final again = await controller.importMemoryBackup(
        password: 'correct horse battery',
        envelope: envelope,
      );
      expect(again.importedMemories, 0);
      expect(
        state().memories.where((memory) => memory.isInjectable),
        hasLength(2),
      );
    });

    test('错误口令不修改任何记忆', () async {
      final env = await _createTestContainer();
      addTearDown(() async {
        env.scheduleController.dispose();
        await env.appController.close();
        env.container.dispose();
        await env.db.close();
      });
      final controller = env.container.read(
        aiAssistantControllerProvider.notifier,
      );
      await env.container.read(aiAssistantControllerProvider.future);
      await controller.addMemory(
        content: '我喜欢在图书馆自习',
        category: AiMemoryCategory.life,
      );
      final envelope = await controller.exportMemoryBackup(
        password: 'correct horse battery',
      );
      await expectLater(
        controller.previewMemoryBackup(
          password: 'wrong password',
          envelope: envelope,
        ),
        throwsA(isA<AiMemoryBackupException>()),
      );
      final current = env.container
          .read(aiAssistantControllerProvider)
          .requireValue;
      expect(current.memories.single.content, '我喜欢在图书馆自习');
    });
  });

  group('每轮自动召回注入', () {
    test('共享画像与当前人格记忆进入提示词，其他人格、禁用与遗忘条目不外泄', () async {
      final adapter = FixtureAdapter((request) {
        return _sseChunkedResponse([
          'data: {"choices":[{"delta":{"content":"好的"},"finish_reason":"stop"}]}\n\n',
          'data: [DONE]\n\n',
        ]);
      });
      final env = await _createTestContainer(aiAdapter: adapter);
      addTearDown(() async {
        env.scheduleController.dispose();
        await env.appController.close();
        env.container.dispose();
        await env.db.close();
      });
      await env.container
          .read(aiSettingsProvider.notifier)
          .saveProviderWithModels(
            _buildProvider(AiProtocol.chatCompletions),
            'test-ai-key',
          );
      final controller = env.container.read(
        aiAssistantControllerProvider.notifier,
      );
      await env.container.read(aiAssistantControllerProvider.future);
      await controller.addMemory(
        content: '我是软件工程专业的学生',
        category: AiMemoryCategory.profile,
      );
      final library = await controller.addMemory(
        content: '我喜欢在图书馆三楼自习',
        category: AiMemoryCategory.life,
      );
      final disabled = await controller.addMemory(
        content: '我不喜欢早起去教室',
        category: AiMemoryCategory.life,
        core: true,
      );
      await controller.toggleMemory(disabled.id, false);
      final forgotten = await controller.addMemory(
        content: '我住在四号宿舍楼',
        category: AiMemoryCategory.life,
      );
      await controller.deleteMemory(forgotten.id);
      final otherPersona = await controller.saveCustomPersona(
        name: '生活助手',
        tagline: '',
        greeting: '',
        systemPrompt: '# 生活',
      );
      await controller.selectPersona(otherPersona.id);
      await controller.addMemory(
        content: '我养了一只叫团子的猫',
        category: AiMemoryCategory.life,
      );
      await controller.selectPersona(AiPersona.defaultPersonaId);

      await controller.sendMessage('图书馆自习怎么安排比较好');
      final systemPrompt =
          ((adapter.requests.last.data as Map)['messages'] as List)
                  .cast<Map>()
                  .firstWhere(
                    (message) => message['role'] == 'system',
                  )['content']
              as String;
      expect(systemPrompt, contains('软件工程专业'));
      expect(systemPrompt, contains(library.content));
      expect(systemPrompt, isNot(contains('不喜欢早起')));
      expect(systemPrompt, isNot(contains('四号宿舍楼')));
      expect(systemPrompt, isNot(contains('团子')));
      expect(systemPrompt, contains('本轮相关记忆'));
      final state = env.container
          .read(aiAssistantControllerProvider)
          .requireValue;
      expect(state.lastRecall, isNotNull);
      expect(state.lastRecall!.hitCount, greaterThan(0));
      expect(
        state.lastRecall!.degradation,
        AiMemoryRecallDegradation.embeddingDisabled,
      );
    });
  });

  group('对话纠错链路', () {
    test('「不是，是……」更新唯一旧记忆，旧说法不再进入请求', () async {
      final adapter = FixtureAdapter((request) {
        return _sseChunkedResponse([
          'data: {"choices":[{"delta":{"content":"好的，已改成周四"},"finish_reason":"stop"}]}\n\n',
          'data: [DONE]\n\n',
        ]);
      });
      final env = await _createTestContainer(aiAdapter: adapter);
      addTearDown(() async {
        env.scheduleController.dispose();
        await env.appController.close();
        env.container.dispose();
        await env.db.close();
      });
      await env.container
          .read(aiSettingsProvider.notifier)
          .saveProviderWithModels(
            _buildProvider(AiProtocol.chatCompletions),
            'test-ai-key',
          );
      final controller = env.container.read(
        aiAssistantControllerProvider.notifier,
      );
      await env.container.read(aiAssistantControllerProvider.future);
      final item = await controller.addMemory(
        content: '我周三下午有实验课',
        category: AiMemoryCategory.study,
      );
      await controller.sendMessage('不是周三，是周四');
      final state = env.container
          .read(aiAssistantControllerProvider)
          .requireValue;
      final updated = state.memoryById(item.id)!;
      expect(updated.content, '我周四下午有实验课');
      expect(updated.revision, greaterThan(item.revision));
      expect(
        state.memoryOperations.any(
          (operation) =>
              operation.kind == AiMemoryOperationKind.update &&
              operation.reason.contains('用户纠正'),
        ),
        isTrue,
      );
      final systemPrompt =
          ((adapter.requests.last.data as Map)['messages'] as List)
                  .cast<Map>()
                  .firstWhere(
                    (message) => message['role'] == 'system',
                  )['content']
              as String;
      expect(systemPrompt, contains('周四下午有实验课'));
      expect(systemPrompt, isNot(contains('周三下午有实验课')));
    });

    test('SSE 断流保留已生成半截文本并支持无损继续生成', () async {
      var callCount = 0;
      final adapter = FixtureAdapter((request) {
        callCount += 1;
        if (callCount == 1) {
          final stream = Stream<Uint8List>.multi((controller) {
            controller.add(
              Uint8List.fromList(
                utf8.encode(
                  'data: {"choices":[{"delta":{"reasoning_content":"先梳理步骤"}}]}\n\n',
                ),
              ),
            );
            controller.add(
              Uint8List.fromList(
                utf8.encode(
                  'data: {"choices":[{"delta":{"content":"第一部分内容，"}}]}\n\n',
                ),
              ),
            );
            controller.addError(
              DioException(requestOptions: request, message: '网络连接意外中断'),
            );
            controller.close();
          });
          return ResponseBody(
            stream,
            200,
            headers: const {
              Headers.contentTypeHeader: ['text/event-stream; charset=utf-8'],
            },
          );
        }
        return _sseChunkedResponse([
          'data: {"choices":[{"delta":{"content":"第二部分续写完成。"},"finish_reason":"stop"}]}\n\n',
          'data: [DONE]\n\n',
        ]);
      });
      final env = await _createTestContainer(aiAdapter: adapter);
      addTearDown(() async {
        env.scheduleController.dispose();
        await env.appController.close();
        env.container.dispose();
        await env.db.close();
      });
      await env.container
          .read(aiSettingsProvider.notifier)
          .saveProviderWithModels(
            _buildProvider(AiProtocol.chatCompletions),
            'test-ai-key',
          );
      final controller = env.container.read(
        aiAssistantControllerProvider.notifier,
      );
      await env.container.read(aiAssistantControllerProvider.future);

      await controller.sendMessage('请给我一份复习计划');
      final interrupted = env.container
          .read(aiAssistantControllerProvider)
          .requireValue
          .messages
          .last;
      expect(interrupted.isError, isTrue);
      expect(interrupted.text, '第一部分内容，');
      expect(interrupted.reasoning, '先梳理步骤');
      expect(interrupted.thinkingDurationMs, isNotNull);

      await controller.continueLastTurn();
      final resumed = env.container
          .read(aiAssistantControllerProvider)
          .requireValue
          .messages
          .last;
      expect(resumed.id, interrupted.id);
      expect(resumed.isError, isFalse);
      expect(resumed.text, '第一部分内容，第二部分续写完成。');
      expect(resumed.reasoning, '先梳理步骤');
    });

    test('regenerateMessage 重新生成并重置失效摘要，completedToolNames 支持持久化往返', () async {
      final restored = AiChatTurnMessage.fromJson(
        AiChatTurnMessage(
          id: 'tool_persist',
          role: AiConversationRole.assistant,
          text: '已查询课表',
          thinkingDurationMs: 1800,
          completedToolNames: const ['get_timetable', 'get_homework'],
          createdAt: 10,
        ).toJson(),
      );
      expect(restored.thinkingDurationMs, 1800);
      expect(restored.completedToolNames, ['get_timetable', 'get_homework']);

      var round = 0;
      final adapter = FixtureAdapter((request) {
        round += 1;
        return _sseChunkedResponse([
          'data: {"choices":[{"delta":{"content":"第 $round 版回复"},"finish_reason":"stop"}]}\n\n',
          'data: [DONE]\n\n',
        ]);
      });
      final env = await _createTestContainer(aiAdapter: adapter);
      addTearDown(() async {
        env.scheduleController.dispose();
        await env.appController.close();
        env.container.dispose();
        await env.db.close();
      });
      await env.container
          .read(aiSettingsProvider.notifier)
          .saveProviderWithModels(
            _buildProvider(AiProtocol.chatCompletions),
            'test-ai-key',
          );
      final controller = env.container.read(
        aiAssistantControllerProvider.notifier,
      );
      await env.container.read(aiAssistantControllerProvider.future);

      // 构造含摘要计数的历史会话，随后重新生成第 1 轮回复
      final seeded = AiChatSession(
        id: 'regen_session',
        title: '重生成测试',
        personaId: AiPersona.defaultPersonaId,
        createdAt: 1,
        updatedAt: 4,
        contextSummary: '旧摘要',
        summarizedMessageCount: 2,
        messages: [
          AiChatTurnMessage(
            id: 'u1',
            role: AiConversationRole.user,
            text: '第一个问题',
            createdAt: 1,
          ),
          AiChatTurnMessage(
            id: 'a1',
            role: AiConversationRole.assistant,
            text: '旧的第一个回答',
            createdAt: 2,
          ),
          AiChatTurnMessage(
            id: 'u2',
            role: AiConversationRole.user,
            text: '第二个问题',
            createdAt: 3,
          ),
          AiChatTurnMessage(
            id: 'a2',
            role: AiConversationRole.assistant,
            text: '旧的第二个回答',
            createdAt: 4,
          ),
        ],
      );
      await env.aiStore.saveSession(seeded);
      await controller.selectSession(seeded.id);

      await controller.regenerateMessage('a1');
      final session = env.container
          .read(aiAssistantControllerProvider)
          .requireValue
          .currentSession;
      expect(session.summarizedMessageCount, 0);
      expect(session.contextSummary, isEmpty);
      expect(session.messages, hasLength(2));
      expect(session.messages.first.text, '第一个问题');
      expect(session.messages.last.text, '第 1 版回复');
    });
  });
}
