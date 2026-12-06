import 'dart:math' as math;

import '../core/week_date.dart';
import '../core/week_timetable.dart';
import 'reminder_identity.dart';
import 'reminder_models.dart';

const _minute = Duration.millisecondsPerMinute;
const _window = 30 * _minute;
final _clock = RegExp(r'^(\d{1,2}):(\d{2})(?::(\d{2}))?$');
typedef _Entry = ({
  WeekDate date,
  int week,
  String identity,
  ReminderCourse course,
});

abstract final class CourseReminderPlanner {
  static ReminderResolution resolve(
    String account,
    String semesterId,
    Iterable<WeekTimetable> tables,
    int nowMillis, {
    ReminderSchoolClock schoolClock = const ReminderSchoolClock(),
  }) {
    if (account.trim().isEmpty) {
      return const ReminderResolution(
        [],
        dataIssue: ReminderDataIssue.noAccount,
      );
    }
    final current = tables.where((t) => t.semesterId == semesterId);
    if (semesterId.trim().isEmpty || current.isEmpty) {
      return const ReminderResolution(
        [],
        dataIssue: ReminderDataIssue.noSemester,
      );
    }
    final today = WeekDate.today(
      DateTime.fromMillisecondsSinceEpoch(nowMillis, isUtc: true),
    );
    if (!current.any((t) => t.dates.contains(today))) {
      return const ReminderResolution(
        [],
        dataIssue: ReminderDataIssue.todayNotCovered,
      );
    }
    final clocks = {for (final c in schoolClock.periods) c.period: c};
    final seen = <(WeekDate, String, String, String, String)>{};
    final exports =
        <(WeekDate, String, String, String, int, int, String), _Entry>{};
    var missing = 0;
    for (final table in current) {
      for (final date in table.dates) {
        if (date.compareTo(today) < 0) continue;
        for (final c in table.courses) {
          if (c.dayOfWeek != date.dayOfWeek ||
              (c.weekNumbers.isNotEmpty &&
                  !c.weekNumbers.contains(table.week))) {
            continue;
          }
          final periods = c.periods;
          final periodKey = periods.join(',');
          if (!seen.add((date, c.id, periodKey, c.startTime, c.location))) {
            continue;
          }
          final first = periods.firstOrNull;
          final start =
              _at(date, c.startTime) ?? _at(date, clocks[first]?.start);
          var end =
              _at(date, c.endTime) ??
              _at(date, clocks[periods.lastOrNull]?.end);
          if (start != null && end != null && end < start) {
            end =
                _at(date.addDays(1), c.endTime) ??
                _at(date.addDays(1), clocks[periods.lastOrNull]?.end);
          }
          if (start == null ||
              end == null ||
              end == start ||
              end - start > 12 * 60 * _minute ||
              (first != null && periods.last - first + 1 != periods.length)) {
            missing++;
            continue;
          }
          final identity = c.courseId.trim().isEmpty
              ? [c.name, c.teacher].join('|')
              : c.courseId;
          final prefix = [c.courseId, c.name, c.dayOfWeek, ''].join('|');
          final stableId = c.id.trim().isEmpty || c.id.startsWith(prefix)
              ? ['fallback', identity, c.name, c.teacher].join('|')
              : c.id;
          final key = reminderOccurrenceKey([
            account,
            semesterId,
            date.date,
            stableId,
            first ?? 0,
          ]);
          final location = c.location.trim().isEmpty ? '' : c.location;
          final course = ReminderCourse(
            id: c.id,
            name: c.name,
            location: location,
            startMillis: start,
            endMillis: end,
            periods: periods,
            occurrenceKey: key,
          );
          final export = (
            date,
            identity,
            c.name,
            location,
            start,
            end,
            periodKey,
          );
          final previous = exports[export];
          final prior = previous?.course;
          final canonical =
              prior == null || key.compareTo(prior.occurrenceKey) < 0
              ? course
              : prior;
          exports[export] = (
            date: date,
            week: identical(canonical, prior) ? previous!.week : table.week,
            identity: identity,
            course: prior == null
                ? course
                : canonical.copyWith(
                    sourceCourseIds: {
                      ...prior.sourceCourseIds,
                      ...course.sourceCourseIds,
                    },
                  ),
          );
        }
      }
    }
    final rooms = <String, Set<String>>{};
    for (final e in exports.values) {
      (rooms[e.course.occurrenceKey] ??= {}).add(e.course.location);
    }
    final entries = [
      for (final e in exports.values)
        if (rooms[e.course.occurrenceKey]!.length > 1)
          (
            date: e.date,
            week: e.week,
            identity: e.identity,
            course: e.course.copyWith(
              occurrenceKey: reminderOccurrenceKey([
                e.course.occurrenceKey,
                e.course.location,
              ]),
            ),
          )
        else
          e,
    ]..sort((a, b) => a.course.startMillis.compareTo(b.course.startMillis));

    final merged = <_Entry>[];
    for (final e in entries) {
      final first = e.course.periods.firstOrNull;
      final index = merged.lastIndexWhere((prior) {
        final last = prior.course.periods.lastOrNull;
        return first != null &&
            last != null &&
            first == last + 1 &&
            prior.date == e.date &&
            prior.identity == e.identity &&
            prior.course.location == e.course.location &&
            schoolClock.continuousPairs.contains((last, first)) &&
            _at(e.date, clocks[last]?.end) == prior.course.endMillis &&
            _at(e.date, clocks[first]?.start) == e.course.startMillis;
      });
      if (index < 0) {
        merged.add(e);
        continue;
      }
      final prior = merged[index];
      merged[index] = (
        date: prior.date,
        week: prior.week,
        identity: prior.identity,
        course: prior.course.copyWith(
          endMillis: e.course.endMillis,
          periods: [...prior.course.periods, ...e.course.periods],
          sourceCourseIds: {
            ...prior.course.sourceCourseIds,
            ...e.course.sourceCourseIds,
          },
        ),
      );
    }
    final groups = <int, Map<String, _Entry>>{};
    for (final e in merged) {
      (groups[e.course.startMillis] ??= {}).putIfAbsent(
        e.course.occurrenceKey,
        () => e,
      );
    }
    final instances = [
      for (final group in groups.entries)
        _instance(account, semesterId, group.key, group.value),
    ]..sort((a, b) => a.startMillis.compareTo(b.startMillis));
    return ReminderResolution(
      List.unmodifiable(instances),
      missingTimeCount: missing,
    );
  }

  static ReminderInstance _instance(
    String account,
    String semester,
    int start,
    Map<String, _Entry> group,
  ) {
    final keys = group.keys.toList()..sort();
    final first = group[keys.first]!;
    return ReminderInstance(
      key: keys.length == 1 ? keys.single : reminderOccurrenceKey(keys),
      account: account,
      semesterId: semester,
      date: first.date,
      week: first.week,
      startMillis: start,
      courses: keys.map((key) => group[key]!.course),
    );
  }

  static int? _at(WeekDate date, String? clock) {
    final match = _clock.firstMatch(clock?.trim() ?? '');
    if (match == null) return null;
    final hour = int.parse(match[1]!);
    final minute = int.parse(match[2]!);
    final second = int.parse(match[3] ?? '0');
    if (hour >= 24 || minute >= 60 || second >= 60) return null;
    return date.atSchoolTime(hour, minute, second).millisecondsSinceEpoch;
  }

  static ReminderInstanceState state(
    ReminderInstance instance,
    Map<String, ReminderInstanceState> states,
  ) {
    final group = states[instance.key];
    final members = [for (final key in instance.occurrenceKeys) states[key]];
    final sent =
        group?.sentNodes ??
        members
            .map((s) => s?.sentNodes ?? <int>{})
            .reduce((a, b) => a.intersection(b));
    final starts = [
      for (final s in [group, ...members])
        if (s?.liveStartedAtMillis case final int at) at,
    ];
    return ReminderInstanceState(
      sentNodes: sent,
      stopped:
          group?.stopped == true || members.every((s) => s?.stopped == true),
      liveStartedAtMillis: starts.isEmpty ? null : starts.reduce(math.min),
    );
  }

  static List<ReminderInstance> eligibleInstances(
    Iterable<ReminderInstance> instances,
    Map<String, ReminderInstanceState> states,
  ) {
    final result = <ReminderInstance>[];
    for (final x in instances) {
      if (states[x.key]?.stopped == true) continue;
      final courses = x.courses
          .where((c) => states[c.occurrenceKey]?.stopped != true)
          .toList();
      if (courses.isNotEmpty) result.add(x.withCourses(courses));
    }
    return result;
  }

  static List<ReminderEvent> plan(
    Iterable<ReminderInstance> instances,
    ReminderSettings settings,
    Map<String, ReminderInstanceState> states,
    int now,
  ) {
    if (!settings.enabled) return [];
    final events = <ReminderEvent>[];
    for (final x in instances) {
      final s = state(x, states);
      if (s.stopped || x.startMillis <= now) continue;
      for (final minutes in settings.nodesMinutes) {
        final at = x.startMillis - minutes * _minute;
        if (at > now && !s.sentNodes.contains(minutes)) {
          events.add(ReminderEvent(x.key, at, ReminderEventType.node, minutes));
        }
      }
      final promote = x.startMillis - _window;
      if (settings.liveUpdatesEnabled &&
          s.sentNodes.isNotEmpty &&
          promote > now &&
          !settings.nodesMinutes.contains(30)) {
        events.add(ReminderEvent(x.key, promote, ReminderEventType.promote));
      }
      events.add(ReminderEvent(x.key, x.startMillis, ReminderEventType.start));
    }
    return events..sort((a, b) {
      final at = a.atMillis.compareTo(b.atMillis);
      if (at != 0) return at;
      final key = a.instanceKey.compareTo(b.instanceKey);
      return key != 0 ? key : a.type.index.compareTo(b.type.index);
    });
  }

  static ReminderDecision evaluate(
    ReminderEvent event,
    Iterable<ReminderInstance> instances,
    ReminderSettings settings,
    Map<String, ReminderInstanceState> states,
    int now,
  ) {
    final x = instances.where((x) => x.key == event.instanceKey).firstOrNull;
    if (x == null || !settings.enabled || now >= x.startMillis) {
      return const ReminderDecision(cancel: true);
    }
    final s = state(x, states);
    if (s.stopped) return const ReminderDecision(cancel: true);
    final minutes = event.minutesBefore;
    final promotionAt = x.startMillis - _window;
    final valid = switch (event.type) {
      ReminderEventType.start => event.atMillis == x.startMillis,
      ReminderEventType.promote =>
        settings.liveUpdatesEnabled &&
            s.sentNodes.isNotEmpty &&
            event.atMillis == promotionAt &&
            !settings.nodesMinutes.contains(30),
      ReminderEventType.node =>
        minutes != null &&
            settings.nodesMinutes.contains(minutes) &&
            !s.sentNodes.contains(minutes) &&
            event.atMillis == x.startMillis - minutes * _minute &&
            now - event.atMillis <= _minute,
    };
    if (!valid) return const ReminderDecision();
    if (now < event.atMillis) {
      return ReminderDecision(rescheduleAtMillis: event.atMillis);
    }
    final node = event.type == ReminderEventType.node;
    final start =
        s.liveStartedAtMillis ?? math.max(event.atMillis, promotionAt);
    final updated = node
        ? {
            ...states,
            x.key: ReminderInstanceState(
              sentNodes: {...s.sentNodes, minutes!},
              liveStartedAtMillis: start,
            ),
          }
        : states;
    final promote =
        activeInstance(instances, settings, updated, now)?.key == x.key;
    return ReminderDecision(
      deliver: node || promote,
      alert: node,
      promote: promote,
      liveStartedAtMillis: start,
    );
  }

  static ReminderInstance? activeInstance(
    Iterable<ReminderInstance> instances,
    ReminderSettings settings,
    Map<String, ReminderInstanceState> states,
    int now,
  ) {
    if (!settings.enabled || !settings.liveUpdatesEnabled) return null;
    ReminderInstance? earliest;
    for (final x in instances) {
      if (now >= x.startMillis || now < x.startMillis - _window) continue;
      final s = state(x, states);
      if (!s.stopped &&
          s.sentNodes.isNotEmpty &&
          (earliest == null || x.startMillis < earliest.startMillis)) {
        earliest = x;
      }
    }
    return earliest;
  }

  static int progress(
    ReminderInstance x,
    ReminderInstanceState state,
    int now, {
    int scale = 100,
  }) {
    final start = state.liveStartedAtMillis;
    if (start == null) return 0;
    final length = x.startMillis - start;
    return length <= 0
        ? scale
        : ((now - start) * scale ~/ length).clamp(0, scale);
  }
}
