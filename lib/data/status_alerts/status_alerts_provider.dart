import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../app/app_providers.dart';
import '../app/feature_query_provider.dart';
import 'status_alerts_controller.dart';

final statusWarningsControllerProvider =
    FutureProvider.autoDispose<StatusWarningsController?>((ref) async {
      final app = await ref.watch(appControllerProvider.future);
      final reader = watchFeatureReader(ref, app);
      if (reader == null) return null;
      final controller = StatusWarningsController(reader);
      ref.onDispose(controller.dispose);
      return controller;
    });

final statusAlienationsControllerProvider =
    FutureProvider.autoDispose<StatusAlienationsController?>((ref) async {
      final app = await ref.watch(appControllerProvider.future);
      final reader = watchFeatureReader(ref, app);
      if (reader == null) return null;
      final controller = StatusAlienationsController(reader);
      ref.onDispose(controller.dispose);
      return controller;
    });
