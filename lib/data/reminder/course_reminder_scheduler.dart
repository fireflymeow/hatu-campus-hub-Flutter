import '../core/timetable_cache_codec.dart';
import '../core/week_date.dart';
import 'course_reminder_planner.dart';
import 'reminder_models.dart';
import 'reminder_ports.dart';
import 'reminder_store.dart';
import 'reminder_timetable_target.dart';

typedef _CourseContext = ({
  String key,
  ReminderSettings settings,
  ReminderResolution resolution,
  ReminderLedger ledger,
});

class CourseReminderScheduler {
  CourseReminderScheduler({
    required this.store,
    required this.platform,
    required this.activeAccount,
    required this.readTimetable,
    this.schoolClock = const ReminderSchoolClock(),
    DateTime Function()? now,
  }) : _now = now ?? DateTime.now;

  final ReminderStore store;
  final ReminderPlatform platform;
  final Future<String> Function() activeAccount;
  final Future<CachedSchoolData?> Function(String account) readTimetable;
  final ReminderSchoolClock schoolClock;
  final DateTime Function() _now;

  int get _millis => _now().millisecondsSinceEpoch;

  Future<String?> _current([String? expectedKey]) async {
    final account = await activeAccount();
    if (account.trim().isEmpty) return null;
    final key = store.courseAccountKey(account);
    if ((expectedKey != null && key != expectedKey) ||
        await store.isInactive(key)) {
      return null;
    }
    return account;
  }

  Future<void> restoreAccount(String account) => store.runExclusive(() async {
    if (await activeAccount() != account || account.isEmpty) return;
    await store.activate(store.courseAccountKey(account));
    await _reconcile(account);
  });

  Future<void> clearAccount(String account) => store.runExclusive(() async {
    final key = store.courseAccountKey(account);
    await store.deactivate(key);
    if (await store.courseOwner() == key) await _retire(key);
  });

  Future<void> suspend() => store.runExclusive(() async {
    final account = await activeAccount();
    final key = store.courseAccountKey(account);
    if (account.isNotEmpty && await store.courseOwner() == key) {
      await _retire(key);
    }
  });

  Future<void> _retire(String? owner) async {
    for (final kind in CourseAlarmKind.values) {
      await platform.replaceCourseAlarm(kind, null);
    }
    await platform.cancelCourseNotices();
    if (owner != null) {
      final ledger = await store.ledger(owner);
      ledger.posted.clear();
      ledger.promotedKey = null;
      await store.saveLedger(owner, ledger);
    }
    await store.saveCourseOwner(null);
  }

  Future<void> onSuccessfulSync(String expectedAccount) => store.runExclusive(
    () async {
      final account = await _current();
      if (account == null || account != expectedAccount) return;
      final snapshot = await readTimetable(account);
      if (snapshot == null) return;
      final key = store.courseAccountKey(account);
      await store.transaction(() async {
        await store.saveSuccessfulSnapshot(account, snapshot);
        if (await store.permissionGuide(key) ==
            ReminderPermissionGuide.unoffered) {
          await store.savePermissionGuide(key, ReminderPermissionGuide.pending);
        }
      });
      await _reconcile(account);
      await _permissionGuidePending(key);
    },
  );

  Future<ReminderResolution> _resolve(String? account, int now) async {
    if (account == null) {
      return const ReminderResolution(
        [],
        dataIssue: ReminderDataIssue.noAccount,
      );
    }
    final snapshot = await store.successfulSnapshot(account);
    if (snapshot == null) {
      return const ReminderResolution(
        [],
        dataIssue: ReminderDataIssue.noSnapshot,
      );
    }
    return CourseReminderPlanner.resolve(
      account,
      snapshot.semesterId,
      snapshot.timetables.values,
      now,
      schoolClock: schoolClock,
    );
  }

  Future<void> updateSettings(ReminderSettings settings) =>
      store.runExclusive(() async {
        final account = await _current();
        if (account != null &&
            !settings.enabled &&
            (await store.settings()).enabled) {
          final context = await _context(account, _millis);
          final ledger = context.ledger;
          for (final x in context.resolution.instances) {
            if (CourseReminderPlanner.state(
              x,
              ledger.states,
            ).sentNodes.isNotEmpty) {
              ledger.dormant.addAll({x.key, ...x.occurrenceKeys});
            }
          }
          // Unresolved courses can become available again in the next successful snapshot.
          ledger.dormant.addAll(
            ledger.states.entries
                .where((entry) => entry.value.sentNodes.isNotEmpty)
                .map((entry) => entry.key),
          );
          await store.transaction(() async {
            await store.saveLedger(context.key, ledger);
            await store.saveSettings(settings);
          });
        } else {
          await store.saveSettings(settings);
        }
        await _reconcile(account);
      });

  Future<ReminderDiagnostics> diagnostics() => store.runExclusive(() async {
    final account = await _current();
    final status = await platform.diagnostics();
    final r = await _resolve(account, _millis);
    return ReminderDiagnostics(
      notificationsAllowed: status.notificationsAllowed,
      channelEnabled: status.channelEnabled,
      scheduleChannelEnabled: status.scheduleChannelEnabled,
      exactAlarmsAllowed: status.exactAlarmsAllowed,
      promotionSupported: status.promotionSupported,
      promotionAllowed: status.promotionAllowed,
      promotable: status.promotable,
      actuallyPromoted: status.actuallyPromoted,
      missingTimeCount: r.missingTimeCount,
      dataIssue: r.dataIssue,
    );
  });

  Future<bool> permissionGuidePending(String expectedAccount) =>
      store.runExclusive(() async {
        if (expectedAccount.isEmpty || await _current() != expectedAccount) {
          return false;
        }
        return _permissionGuidePending(store.courseAccountKey(expectedAccount));
      });

  Future<bool> _permissionGuidePending(String key) async {
    if (await store.permissionGuide(key) != ReminderPermissionGuide.pending) {
      return false;
    }
    if (!(await platform.diagnostics()).notificationsAllowed) return true;
    await store.savePermissionGuide(key, ReminderPermissionGuide.consumed);
    return false;
  }

  Future<void> finishPermissionGuide(
    String expectedAccount, {
    required bool request,
  }) async {
    final shouldRequest = await store.runExclusive(() async {
      if (expectedAccount.isEmpty || await _current() != expectedAccount) {
        return false;
      }
      final key = store.courseAccountKey(expectedAccount);
      if (await store.permissionGuide(key) != ReminderPermissionGuide.pending) {
        return false;
      }
      final allowed = (await platform.diagnostics()).notificationsAllowed;
      await store.savePermissionGuide(key, ReminderPermissionGuide.consumed);
      return request && !allowed;
    });
    // 系统对话框可能跨越前台生命周期，不能占用回调队列。
    try {
      if (shouldRequest) await platform.requestNotificationPermission();
    } finally {
      await store.runExclusive(() async {
        final account = await _current();
        if (account == expectedAccount) await _reconcile(account);
      });
    }
  }

  Future<void> reconcile() =>
      store.runExclusive(() async => _reconcile(await _current()));

  Future<void> onDay(String accountKey) => store.runExclusive(() async {
    final account = await _current(accountKey);
    if (account != null) await _reconcile(account);
  });

  Future<void> onAlarm(String accountKey, List<ReminderEvent> events) =>
      store.runExclusive(() async {
        final account = await _current(accountKey);
        if (account != null) await _reconcile(account, events: events);
      });

  Future<void> onProgress(String accountKey) => store.runExclusive(() async {
    final account = await _current(accountKey);
    if (account == null || await store.courseOwner() != accountKey) return;
    final now = _millis;
    final context = await _context(account, now);
    // 总开关关闭时可能还有旧闹钟残留，回调到达即兜底撤掉。
    if (!context.settings.enabled) {
      await _retire(accountKey);
      return;
    }
    final instances = _eligible(context);
    final nodes = _nodeTimes(instances, context.settings);
    final active =
        nodes.any((at) => (now - at).abs() <= Duration.millisecondsPerMinute)
        ? _active(instances, context, now)
        : await _refreshVisible(instances, context, now, const []);
    await _scheduleProgress(context, active, nodes, now);
  });

  Future<void> stop(String accountKey, String instanceKey) =>
      _stop(accountKey, instanceKey, null);

  Future<void> dismiss(
    String accountKey,
    String instanceKey,
    int postedStart,
  ) => _stop(accountKey, instanceKey, postedStart);

  Future<void> _stop(String accountKey, String instanceKey, int? postedStart) =>
      store.runExclusive(() async {
        final account = await _current(accountKey);
        if (account == null) return;
        final now = _millis;
        final context = await _context(account, now);
        final instance = context.resolution.instances
            .where((x) => x.key == instanceKey)
            .firstOrNull;
        if (instance == null) return;
        final ledger = context.ledger;
        if (postedStart != null &&
            (postedStart <= now ||
                postedStart != instance.startMillis ||
                postedStart != ledger.posted[instanceKey])) {
          return;
        }
        for (final key in {instanceKey, ...instance.occurrenceKeys}) {
          final before = ledger.states[key];
          ledger.states[key] = ReminderInstanceState(
            stopped: true,
            sentNodes: before?.sentNodes ?? const [],
            liveStartedAtMillis: before?.liveStartedAtMillis,
          );
        }
        await store.saveLedger(accountKey, ledger);
        await _reconcile(account);
      });

  Future<_CourseContext> _context(String account, int now) async {
    final key = store.courseAccountKey(account);
    return (
      key: key,
      settings: await store.settings(),
      resolution: await _resolve(account, now),
      ledger: await store.ledger(key),
    );
  }

  List<ReminderInstance> _eligible(_CourseContext context) =>
      CourseReminderPlanner.eligibleInstances(
        context.resolution.instances,
        context.ledger.states,
      );

  Future<void> _reconcile(
    String? account, {
    List<ReminderEvent> events = const [],
  }) async {
    final owner = await store.courseOwner();
    final key = account == null ? null : store.courseAccountKey(account);
    if (owner != key) await _retire(owner);
    if (account == null) return;

    final now = _millis;
    final context = await _context(account, now);
    if (!context.settings.enabled) {
      if (owner == key) await _retire(owner);
      return;
    }
    if (owner != key) await store.saveCourseOwner(key);
    final instances = _eligible(context);
    final active = await _refreshVisible(instances, context, now, events);
    final plan = CourseReminderPlanner.plan(
      instances,
      context.settings,
      context.ledger.states,
      now,
    );
    final dormant = {
      for (final x in instances)
        if (_isDormant(x, context)) x.key,
    };
    final next = plan.where(
      (event) =>
          event.type != ReminderEventType.promote ||
          !dormant.contains(event.instanceKey),
    );
    final first = next.firstOrNull;
    await platform.replaceCourseAlarm(
      CourseAlarmKind.chain,
      first == null
          ? null
          : CourseAlarm(
              context.key,
              first.atMillis,
              events: next.takeWhile(
                (event) => event.atMillis == first.atMillis,
              ),
            ),
    );
    final tomorrow = WeekDate.today(
      DateTime.fromMillisecondsSinceEpoch(now, isUtc: true),
    ).addDays(1);
    await platform.replaceCourseAlarm(
      CourseAlarmKind.day,
      CourseAlarm(context.key, tomorrow.atSchoolTime().millisecondsSinceEpoch),
    );
    await _scheduleProgress(
      context,
      active,
      _nodeTimes(instances, context.settings),
      now,
    );
  }

  bool _isDormant(ReminderInstance x, _CourseContext c) =>
      c.ledger.dormant.contains(x.key) ||
      x.occurrenceKeys.any(c.ledger.dormant.contains);

  ReminderInstance? _active(
    List<ReminderInstance> instances,
    _CourseContext c,
    int now,
  ) => CourseReminderPlanner.activeInstance(
    instances.where((x) => !_isDormant(x, c)),
    c.settings,
    c.ledger.states,
    now,
  );

  Future<ReminderInstance?> _refreshVisible(
    List<ReminderInstance> instances,
    _CourseContext c,
    int now,
    List<ReminderEvent> events,
  ) async {
    final ledger = c.ledger;
    final due = <String, (ReminderEvent, ReminderDecision)>{};
    // START 和 PROMOTE 只唤醒重排，撤下和静默升格以当前开课时间为准。
    for (final event in events) {
      if (event.type != ReminderEventType.node) continue;
      final decision = CourseReminderPlanner.evaluate(
        event,
        instances,
        c.settings,
        ledger.states,
        now,
      );
      if (decision.deliver) {
        due.putIfAbsent(event.instanceKey, () => (event, decision));
      }
    }

    final visible = [
      for (final x in instances)
        if (now < x.startMillis &&
            (due.containsKey(x.key) ||
                (!_isDormant(x, c) &&
                    CourseReminderPlanner.state(
                      x,
                      ledger.states,
                    ).sentNodes.isNotEmpty)))
          x,
    ];
    final keys = visible.map((x) => x.key).toSet();
    for (final key
        in ledger.posted.keys.where((key) => !keys.contains(key)).toList()) {
      await platform.cancelCourseNotice(key);
      ledger.posted.remove(key);
      if (ledger.promotedKey == key) ledger.promotedKey = null;
      await store.saveLedger(c.key, ledger);
    }

    final hypothetical = {
      ...ledger.states,
      for (final entry in due.entries)
        entry.key: ReminderInstanceState(
          sentNodes: [entry.value.$1.minutesBefore!],
        ),
    };
    final candidate = CourseReminderPlanner.activeInstance(
      visible,
      c.settings,
      hypothetical,
      now,
    );
    final ordered = [
      ...visible.where((x) => x.key != candidate?.key),
      ?candidate,
    ];
    for (final x in ordered) {
      final delivery = due[x.key];
      final old = CourseReminderPlanner.state(x, ledger.states);
      final started =
          delivery?.$2.liveStartedAtMillis ?? old.liveStartedAtMillis;
      final promote =
          x.key == candidate?.key &&
          (ledger.promotedKey == null || ledger.promotedKey == x.key);
      final state = ReminderInstanceState(
        sentNodes: {
          ...old.sentNodes,
          if (delivery != null) delivery.$1.minutesBefore!,
        },
        liveStartedAtMillis: started,
      );
      final previousStart = ledger.posted[x.key];
      final changedStart = previousStart != x.startMillis;
      final previousPromotion = ledger.promotedKey;
      if (changedStart) {
        // 若系统投递后进程退出，恢复仍能按实例撤下通知。
        ledger.posted[x.key] = x.startMillis;
        await store.saveLedger(c.key, ledger);
      }
      if (await _post(
        x,
        c,
        state,
        now,
        promote: promote,
        alert: delivery != null,
      )) {
        if (promote) {
          ledger.promotedKey = x.key;
        } else if (ledger.promotedKey == x.key) {
          ledger.promotedKey = null;
        }
        if (delivery != null) {
          final minutes = delivery.$1.minutesBefore!;
          ledger.states[x.key] = state;
          for (final key in x.occurrenceKeys) {
            final member = ledger.states[key];
            ledger.states[key] = ReminderInstanceState(
              sentNodes: {...?member?.sentNodes, minutes},
              liveStartedAtMillis: member?.liveStartedAtMillis ?? started,
            );
          }
          ledger.dormant.removeAll({x.key, ...x.occurrenceKeys});
        }
        if (delivery != null || previousPromotion != ledger.promotedKey) {
          await store.saveLedger(c.key, ledger);
        }
      } else if (changedStart) {
        if (previousStart == null) {
          ledger.posted.remove(x.key);
        } else {
          ledger.posted[x.key] = previousStart;
        }
        await store.saveLedger(c.key, ledger);
      }
    }
    return _active(instances, c, now);
  }

  Future<bool> _post(
    ReminderInstance x,
    _CourseContext c,
    ReminderInstanceState state,
    int now, {
    required bool promote,
    required bool alert,
  }) async {
    try {
      return await platform.postCourseNotice(
        CourseReminderNotice(
          instanceKey: x.key,
          accountKey: c.key,
          openPayload: {
            'action': ReminderTimetableTarget.action,
            'reminder_account_key': c.key,
            'reminder_semester': x.semesterId,
            'reminder_week': x.week,
            'reminder_date': x.date.date,
            'reminder_course_ids': {
              for (final course in x.courses) ...course.sourceCourseIds,
            }.where((id) => id.trim().isNotEmpty).take(128).toList(),
          },
          courses: x.courses,
          startMillis: x.startMillis,
          alert: alert,
          promote: promote,
          hideLockScreenDetails: c.settings.hideLockScreenDetails,
          liveStartedAtMillis: state.liveStartedAtMillis,
          progress: CourseReminderPlanner.progress(x, state, now, scale: 1000),
        ),
      );
    } on ReminderPermissionDenied {
      return false;
    }
  }

  Set<int> _nodeTimes(
    List<ReminderInstance> instances,
    ReminderSettings settings,
  ) => {
    for (final x in instances)
      for (final minute in settings.nodesMinutes)
        x.startMillis - minute * Duration.millisecondsPerMinute,
  };

  Future<void> _scheduleProgress(
    _CourseContext c,
    ReminderInstance? active,
    Set<int> nodes,
    int now,
  ) {
    CourseAlarm? alarm;
    if (active != null) {
      const minute = Duration.millisecondsPerMinute;
      var next =
          now + (active.startMillis - now > 10 * minute ? 5 : 2) * minute;
      for (final node in nodes.toList()..sort()) {
        if ((next - node).abs() <= minute) next = node + minute + 1;
      }
      if (next < active.startMillis) alarm = CourseAlarm(c.key, next);
    }
    return platform.replaceCourseAlarm(CourseAlarmKind.progress, alarm);
  }
}
