import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hatucampushub/data/classroom/classroom_messages.dart';
import 'package:hatucampushub/data/classroom/classroom_models.dart';
import 'package:hatucampushub/data/classroom/classroom_query_controller.dart';
import 'package:hatucampushub/data/classroom/classroom_repository.dart';
import 'package:hatucampushub/data/core/feature_error.dart';
import 'package:hatucampushub/data/core/feature_response.dart';
import 'package:hatucampushub/data/core/school_errors.dart';
import 'package:hatucampushub/data/core/week_date.dart';
import 'package:hatucampushub/l10n/generated/app_localizations_zh.dart';

void main() {
  final day = WeekDate.parse('2025-03-10');
  final strings = AppLocalizationsZh();

  ClassroomQueryController open(FakeSchool school) {
    final controller = ClassroomQueryController(school.request, today: day);
    addTearDown(controller.dispose);
    return controller;
  }

  test('theFiltersArriveAndTheFirstQueryRunsByItself', () async {
    final school = FakeSchool();
    final holder = open(school);
    final state = await until(
      'first query',
      () => holder.state,
      (state) => state.searched && !state.busy,
    );
    expect(state.nodes, [1, 2, 3, 4]);
    expect(state.campuses.single.label, '主校区');
    expect(state.endDate, day.addDays(10));
    expect(state.start, 1);
    expect(state.end, 1);
    expect(state.filtersReady, isTrue);
    expect(state.buildingsReady, isTrue);
    expect(state.rooms.map((room) => room.name), ['A101']);
    expect(state.draft, state.applied);
    expect(state.error, isNull);
  });

  test('theAppliedSnapshotIsTheScopeThatWasSent', () async {
    final school = FakeSchool();
    final holder = open(school);
    await until(
      'filters',
      () => holder.state,
      (state) => state.filtersReady && !state.busy,
    );
    holder.selectDate(day.addDays(1));
    holder.selectStart(2, true);
    holder.selectEnd(3, true);
    holder.runQuery();
    final state = await until(
      'query',
      () => holder.state,
      (state) => state.searched && !state.busy && state.applied?.start == 2,
    );
    expect(state.applied?.date, day.addDays(1));
    expect(state.applied?.start, 2);
    expect(state.applied?.end, 3);
    expect(state.applied?.quickMode, isNull);
  });

  test('anEmptyNodeListIsAFilterFailureAndNoQueryIsSent', () async {
    final school = FakeSchool()..nodes = const {'data': <Object?>[]};
    final holder = open(school);
    final state = await until(
      'filter failure',
      () => holder.state,
      (state) => state.filterError != null && !state.busy,
    );
    expect(
      classroomFilterMessage(state.filterError, strings),
      strings.classroomNoValidNodes,
    );
    expect(state.filtersReady, isFalse);
    expect(state.searched, isFalse);
    expect(school.asked, isNot(contains(ClassroomRepository.idlePath)));
  });

  test('pickingAnotherCampusReloadsItsBuildingsAndClearsThePick', () async {
    final school = FakeSchool();
    final holder = open(school);
    await until(
      'filters',
      () => holder.state,
      (state) => state.filtersReady && state.buildingsReady && !state.busy,
    );
    holder.selectBuilding(const ClassroomChoice('b1', '2号楼'));
    school.buildings = choiceRows('buildingId', 'buildingName', {'b2': '3号楼'});
    holder.selectCampus(const ClassroomChoice('c2', '分校区'));
    final state = await until(
      'buildings',
      () => holder.state,
      (state) =>
          state.buildings.map((choice) => choice.id).join() == 'b2' &&
          !state.buildingBusy,
    );
    expect(state.campus.id, 'c2');
    expect(state.building, ClassroomChoice.all);
  });

  test('aDateBeyondTheSchoolRangeIsRejectedWithoutARequest', () async {
    final school = FakeSchool();
    final holder = open(school);
    await until(
      'first query',
      () => holder.state,
      (state) => state.searched && !state.busy,
    );
    final requestsBefore = school.asked
        .where((path) => path == ClassroomRepository.idlePath)
        .length;
    holder.selectDate(day.addDays(30));
    final state = await until(
      'range error',
      () => holder.state,
      (state) => state.error != null,
    );
    expect(state.error, isA<ClassroomDateOutOfRange>());
    expect(state.canQuery, isFalse);
    holder.runQuery();
    expect(
      school.asked.where((path) => path == ClassroomRepository.idlePath).length,
      requestsBefore,
    );
    expect(
      classroomQueryMessage(state.error, strings),
      strings.classroomDateOutOfRange,
    );
  });

  test('movingTheDateBackIntoRangeClearsTheRangeComplaint', () async {
    final holder = open(FakeSchool());
    await until(
      'first query',
      () => holder.state,
      (state) => state.searched && !state.busy,
    );
    holder.selectDate(day.addDays(30));
    await until(
      'range error',
      () => holder.state,
      (state) => state.error is ClassroomDateOutOfRange,
    );
    holder.selectDate(day.addDays(1));
    final state = await until(
      'cleared',
      () => holder.state,
      (state) => state.error == null,
    );
    expect(state.dateValid, isTrue);
  });

  test('aQuickModeCoversItsOwnNodeRange', () async {
    final holder = open(FakeSchool());
    await until(
      'filters',
      () => holder.state,
      (state) => state.filtersReady && !state.busy,
    );
    holder.applyQuickMode('M', (1, 4));
    expect(holder.state.start, 1);
    expect(holder.state.end, 4);
    expect(holder.state.quickMode, 'M');
    expect(holder.state.draft.quickMode, 'M');
  });

  test('anExpiredSessionIsReportedAsAnAuthenticationFailure', () async {
    final school = FakeSchool()
      ..roomFailure = const SchoolAuthenticationException();
    final holder = open(school);
    final state = await until(
      'auth failure',
      () => holder.state,
      (state) => state.error != null && !state.busy,
    );
    expect(
      state.error,
      isA<ClassroomSyncFailure>().having(
        (failure) => failure.error,
        'error',
        isA<AuthFailed>(),
      ),
    );
    expect(state.authFailure, isTrue);
    expect(
      classroomQueryMessage(state.error, strings),
      strings.schoolErrorSessionExpired,
    );
  });

  test('离页取消首次查询，返回时重试，成功后再次返回不重复请求', () async {
    final gate = Completer<FeatureResponse>();
    final school = FakeSchool();
    school.roomHandler = (params, token) => gate.future;
    final holder = open(school);
    await until(
      'query in flight',
      () => holder.state,
      (state) =>
          state.busy && school.asked.contains(ClassroomRepository.idlePath),
    );
    holder.setPageActive(false);
    final state = await until(
      'left page',
      () => holder.state,
      (state) => !state.busy,
    );
    expect(state.pageActive, isFalse);
    expect(state.searched, isFalse);
    expect(holder.state.rooms, isEmpty);
    school.roomHandler = (params, token) async => roomBody('重新查询');
    holder.setPageActive(true);
    await until(
      'query resumed',
      () => holder.state,
      (state) => state.searched && !state.busy,
    );
    gate.complete(roomBody('迟到'));
    await Future<void>.delayed(Duration.zero);
    expect(holder.state.rooms.single.name, '重新查询');
    holder
      ..setPageActive(false)
      ..setPageActive(true);
    expect(
      school.asked.where((path) => path == ClassroomRepository.idlePath),
      hasLength(2),
    );
  });

  test('重试筛选成功后自动执行首次查询', () async {
    final school = FakeSchool()..nodes = const {'data': <Object?>[]};
    final holder = open(school);
    await holder.ready;
    expect(holder.state.filterError, isNotNull);
    expect(school.asked, isNot(contains(ClassroomRepository.idlePath)));
    school.nodes = {
      'data': [
        {'nodeName': '1'},
      ],
    };
    holder.reloadFilters();
    final state = await until(
      'query',
      () => holder.state,
      (state) => state.searched && !state.busy,
    );
    expect(state.searched, isTrue);
    expect(
      school.asked.where((path) => path == ClassroomRepository.nodesPath),
      hasLength(2),
    );
    expect(
      school.asked.where((path) => path == ClassroomRepository.idlePath),
      hasLength(1),
    );
  });

  test('过滤重载和查询分别维护忙碌状态', () async {
    final school = FakeSchool();
    Completer<FeatureResponse>? nodes;
    final holder = ClassroomQueryController((path, params, {cancelToken}) {
      if (path == ClassroomRepository.nodesPath && nodes != null) {
        return nodes.future;
      }
      return school.request(path, params, cancelToken: cancelToken);
    }, today: day);
    addTearDown(holder.dispose);
    await holder.ready;
    final rooms = Completer<FeatureResponse>();
    school.roomHandler = (_, _) => rooms.future;
    nodes = Completer<FeatureResponse>();
    holder.runQuery();
    holder.reloadFilters();
    rooms.complete(roomBody('在途查询'));
    await until(
      '查询返回',
      () => holder.state,
      (state) => state.rooms.single.name == '在途查询',
    );
    expect(holder.state.busy, isTrue);
    holder.setPageActive(false);
    expect(holder.state.busy, isTrue);
    nodes.complete(FeatureResponse(school.nodes));
    await until('过滤完成', () => holder.state, (state) => !state.busy);
  });

  test('重载与释放会取消各组筛选请求', () async {
    final tokens = <String, List<CancelToken>>{};
    final pending = Completer<FeatureResponse>();
    final holder = ClassroomQueryController((path, params, {cancelToken}) {
      tokens.putIfAbsent(path, () => []).add(cancelToken!);
      return pending.future;
    }, today: day);
    expect(
      tokens[ClassroomRepository.nodesPath]!.single,
      same(tokens[ClassroomRepository.campusesPath]!.single),
    );
    expect(
      tokens[ClassroomRepository.nodesPath]!.single,
      same(tokens[ClassroomRepository.datesPath]!.single),
    );
    holder.reloadFilters();
    holder.reloadTypes();
    holder.selectCampus(const ClassroomChoice('new', '新校区'));
    for (final group in tokens.values) {
      expect(group, hasLength(2));
      expect(group.first.isCancelled, isTrue);
      expect(group.last.isCancelled, isFalse);
    }
    holder.dispose();
    for (final group in tokens.values) {
      expect(group.last.isCancelled, isTrue);
    }
    pending.complete(FeatureResponse(const {'data': []}));
  });

  test('refreshingTheFiltersKeepsTheAppliedResult', () async {
    final school = FakeSchool();
    final holder = open(school);
    final loaded = await until(
      'first query',
      () => holder.state,
      (state) => state.searched && !state.busy,
    );
    final applied = loaded.applied;
    school.endDate = '2025-03-25';
    holder.reloadFilters();
    final state = await until(
      'filters reloaded',
      () => holder.state,
      (state) =>
          state.endDate == day.addDays(15) && !state.busy && state.filtersReady,
    );
    expect(state.applied, applied);
  });

  test('aFailedBuildingLoadBlocksTheQueryAndCanBeRetried', () async {
    final school = FakeSchool();
    var failBuildings = true;
    final holder = ClassroomQueryController((path, params, {cancelToken}) {
      if (path == ClassroomRepository.buildingsPath && failBuildings) {
        throw Exception('building api down');
      }
      return school.request(path, params, cancelToken: cancelToken);
    }, today: day);
    addTearDown(holder.dispose);
    final failed = await until(
      'building failure',
      () => holder.state,
      (state) => state.buildingError != null && !state.buildingBusy,
    );
    expect(
      classroomBuildingMessage(failed.buildingError, strings),
      'building api down',
    );
    expect(failed.canQuery, isFalse);
    expect(failed.rooms, isEmpty);
    failBuildings = false;
    holder.reloadBuildings();
    final recovered = await until(
      'building retry',
      () => holder.state,
      (state) => state.searched && state.canQuery,
    );
    expect(recovered.buildingError, isNull);
    expect(recovered.buildings.single.id, 'b1');
    expect(recovered.rooms.single.name, 'A101');
  });

  test('aNewIdleQueryDropsTheResultOfTheOneItReplaced', () async {
    final first = Completer<FeatureResponse>();
    final second = Completer<FeatureResponse>();
    final calls = <({Map<String, String> params, CancelToken? token})>[];
    final school = FakeSchool();
    school.roomHandler = (params, token) {
      calls.add((params: params, token: token));
      return calls.length == 1 ? first.future : second.future;
    };
    final holder = open(school);
    await until(
      'first rooms',
      () => holder.state,
      (state) => state.busy && calls.length == 1,
    );
    holder.selectDate(day.addDays(1));
    holder.runQuery();
    await until('second rooms', () => calls.length, (value) => value == 2);
    expect(calls.first.token?.isCancelled, isTrue);
    expect(calls.last.params, holder.state.draft.parameters());
    expect(calls.last.params, isNot(calls.first.params));
    first.complete(roomBody('旧教室'));
    await Future<void>.delayed(const Duration(milliseconds: 30));
    expect(holder.state.rooms, isEmpty);
    expect(holder.state.searched, isFalse);
    second.complete(roomBody('新教室'));
    final state = await until(
      'new result',
      () => holder.state,
      (state) => state.searched && !state.busy,
    );
    expect(state.rooms.single.name, '新教室');
    expect(state.applied?.date, day.addDays(1));
  });

  test('aStaleBuildingResponseCannotReplaceTheCampusNowSelected', () async {
    final first = Completer<FeatureResponse>();
    final second = Completer<FeatureResponse>();
    var calls = 0;
    final school = FakeSchool();
    final holder = ClassroomQueryController((path, params, {cancelToken}) {
      if (path == ClassroomRepository.buildingsPath) {
        calls++;
        return calls == 1 ? first.future : second.future;
      }
      return school.request(path, params, cancelToken: cancelToken);
    }, today: day);
    addTearDown(holder.dispose);
    await until('first buildings', () => calls, (value) => value == 1);
    holder.selectCampus(const ClassroomChoice('c2', '分校区'));
    await until('second buildings', () => calls, (value) => value == 2);
    first.complete(
      FeatureResponse(choiceRows('buildingId', 'buildingName', {'b1': '2号楼'})),
    );
    await Future<void>.delayed(const Duration(milliseconds: 30));
    expect(holder.state.buildings, isEmpty);
    second.complete(
      FeatureResponse(choiceRows('buildingId', 'buildingName', {'b2': '3号楼'})),
    );
    final state = await until(
      'current buildings',
      () => holder.state,
      (state) => state.buildingsReady && !state.buildingBusy,
    );
    expect(state.buildings.single.id, 'b2');
    expect(state.building, ClassroomChoice.all);
  });
}

Future<T> until<T>(
  String what,
  T Function() read,
  bool Function(T value) done,
) async {
  final deadline = DateTime.now().add(const Duration(seconds: 5));
  while (DateTime.now().isBefore(deadline)) {
    final value = read();
    if (done(value)) return value;
    await Future<void>.delayed(const Duration(milliseconds: 5));
  }
  fail('$what timed out: ${read()}');
}

FeatureResponse roomBody(String name) => FeatureResponse({
  'data': [
    {'classroomName': name, 'classroomId': 'r1'},
  ],
});

JsonObject choiceRows(String id, String label, Map<String, String> pairs) => {
  'data': [
    for (final entry in pairs.entries) {id: entry.key, label: entry.value},
  ],
};

class FakeSchool {
  JsonObject nodes = {
    'data': [
      for (final node in [1, 2, 3, 4]) {'nodeName': '$node'},
    ],
  };
  JsonObject campuses = choiceRows('campusId', 'campusName', {'c1': '主校区'});
  String? endDate = '2025-03-20';
  JsonObject buildings = choiceRows('buildingId', 'buildingName', {
    'b1': '2号楼',
  });
  JsonObject roomPayload = roomBody('A101').body;
  Exception? roomFailure;
  final asked = <String>[];
  Future<FeatureResponse> Function(
    Map<String, String> params,
    CancelToken? token,
  )?
  roomHandler;

  Future<FeatureResponse> request(
    String path,
    Map<String, String> params, {
    CancelToken? cancelToken,
  }) async {
    asked.add(path);
    if (path == ClassroomRepository.idlePath && roomHandler != null) {
      return roomHandler!(params, cancelToken);
    }
    if (path == ClassroomRepository.idlePath && roomFailure != null) {
      throw roomFailure!;
    }
    return FeatureResponse(switch (path) {
      ClassroomRepository.nodesPath => nodes,
      ClassroomRepository.campusesPath => campuses,
      ClassroomRepository.datesPath => <String, Object?>{
        'data': <Object?>[
          <String, Object?>{'endDate': endDate ?? ''},
        ],
      },
      ClassroomRepository.typesPath => choiceRows('dm', 'dmmc', {'t1': '普通教室'}),
      ClassroomRepository.buildingsPath => buildings,
      ClassroomRepository.idlePath => roomPayload,
      _ => <String, Object?>{},
    });
  }
}
