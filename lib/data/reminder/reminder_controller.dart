import 'dart:async';

import 'course_reminder_scheduler.dart';
import 'reminder_models.dart';
import 'reminder_ports.dart';
import 'schedule_reminder_scheduler.dart';

class ReminderController {
  ReminderController(this.courses, this.schedules);

  final CourseReminderScheduler courses;
  final ScheduleReminderScheduler schedules;
  final _changes = StreamController<int>.broadcast();
  int _revision = 0;
  Object? _lastError;
  Object? get lastError => _lastError;
  Stream<int> get changes => _changes.stream;

  Future<void> restoreAccount(String account) => _run(() async {
    if (account.trim().isEmpty) {
      try {
        await courses.reconcile();
      } finally {
        await schedules.reconcile(expectedAccount: '');
      }
      return;
    }
    try {
      await courses.restoreAccount(account);
    } finally {
      await schedules.reconcile(expectedAccount: account);
    }
  });

  Future<void> suspendCourses() => _run(courses.suspend);

  Future<void> clearAccount(String account) => _run(() async {
    if (account.trim().isEmpty) return;
    try {
      await courses.clearAccount(account);
    } finally {
      await schedules.clearAccount(account);
    }
  });

  Future<void> onSuccessfulSync(String account) =>
      _run(() => courses.onSuccessfulSync(account));

  Future<void> scheduleChanged(String expectedAccount) =>
      _run(() => schedules.reconcile(expectedAccount: expectedAccount));

  Future<void> reconcile({bool preserveDueScheduleAlarms = true}) => _notify(
    () async {
      try {
        await courses.reconcile();
      } finally {
        await schedules.reconcile(preserveDueAlarms: preserveDueScheduleAlarms);
      }
    },
  );

  Future<void> updateSettings(ReminderSettings settings) => _notify(() async {
    try {
      await courses.updateSettings(settings);
    } finally {
      if (settings.hideLockScreenDetails) await schedules.reconcile();
    }
  });

  Future<void> finishPermissionGuide(String account, {required bool request}) =>
      _notify(() => courses.finishPermissionGuide(account, request: request));

  Future<void> openPermissionSettings(ReminderPermission permission) =>
      courses.platform.openPermissionSettings(permission);

  Future<void> onCourseAlarm(String key, List<ReminderEvent> events) =>
      _notify(() => courses.onAlarm(key, events));

  Future<void> onCourseDay(String key) => _notify(() => courses.onDay(key));

  Future<void> onCourseProgress(String key) =>
      _notify(() => courses.onProgress(key));

  Future<void> stopCourse(String key, String instanceKey) =>
      _notify(() => courses.stop(key, instanceKey));

  Future<void> dismissCourse(String key, String instanceKey, int postedStart) =>
      _notify(() => courses.dismiss(key, instanceKey, postedStart));

  Future<void> onScheduleAlarm(String key, String taskId, int atMillis) =>
      _notify(() => schedules.onAlarm(key, taskId, atMillis));

  Future<void> _run(Future<void> Function() operation) async {
    try {
      await _notify(operation);
    } on Object {
      // 系统提醒失败不应将已提交的排课或登录标为失败。
    }
  }

  Future<void> _notify(Future<void> Function() operation) async {
    try {
      await operation();
      _lastError = null;
    } on Object catch (error) {
      _lastError = error;
      rethrow;
    } finally {
      if (!_changes.isClosed) _changes.add(++_revision);
    }
  }

  Future<void> dispose() => _changes.close();
}
