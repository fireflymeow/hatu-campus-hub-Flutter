import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../app/app_providers.dart';
import '../app/feature_query_provider.dart';
import 'grade_ranking_controller.dart';

final gradeRankingControllerProvider =
    FutureProvider.autoDispose<GradeRankingController?>((ref) async {
      final app = await ref.watch(appControllerProvider.future);
      final reader = watchFeatureReader(ref, app);
      if (reader == null) return null;
      final controller = GradeRankingController(reader);
      ref.onDispose(controller.dispose);
      return controller;
    });

final additionalPointsControllerProvider =
    FutureProvider.autoDispose<AdditionalPointsController?>((ref) async {
      final app = await ref.watch(appControllerProvider.future);
      final reader = watchFeatureReader(ref, app);
      if (reader == null) return null;
      final controller = AdditionalPointsController(reader);
      ref.onDispose(controller.dispose);
      return controller;
    });
