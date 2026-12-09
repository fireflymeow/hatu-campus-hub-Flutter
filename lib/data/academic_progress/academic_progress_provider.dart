import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../app/app_providers.dart';
import '../app/feature_query_provider.dart';
import 'academic_progress_controller.dart';

final academicProgressControllerProvider =
    FutureProvider.autoDispose<AcademicProgressController?>((ref) async {
      final app = await ref.watch(appControllerProvider.future);
      final reader = watchFeatureReader(ref, app);
      if (reader == null) return null;
      final controller = AcademicProgressController(reader);
      ref.onDispose(controller.dispose);
      return controller;
    });
