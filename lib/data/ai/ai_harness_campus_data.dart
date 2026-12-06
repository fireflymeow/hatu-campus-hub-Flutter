import 'dart:convert';
import 'dart:math';
import 'dart:ui' show Locale;

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../l10n/l10n.dart';
import '../app/app_providers.dart';
import '../classroom/classroom_models.dart';
import '../classroom/classroom_parser.dart';
import '../classroom/classroom_repository.dart';
import '../core/school_errors.dart';
import '../library/library_databases.dart';
import '../plugins/plugin_manager.dart';
import 'ai_assistant_models.dart';
import 'ai_conversation_models.dart';
import 'ai_plugin_bridge.dart';

/// 应用原生可读取的校园数据，保留功能节点的启用边界。
class AiHarnessCampusData implements AiToolPlugin {
  const AiHarnessCampusData({this.now, this.shareAnalysis = false});

  final DateTime Function()? now;
  final bool shareAnalysis;
  static final _random = Random.secure();

  static const _borrowDriver = 'qiangzhi_classroom_borrow';
  static const _libraryDriver = 'hatu_library_databases';
  static const _borrowing = AiToolSpec(
    name: 'list_borrow_records',
    description: '查询当前教务账号的我的教室借用及审核状态。优先联网，支持关键词筛选，明细以原生卡片展示。',
    parametersSchema: {
      'type': 'object',
      'properties': {
        'keyword': {'type': 'string', 'description': '按用途、教室或校区筛选'},
        'status': {'type': 'string', 'description': '审核状态'},
      },
    },
  );
  static const _library = AiToolSpec(
    name: 'list_library_databases',
    description: '查询电子资源原生目录的名称及说明。通过插件功能入口打开资源页。',
    parametersSchema: {
      'type': 'object',
      'properties': {
        'keyword': {'type': 'string', 'description': '按名称或说明筛选'},
      },
    },
  );

  @override
  String get id => 'hatu.builtin.campus_data';

  bool _enabled(Ref ref, String driver) => ref
      .read(activeFeatureSectionsProvider)
      .any(
        (section) => section.nodes.any((node) => node.node.driver == driver),
      );

  @override
  bool isEnabled(Ref ref) =>
      _enabled(ref, _borrowDriver) || _enabled(ref, _libraryDriver);

  @override
  List<AiToolSpec> buildToolSpecs(Ref ref) => [
    if (_enabled(ref, _borrowDriver)) _borrowing,
    if (_enabled(ref, _libraryDriver)) _library,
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
    if (call.name != _borrowing.name && call.name != _library.name) return null;
    if (cancelToken?.isCancelled == true) throw const SchoolRequestCancelled();
    final args = call.decodeArguments();
    final keyword = _filter(args['keyword']);
    final clock = this.now ?? now;
    if (call.name == _library.name && _enabled(ref, _libraryDriver)) {
      return _listDatabases(call, clock, keyword);
    }
    if (call.name == _borrowing.name && _enabled(ref, _borrowDriver)) {
      return _listBorrowRecords(
        ref,
        call,
        clock,
        keyword,
        _filter(args['status']),
        cancelToken,
      );
    }
    return null;
  }

  AiToolExecutionOutcome _listDatabases(
    AiToolCall call,
    DateTime Function() now,
    String keyword,
  ) {
    final l10n = lookupAppLocalizations(const Locale('zh'));
    final term = keyword.toLowerCase();
    final rows = [
      for (final resource in libraryDatabases(l10n))
        if (resource.name.toLowerCase().contains(term) ||
            resource.description.toLowerCase().contains(term))
          [resource.name, resource.description].join(' · '),
    ];
    return _outcome(
      call,
      {'status': 'ok', 'count': rows.length},
      card: AiHarnessCard(
        cardId: _cardId(now),
        kind: AiHarnessCardKind.libraryDatabases,
        rows: List.unmodifiable(rows),
        fetchedAt: now(),
      ),
    );
  }

  Future<AiToolExecutionOutcome> _listBorrowRecords(
    Ref ref,
    AiToolCall call,
    DateTime Function() now,
    String keyword,
    String status,
    CancelToken? cancelToken,
  ) async {
    final app = await ref.read(appControllerProvider.future);
    final generation = app.featureGeneration;
    final account = app.state.account;
    void checkScope() {
      if (!ref.mounted ||
          cancelToken?.isCancelled == true ||
          app.state.account != account ||
          app.featureGeneration != generation ||
          app.accountTransitioning ||
          !identical(ref.read(appControllerProvider).value, app) ||
          !_enabled(ref, _borrowDriver)) {
        throw const SchoolRequestCancelled();
      }
    }

    checkScope();
    if (account.isEmpty) return _outcome(call, {'status': 'requiresLogin'});

    List<ClassroomBorrowRecord>? records;
    DateTime? fetchedAt;
    var stale = false;
    var requiresLogin = !app.state.authenticated;
    if (!requiresLogin) {
      try {
        final snapshot = await ClassroomRepository(app)
            .borrowRecords(cancelToken: cancelToken);
        checkScope();
        final meta = snapshot.meta;
        records = snapshot.records;
        stale = meta.refreshFailed || meta.cachedAt > 0;
        fetchedAt = meta.cachedAt > 0
            ? DateTime.fromMillisecondsSinceEpoch(meta.cachedAt)
            : stale
            ? null
            : now();
      } on SchoolRequestCancelled {
        rethrow;
      } on SchoolAuthenticationException {
        requiresLogin = true;
      } on Exception {
        // 联网失败时允许使用当前账号此前已校验的借用记录。
      }
    }
    checkScope();
    if (records == null) {
      final cached = await app.cachedFeature(
        ClassroomRepository.borrowRecordsPath,
        const {},
        validate: ClassroomParser.records,
      );
      checkScope();
      if (cached == null) {
        return _outcome(call, {
          'status': requiresLogin ? 'requiresLogin' : 'unavailable',
        });
      }
      records = ClassroomParser.records(cached.body);
      stale = true;
      if (cached.meta.cachedAt > 0) {
        fetchedAt = DateTime.fromMillisecondsSinceEpoch(cached.meta.cachedAt);
      }
    }

    final matches = filterClassroomBorrowRecords(
      records,
      keyword,
      status.isEmpty ? null : status,
    );
    final shown = matches.take(40);
    final l10n = lookupAppLocalizations(const Locale('zh'));
    return _outcome(
      call,
      {
        'status': 'ok',
        'count': matches.length,
        'truncated': matches.length > 40,
        'fromCache': stale,
        if (shareAnalysis)
          'records': [
            for (final record in shown)
              {
                'title': record.title,
                'room': record.room,
                'week': record.week,
                'day': record.day,
                'node': record.node,
                'status': record.status,
              },
          ],
      },
      card: AiHarnessCard(
        cardId: _cardId(now),
        kind: AiHarnessCardKind.borrowRecords,
        accountScope: account,
        fetchedAt: fetchedAt,
        stale: stale,
        rows: List.unmodifiable([
          for (final record in shown)
            [
              record.title.isEmpty ? l10n.borrowRecordsUntitled : record.title,
              record.campus,
              record.building,
              record.room,
              if (record.week.isNotEmpty &&
                  record.day.isNotEmpty &&
                  record.node.isNotEmpty)
                l10n.borrowRecordsScheduleTemplate(
                  record.week,
                  record.day,
                  record.node,
                ),
              record.status,
            ].where((text) => text.isNotEmpty).join(' · '),
        ]),
      ),
    );
  }

  String _filter(Object? input) => input is String ? input.trim() : '';

  String _cardId(DateTime Function() now) =>
      'campus-${now().microsecondsSinceEpoch}-${_random.nextInt(1 << 24)}';

  AiToolExecutionOutcome _outcome(
    AiToolCall call,
    Map<String, Object?> output, {
    AiServiceCard? card,
  }) => AiToolExecutionOutcome(
    result: AiToolResult(
      callId: call.id,
      name: call.name,
      outputJson: jsonEncode(output),
    ),
    cards: [?card],
  );
}
