import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../app/app_providers.dart';
import '../app/feature_query_provider.dart';
import 'cultivate_controller.dart';

final cultivateCoursesControllerProvider =
    FutureProvider.autoDispose<CultivateCoursesController?>((ref) async {
      final app = await ref.watch(appControllerProvider.future);
      final reader = watchFeatureReader(ref, app);
      if (reader == null) return null;
      final controller = CultivateCoursesController(reader);
      ref.onDispose(controller.dispose);
      return controller;
    });

final cultivateOverviewControllerProvider =
    FutureProvider.autoDispose<CultivateOverviewController?>((ref) async {
      final app = await ref.watch(appControllerProvider.future);
      final reader = watchFeatureReader(ref, app);
      if (reader == null) return null;
      final controller = CultivateOverviewController(reader);
      ref.onDispose(controller.dispose);
      return controller;
    });
