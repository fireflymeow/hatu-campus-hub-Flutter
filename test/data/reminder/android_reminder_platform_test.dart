import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hatucampushub/data/reminder/android_reminder_platform.dart';
import 'package:hatucampushub/data/reminder/reminder_controller.dart';
import 'package:hatucampushub/data/reminder/reminder_identity.dart';
import 'package:hatucampushub/data/reminder/reminder_models.dart';
import 'package:hatucampushub/data/reminder/reminder_ports.dart';
import 'package:hatucampushub/data/reminder/reminder_timetable_target.dart';
import 'package:hatucampushub/data/reminder/schedule_focus_target.dart';
import 'package:hatucampushub/data/schedule/schedule_models.dart';
import 'package:hatucampushub/ui/shell/destination.dart';
import 'package:hatucampushub/ui/shell/navigation_state.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('hatucampushub/reminders');
  const platform = AndroidReminderPlatform(channel);
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  const at = 1795568400000;
  final account = 'a' * 64;
  final payload = <String, Object>{
    'action': ReminderTimetableTarget.action,
    'reminder_account_key': account,
    'reminder_semester': '2026-1',
    'reminder_week': 3,
    'reminder_date': '2026-11-25',
    'reminder_course_ids': ['course-1'],
  };

  Future<Object?> fromAndroid(String method, [Object? arguments]) async {
    final result = Completer<Object?>();
    await messenger.handlePlatformMessage(
      channel.name,
      channel.codec.encodeMethodCall(MethodCall(method, arguments)),
      (reply) {
        if (reply == null) {
          result.completeError(MissingPluginException(method));
        } else {
          try {
            result.complete(channel.codec.decodeEnvelope(reply));
          } on PlatformException catch (error) {
            result.completeError(error);
          }
        }
      },
    );
    return result.future;
  }

  tearDown(() {
    messenger.setMockMethodCallHandler(channel, null);
    channel.setMethodCallHandler(null);
  });

  test('保留课程作用域、毫秒、事件枚举和日程保留集合', () async {
    final calls = <MethodCall>[];
    messenger.setMockMethodCallHandler(
      channel,
      (call) async => calls.add(call),
    );
    await platform.replaceCourseAlarm(
      CourseAlarmKind.chain,
      CourseAlarm(
        account,
        at,
        events: const [
          ReminderEvent('group', at, ReminderEventType.node, 15),
          ReminderEvent('group', at, ReminderEventType.start),
        ],
      ),
    );
    await platform.replaceCourseAlarm(
      CourseAlarmKind.day,
      CourseAlarm(account, at),
    );
    await platform.replaceCourseAlarm(CourseAlarmKind.progress, null);
    await platform.replaceScheduleAlarms(
      account,
      const [ScheduleAlarm('含空格 / #', at)],
      keepTaskIds: const {'pending'},
    );
    await platform.replaceScheduleAlarms(null, const []);

    expect(calls.map((call) => call.method), [
      'replaceCourseAlarm',
      'replaceCourseAlarm',
      'replaceCourseAlarm',
      'replaceScheduleAlarms',
      'replaceScheduleAlarms',
    ]);
    expect(calls.map((call) => call.arguments), [
      {
        'kind': 421,
        'alarm': {
          'accountKey': account,
          'atMillis': at,
          'events': [
            {
              'instanceKey': 'group',
              'atMillis': at,
              'type': 'node',
              'minutesBefore': 15,
            },
            {
              'instanceKey': 'group',
              'atMillis': at,
              'type': 'start',
              'minutesBefore': null,
            },
          ],
        },
      },
      {
        'kind': 422,
        'alarm': {'accountKey': account, 'atMillis': at},
      },
      {'kind': 423, 'alarm': null},
      {
        'accountKey': account,
        'alarms': [
          {'taskId': '含空格 / #', 'atMillis': at},
        ],
        'keepTaskIds': ['pending'],
      },
      {'accountKey': null, 'alarms': [], 'keepTaskIds': []},
    ]);
  });

  test('通知传入打开载荷、显示信息与空地点，并保留拒绝投递结果', () async {
    messenger.setMockMethodCallHandler(channel, (call) async {
      expect(call.method, 'postCourseNotice');
      expect(call.arguments, {
        'instanceKey': 'group',
        'accountKey': account,
        'openPayload': payload,
        'startMillis': at,
        'alert': false,
        'promote': true,
        'hideLockScreenDetails': true,
        'liveStartedAtMillis': at - 900000,
        'progress': 420,
        'courses': [
          {
            'name': '高等数学',
            'location': '',
            'startMillis': at,
            'endMillis': at + 2700000,
          },
        ],
      });
      return false;
    });
    final posted = await platform.postCourseNotice(
      CourseReminderNotice(
        instanceKey: 'group',
        accountKey: account,
        openPayload: payload,
        startMillis: at,
        alert: false,
        promote: true,
        hideLockScreenDetails: true,
        liveStartedAtMillis: at - 900000,
        progress: 420,
        courses: [
          ReminderCourse(
            id: 'course-1',
            name: '高等数学',
            location: '',
            startMillis: at,
            endMillis: at + 2700000,
            periods: const [1],
            occurrenceKey: 'group',
          ),
        ],
      ),
    );
    expect(posted, isFalse);
  });

  test('诊断区分权限、资格与实际提升，权限错误有独立映射', () async {
    messenger.setMockMethodCallHandler(channel, (call) async {
      switch (call.method) {
        case 'diagnostics':
          return {
            'notificationsAllowed': true,
            'channelEnabled': false,
            'scheduleChannelEnabled': false,
            'exactAlarmsAllowed': true,
            'promotionSupported': true,
            'promotionAllowed': false,
            'promotable': null,
            'actuallyPromoted': false,
          };
        case 'postScheduleNotice':
          throw PlatformException(code: 'permission_denied');
        case 'cancelCourseNotice':
          throw PlatformException(code: 'reminder_platform_failure');
        case 'openPermissionSettings':
          expect(call.arguments, 'promotion');
          return false;
        default:
          return null;
      }
    });
    final diagnostics = await platform.diagnostics();
    expect(diagnostics.notificationsAllowed, isTrue);
    expect(diagnostics.channelEnabled, isFalse);
    expect(diagnostics.scheduleChannelEnabled, isFalse);
    expect(diagnostics.exactAlarmsAllowed, isTrue);
    expect(diagnostics.promotionSupported, isTrue);
    expect(diagnostics.promotionAllowed, isFalse);
    expect(diagnostics.promotable, isNull);
    expect(diagnostics.actuallyPromoted, isFalse);
    await platform.openPermissionSettings(ReminderPermission.promotion);
    await expectLater(
      platform.postScheduleNotice(account, 'task', '日程'),
      throwsA(isA<ReminderPermissionDenied>()),
    );
    await expectLater(
      platform.cancelCourseNotice('group'),
      throwsA(isA<PlatformException>()),
    );
  });

  test('广播汇入同一 owner，等待权限时仍可处理回调', () async {
    final owner = _RecordingController();
    final permission = Completer<bool>();
    messenger.setMockMethodCallHandler(channel, (call) async {
      switch (call.method) {
        case 'ready':
          await fromAndroid('reconcile', {'systemRecovery': true});
          return null;
        case 'requestNotificationPermission':
          return permission.future;
        default:
          throw MissingPluginException(call.method);
      }
    });
    await platform.connect(
      reminders: () async => owner,
      showApp: () => fail('广播冷启动不挂载界面'),
      openReminder: (_) async => fail('广播不打开课表'),
    );
    final waitingPermission = platform.requestNotificationPermission();
    await fromAndroid('reconcile');
    final course = {'accountKey': account, 'instanceKey': 'group'};
    await fromAndroid('onCourseAlarm', {
      'accountKey': account,
      'events': [
        {
          'instanceKey': 'group',
          'atMillis': at,
          'type': 'node',
          'minutesBefore': 15,
        },
        {
          'instanceKey': 'group',
          'atMillis': at,
          'type': 'promote',
          'minutesBefore': null,
        },
      ],
    });
    await fromAndroid('onCourseDay', account);
    await fromAndroid('onCourseProgress', account);
    await fromAndroid('stopCourse', course);
    await fromAndroid('dismissCourse', {...course, 'postedStart': at});
    await fromAndroid('onScheduleAlarm', {
      'accountKey': account,
      'taskId': 'task',
      'atMillis': at,
    });
    expect(owner.calls, [
      ('reconcile', false),
      ('reconcile', true),
      ('alarm', account),
      ('day', account),
      ('progress', account),
      ('stop', account, 'group'),
      ('dismiss', account, 'group', at),
      ('schedule', account, 'task', at),
    ]);
    expect(
      owner.events.map(
        (e) => (e.instanceKey, e.atMillis, e.type, e.minutesBefore),
      ),
      [
        ('group', at, ReminderEventType.node, 15),
        ('group', at, ReminderEventType.promote, null),
      ],
    );
    permission.complete(true);
    await waitingPermission;
  });

  test('冷启动和热启动分别投递一次，重复附着界面不重放课表定位', () async {
    final opened = <Map<Object?, Object?>>[];
    var attachments = 0;
    messenger.setMockMethodCallHandler(channel, (call) async {
      expect(call.method, 'ready');
      await fromAndroid('openCourseReminder', payload);
      await fromAndroid('showApp');
      return null;
    });
    await platform.connect(
      reminders: () async => fail('课表定位走应用控制器入口'),
      showApp: () => attachments++,
      openReminder: (arguments) async => opened.add(arguments),
    );
    expect(opened, [payload]);
    await fromAndroid('showApp');
    expect(opened, [payload]);
    await fromAndroid('openCourseReminder', payload);
    await fromAndroid('showApp');
    expect(opened, [payload, payload]);
    expect(attachments, 3);
  });

  test('postRichScheduleNotice 与 cancelScheduleNotice 透传全部载荷字段', () async {
    final calls = <MethodCall>[];
    messenger.setMockMethodCallHandler(
      channel,
      (call) async => calls.add(call),
    );
    await platform.postRichScheduleNotice(
      ScheduleNoticePayload(
        accountKey: account,
        taskId: 'hw:chaoxing:course-1:task-1',
        title: '完成实验报告',
        subtitle: '大学物理 · 20:00',
        dateText: '2026-11-25',
        dueMillis: at,
        hideLockScreenDetails: true,
      ),
    );
    await platform.cancelScheduleNotice('hw:chaoxing:course-1:task-1');
    await platform.protectScheduleNotices();

    expect(calls.map((c) => c.method), [
      'postScheduleNotice',
      'cancelScheduleNotice',
      'protectScheduleNotices',
    ]);
    expect(calls.first.arguments, {
      'accountKey': account,
      'taskId': 'hw:chaoxing:course-1:task-1',
      'title': '完成实验报告',
      'subtitle': '大学物理 · 20:00',
      'date': '2026-11-25',
      'dueMillis': at,
      'hideLockScreenDetails': true,
    });
    expect(calls[1].arguments, 'hw:chaoxing:course-1:task-1');
    expect(calls.last.arguments, isNull);
  });

  test('openScheduleReminder 在冷启动与热启动均切到日程并写入聚焦目标，无效载荷不跳转', () async {
    final schedulePayload = <String, Object?>{
      'action': ScheduleFocusTarget.action,
      'schedule_account_key': account,
      'schedule_task_id': 'task-42',
      'schedule_date': '2026-11-25',
    };
    final secondPayload = <String, Object?>{
      'action': ScheduleFocusTarget.action,
      'schedule_account_key': account,
      'schedule_task_id': 'hw:chaoxing:course-1:99',
      'schedule_date': '2026-11-26',
    };
    final container = ProviderContainer();
    addTearDown(container.dispose);

    var showCalls = 0;
    messenger.setMockMethodCallHandler(channel, (call) async {
      expect(call.method, 'ready');
      await fromAndroid('openScheduleReminder', schedulePayload);
      await fromAndroid('showApp');
      return null;
    });

    await platform.connect(
      reminders: () async => _RecordingController(),
      showApp: () => showCalls++,
      openReminder: (_) async => fail('日程通知不应触发课表跳转'),
      openScheduleReminder: (arguments) async {
        if (container
            .read(scheduleFocusTargetProvider.notifier)
            .focusFromPayload(arguments)) {
          container
              .read(currentDestinationProvider.notifier)
              .select(AppDestination.schedule);
        }
      },
    );

    expect(showCalls, 1);
    expect(container.read(currentDestinationProvider), AppDestination.schedule);
    expect(
      container.read(scheduleFocusTargetProvider),
      ScheduleFocusTarget(
        accountKey: account,
        itemId: 'task-42',
        dateText: '2026-11-25',
        serial: 1,
      ),
    );

    container
        .read(currentDestinationProvider.notifier)
        .select(AppDestination.timetable);
    await fromAndroid('openScheduleReminder', {'action': 'invalid'});
    expect(
      container.read(currentDestinationProvider),
      AppDestination.timetable,
    );

    await fromAndroid('openScheduleReminder', secondPayload);
    expect(container.read(currentDestinationProvider), AppDestination.schedule);
    expect(
      container.read(scheduleFocusTargetProvider),
      ScheduleFocusTarget(
        accountKey: account,
        itemId: 'hw:chaoxing:course-1:99',
        dateText: '2026-11-26',
        serial: 2,
      ),
    );
  });

  test('ScheduleFocusTarget.matchesOwner 与 matchesAccount 正确匹配访客与登录账号通知', () {
    final guestKey = scheduleReminderOwnerKey(const GuestScheduleOwner());
    final guestTarget = ScheduleFocusTarget.parse({
      'action': ScheduleFocusTarget.action,
      'schedule_account_key': guestKey,
      'schedule_task_id': 'guest-task-1',
      'schedule_date': '2026-11-25',
    })!;

    expect(guestTarget.matchesOwner(const GuestScheduleOwner()), isTrue);
    expect(guestTarget.matchesAccount(''), isTrue);
    expect(guestTarget.matchesAccount('   '), isTrue);
    expect(guestTarget.matchesOwner(AccountScheduleOwner('20260001')), isFalse);
    expect(guestTarget.matchesAccount('20260001'), isFalse);

    final userKey = scheduleReminderOwnerKey(AccountScheduleOwner('20260001'));
    final userTarget = ScheduleFocusTarget.parse({
      'action': ScheduleFocusTarget.action,
      'schedule_account_key': userKey,
      'schedule_task_id': 'user-task-1',
    })!;

    expect(userTarget.matchesOwner(AccountScheduleOwner('20260001')), isTrue);
    expect(userTarget.matchesAccount(' 20260001 '), isTrue);
    expect(userTarget.matchesOwner(const GuestScheduleOwner()), isFalse);
    expect(userTarget.matchesAccount(''), isFalse);
  });
}

class _RecordingController implements ReminderController {
  final calls = <Object>[];
  List<ReminderEvent> events = [];

  @override
  Future<void> reconcile({bool preserveDueScheduleAlarms = true}) async {
    calls.add(('reconcile', preserveDueScheduleAlarms));
  }

  @override
  Future<void> onCourseAlarm(String key, List<ReminderEvent> events) async {
    this.events = events;
    calls.add(('alarm', key));
  }

  @override
  Future<void> onCourseDay(String key) async => calls.add(('day', key));

  @override
  Future<void> onCourseProgress(String key) async =>
      calls.add(('progress', key));

  @override
  Future<void> stopCourse(String key, String instanceKey) async =>
      calls.add(('stop', key, instanceKey));

  @override
  Future<void> dismissCourse(
    String key,
    String instanceKey,
    int postedStart,
  ) async => calls.add(('dismiss', key, instanceKey, postedStart));

  @override
  Future<void> onScheduleAlarm(String key, String taskId, int atMillis) async =>
      calls.add(('schedule', key, taskId, atMillis));

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
