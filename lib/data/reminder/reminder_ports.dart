import 'reminder_models.dart';

enum CourseAlarmKind {
  chain(421),
  day(422),
  progress(423);

  const CourseAlarmKind(this.requestCode);
  final int requestCode;
}

class CourseAlarm {
  CourseAlarm(
    this.accountKey,
    this.atMillis, {
    Iterable<ReminderEvent> events = const [],
  }) : events = List.unmodifiable(events);
  final String accountKey;
  final int atMillis;
  final List<ReminderEvent> events;
}

class CourseReminderNotice {
  const CourseReminderNotice({
    required this.instanceKey,
    required this.accountKey,
    required this.openPayload,
    required this.courses,
    required this.startMillis,
    required this.alert,
    required this.promote,
    required this.hideLockScreenDetails,
    required this.liveStartedAtMillis,
    required this.progress,
  });

  final String instanceKey, accountKey;
  final Map<String, Object> openPayload;
  final List<ReminderCourse> courses;
  final int startMillis, progress;
  final bool alert, promote, hideLockScreenDetails;
  final int? liveStartedAtMillis;
}

class ScheduleAlarm {
  const ScheduleAlarm(this.taskId, this.atMillis);
  final String taskId;
  final int atMillis;
}

class ScheduleNoticePayload {
  const ScheduleNoticePayload({
    required this.accountKey,
    required this.taskId,
    required this.title,
    this.subtitle = '',
    this.dateText,
    this.dueMillis,
    this.hideLockScreenDetails = false,
  });

  final String accountKey;
  final String taskId;
  final String title;
  final String subtitle;
  final String? dateText;
  final int? dueMillis;
  final bool hideLockScreenDetails;
}

enum ReminderPermission { notifications, exactAlarms, promotion }

class ReminderPermissionDenied implements Exception {
  const ReminderPermissionDenied();
}

abstract interface class ReminderPlatform {
  Future<void> replaceCourseAlarm(CourseAlarmKind kind, CourseAlarm? alarm);
  Future<bool> postCourseNotice(CourseReminderNotice notice);
  Future<void> cancelCourseNotice(String instanceKey);
  Future<void> cancelCourseNotices();

  Future<void> replaceScheduleAlarms(
    String? accountKey,
    List<ScheduleAlarm> alarms, {
    Set<String> keepTaskIds = const {},
  });
  Future<void> postScheduleNotice(
    String accountKey,
    String taskId,
    String title,
  );
  Future<void> postRichScheduleNotice(ScheduleNoticePayload notice);
  Future<void> cancelScheduleNotice(String taskId);
  Future<void> cancelScheduleNotices();
  Future<void> protectScheduleNotices();

  Future<ReminderDiagnostics> diagnostics();
  Future<void> openPermissionSettings(ReminderPermission permission);
  Future<void> requestNotificationPermission();
}

class NoopReminderPlatform implements ReminderPlatform {
  const NoopReminderPlatform();

  @override
  Future<void> replaceCourseAlarm(
    CourseAlarmKind kind,
    CourseAlarm? alarm,
  ) async {}

  @override
  Future<bool> postCourseNotice(CourseReminderNotice notice) async => false;

  @override
  Future<void> cancelCourseNotice(String instanceKey) async {}

  @override
  Future<void> cancelCourseNotices() async {}

  @override
  Future<void> replaceScheduleAlarms(
    String? accountKey,
    List<ScheduleAlarm> alarms, {
    Set<String> keepTaskIds = const {},
  }) async {}

  @override
  Future<void> postScheduleNotice(
    String accountKey,
    String taskId,
    String title,
  ) async {}

  @override
  Future<void> postRichScheduleNotice(ScheduleNoticePayload notice) async {}

  @override
  Future<void> cancelScheduleNotice(String taskId) async {}

  @override
  Future<void> cancelScheduleNotices() async {}

  @override
  Future<void> protectScheduleNotices() async {}

  @override
  Future<ReminderDiagnostics> diagnostics() async =>
      const ReminderDiagnostics();

  @override
  Future<void> openPermissionSettings(ReminderPermission permission) async {}

  @override
  Future<void> requestNotificationPermission() async {}
}
