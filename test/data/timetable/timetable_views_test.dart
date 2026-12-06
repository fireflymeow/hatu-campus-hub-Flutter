import 'dart:async';

import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hatucampushub/data/app/app_providers.dart';
import 'package:hatucampushub/data/app/app_state.dart';
import 'package:hatucampushub/data/app/app_store.dart';
import 'package:hatucampushub/data/app/sync_status.dart';
import 'package:hatucampushub/data/core/course.dart';
import 'package:hatucampushub/data/core/school_cache_database.dart';
import 'package:hatucampushub/data/core/week_date.dart';
import 'package:hatucampushub/data/core/week_timetable.dart';
import 'package:hatucampushub/data/timetable/timetable_preferences.dart';
import 'package:hatucampushub/data/timetable/timetable_timeline.dart';
import 'package:hatucampushub/data/timetable/timetable_timeline_progress.dart';
import 'package:hatucampushub/data/timetable/timetable_week.dart';

class _GatedPreferenceStore extends AppStore {
  _GatedPreferenceStore(super.database);

  final writes = <String>[];
  final firstStarted = Completer<void>();
  final releaseFirst = Completer<void>();

  @override
  Future<void> writeDevicePreference(String key, String value) async {
    writes.add(value);
    if (writes.length == 1) {
      firstStarted.complete();
      await releaseFirst.future;
    }
    await super.writeDevicePreference(key, value);
  }
}

Course _course(
  String id,
  List<int> periods, [
  String start = '',
  String end = '',
]) => Course(
  id: id,
  courseId: id,
  name: id,
  teacher: '教师',
  location: '地点',
  dayOfWeek: DateTime.monday,
  periods: periods,
  startTime: start,
  endTime: end,
  teachingWeeks: '',
);

WeekTimetable _table({
  List<Course> courses = const [],
  List<int> periods = const [1],
  List<WeekDate>? dates,
}) => WeekTimetable(
  semesterId: 'term',
  week: 7,
  currentWeek: 7,
  maxWeek: 20,
  dates: dates ?? [WeekDate.parse('2026-10-14')],
  periods: periods,
  courses: courses,
  syncedAt: 0,
);

String _label(TimelineCourse entry) => entry.timeLabel(
  periodLabel: (periods) => '第$periods节',
  unknownLabel: '时间未提供',
);

void main() {
  test('课表视图依次落盘，写入失败保留原视图并允许下次写入', () async {
    final database = SchoolCacheDatabase(NativeDatabase.memory());
    addTearDown(database.close);
    final store = _GatedPreferenceStore(database);
    final container = ProviderContainer(
      overrides: [appStoreProvider.overrideWith((_) async => store)],
    );
    addTearDown(container.dispose);
    final provider = timetableViewPreferenceProvider;
    expect(await container.read(provider.future), TimetableView.weekGrid);
    final preferences = container.read(provider.notifier);
    final first = expectLater(
      preferences.select(TimetableView.weekTimeline),
      throwsStateError,
    );
    await store.firstStarted.future;
    final second = preferences.select(TimetableView.day);
    await Future<void>.delayed(Duration.zero);
    expect(store.writes, ['WEEK_TIMELINE']);
    expect(container.read(provider).value, TimetableView.weekGrid);
    expect(await store.readDevicePreference('timetable-view'), isNull);
    store.releaseFirst.completeError(StateError('write failed'));
    await first;
    await second;
    expect(store.writes, ['WEEK_TIMELINE', 'DAY']);
    expect(container.read(provider).value, TimetableView.day);
    expect(await store.readDevicePreference('timetable-view'), 'DAY');
  });

  test('timelineCardsEnterInOrderAndAxisWaitsUntilTheyFinish', () {
    expect(timelineCardProgress(0, 0), 0);
    expect(
      timelineCardProgress(100, 0),
      greaterThan(timelineCardProgress(100, 1)),
    );
    expect(timelineCardProgress(20, 1), 0);
    expect(timelineCardProgress(50, 0), 0);
    expect(timelineCardProgress(175, 0), 0.5);
    expect(timelineCardProgress(175, 1), greaterThan(0));
    expect(timelineCardProgress(175, 2), greaterThan(0));
    expect(timelineCardProgress(175, 3), 0);
    const lastCardEnd = 50.0 + 250 + 50 * 3;
    expect(timelineCardProgress(lastCardEnd, 3), 1);
    expect(timelineAxisProgress(lastCardEnd, 4), 0);
    expect(timelineDateProgress(lastCardEnd, 4), 0);
    expect(timelineDateProgress(lastCardEnd + 70, 4), 0.5);
    expect(timelineDateProgress(lastCardEnd + 140, 4), 1);
    expect(timelineAxisProgress(lastCardEnd + 140, 4), 0);
    expect(timelineAxisProgress(lastCardEnd + 140 + 90, 4), 0.5);
    expect(timelineAxisProgress(timelineEntranceDuration(4).toDouble(), 4), 1);
    expect(timelineEntranceDuration(8), lessThan(1000));
    expect(timelineEntranceDuration(0), 320);
    expect(timelineDateProgress(70, 0), 0.5);
    expect(timelineAxisProgress(140, 0), 0);
  });

  test(
    'timetableTooltipCollectsAllWarningsWithoutBlankOrDuplicateMessages',
    () {
      const expired = '登录已失效：当前没有有效登录会话，请重新登录。';
      const state = AppState(account: 'student', requiresLogin: true);
      List<String> labels(AppState state, String? syncError) =>
          timetableWarnings(
            syncError: syncError,
            warnings: syncWarnings(state),
            warningLabel: (_) => expired,
          );
      expect(labels(state, ' $expired '), [expired]);
      expect(labels(const AppState(authenticated: true), ' '), isEmpty);
      expect(labels(const AppState(authenticated: true), '课表无效'), ['课表无效']);
    },
  );

  test('unknownPreferenceFallsBackWithoutAccountData', () {
    expect(TimetableView.fromStored(null), TimetableView.weekGrid);
    expect(TimetableView.fromStored('future-view'), TimetableView.weekGrid);
    for (final view in TimetableView.values) {
      expect(TimetableView.fromStored(view.storedName), view);
    }
  });

  test(
    'missingPeriodsSplitWithoutInventingClockIntervalsOrLosingConflicts',
    () {
      final entries = timelineCourses([
        _course('split', [1, 2, 5, 6], '08:00', '12:00'),
        _course('overlap', [1, 2]),
      ]);
      expect(entries, hasLength(3));
      final spans = entries.where((entry) => entry.course.id == 'split');
      expect(spans.map((entry) => entry.periods), [
        [1, 2],
        [5, 6],
      ]);
      expect(spans.map(_label), ['第1、2节', '第5、6节']);
      expect(entries.any((entry) => entry.course.id == 'overlap'), isTrue);
    },
  );

  test('validClockSortsAndMissingClockFallsBackToPeriods', () {
    final entries = timelineCourses([
      _course('late', [9], '15:00', '16:00'),
      _course('missing2', [4], 'oops'),
      _course('early', [1], '08:00', '09:00'),
      _course('missing1', [2]),
    ]);
    expect(entries.map((entry) => entry.course.id), [
      'early',
      'missing1',
      'missing2',
      'late',
    ]);
    expect(_label(entries.first), '08:00–09:00');
    expect(_label(timelineCourses([_course('none', [])]).single), '时间未提供');
  });

  test('splitRunsSortAtTheirActualPeriodNotRepeatedRecordClock', () {
    final entries = timelineCourses([
      _course('split', [1, 5], '08:00', '12:00'),
      _course('middle', [3], '09:00', '10:00'),
    ]);
    expect(entries.map((entry) => entry.periods.single), [1, 3, 5]);
    expect(entries.map(_label), ['第1节', '09:00–10:00', '第5节']);
  });

  test('notesPreserveCoursePunctuationAndSplitOnlySeparators', () {
    expect(
      unscheduledCourseNotes('劳动教育1-17;经济与社会:如何用决策思维洞察生活(线上);'),
      '劳动教育1-17\n经济与社会:如何用决策思维洞察生活(线上)',
    );
    expect(unscheduledCourseNotes('未安排上课的课程：甲；乙'), '甲\n乙');
    expect(unscheduledCourseNotes(' 未安排上课的课程: 甲 ;; \r\n 乙; '), '甲\n乙');
  });

  test('initialDayUsesOnlySchoolDates', () {
    final today = WeekDate.today(DateTime.utc(2026, 10, 13, 16));
    expect(today.date, '2026-10-14');
    expect(initialTimetableDay(_table(), today), DateTime.wednesday);
    expect(initialTimetableDay(_table(), today.addDays(7)), DateTime.monday);
    expect(initialTimetableDay(null, today), DateTime.monday);
  });

  test('完整时钟按开始时间排序，连堂只保留外层边界', () {
    final late = _course('late', [1, 2], '10:00', '11:45');
    final early = _course('early', [4], '08:00', '09:00');
    final entries = timelineCourses([late, early]);
    expect(entries.map((entry) => entry.course), [early, late]);
    expect(entries.last.periods, [1, 2]);
    expect(_label(entries.last), '10:00–11:45');
    expect(clockSeconds('24:00'), isNull);
    expect(clockSeconds('08:00:60'), isNull);
    expect(clockSeconds('08:00:01'), 28801);
  });

  test('网格保留所有相交课程，相邻时段与后续断段独立', () {
    final split = _course('split', [1, 2, 5, 6]);
    final overlap = _course('overlap', [2, 3]);
    final adjacent = _course('adjacent', [4]);
    final firstDate = WeekDate.parse('2026-10-12');
    final week = TimetableWeek(
      _table(
        courses: [split, overlap, adjacent],
        periods: [6, 5, 4, 3, 2, 1, 1],
        dates: [for (var day = 0; day < 7; day++) firstDate.addDays(day)],
      ),
    );
    expect(week.periods, [1, 2, 3, 4, 5, 6]);
    expect(week.days, hasLength(7));
    final grid = week.days.first.grid;
    expect(grid.map((entry) => (entry.start, entry.end)), [
      (0, 3),
      (3, 4),
      (4, 6),
    ]);
    expect(grid.first.spans.map((span) => span.course), [split, overlap]);
    expect(grid.last.spans.single.course, same(split));
    expect(week.days.last.date, firstDate.addDays(6));
    expect(week.days.last.grid, isEmpty);
    expect(week.days.last.timeline, isEmpty);

    final fallback = TimetableWeek(_table(courses: [split], periods: []));
    expect(fallback.periods, [1, 2, 5, 6]);
    expect(fallback.days.first.grid.single.spans.single.length, 4);
    expect(fallback.days.first.timeline.map((entry) => entry.periods), [
      [1, 2],
      [5, 6],
    ]);
  });

  test('三视图共用选中周，切换偏好与账号时独立保存', () async {
    final db = SchoolCacheDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    final store = AppStore(db);
    final source = StreamController<AppState>();
    final container = ProviderContainer(
      overrides: [
        appStateProvider.overrideWith((_) => source.stream),
        appStoreProvider.overrideWith((_) async => store),
      ],
    );
    addTearDown(container.dispose);
    addTearDown(() => unawaited(source.close()));

    const selectedWeek = 7;
    final table = _table(
      courses: [
        _course('shared', [1]),
      ],
    );
    final initial = AppState(
      account: 'one',
      timetables: {7: table},
      selectedWeek: selectedWeek,
    );
    final updated = Completer<void>();
    final subscription = container.listen(appStateProvider, (_, next) {
      if (next.value?.account == 'two') updated.complete();
    });
    addTearDown(subscription.close);
    final published = container.read(appStateProvider.future);
    source.add(initial);
    await published;
    final week = container.read(timetableWeekProvider)!;
    expect(week.snapshot, same(table));
    expect(
      await container.read(timetableViewPreferenceProvider.future),
      TimetableView.weekGrid,
    );
    final preference = container.read(timetableViewPreferenceProvider.notifier);
    for (final view in TimetableView.values) {
      await preference.select(view);
      expect(container.read(timetableWeekProvider), same(week));
      expect(
        container.read(appStateProvider).value?.selectedWeek,
        selectedWeek,
      );
      expect(
        await store.readDevicePreference('timetable-view'),
        view.storedName,
      );
    }

    source.add(const AppState(account: 'two'));
    await updated.future;
    expect(container.read(timetableWeekProvider), isNull);
    expect(
      container.read(timetableViewPreferenceProvider).value,
      TimetableView.day,
    );
    container.invalidate(timetableViewPreferenceProvider);
    expect(
      await container.read(timetableViewPreferenceProvider.future),
      TimetableView.day,
    );
  });
}
