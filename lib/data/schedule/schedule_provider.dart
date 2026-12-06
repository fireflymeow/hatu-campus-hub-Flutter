import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../ai/ai_providers.dart';
import '../app/app_providers.dart';
import 'schedule_controller.dart';
import 'schedule_import_api.dart';
import 'schedule_models.dart';

final scheduleControllerProvider =
    FutureProvider.autoDispose<ScheduleController>((ref) async {
      final appFuture = ref.watch(appControllerProvider.future),
          storeFuture = ref.watch(appStoreProvider.future);
      final app = await appFuture;
      if (!ref.mounted) throw StateError('Disposed schedule provider');
      ref.watch(
        appStateProvider.select(
          (value) => (
            value.value?.account,
            app.featureGeneration,
            app.accountTransitioning,
          ),
        ),
      );
      final account = app.state.account, generation = app.featureGeneration;
      final store = await storeFuture;
      if (!ref.mounted) throw StateError('Disposed schedule provider');
      // 与 AI 设置共用同一份存储实例，确保读取与更新一致。
      final aiConfigStore = await ref.watch(aiConfigStoreProvider.future);
      if (!ref.mounted) throw StateError('Disposed schedule provider');
      final api = ScheduleImportApi(
        aiConfigStore,
        aiClient: ref.watch(aiClientProvider),
      );
      final holder = ScheduleController(
        ScheduleOwner.fromAccount(account),
        store.schedules,
        api.call,
        onSaved: app.reminders?.scheduleChanged,
        current: () =>
            !app.accountTransitioning &&
            app.state.account == account &&
            app.featureGeneration == generation,
      );
      ref.onDispose(() {
        holder.dispose();
        api.close();
      });
      await holder.load();
      return holder;
    });

final scheduleAiConfiguredProvider = FutureProvider.autoDispose<bool>((
  ref,
) async {
  ref.watch(
    aiSettingsProvider.select((value) {
      final settings = value.value;
      return (settings?.scheduleProvider, settings?.scheduleModel);
    }),
  );
  final aiStore = await ref.watch(aiConfigStoreProvider.future);
  if (!ref.mounted) {
    throw StateError('Disposed schedule config provider');
  }
  return await resolveScheduleModel(aiStore) != null;
});
