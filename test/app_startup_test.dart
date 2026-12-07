import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hatucampushub/app/app.dart';
import 'package:hatucampushub/app/appearance_preferences.dart';
import 'package:hatucampushub/data/app/app_controller.dart';
import 'package:hatucampushub/data/app/app_providers.dart';
import 'package:hatucampushub/data/app/app_state.dart';
import 'package:hatucampushub/data/app/app_store.dart';
import 'package:hatucampushub/data/homework/homework_providers.dart';
import 'package:hatucampushub/data/reminder/android_reminder_platform.dart';
import 'package:hatucampushub/data/reminder/reminder_controller.dart';
import 'package:hatucampushub/main.dart' as entry;
import 'package:hatucampushub/ui/icons/icons.dart';
import 'package:hatucampushub/ui/shell/destination.dart';
import 'package:hatucampushub/ui/shell/homework_badge.dart';
import 'package:hatucampushub/ui/shell/navigation_state.dart';
import 'package:prism_ui/prism_ui.dart';

void main() {
  testWidgets('只有已定位课程的通知会从当前页面切到课表', (tester) async {
    const channel = MethodChannel('test/reminder-course-entry');
    final messenger = tester.binding.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(channel, (call) async {
      expect(call.method, 'ready');
      return null;
    });
    addTearDown(() {
      channel.setMethodCallHandler(null);
      messenger.setMockMethodCallHandler(channel, null);
    });

    final store = Completer<AppStore>();
    final app = _CourseReminderAppController();
    final container = ProviderContainer(
      overrides: [
        reminderPlatformProvider.overrideWithValue(
          const AndroidReminderPlatform(channel),
        ),
        appStoreProvider.overrideWith((_) => store.future),
        appControllerProvider.overrideWith((_) => app),
      ],
    );
    addTearDown(container.dispose);
    await entry.startApp(container);
    container
        .read(currentDestinationProvider.notifier)
        .select(AppDestination.schedule);

    Future<void> openCourse(String course) => messenger.handlePlatformMessage(
      channel.name,
      channel.codec.encodeMethodCall(
        MethodCall('openCourseReminder', {
          'reminder_course_ids': [course],
        }),
      ),
      (_) {},
    );

    await openCourse('missing');
    expect(container.read(currentDestinationProvider), AppDestination.schedule);
    await openCourse('located');
    expect(
      container.read(currentDestinationProvider),
      AppDestination.timetable,
    );
  });

  testWidgets('原生显示应用后首帧先上屏，再校准提醒与读取作业红点', (tester) async {
    const channel = MethodChannel('test/reminder-startup');
    final messenger = tester.binding.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(channel, (call) async {
      expect(call.method, 'ready');
      return null;
    });
    addTearDown(() {
      channel.setMethodCallHandler(null);
      messenger.setMockMethodCallHandler(channel, null);
    });
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final store = Completer<AppStore>();
    final reminders = _ReminderController();
    var badgeReads = 0;
    final container = ProviderContainer(
      overrides: [
        reminderPlatformProvider.overrideWithValue(
          const AndroidReminderPlatform(channel),
        ),
        appStoreProvider.overrideWith((_) => store.future),
        appStateProvider.overrideWith((_) => Stream.value(const AppState())),
        reminderControllerProvider.overrideWith((_) => reminders),
        homeworkDueSoonProvider.overrideWith((_) {
          badgeReads++;
          return true;
        }),
      ],
    );
    addTearDown(container.dispose);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await entry.startApp(container);
    expect(find.byType(HatuApp), findsNothing);
    expect(reminders.calls, 0);

    ({bool dock, int reminders, int badge})? firstFrame;
    tester.binding.addPostFrameCallback((_) {
      firstFrame = (
        dock: find.byType(NavigationDock).evaluate().isNotEmpty,
        reminders: reminders.calls,
        badge: badgeReads,
      );
    });
    await messenger.handlePlatformMessage(
      channel.name,
      channel.codec.encodeMethodCall(const MethodCall('showApp')),
      (_) {},
    );
    await tester.pump();
    expect(firstFrame, (dock: true, reminders: 0, badge: 0));
    expect(container.read(appearancePreferenceProvider).isLoading, isTrue);
    expect(reminders.calls, 1);
    await tester.pump();
    expect(badgeReads, 1);
    expect(
      tester.widget<HomeworkBadge>(find.byType(HomeworkBadge)).visible,
      isTrue,
    );

    final badge = find
        .descendant(
          of: find.byType(HomeworkBadge),
          matching: find.byWidgetPredicate(
            (widget) =>
                widget is CustomPaint && widget.foregroundPainter != null,
          ),
        )
        .first;
    final icon = find.descendant(
      of: find.byType(NavigationDock),
      matching: find.byWidgetPredicate(
        (widget) =>
            widget is AnimatedGlyph &&
            widget.glyph == AppDestination.homework.glyph,
      ),
    );
    final center = tester.getTopRight(icon) - tester.getTopLeft(badge);
    final size = tester.getSize(badge);
    expect(
      (Offset.zero & size).deflate(AppCorner.sm / 2).contains(center),
      isTrue,
    );
    final painter = tester.widget<CustomPaint>(badge).foregroundPainter!;
    expect(
      (Canvas canvas) => painter.paint(canvas, size),
      paints..circle(
        x: center.dx,
        y: center.dy,
        radius: AppCorner.sm / 2,
        color: tester.element(badge).colorScheme.error,
      ),
    );

    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pump();
    expect(reminders.calls, 2);
    await tester.pumpWidget(const SizedBox.shrink());
  });
}

class _CourseReminderAppController implements AppController {
  @override
  Future<bool> openReminderPayload(Map<Object?, Object?> payload) async =>
      (payload['reminder_course_ids'] as List).single == 'located';

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _ReminderController implements ReminderController {
  int calls = 0;

  @override
  Future<void> reconcile({bool preserveDueScheduleAlarms = true}) async {
    calls++;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
