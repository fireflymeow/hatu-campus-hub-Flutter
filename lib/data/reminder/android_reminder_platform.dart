import 'package:flutter/services.dart';

import 'reminder_controller.dart';
import 'reminder_models.dart';
import 'reminder_ports.dart';

class AndroidReminderPlatform implements ReminderPlatform {
  const AndroidReminderPlatform([
    this._channel = const MethodChannel('hatucampushub/reminders'),
  ]);

  final MethodChannel _channel;

  Future<void> connect({
    required Future<ReminderController> Function() reminders,
    required void Function() showApp,
    required Future<void> Function(Map<Object?, Object?>) openReminder,
    Future<void> Function(Map<Object?, Object?>)? openScheduleReminder,
  }) async {
    _channel.setMethodCallHandler((call) async {
      switch (call.method) {
        case 'showApp':
          showApp();
        case 'openCourseReminder':
          await openReminder(call.arguments as Map<Object?, Object?>);
        case 'openScheduleReminder':
          await openScheduleReminder?.call(
            call.arguments as Map<Object?, Object?>,
          );
        case 'onCourseAlarm':
          final args = call.arguments as Map<Object?, Object?>;
          final events = [
            for (final event in (args['events'] as List).cast<Map>())
              ReminderEvent(
                event['instanceKey'] as String,
                event['atMillis'] as int,
                ReminderEventType.values.byName(event['type'] as String),
                event['minutesBefore'] as int?,
              ),
          ];
          await (await reminders()).onCourseAlarm(
            args['accountKey'] as String,
            events,
          );
        case 'onCourseDay':
          await (await reminders()).onCourseDay(call.arguments as String);
        case 'onCourseProgress':
          await (await reminders()).onCourseProgress(call.arguments as String);
        case 'stopCourse':
          final args = call.arguments as Map<Object?, Object?>;
          await (await reminders()).stopCourse(
            args['accountKey'] as String,
            args['instanceKey'] as String,
          );
        case 'dismissCourse':
          final args = call.arguments as Map<Object?, Object?>;
          await (await reminders()).dismissCourse(
            args['accountKey'] as String,
            args['instanceKey'] as String,
            args['postedStart'] as int,
          );
        case 'onScheduleAlarm':
          final args = call.arguments as Map<Object?, Object?>;
          await (await reminders()).onScheduleAlarm(
            args['accountKey'] as String,
            args['taskId'] as String,
            args['atMillis'] as int,
          );
        case 'reconcile':
          final args = call.arguments as Map<Object?, Object?>?;
          await (await reminders()).reconcile(
            preserveDueScheduleAlarms: args?['systemRecovery'] != true,
          );
        default:
          throw MissingPluginException(call.method);
      }
    });
    await _channel.invokeMethod<void>('ready');
  }

  Future<T?> _invoke<T>(String method, [Object? arguments]) async {
    try {
      return await _channel.invokeMethod<T>(method, arguments);
    } on PlatformException catch (error) {
      if (error.code == 'permission_denied') {
        throw const ReminderPermissionDenied();
      }
      rethrow;
    }
  }

  @override
  Future<void> replaceCourseAlarm(CourseAlarmKind kind, CourseAlarm? alarm) =>
      _invoke<void>('replaceCourseAlarm', {
        'kind': kind.requestCode,
        'alarm': alarm == null
            ? null
            : {
                'accountKey': alarm.accountKey,
                'atMillis': alarm.atMillis,
                if (kind == CourseAlarmKind.chain)
                  'events': [
                    for (final event in alarm.events)
                      {
                        'instanceKey': event.instanceKey,
                        'atMillis': event.atMillis,
                        'type': event.type.name,
                        'minutesBefore': event.minutesBefore,
                      },
                  ],
              },
      });

  @override
  Future<bool> postCourseNotice(CourseReminderNotice notice) async =>
      await _invoke<bool>('postCourseNotice', {
        'instanceKey': notice.instanceKey,
        'accountKey': notice.accountKey,
        'openPayload': notice.openPayload,
        'startMillis': notice.startMillis,
        'alert': notice.alert,
        'promote': notice.promote,
        'hideLockScreenDetails': notice.hideLockScreenDetails,
        'liveStartedAtMillis': notice.liveStartedAtMillis,
        'progress': notice.progress,
        'courses': [
          for (final course in notice.courses)
            {
              'name': course.name,
              'location': course.location,
              'startMillis': course.startMillis,
              'endMillis': course.endMillis,
            },
        ],
      }) ??
      false;

  @override
  Future<void> cancelCourseNotice(String instanceKey) =>
      _invoke<void>('cancelCourseNotice', instanceKey);

  @override
  Future<void> cancelCourseNotices() => _invoke<void>('cancelCourseNotices');

  @override
  Future<void> replaceScheduleAlarms(
    String? accountKey,
    List<ScheduleAlarm> alarms, {
    Set<String> keepTaskIds = const {},
  }) => _invoke<void>('replaceScheduleAlarms', {
    'accountKey': accountKey,
    'alarms': [
      for (final alarm in alarms)
        {'taskId': alarm.taskId, 'atMillis': alarm.atMillis},
    ],
    'keepTaskIds': keepTaskIds.toList(),
  });

  @override
  Future<void> postScheduleNotice(
    String accountKey,
    String taskId,
    String title, {
    String subtitle = '',
    String? dateText,
    int? dueMillis,
    bool hideLockScreenDetails = false,
  }) => postRichScheduleNotice(
    ScheduleNoticePayload(
      accountKey: accountKey,
      taskId: taskId,
      title: title,
      subtitle: subtitle,
      dateText: dateText,
      dueMillis: dueMillis,
      hideLockScreenDetails: hideLockScreenDetails,
    ),
  );

  @override
  Future<void> postRichScheduleNotice(ScheduleNoticePayload notice) =>
      _invoke<void>('postScheduleNotice', {
        'accountKey': notice.accountKey,
        'taskId': notice.taskId,
        'title': notice.title,
        'subtitle': notice.subtitle,
        'date': notice.dateText,
        'dueMillis': notice.dueMillis,
        'hideLockScreenDetails': notice.hideLockScreenDetails,
      });

  @override
  Future<void> cancelScheduleNotice(String taskId) =>
      _invoke<void>('cancelScheduleNotice', taskId);

  @override
  Future<void> cancelScheduleNotices() =>
      _invoke<void>('cancelScheduleNotices');

  @override
  Future<void> protectScheduleNotices() =>
      _invoke<void>('protectScheduleNotices');

  @override
  Future<ReminderDiagnostics> diagnostics() async {
    final values = await _invoke<Map<Object?, Object?>>('diagnostics');
    return ReminderDiagnostics(
      notificationsAllowed: values?['notificationsAllowed'] == true,
      channelEnabled: values?['channelEnabled'] == true,
      scheduleChannelEnabled: values?['scheduleChannelEnabled'] == true,
      exactAlarmsAllowed: values?['exactAlarmsAllowed'] == true,
      promotionSupported: values?['promotionSupported'] == true,
      promotionAllowed: values?['promotionAllowed'] == true,
      promotable: values?['promotable'] as bool?,
      actuallyPromoted: values?['actuallyPromoted'] == true,
    );
  }

  @override
  Future<void> openPermissionSettings(ReminderPermission permission) =>
      _invoke<void>('openPermissionSettings', permission.name);

  @override
  Future<void> requestNotificationPermission() =>
      _invoke<void>('requestNotificationPermission');
}
