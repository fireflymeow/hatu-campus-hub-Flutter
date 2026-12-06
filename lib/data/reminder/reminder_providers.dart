import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../app/app_providers.dart';
import 'reminder_models.dart';

export '../app/app_providers.dart'
    show reminderControllerProvider, reminderPlatformProvider;

final _reminderChangesProvider = StreamProvider<int>((ref) async* {
  final controller = await ref.watch(reminderControllerProvider.future);
  yield* controller.changes;
});

final reminderSettingsProvider = FutureProvider<ReminderSettings>((ref) async {
  ref.watch(_reminderChangesProvider);
  final controller = await ref.watch(reminderControllerProvider.future);
  return controller.courses.store.settings();
});

final reminderDiagnosticsProvider = FutureProvider<ReminderDiagnostics>((
  ref,
) async {
  ref.watch(_reminderChangesProvider);
  final controller = await ref.watch(reminderControllerProvider.future);
  return controller.courses.diagnostics();
});

final reminderPermissionGuideProvider = FutureProvider<bool>((ref) async {
  final app = ref.watch(appStateProvider).value;
  if (app == null ||
      !app.authenticated ||
      app.syncing ||
      app.lastSuccessAt == 0) {
    return false;
  }
  ref.watch(_reminderChangesProvider);
  final controller = await ref.watch(reminderControllerProvider.future);
  return controller.courses.permissionGuidePending(app.account);
});
