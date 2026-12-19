import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hatucampushub/app/app.dart';
import 'package:hatucampushub/data/ai/ai_shared_import.dart';
import 'package:hatucampushub/data/app/app_providers.dart';
import 'package:hatucampushub/data/app/foreground_refresh_connector.dart';
import 'package:hatucampushub/data/diagnostics/diagnostic_event_log.dart';
import 'package:hatucampushub/data/plugins/bundled_plugin_suites.dart';
import 'package:hatucampushub/data/reminder/android_reminder_platform.dart';
import 'package:hatucampushub/data/reminder/schedule_focus_target.dart';
import 'package:hatucampushub/data/widget/widget_sync_connector.dart';
import 'package:hatucampushub/ui/shell/destination.dart';
import 'package:hatucampushub/ui/shell/navigation_state.dart';

Future<void> main() {
  WidgetsFlutterBinding.ensureInitialized();
  return startApp(ProviderContainer());
}

Future<void> startApp(ProviderContainer container) async {
  DiagnosticErrorHooks.install(container.read(diagnosticEventLogProvider));
  // 首启播种随包官方套组：不阻塞首帧，失败只降级为未安装。
  unawaited(seedBundledPluginSuites(container));
  unawaited(connectAiSystemShare(container));
  unawaited(connectAndroidWidgets(container));
  final platform = container.read(reminderPlatformProvider);
  if (platform is AndroidReminderPlatform) {
    var showing = false;
    // showApp 由原生端在 Activity 附着后独立发送，后台引擎只处理提醒。
    await platform.connect(
      reminders: () => container.read(reminderControllerProvider.future),
      showApp: () {
        if (showing) return;
        showing = true;
        _mountApp(container, const _ForegroundReminders());
      },
      openReminder: (payload) async {
        final app = await container.read(appControllerProvider.future);
        if (await app.openReminderPayload(payload)) {
          container
              .read(currentDestinationProvider.notifier)
              .select(AppDestination.timetable);
        }
      },
      openScheduleReminder: (payload) async {
        if (container
            .read(scheduleFocusTargetProvider.notifier)
            .focusFromPayload(payload)) {
          container
              .read(currentDestinationProvider.notifier)
              .select(AppDestination.schedule);
        }
      },
    );
  } else {
    _mountApp(container, const HatuApp());
  }
}

void _mountApp(ProviderContainer container, Widget child) {
  runApp(UncontrolledProviderScope(container: container, child: child));
}

class _ForegroundReminders extends ConsumerStatefulWidget {
  const _ForegroundReminders();

  @override
  ConsumerState<_ForegroundReminders> createState() =>
      _ForegroundRemindersState();
}

class _ForegroundRemindersState extends ConsumerState<_ForegroundReminders>
    with WidgetsBindingObserver {
  final _foreground = StreamController<bool>.broadcast();
  ForegroundRefreshConnector? _refreshConnector;
  WidgetSyncConnector? _widgetSyncConnector;
  bool _drewFirstFrame = false;

  @override
  void initState() {
    super.initState();
    final binding = WidgetsBinding.instance;
    binding.addObserver(this);
    binding.addPostFrameCallback((_) {
      if (!mounted) return;
      _drewFirstFrame = true;
      final resumed = binding.lifecycleState == AppLifecycleState.resumed;
      _refreshConnector = ForegroundRefreshConnector(
        foreground: _foreground.stream,
        initiallyForeground: resumed,
        refresh: _refreshOnForeground,
      );
      _widgetSyncConnector = WidgetSyncConnector(
        ProviderScope.containerOf(context, listen: false),
      );
      if (resumed) {
        unawaited(_reconcile());
      }
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _widgetSyncConnector?.dispose();
    unawaited(_refreshConnector?.dispose());
    unawaited(_foreground.close());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => const HatuApp();

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (!_drewFirstFrame) return;
    final resumed = state == AppLifecycleState.resumed;
    if (!_foreground.isClosed) {
      _foreground.add(resumed);
    }
    if (resumed) {
      _widgetSyncConnector?.scheduleSync(force: true);
      unawaited(_reconcile());
    }
  }

  Future<void> _reconcile() async {
    try {
      final reminders = await ref.read(reminderControllerProvider.future);
      await reminders.reconcile();
    } on Object {
      // 系统提醒失败不应中断前台恢复。
    }
  }

  Future<void> _refreshOnForeground() async {
    if (!mounted) return;
    final state = ref.read(appStateProvider).value;
    if (state == null || state.account.isEmpty || state.restoring) return;
    try {
      final controller = await ref.read(appControllerProvider.future);
      await controller.refresh();
    } on Object {
      // 前台自动同步失败不应中断界面恢复。
    }
  }
}
