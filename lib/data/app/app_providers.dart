import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/academic_suite_data.dart';
import '../core/school_cache_database.dart';
import '../library/library_browser_store.dart';
import '../library/library_providers.dart';
import '../login/school_browser_cleaner.dart';
import '../plugins/plugin_manager.dart';
import '../reminder/android_reminder_platform.dart';
import '../reminder/course_reminder_scheduler.dart';
import '../reminder/reminder_controller.dart';
import '../reminder/reminder_ports.dart';
import '../reminder/schedule_reminder_scheduler.dart';
import '../security/credential_vault.dart';
import '../security/password_protection.dart';
import '../security/secure_secret_store.dart';
import '../security/session_vault.dart';
import 'app_controller.dart';
import 'app_state.dart';
import 'app_store.dart';

final reminderPlatformProvider = Provider<ReminderPlatform>(
  (ref) => !kIsWeb && Platform.isAndroid
      ? const AndroidReminderPlatform()
      : const NoopReminderPlatform(),
);

final schoolBrowserCleanerProvider = Provider<SchoolBrowserOriginCleaner>(
  (_) => InAppWebViewSchoolBrowserCleaner(),
);

final appStoreProvider = FutureProvider<AppStore>((ref) async {
  final handoff = ref.watch(_handoffProvider);
  final database = await SchoolCacheDatabase.open();
  if (!ref.mounted) {
    await database.close();
    throw StateError('App store disposed');
  }
  ref.onDispose(
    () => unawaited(
      Future.microtask(() async {
        try {
          await handoff.pending;
        } finally {
          await database.close();
        }
      }),
    ),
  );
  return AppStore(database);
});

final academicStoreProvider = FutureProvider<AppStore>((ref) async {
  final id = ref.watch(
    activeTimetableSuiteProvider.select((suite) => suite?.id),
  );
  final device = await ref.watch(appStoreProvider.future);
  return device.forAcademicSuite(id ?? '');
});

final _handoffProvider = Provider((_) => _AcademicHandoff());

class _AcademicHandoff {
  Future<void>? pending;
}

final appControllerProvider = FutureProvider<AppController>((ref) async {
  // 清单未就绪时套组作用域未知；先等清单（失败按原路径向上报错），
  // 再注册套组依赖，避免先落到空作用域建控制器，再随清单就绪丢弃重建。
  if (ref.read(installedPluginsProvider).isLoading) {
    await ref.read(installedPluginsProvider.future);
    if (!ref.mounted) throw StateError('App controller disposed');
  }
  final suite = ref.watch(
    activeTimetableSuiteProvider.select(
      (s) => (
        id: s?.id,
        driver: s?.contributes.timetable?.driver,
        webLoginUrl: s?.contributes.timetable?.webLoginUrl,
      ),
    ),
  );
  final handoff = ref.watch(_handoffProvider);
  final platform = ref.watch(reminderPlatformProvider);
  final storeFuture = ref.watch(academicStoreProvider.future);
  final store = await storeFuture;
  if (!ref.mounted) throw StateError('App controller disposed');
  final runtime = AcademicSuiteRuntime.forSuite(suite.id ?? '');
  await handoff.pending;
  await runtime.draining;
  if (!ref.mounted) throw StateError('App controller disposed');
  final secrets = FlutterSecretStorage.academicSuite(suite.id ?? '');
  final reminders = ReminderController(
    CourseReminderScheduler(
      store: store.reminders,
      platform: platform,
      activeAccount: store.activeAccount,
      readTimetable: store.timetable.load,
    ),
    ScheduleReminderScheduler(
      store: store.reminders,
      schedules: store.schedules,
      platform: platform,
      activeAccount: store.activeAccount,
    ),
  );
  final libraryCleaner = ref.read(libraryBrowserCleanerProvider);
  final schoolCleaner = ref.read(schoolBrowserCleanerProvider);
  final schoolOrigins = <String>[
    if (suite.webLoginUrl != null && suite.webLoginUrl!.trim().isNotEmpty)
      suite.webLoginUrl!.trim(),
  ];
  final libraryCredentials = CredentialVault(
    purpose: SecretPurpose.libraryPassword,
    storage: ref.read(librarySecretStorageProvider),
    probe: ref.read(libraryKeySecurityProbeProvider),
  );
  final controller = AppController(
    store: store,
    sessions: SessionVault(storage: secrets),
    resumedSession: runtime.session,
    schoolLoginEnabled: suite.driver == 'qiangzhi_app',
    credentials: CredentialVault(storage: secrets),
    hasPendingBorrow: store.borrows.pending,
    reminders: reminders,
    schoolBrowserCleaner: schoolCleaner,
    schoolBrowserOrigins: schoolOrigins,
    onClearAccount: (_) async {
      await Future.wait([
        libraryCredentials.clear(),
        libraryCleaner.clearOnLogout(),
      ]);
    },
  );
  Future<void> stop() {
    runtime.session = controller.resumableSession;
    runtime.stop = null;
    return handoff.pending = runtime.draining = controller
        .dispose()
        .then((_) => reminders.suspendCourses())
        .whenComplete(reminders.dispose);
  }

  runtime.stop = stop;
  ref.onDispose(() {
    if (runtime.stop == stop) unawaited(stop());
  });
  unawaited(controller.initialize());
  return controller;
});

final reminderControllerProvider = FutureProvider<ReminderController>(
  (ref) async => (await ref.watch(appControllerProvider.future)).reminders!,
);

final appStateProvider = StreamProvider<AppState>((ref) {
  final controller = ref.watch(appControllerProvider.future);
  return Stream.multi((output) async {
    StreamSubscription<AppState>? subscription;
    var cancelled = false;
    output.onCancel = () async {
      cancelled = true;
      await subscription?.cancel();
    };
    output.add(const AppState());
    try {
      final app = await controller;
      if (cancelled) return;
      subscription = app.changes.listen(
        output.addSync,
        onDone: output.closeSync,
      );
      output.addSync(app.state);
    } on Object catch (error, stack) {
      if (cancelled) return;
      output.addError(error, stack);
      await output.close();
    }
  });
});
