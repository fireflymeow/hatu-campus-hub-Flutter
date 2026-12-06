import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../app/app_controller.dart';
import '../app/app_providers.dart';
import '../core/feature_response.dart';
import 'borrow_records_controller.dart';
import 'classroom_parser.dart';
import 'classroom_query_controller.dart';
import 'classroom_repository.dart';

final classroomQueryControllerProvider =
    FutureProvider.autoDispose<ClassroomQueryController>((ref) async {
      final app = await ref.watch(appControllerProvider.future);
      final isCurrent = _watchScope(ref, app);
      final controller = ClassroomQueryController(
        (path, params, {cancelToken}) => _read(app, path, params, cancelToken),
        isCurrent: isCurrent,
      );
      ref.onDispose(controller.dispose);
      return controller;
    });

final borrowRecordsControllerProvider =
    FutureProvider.autoDispose<BorrowRecordsController>((ref) async {
      final app = await ref.watch(appControllerProvider.future);
      final isCurrent = _watchScope(ref, app);
      final controller = BorrowRecordsController(
        (path, params, {cancelToken}) => _read(app, path, params, cancelToken),
        isCurrent: isCurrent,
      );
      ref.onDispose(controller.dispose);
      return controller;
    });

bool Function() _watchScope(Ref ref, AppController app) {
  if (!ref.mounted) throw StateError('Classroom provider disposed');
  (String, int, bool) scope() =>
      (app.state.account, app.featureGeneration, app.accountTransitioning);
  final current = ref.watch(appStateProvider.select((_) => scope()));
  return () => !app.accountTransitioning && scope() == current;
}

Future<FeatureResponse> _read(
  AppController app,
  String path,
  Map<String, String> params,
  CancelToken? cancelToken,
) {
  return app.requestFeature(
    path,
    params,
    validate: (body) => _validate(path, body),
    allowFallback:
        path != ClassroomRepository.idlePath &&
        path != ClassroomRepository.nodesPath,
    cancelToken: cancelToken,
  );
}

void _validate(String path, JsonObject body) {
  switch (path) {
    case ClassroomRepository.nodesPath:
      ClassroomParser.nodes(body);
    case ClassroomRepository.campusesPath:
      ClassroomParser.choices(body, 'campusId', 'campusName');
    case ClassroomRepository.buildingsPath:
      ClassroomParser.choices(body, 'buildingId', 'buildingName');
    case ClassroomRepository.datesPath:
      ClassroomParser.endDate(body);
    case ClassroomRepository.typesPath:
      ClassroomParser.choices(body, 'dm', 'dmmc');
    case ClassroomRepository.idlePath:
      ClassroomParser.rooms(body);
    case ClassroomRepository.borrowRecordsPath:
      ClassroomParser.records(body);
    default:
      throw ArgumentError('Unsupported classroom read');
  }
}
