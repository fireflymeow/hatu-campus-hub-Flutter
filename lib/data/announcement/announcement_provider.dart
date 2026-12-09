import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../app/app_providers.dart';
import '../app/feature_query_provider.dart';
import 'announcement_controller.dart';

final announcementsControllerProvider =
    FutureProvider.autoDispose<AnnouncementsController?>((ref) async {
      final app = await ref.watch(appControllerProvider.future);
      final reader = watchFeatureReader(ref, app);
      if (reader == null) return null;
      final controller = AnnouncementsController(reader);
      ref.onDispose(controller.dispose);
      return controller;
    });

final messageSummaryControllerProvider =
    FutureProvider.autoDispose<MessageSummaryController?>((ref) async {
      final app = await ref.watch(appControllerProvider.future);
      final reader = watchFeatureReader(ref, app);
      if (reader == null) return null;
      final controller = MessageSummaryController(reader);
      ref.onDispose(controller.dispose);
      return controller;
    });
