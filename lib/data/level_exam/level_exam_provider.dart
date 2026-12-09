import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../app/app_providers.dart';
import '../app/feature_query_provider.dart';
import 'level_exam_controller.dart';

final levelExamScoresControllerProvider =
    FutureProvider.autoDispose<LevelExamScoresController?>((ref) async {
      final app = await ref.watch(appControllerProvider.future);
      final reader = watchFeatureReader(ref, app);
      if (reader == null) return null;
      final controller = LevelExamScoresController(reader);
      ref.onDispose(controller.dispose);
      return controller;
    });

final levelExamApplicationsControllerProvider =
    FutureProvider.autoDispose<LevelExamApplicationsController?>((ref) async {
      final app = await ref.watch(appControllerProvider.future);
      final reader = watchFeatureReader(ref, app);
      if (reader == null) return null;
      final controller = LevelExamApplicationsController(reader);
      ref.onDispose(controller.dispose);
      return controller;
    });
