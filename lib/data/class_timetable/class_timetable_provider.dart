import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../app/app_providers.dart';
import '../app/feature_query_provider.dart';
import 'class_timetable_controller.dart';

final classTimetableControllerProvider =
    FutureProvider.autoDispose<ClassTimetableController?>((ref) async {
      final app = await ref.watch(appControllerProvider.future);
      final reader = watchFeatureReader(ref, app);
      if (reader == null) return null;
      final controller = ClassTimetableController(reader);
      ref.onDispose(controller.dispose);
      return controller;
    });
