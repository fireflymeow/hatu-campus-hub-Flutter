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

  final _postedNotices = <String, Map<String, int>>{};
  final _trackedReminderIds = <String, Set<String>>{};

  Future<ScheduleOwner?> _current() async {
    final owner = ScheduleOwner.fromAccount(await activeAccount());
    if (owner is AccountScheduleOwner &&
        await store.isInactive(scheduleReminderOwnerKey(owner))) {
      return null;
    }
    return owner;
  }

  Future<void> reconcile({String? expectedAccount}) =>
      store.runExclusive(() async {
        final owner = await _current();
        if (expectedAccount != null &&
            owner != ScheduleOwner.fromAccount(expectedAccount)) {
          return;
        }
        await _reconcile(owner);
      });

  Future<void> _reconcile(
    ScheduleOwner? owner, {
    int? keepAt,
    String? justPostedTaskId,
  }) async {
    final old = await store.scheduleAlarms();
    final key = owner == null ? null : scheduleReminderOwnerKey(owner);
    final staleNoticeOwners = _postedNotices.keys
        .where((k) => k != key)
        .toList();
    if ((old.accountKey != null && old.accountKey != key) || owner == null) {
      await _clear();
    } else if (staleNoticeOwners.isNotEmpty) {
      for (final staleKey in staleNoticeOwners) {
        _postedNotices.remove(staleKey);
        _trackedReminderIds.remove(staleKey);
      }
      await platform.cancelScheduleNotices();
    }
    if (owner == null || key == null) return;

    await schedules.reminderRevision(owner);
    final ScheduleSnapshot snapshot;
    try {
      snapshot = await schedules.read(owner);
    } on FormatException {
      if (old.accountKey == key) {
        await _clear();
      }
      return;
    }

    final now = _now().millisecondsSinceEpoch;
    final tasksById = {for (final task in snapshot.data.tasks) task.id: task};
    final overlaysByAlarmId = {
      for (final overlay in snapshot.data.homeworkOverlays.values)
        homeworkReminderTaskId(overlay.pluginId, overlay.taskId): overlay,
    };

    final keep = <String, int>{};
    if (keepAt != null && old.accountKey == key) {
      // 同一触发批的另一次 431 可能已在系统回调队列中；更早漏触发的过期条目
      // 交给下面的正常续排，否则会永久停在旧时刻。
      for (final task in snapshot.data.tasks) {
        final at = old.times[task.id];
        if (at != null &&
            at == keepAt &&
            nextScheduleReminderAt(task, at - 1) == at) {
          keep[task.id] = at;
        }
      }
      for (final entry in overlaysByAlarmId.entries) {
        final at = old.times[entry.key];
        if (at != null &&
            at == keepAt &&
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

    final activeReminderIds = <String>{
      for (final task in snapshot.data.tasks)
        if (task.reminderMinutes != null &&
            !task.isUnscheduled &&
            (task.repeat != null || !task.done))
          task.id,
      for (final entry in overlaysByAlarmId.entries)
        if (entry.value.disposition == HomeworkOverlayDisposition.normal &&
            entry.value.reminderMinutes != null &&
            homeworkOverlayDueMillis(entry.value) != null)
          entry.key,
    };

    final cancelIds = <String>{};
    if (old.accountKey == key) {
      for (final entry in old.times.entries) {
        if (entry.key == justPostedTaskId) continue;
        if (nextTimes[entry.key] != entry.value) {
          cancelIds.add(entry.key);
        }
      }
    }
    final previousTracked = _trackedReminderIds[key];
    if (previousTracked != null) {
      for (final id in previousTracked) {
        if (id != justPostedTaskId && !activeReminderIds.contains(id)) {
          cancelIds.add(id);
        }
      }
    }
    final posted = _postedNotices[key];
    if (posted != null) {
      for (final entry in posted.entries.toList()) {
        final alarmId = entry.key;
        if (alarmId == justPostedTaskId) continue;
        final postedAt = entry.value;
        final stillValid = switch (parseHomeworkReminderTaskId(alarmId)) {
          final parsed? => () {
            final overlay = snapshot
                .data
                .homeworkOverlays['${parsed.pluginId}\u0000${parsed.taskId}'];
            return overlay != null &&
                nextHomeworkOverlayReminderAt(overlay, postedAt - 1) ==
                    postedAt;
          }(),
          null => () {
            final task = tasksById[alarmId];
            return task != null &&
                nextScheduleReminderAt(task, postedAt - 1) == postedAt &&
                scheduleReminderStillPending(task, postedAt);
          }(),
        };
        if (!stillValid) {
          cancelIds.add(alarmId);
          posted.remove(alarmId);
        }
      }
      if (posted.isEmpty) {
        _postedNotices.remove(key);
      }
    }

    if (activeReminderIds.isEmpty) {
      _trackedReminderIds.remove(key);
    } else {
      _trackedReminderIds[key] = activeReminderIds;
    }

    for (final id in cancelIds) {
      await platform.cancelScheduleNotice(id);
    }

    if (nextTimes.isEmpty) {
      if (old.accountKey != null) {
        await store.saveScheduleAlarms(null, const {});
      }
      await platform.replaceScheduleAlarms(null, const []);
    } else {
      await store.saveScheduleAlarms(key, nextTimes);
      await platform.replaceScheduleAlarms(
        key,
        alarms,
        keepTaskIds: keep.keys.toSet(),
      );
    }
  }

  Future<void> clearAccount(String account) => store.runExclusive(() async {
    final trimmed = account.trim();
    if (trimmed.isEmpty) return;
    final key = scheduleReminderOwnerKey(AccountScheduleOwner(trimmed));
    final hadPosted = _postedNotices.remove(key)?.isNotEmpty ?? false;
    _trackedReminderIds.remove(key);
    if ((await store.scheduleAlarms()).accountKey == key) {
      await _clear();
    } else if (hadPosted) {
      await platform.cancelScheduleNotices();
    }
  });

  Future<void> _clear() async {
    _postedNotices.clear();
    _trackedReminderIds.clear();
    await platform.replaceScheduleAlarms(null, const []);
    await platform.cancelScheduleNotices();
    await store.saveScheduleAlarms(null, const {});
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

        final ScheduleSnapshot snapshot;
        try {
          snapshot = await schedules.read(owner);
        } on FormatException {
          registered.times.remove(taskId);
          await store.saveScheduleAlarms(accountKey, registered.times);
          await _reconcile(owner, keepAt: atMillis);
          return;
        }

        final hideLockScreenDetails =
            (await store.settings()).hideLockScreenDetails;
        final payload = _buildNoticePayload(
          accountKey: accountKey,
          alarmTaskId: taskId,
          atMillis: atMillis,
          data: snapshot.data,
          hideLockScreenDetails: hideLockScreenDetails,
        );

        registered.times.remove(taskId);
        await store.saveScheduleAlarms(accountKey, registered.times);

        if (payload != null) {
          var posted = false;
          try {
            await platform.postRichScheduleNotice(payload);
            posted = true;
            (_postedNotices[accountKey] ??= {})[taskId] = atMillis;
          } on ReminderPermissionDenied {
            // 下次发生仍要续排。
          } finally {
            await _reconcile(
              owner,
              keepAt: atMillis,
              justPostedTaskId: posted ? taskId : null,
            );
          }
        } else {
          _postedNotices[accountKey]?.remove(taskId);
          await platform.cancelScheduleNotice(taskId);
          await _reconcile(owner, keepAt: atMillis);
        }
      });

  ScheduleNoticePayload? _buildNoticePayload({
    required String accountKey,
    required String alarmTaskId,
    required int atMillis,
    required ScheduleData data,
    required bool hideLockScreenDetails,
  }) {
    if (parseHomeworkReminderTaskId(alarmTaskId) case final parsed?) {
      final overlay =
          data.homeworkOverlays['${parsed.pluginId}\u0000${parsed.taskId}'];
      if (overlay == null ||
          nextHomeworkOverlayReminderAt(overlay, atMillis - 1) != atMillis) {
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
