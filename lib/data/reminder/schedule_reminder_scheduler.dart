import 'dart:ui';

import '../../l10n/generated/app_localizations.dart';
import '../core/school_clock.dart';
import '../schedule/schedule_models.dart';
import '../schedule/schedule_store.dart';
import 'reminder_identity.dart';
import 'reminder_ports.dart';
import 'reminder_store.dart';
import 'schedule_reminder_planner.dart';

class ScheduleReminderScheduler {
  ScheduleReminderScheduler({
    required this.store,
    required this.schedules,
    required this.platform,
    required this.activeAccount,
    DateTime Function()? now,
  }) : _now = now ?? DateTime.now;

  final ReminderStore store;
  final ScheduleStore schedules;
  final ReminderPlatform platform;
  final Future<String> Function() activeAccount;
  final DateTime Function() _now;

  static final _l10n = lookupAppLocalizations(const Locale('zh'));

  Future<ScheduleOwner?> _current() async {
    final owner = ScheduleOwner.fromAccount(await activeAccount());
    if (owner is AccountScheduleOwner &&
        await store.isInactive(scheduleReminderOwnerKey(owner))) {
      return null;
    }
    return owner;
  }

  Future<void> reconcile({
    String? expectedAccount,
    bool preserveDueAlarms = true,
  }) => store.runExclusive(() async {
    final owner = await _current();
    if (expectedAccount != null &&
        owner != ScheduleOwner.fromAccount(expectedAccount)) {
      return;
    }
    await _reconcile(owner, preserveDueAlarms: preserveDueAlarms);
  });

  Future<void> _reconcile(
    ScheduleOwner? owner, {
    int? keepAt,
    bool preserveDueAlarms = false,
  }) async {
    final old = await store.scheduleAlarms();
    final key = owner == null ? null : scheduleReminderOwnerKey(owner);
    final notices = await store.scheduleNotices();
    if ((old.accountKey != null && old.accountKey != key) || owner == null) {
      await _clear();
    } else if (notices.accountKey != null && notices.accountKey != key) {
      await _clearNotices();
    }
    if (owner == null || key == null) return;

    final hideLockScreenDetails =
        (await store.settings()).hideLockScreenDetails;
    if (hideLockScreenDetails && notices.accountKey == key) {
      await platform.protectScheduleNotices();
    }

    await schedules.reminderRevision(owner);
    final ScheduleSnapshot snapshot;
    try {
      snapshot = await schedules.read(owner);
    } on FormatException {
      if (old.accountKey == key || notices.accountKey == key) {
        await _clear();
      }
      return;
    }

    final now = _now().millisecondsSinceEpoch;
    final tasksById = {for (final task in snapshot.data.tasks) task.id: task};
    final overlaysByAlarmId = snapshot.data.homeworkOverlays;

    final keep = <String, int>{};
    if (old.accountKey == key && (keepAt != null || preserveDueAlarms)) {
      // 前台对账时 431 可能已到期但尚未送达。保留原登记等待系统回调；
      // 闹钟回调自身仍只保留同批次登记，以便其他漏触发的重复项能续排。
      bool shouldKeep(int at) => keepAt != null ? at == keepAt : at <= now;
      for (final task in snapshot.data.tasks) {
        final at = old.times[task.id];
        if (at != null &&
            shouldKeep(at) &&
            nextScheduleReminderAt(task, at - 1) == at) {
          final next = keepAt == null && task.repeat != null
              ? nextScheduleReminderAt(task, at)
              : null;
          if (next == null || next > now) keep[task.id] = at;
        }
      }
      for (final entry in overlaysByAlarmId.entries) {
        final at = old.times[entry.key];
        if (at != null &&
            shouldKeep(at) &&
            nextHomeworkOverlayReminderAt(entry.value, at - 1) == at) {
          keep[entry.key] = at;
        }
      }
    }

    final alarms = <ScheduleAlarm>[
      for (final task in snapshot.data.tasks)
        if (!keep.containsKey(task.id))
          if (nextScheduleReminderAt(task, now) case final int at when at > now)
            ScheduleAlarm(task.id, at),
      for (final entry in overlaysByAlarmId.entries)
        if (!keep.containsKey(entry.key))
          if (nextHomeworkOverlayReminderAt(entry.value, now) case final int at
              when at > now)
            ScheduleAlarm(entry.key, at),
    ];

    final nextTimes = <String, int>{
      ...keep,
      for (final alarm in alarms) alarm.taskId: alarm.atMillis,
    };

    final cancelIds = <String>{};
    if (old.accountKey == key) {
      for (final entry in old.times.entries) {
        if (nextTimes[entry.key] != entry.value) {
          cancelIds.add(entry.key);
        }
      }
    }
    final posted = notices.accountKey == key ? notices.posted : <String, int>{};
    final pending = notices.accountKey == key
        ? notices.pending
        : <String, int>{};
    // 待投递可能已抵达 Android。统一由下方恢复逻辑决定重投或撤回。
    cancelIds.removeAll(pending.keys);
    for (final MapEntry(key: id, value: postedAt) in posted.entries) {
      if (pending.containsKey(id)) continue;
      final overlay = overlaysByAlarmId[id];
      final task = tasksById[id];
      final stillValid = overlay != null
          ? nextHomeworkOverlayReminderAt(overlay, postedAt - 1) == postedAt
          : task != null &&
                nextScheduleReminderAt(task, postedAt - 1) == postedAt &&
                scheduleReminderStillPending(task, postedAt);
      if (!stillValid) cancelIds.add(id);
    }

    var postedChanged = false;
    for (final id in cancelIds) {
      await platform.cancelScheduleNotice(id);
      postedChanged = posted.remove(id) != null || postedChanged;
    }
    if (postedChanged) await store.saveScheduleNotices(key, posted, pending);

    if (nextTimes.isNotEmpty || old.accountKey != null) {
      await store.saveScheduleAlarms(nextTimes.isEmpty ? null : key, nextTimes);
    }
    ({Object error, StackTrace stack})? failure;
    try {
      await platform.replaceScheduleAlarms(
        nextTimes.isEmpty ? null : key,
        alarms,
        keepTaskIds: keep.keys.toSet(),
      );
    } on Object catch (error, stack) {
      // 续排失败仍应投递已到点的提醒，后续对账会重试注册。
      failure = (error: error, stack: stack);
    }
    for (final MapEntry(key: id, value: at) in pending.entries.toList()) {
      if (at > now) continue;
      if (await _current() != owner) return;
      final payload = _buildNoticePayload(
        accountKey: key,
        alarmTaskId: id,
        atMillis: at,
        data: snapshot.data,
        hideLockScreenDetails: hideLockScreenDetails,
      );
      try {
        if (payload == null) {
          await platform.cancelScheduleNotice(id);
          posted.remove(id);
        } else {
          // 用同一系统通知 ID，重投覆盖进程退出前可能已发出的通知。
          await platform.postRichScheduleNotice(payload);
          posted[id] = at;
        }
      } on Object catch (error, stack) {
        // 投递权限被拒绝时跳过本次，其他错误等待重试。
        if (payload == null || error is! ReminderPermissionDenied) {
          failure ??= (error: error, stack: stack);
          continue;
        }
      }
      pending.remove(id);
      await store.saveScheduleNotices(key, posted, pending);
    }
    if (failure case (:final error, :final stack)) {
      Error.throwWithStackTrace(error, stack);
    }
  }

  Future<void> clearAccount(String account) => store.runExclusive(() async {
    final trimmed = account.trim();
    if (trimmed.isEmpty) return;
    final key = scheduleReminderOwnerKey(AccountScheduleOwner(trimmed));
    if ((await store.scheduleAlarms()).accountKey == key) {
      await _clear();
    } else if ((await store.scheduleNotices()).accountKey == key) {
      await _clearNotices();
    }
  });

  Future<void> _clear() async {
    await _clearNotices();
    await platform.replaceScheduleAlarms(null, const []);
    await store.saveScheduleAlarms(null, const {});
  }

  Future<void> _clearNotices() async {
    await platform.cancelScheduleNotices();
    await store.saveScheduleNotices(null, const {}, const {});
  }

  Future<void> onAlarm(String accountKey, String taskId, int atMillis) =>
      store.runExclusive(() async {
        final owner = await _current();
        if (owner == null || scheduleReminderOwnerKey(owner) != accountKey) {
          return;
        }
        final registered = await store.scheduleAlarms();
        if (registered.accountKey != accountKey ||
            registered.times[taskId] != atMillis) {
          return;
        }
        final now = _now().millisecondsSinceEpoch;
        if (now < atMillis) {
          await _reconcile(owner, keepAt: atMillis);
          return;
        }

        final notices = await store.scheduleNotices();
        if (notices.accountKey != null && notices.accountKey != accountKey) {
          await _clearNotices();
        }
        final posted = notices.accountKey == accountKey
            ? notices.posted
            : <String, int>{};
        final pending = notices.accountKey == accountKey
            ? notices.pending
            : <String, int>{};
        registered.times.remove(taskId);
        pending[taskId] = atMillis;
        // 消费闹钟和登记待投递原子落盘，重启后据此恢复。
        await store.transaction(() async {
          await store.saveScheduleAlarms(accountKey, registered.times);
          await store.saveScheduleNotices(accountKey, posted, pending);
        });
        await _reconcile(owner, keepAt: atMillis);
      });

  ScheduleNoticePayload? _buildNoticePayload({
    required String accountKey,
    required String alarmTaskId,
    required int atMillis,
    required ScheduleData data,
    required bool hideLockScreenDetails,
  }) {
    if (data.homeworkOverlays[alarmTaskId] case final overlay?) {
      if (nextHomeworkOverlayReminderAt(overlay, atMillis - 1) != atMillis) {
        return null;
      }
      final dueMillis = homeworkOverlayDueMillis(overlay);
      if (dueMillis == null) return null;
      final dateText = overlay.plannedDate != null
          ? dayText(overlay.plannedDate!)
          : dayText(
              scheduleDay(
                DateTime.fromMillisecondsSinceEpoch(dueMillis, isUtc: true),
              ),
            );
      final timeLabel = overlay.plannedDate != null
          ? (overlay.plannedTime ?? _l10n.classroomQuickAllday)
          : _formatClock(dueMillis);
      final subtitle = [
        if (overlay.courseSnapshot.trim().isNotEmpty)
          overlay.courseSnapshot.trim(),
        timeLabel,
      ].join(' · ');
      final title = overlay.titleSnapshot.trim().isEmpty
          ? _l10n.coreTabHomework
          : overlay.titleSnapshot.trim();
      return ScheduleNoticePayload(
        accountKey: accountKey,
        taskId: alarmTaskId,
        title: title,
        subtitle: subtitle,
        dateText: dateText,
        dueMillis: dueMillis,
        hideLockScreenDetails: hideLockScreenDetails,
      );
    }

    final task = data.tasks.where((t) => t.id == alarmTaskId).firstOrNull;
    if (task == null ||
        nextScheduleReminderAt(task, atMillis - 1) != atMillis ||
        // 迟到跨午夜时仍按原触发日判断完成态。
        !scheduleReminderStillPending(task, atMillis)) {
      return null;
    }
    final minutes = task.reminderMinutes!;
    final dueMillis = atMillis + minutes * Duration.millisecondsPerMinute;
    final dateText = task.repeat == null && task.date != null
        ? dayText(task.date!)
        : dayText(
            scheduleDay(
              DateTime.fromMillisecondsSinceEpoch(dueMillis, isUtc: true),
            ),
          );
    final subtitle = [
      if (task.courseName.trim().isNotEmpty) task.courseName.trim(),
      task.time ?? _l10n.classroomQuickAllday,
      if (task.note.trim().isNotEmpty) task.note.trim(),
    ].join(' · ');
    final title = task.title.trim().isEmpty
        ? _l10n.scheduleUntitled
        : task.title.trim();
    return ScheduleNoticePayload(
      accountKey: accountKey,
      taskId: task.id,
      title: title,
      subtitle: subtitle,
      dateText: dateText,
      dueMillis: dueMillis,
      hideLockScreenDetails: hideLockScreenDetails,
    );
  }

  String _formatClock(int millis) {
    final local = shanghaiTime(
      DateTime.fromMillisecondsSinceEpoch(millis, isUtc: true),
    );
    return '${local.hour.toString().padLeft(2, '0')}:'
        '${local.minute.toString().padLeft(2, '0')}';
  }
}
