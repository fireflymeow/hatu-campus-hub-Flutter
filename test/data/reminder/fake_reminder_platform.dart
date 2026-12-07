import 'package:hatucampushub/data/reminder/reminder_models.dart';
import 'package:hatucampushub/data/reminder/reminder_ports.dart';

class FakeReminderPlatform extends NoopReminderPlatform {
  final courseAlarms = <CourseAlarmKind, CourseAlarm>{};
  final courseNotices = <String, CourseReminderNotice>{};
  final coursePosts = <CourseReminderNotice>[];
  final scheduleAlarms = <String, ScheduleAlarm>{};
  final scheduleNotices = <(String, String, String)>[];
  final scheduleNoticePayloads = <ScheduleNoticePayload>[];
  final activeScheduleNotices = <String, ScheduleNoticePayload>{};
  final cancelledScheduleNotices = <String>[];
  Future<bool> Function(CourseReminderNotice)? beforeCoursePost;
  Future<void> Function(ScheduleNoticePayload)? beforeSchedulePost;
  void Function()? beforeScheduleAlarms;
  bool notificationsAllowed = true,
      channelEnabled = true,
      scheduleChannelEnabled = true;
  bool exactAlarmsAllowed = true, promotionSupported = false;
  bool promotionAllowed = false, actuallyPromoted = false;
  bool? promotable;
  int requests = 0;
  final openedPermissions = <ReminderPermission>[];

  CourseAlarm get chain => courseAlarms[CourseAlarmKind.chain]!;

  @override
  Future<ReminderDiagnostics> diagnostics() async => ReminderDiagnostics(
    notificationsAllowed: notificationsAllowed,
    channelEnabled: channelEnabled,
    scheduleChannelEnabled: scheduleChannelEnabled,
    exactAlarmsAllowed: exactAlarmsAllowed,
    promotionSupported: promotionSupported,
    promotionAllowed: promotionAllowed,
    promotable: promotable,
    actuallyPromoted: actuallyPromoted,
  );

  @override
  Future<void> openPermissionSettings(ReminderPermission permission) async {
    openedPermissions.add(permission);
  }

  @override
  Future<void> requestNotificationPermission() async {
    requests++;
    notificationsAllowed = true;
  }

  @override
  Future<void> replaceCourseAlarm(
    CourseAlarmKind kind,
    CourseAlarm? alarm,
  ) async {
    if (alarm == null) {
      courseAlarms.remove(kind);
    } else {
      courseAlarms[kind] = alarm;
    }
  }

  @override
  Future<bool> postCourseNotice(CourseReminderNotice notice) async {
    if (!notificationsAllowed ||
        !channelEnabled ||
        !(await beforeCoursePost?.call(notice) ?? true)) {
      return false;
    }
    coursePosts.add(notice);
    courseNotices[notice.instanceKey] = notice;
    return true;
  }

  @override
  Future<void> cancelCourseNotice(String instanceKey) async {
    courseNotices.remove(instanceKey);
  }

  @override
  Future<void> cancelCourseNotices() async => courseNotices.clear();

  @override
  Future<void> replaceScheduleAlarms(
    String? accountKey,
    List<ScheduleAlarm> alarms, {
    Set<String> keepTaskIds = const {},
  }) async {
    beforeScheduleAlarms?.call();
    scheduleAlarms.removeWhere((id, _) => !keepTaskIds.contains(id));
    scheduleAlarms.addEntries(
      alarms.map((alarm) => MapEntry(alarm.taskId, alarm)),
    );
  }

  @override
  Future<void> postScheduleNotice(
    String accountKey,
    String taskId,
    String title,
  ) => postRichScheduleNotice(
    ScheduleNoticePayload(accountKey: accountKey, taskId: taskId, title: title),
  );

  @override
  Future<void> postRichScheduleNotice(ScheduleNoticePayload notice) async {
    await beforeSchedulePost?.call(notice);
    scheduleNoticePayloads.add(notice);
    scheduleNotices.add((notice.accountKey, notice.taskId, notice.title));
    activeScheduleNotices[notice.taskId] = notice;
  }

  @override
  Future<void> cancelScheduleNotice(String taskId) async {
    cancelledScheduleNotices.add(taskId);
    activeScheduleNotices.remove(taskId);
  }

  @override
  Future<void> cancelScheduleNotices() async {
    scheduleNotices.clear();
    activeScheduleNotices.clear();
  }

  @override
  Future<void> protectScheduleNotices() async {
    activeScheduleNotices.updateAll(
      (_, notice) => notice.hideLockScreenDetails
          ? notice
          : ScheduleNoticePayload(
              accountKey: notice.accountKey,
              taskId: notice.taskId,
              title: notice.title,
              subtitle: notice.subtitle,
              dateText: notice.dateText,
              dueMillis: notice.dueMillis,
              hideLockScreenDetails: true,
            ),
    );
  }
}
