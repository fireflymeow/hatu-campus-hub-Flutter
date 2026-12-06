import 'package:flutter_test/flutter_test.dart';
import 'package:hatucampushub/data/reminder/course_reminder_planner.dart';
import 'package:hatucampushub/data/reminder/reminder_models.dart';

import 'reminder_fixtures.dart';

void main() {
  final x = resolve([course()]).instances.single;
  const defaults = ReminderSettings.defaults();
  const node = ReminderEventType.node;
  const promote = ReminderEventType.promote;
  final sent = ReminderInstanceState(
    sentNodes: [15],
    liveStartedAtMillis: at(9, 45),
  );

  test('settingsValidateDeduplicateAndSort', () {
    expect(defaults.nodesMinutes, [15]);
    expect(defaults.enabled, isTrue);
    expect(defaults.liveUpdatesEnabled, isTrue);
    expect(defaults.hideLockScreenDetails, isFalse);
    expect(ReminderSettings(nodesMinutes: [15, 30, 15, 5]).nodesMinutes, [
      30,
      15,
      5,
    ]);
    for (final nodes in <List<int>>[
      [],
      [0],
      [-1],
      [121],
      [1, 2, 3, 4, 5],
    ]) {
      expect(() => ReminderSettings(nodesMinutes: nodes), throwsArgumentError);
    }
  });
  test('fiveLifecycleConfigurationsAndNoDuplicateThirtyNode', () {
    for (final nodes in [
      [15],
      [30, 15, 10, 5],
      [60, 15],
      [120],
      [5],
    ]) {
      final settings = ReminderSettings(nodesMinutes: nodes);
      final plan = CourseReminderPlanner.plan([x], settings, {}, at(7));
      expect(plan.where((e) => e.type == node), hasLength(nodes.length));
      expect(plan.where((e) => e.type == promote), isEmpty);
      final first = plan.first;
      final decision = CourseReminderPlanner.evaluate(
        first,
        [x],
        settings,
        {},
        first.atMillis,
      );
      expect(decision.deliver, isTrue);
      expect(decision.alert, isTrue);
      expect(decision.promote, nodes.first <= 30);
      final states = {
        x.key: ReminderInstanceState(
          sentNodes: [nodes.first],
          liveStartedAtMillis: decision.liveStartedAtMillis,
        ),
      };
      final promotions = CourseReminderPlanner.plan(
        [x],
        settings,
        states,
        first.atMillis,
      ).where((e) => e.type == promote);
      expect(promotions, hasLength(nodes.first > 30 ? 1 : 0));
      if (promotions.isNotEmpty) {
        final event = promotions.single;
        final d = CourseReminderPlanner.evaluate(
          event,
          [x],
          settings,
          states,
          event.atMillis,
        );
        expect((d.deliver, d.alert, d.promote), (true, false, true));
      }
    }
  });
  test('registeredToleranceIsInclusiveButRestorationNeverBackfills', () {
    final event = CourseReminderPlanner.plan([x], defaults, {}, at(9)).first;
    final time = event.atMillis;
    expect(
      CourseReminderPlanner.evaluate(
        event,
        [x],
        defaults,
        {},
        time + 60000,
      ).deliver,
      isTrue,
    );
    expect(
      CourseReminderPlanner.evaluate(
        event,
        [x],
        defaults,
        {},
        time + 60001,
      ).deliver,
      isFalse,
    );
    expect(
      CourseReminderPlanner.evaluate(
        event,
        [x],
        defaults,
        {},
        time - 1,
      ).rescheduleAtMillis,
      time,
    );
    expect(
      CourseReminderPlanner.plan(
        [x],
        defaults,
        {},
        time,
      ).where((e) => e.type == node),
      isEmpty,
    );
    expect(
      CourseReminderPlanner.evaluate(
        event,
        [x],
        defaults,
        {},
        x.startMillis,
      ).cancel,
      isTrue,
    );
  });
  test('sentNodesDoNotRepeatAndProgressStartDoesNotReset', () {
    final settings = ReminderSettings(nodesMinutes: [15, 5]);
    final states = {x.key: sent};
    final event = CourseReminderPlanner.plan(
      [x],
      settings,
      states,
      at(9, 46),
    ).first;
    expect(
      CourseReminderPlanner.evaluate(
        event,
        [x],
        settings,
        states,
        at(9, 55),
      ).liveStartedAtMillis,
      at(9, 45),
    );
    expect(CourseReminderPlanner.progress(x, sent, at(9, 55)), 66);
    expect(
      CourseReminderPlanner.evaluate(
        event,
        [x],
        settings,
        {
          x.key: ReminderInstanceState(sentNodes: [15, 5]),
        },
        event.atMillis,
      ).deliver,
      isFalse,
    );
  });
  test('stoppingSurvivesRefreshAndConflictCompositionChanges', () {
    final group = resolve([course(), course(id: 'b', end: '11:00')])
        .instances
        .single;
    expect(group.courses, hasLength(2));
    expect(group.courses.map((c) => c.endMillis).toSet(), hasLength(2));
    final states = {
      for (final key in group.occurrenceKeys)
        key: ReminderInstanceState(stopped: true),
    };
    final changed = resolve([course(room: 'B202', start: '10:10')])
        .instances
        .single;
    expect(CourseReminderPlanner.state(changed, states).stopped, isTrue);
    expect(
      CourseReminderPlanner.plan([changed], defaults, states, at(7)),
      isEmpty,
    );
  });
  test('independentNotificationsPromoteOnlyEarliestTriggeredThenContinue', () {
    final second = resolve([course(id: 'b', start: '10:10', end: '11:00')])
        .instances
        .single;
    final states = {x.key: sent, second.key: sent};
    expect(
      CourseReminderPlanner.activeInstance(
        [second, x],
        defaults,
        states,
        at(9, 55),
      ),
      x,
    );
    expect(
      CourseReminderPlanner.activeInstance(
        [second, x],
        defaults,
        states,
        at(10),
      ),
      second,
    );
    expect(
      CourseReminderPlanner.activeInstance([second], defaults, {}, at(10)),
      isNull,
    );
    expect(
      CourseReminderPlanner.activeInstance(
        [x],
        ReminderSettings(liveUpdatesEnabled: false),
        states,
        at(9, 55),
      ),
      isNull,
    );
    expect(
      CourseReminderPlanner.plan(
        [x],
        ReminderSettings(enabled: false),
        states,
        at(9),
      ),
      isEmpty,
    );
  });
  test('reliableSchoolBreaksMergeButSameNameAloneNeverDoes', () {
    final courses = [
      course(),
      course(
        id: 'second',
        identity: 'a',
        name: 'a',
        start: '10:55',
        end: '11:40',
        periods: [2],
      ),
    ];
    expect(resolve(courses).instances, hasLength(2));
    final merged = resolve(courses, schoolClock: clock).instances.single;
    expect(merged.startMillis, at(10));
    expect(merged.endMillis, at(11, 40));
  });
  test('missingPlaceAllowedMissingTimeSkippedWeekRulesAndInvalidCoverage', () {
    final courses = [
      course(room: ''),
      course(id: 'b', start: ''),
      course(id: 'c', weeks: {2}),
    ];
    final result = resolve(courses);
    expect(result.instances.single.courses.single.location, isEmpty);
    expect(result.missingTimeCount, 1);
    expect(
      CourseReminderPlanner.resolve('account', 'wrong', [
        table(courses),
      ], at(7)).dataIssue,
      ReminderDataIssue.noSemester,
    );
    expect(
      CourseReminderPlanner.resolve('account', 'term', [
        table(courses),
      ], at(7) + 7 * Duration.millisecondsPerDay).dataIssue,
      ReminderDataIssue.todayNotCovered,
    );
  });
  test('timezoneIsShanghaiAndAccountIdentityIsSeparate', () {
    expect(
      x.key,
      isNot(resolve([course()], account: 'other').instances.single.key),
    );
    expect(x.startMillis, DateTime.utc(2026, 10, 15, 2).millisecondsSinceEpoch);
  });
  test('sameCourseIdDifferentRecordsRemainConflictAndStoppedMemberDoesNotStopNewMember', () {
    final group = resolve([
      course(),
      course(id: 'record-b', identity: 'a', name: 'a', room: 'B202'),
    ]).instances.single;
    expect(group.courses, hasLength(2));
    final old = group.courses.firstWhere((c) => c.id == 'a');
    final states = {
      old.occurrenceKey: ReminderInstanceState(sentNodes: [15], stopped: true),
    };
    final remaining = CourseReminderPlanner.eligibleInstances([
      group,
    ], states).single;
    expect(remaining.key, group.key);
    expect(remaining.courses.single.id, 'record-b');
    expect(CourseReminderPlanner.state(remaining, states).stopped, isFalse);
    expect(CourseReminderPlanner.state(group, states).sentNodes, isEmpty);
  });
  test(
    'reliablePeriodClockResolvesMissingTimesAndMergedSourceIdsAreRetained',
    () {
      final result = resolve([
        course(start: '', end: ''),
        course(
          id: 'record-b',
          identity: 'a',
          start: '10:55',
          end: '11:40',
          periods: [2],
        ),
      ], schoolClock: clock);
      expect(result.missingTimeCount, 0);
      expect(result.instances.single.courses.single.sourceCourseIds, {
        'a',
        'record-b',
      });
    },
  );
  test('parserSynthesizedIdentityExcludesCorrectedClockAndRoom', () {
    final a = resolve([
      course(id: 'a|a|4|1|10:00|A101', identity: 'a', name: 'a'),
    ]).instances.single;
    final b = resolve([
      course(
        id: 'a|a|4|1|10:10|B202',
        identity: 'a',
        name: 'a',
        start: '10:10',
        end: '10:55',
        room: 'B202',
      ),
    ]).instances.single;
    expect(a.key, b.key);
    expect(
      CourseReminderPlanner.state(b, {
        a.key: ReminderInstanceState(stopped: true),
      }).stopped,
      isTrue,
    );
  });
  test('duplicateExportsWithDifferentIdsDoNotBecomeConflict', () {
    final result = resolve([
      course(),
      course(id: 'export-two', identity: 'a', name: 'a'),
    ]);
    expect(result.instances.single.courses.single.sourceCourseIds, {
      'a',
      'export-two',
    });
  });
  test('splitAndMergedRecordRepresentationsKeepFirstPeriodIdentity', () {
    final split = resolve([
      course(),
      course(
        id: 'second',
        identity: 'a',
        start: '10:55',
        end: '11:40',
        periods: [2],
      ),
    ], schoolClock: clock);
    final merged = resolve([
      course(end: '11:40', periods: [1, 2]),
    ], schoolClock: clock);
    expect(split.instances.single.key, merged.instances.single.key);
  });
  test('selectedThirtyNodeDoesNotCreateSecondSilentConversion', () {
    final events = CourseReminderPlanner.plan(
      [x],
      ReminderSettings(nodesMinutes: [120, 30]),
      {
        x.key: ReminderInstanceState(
          sentNodes: [120],
          liveStartedAtMillis: at(9, 30),
        ),
      },
      at(8, 1),
    );
    expect(events.where((e) => e.atMillis == at(9, 30)).single.type, node);
  });
  test('staleClockEventAndRemovedSettingNeverDeliver', () {
    final event = ReminderEvent(x.key, at(9, 45), node, 15);
    final changed = resolve([course(start: '10:10')]).instances.single;
    expect(
      CourseReminderPlanner.evaluate(
        event,
        [changed],
        defaults,
        {},
        at(9, 45),
      ).deliver,
      isFalse,
    );
    expect(
      CourseReminderPlanner.evaluate(
        event,
        [x],
        ReminderSettings(nodesMinutes: [5]),
        {},
        at(9, 45),
      ).deliver,
      isFalse,
    );
    expect(
      CourseReminderPlanner.evaluate(event, [], defaults, {}, at(9, 45)).cancel,
      isTrue,
    );
  });
  test(
    'conflictRegroupingRetainsMemberDeliveryWithoutSuppressingNewMember',
    () {
      final group = resolve([course(), course(id: 'b')]).instances.single;
      expect(
        CourseReminderPlanner.state(group, {x.key: sent}).sentNodes,
        isEmpty,
      );
      final all = {for (final key in group.occurrenceKeys) key: sent};
      expect(CourseReminderPlanner.state(group, all).sentNodes, {15});
      expect(CourseReminderPlanner.state(x, all).sentNodes, {15});
    },
  );
  test('rebootAfterAllNodesNeverCreatesReminderOrLiveActivity', () {
    final events = CourseReminderPlanner.plan(
      [x],
      ReminderSettings(nodesMinutes: [120, 15, 5]),
      {},
      at(9, 59),
    );
    expect(events.map((e) => e.type), [ReminderEventType.start]);
    expect(
      CourseReminderPlanner.activeInstance([x], defaults, {}, at(9, 59)),
      isNull,
    );
  });
}
