import 'dart:math' as math;

import '../core/course.dart';
import '../core/school_clock.dart';

String scheduleCourseId(Course course) =>
    course.courseId.trim().isEmpty ? course.id : course.courseId;

enum Quadrant { importantUrgent, important, urgent, neither }

enum RepeatKind { daily, weekly, biweekly, monthly, yearly }

typedef ScheduleSubtask = ({String id, String title, bool done});
typedef ScheduleOccurrence = ({
  ScheduleTask task,
  DateTime date,
  int overdueDays,
});

extension OccurrenceCompletion on ScheduleOccurrence {
  bool get done => task.isDoneOn(date);
}

const builtInCategories = ['作业', '考试', '生活', '其他'];

final _clockPattern = RegExp(r'^(?:[01]\d|2[0-3]):[0-5]\d$');

DateTime calendarDay(DateTime date) =>
    DateTime.utc(date.year, date.month, date.day);

String dayText(DateTime date) =>
    calendarDay(date).toIso8601String().split('T').first;

DateTime parseDay(String text) {
  final day = DateTime.tryParse(text);
  if (day == null || dayText(day) != text) {
    throw const FormatException('Invalid schedule date');
  }
  return calendarDay(day);
}

/// 取「今天」统一走这里：设备时区可能不是 UTC+8。
DateTime scheduleDay(DateTime instant) => calendarDay(shanghaiTime(instant));

/// 日程数据归属模型：区分访客本地槽位与教务账号槽位。
sealed class ScheduleOwner {
  const ScheduleOwner();

  factory ScheduleOwner.fromAccount(String account) => account.trim().isEmpty
      ? const GuestScheduleOwner()
      : AccountScheduleOwner(account.trim());

  String get storageAccount;
  String get storageKey;
  String get reminderRevisionKey;
  String get snapshotOwnerTag;
  bool get isGuest;
}

final class GuestScheduleOwner extends ScheduleOwner {
  const GuestScheduleOwner();

  @override
  String get storageAccount => '';

  @override
  String get storageKey => 'schedule:guest';

  @override
  String get reminderRevisionKey => 'schedule:guest:431';

  @override
  String get snapshotOwnerTag => 'guest';

  @override
  bool get isGuest => true;

  @override
  bool operator ==(Object other) => other is GuestScheduleOwner;

  @override
  int get hashCode => (GuestScheduleOwner).hashCode;
}

final class AccountScheduleOwner extends ScheduleOwner {
  AccountScheduleOwner(String account) : account = account.trim() {
    if (this.account.isEmpty) {
      throw ArgumentError.value(account, 'account', 'Account cannot be empty');
    }
  }

  final String account;

  @override
  String get storageAccount => account;

  @override
  String get storageKey => 'schedule';

  @override
  String get reminderRevisionKey => 'schedule:431';

  @override
  String get snapshotOwnerTag => account;

  @override
  bool get isGuest => false;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is AccountScheduleOwner && other.account == account;

  @override
  int get hashCode => Object.hash(AccountScheduleOwner, account);
}

/// 日程时间排期密封模型：未安排收集箱 vs 具体某日（可选时刻）。
sealed class ScheduleWhen {
  const ScheduleWhen();
}

final class ScheduleUnscheduled extends ScheduleWhen {
  const ScheduleUnscheduled();

  @override
  bool operator ==(Object other) => other is ScheduleUnscheduled;

  @override
  int get hashCode => (ScheduleUnscheduled).hashCode;
}

final class ScheduleOnDay extends ScheduleWhen {
  ScheduleOnDay(DateTime date, {this.time}) : date = calendarDay(date) {
    if (time != null && !_clockPattern.hasMatch(time!)) {
      throw const FormatException('Invalid schedule time');
    }
  }

  final DateTime date;
  final String? time;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ScheduleOnDay && other.date == date && other.time == time;

  @override
  int get hashCode => Object.hash(ScheduleOnDay, date, time);
}

class RepeatRule {
  RepeatRule(this.kind, [Set<int> weekdays = const {}, DateTime? until])
    : weekdays = Set.unmodifiable(weekdays),
      until = until == null ? null : calendarDay(until) {
    if (weekdays.any((d) => d < 1 || d > 7)) {
      throw ArgumentError.value(weekdays);
    }
  }

  final RepeatKind kind;
  final Set<int> weekdays;
  final DateTime? until;

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    if (other is! RepeatRule) return false;
    return kind == other.kind &&
        until == other.until &&
        weekdays.length == other.weekdays.length &&
        weekdays.containsAll(other.weekdays);
  }

  @override
  int get hashCode =>
      Object.hash(RepeatRule, kind, until, Object.hashAllUnordered(weekdays));
}

class ScheduleTask {
  ScheduleTask({
    required this.id,
    required this.title,
    required this.when,
    this.quadrant = Quadrant.important,
    this.note = '',
    this.courseId = '',
    this.courseName = '',
    this.category = '其他',
    this.repeat,
    List<ScheduleSubtask> subtasks = const [],
    this.reminderMinutes,
    this.isCountdown = false,
    this.done = false,
    this.doneAt = 0,
    this.createdAt = 0,
    Set<DateTime> doneDates = const {},
  }) : subtasks = List.unmodifiable(subtasks),
       doneDates = Set.unmodifiable(doneDates.map(calendarDay)) {
    if (id.trim().isEmpty) {
      throw const FormatException('Invalid schedule task');
    }
    if (when is ScheduleUnscheduled &&
        (repeat != null || reminderMinutes != null || isCountdown)) {
      throw const FormatException(
        'Unscheduled task cannot have repeat, reminder, or countdown',
      );
    }
    if (isCountdown && repeat != null) {
      throw const FormatException('Countdown task cannot repeat');
    }
  }

  final String id;
  final String title;
  final ScheduleWhen when;
  final Quadrant quadrant;
  final String note;
  final String courseId;
  final String courseName;
  final String category;
  final RepeatRule? repeat;
  final List<ScheduleSubtask> subtasks;
  final int? reminderMinutes;
  final bool isCountdown;
  final bool done;
  final int doneAt;
  final int createdAt;
  final Set<DateTime> doneDates;

  DateTime? get date => switch (when) {
    ScheduleOnDay(:final date) => date,
    ScheduleUnscheduled() => null,
  };

  String? get time => switch (when) {
    ScheduleOnDay(:final time) => time,
    ScheduleUnscheduled() => null,
  };

  bool get isUnscheduled => when is ScheduleUnscheduled;

  ScheduleTask _copy({
    String? id,
    ScheduleWhen? when,
    RepeatRule? repeat,
    bool clearRepeat = false,
    List<ScheduleSubtask>? subtasks,
    int? reminderMinutes,
    bool clearReminderMinutes = false,
    bool? isCountdown,
    bool? done,
    int? doneAt,
    Set<DateTime>? doneDates,
  }) => ScheduleTask(
    id: id ?? this.id,
    title: title,
    when: when ?? this.when,
    quadrant: quadrant,
    note: note,
    courseId: courseId,
    courseName: courseName,
    category: category,
    repeat: clearRepeat ? null : (repeat ?? this.repeat),
    subtasks: subtasks ?? this.subtasks,
    reminderMinutes: clearReminderMinutes
        ? null
        : (reminderMinutes ?? this.reminderMinutes),
    isCountdown: isCountdown ?? this.isCountdown,
    done: done ?? this.done,
    doneAt: doneAt ?? this.doneAt,
    createdAt: createdAt,
    doneDates: doneDates ?? this.doneDates,
  );

  ScheduleTask withId(String nextId) => _copy(id: nextId);

  bool isDoneOn(DateTime day) => when is ScheduleUnscheduled || repeat == null
      ? done
      : doneDates.contains(calendarDay(day));

  static Set<DateTime> _pruneDoneDates(Set<DateTime> dates, int nowMillis) {
    final cutoff = calendarDay(
      shanghaiTime(DateTime.fromMillisecondsSinceEpoch(nowMillis, isUtc: true)),
    ).subtract(const Duration(days: 180));
    return {
      for (final d in dates)
        if (!d.isBefore(cutoff)) d,
    };
  }

  ScheduleTask toggle(DateTime day, int nowMillis) {
    if (when is ScheduleUnscheduled || repeat == null) {
      return _copy(done: !done, doneAt: done ? 0 : nowMillis);
    }
    final target = calendarDay(day);
    final dates = {...doneDates};
    if (!dates.remove(target)) {
      dates.add(target);
    }
    return _copy(doneDates: _pruneDoneDates(dates, nowMillis));
  }

  ScheduleTask markDoneOn(DateTime day, int nowMillis) {
    if (isDoneOn(day)) return this;
    if (when is ScheduleUnscheduled || repeat == null) {
      return _copy(done: true, doneAt: nowMillis);
    }
    final dates = {...doneDates, calendarDay(day)};
    return _copy(doneDates: _pruneDoneDates(dates, nowMillis));
  }

  ScheduleTask rescheduleTo(ScheduleWhen nextWhen) {
    final unscheduled = nextWhen is ScheduleUnscheduled;
    return _copy(
      when: nextWhen,
      clearRepeat: unscheduled,
      clearReminderMinutes: unscheduled,
      isCountdown: unscheduled ? false : isCountdown,
    );
  }

  ScheduleTask toggleSubtask(String subtaskId) {
    var changed = false;
    final nextSubtasks = [
      for (final s in subtasks)
        if (s.id == subtaskId)
          () {
            changed = true;
            return (id: s.id, title: s.title, done: !s.done);
          }()
        else
          s,
    ];
    if (!changed) return this;
    return _copy(subtasks: nextSubtasks);
  }

  bool occursOn(DateTime value) {
    if (when case ScheduleOnDay(:final date)) {
      final day = calendarDay(value);
      final days = day.difference(date).inDays;
      if (days < 0) return false;
      if (repeat?.until case final until? when day.isAfter(until)) {
        return false;
      }
      return switch (repeat?.kind) {
        null => days == 0,
        RepeatKind.daily => true,
        RepeatKind.biweekly => days % 14 == 0,
        RepeatKind.weekly =>
          repeat!.weekdays.isEmpty
              ? days % 7 == 0
              : repeat!.weekdays.contains(day.weekday),
        RepeatKind.yearly => date.month == day.month && date.day == day.day,
        RepeatKind.monthly =>
          day.day ==
              math.min(date.day, DateTime.utc(day.year, day.month + 1, 0).day),
      };
    }
    return false;
  }

  Map<String, Object?> toJson() => {
    'id': id,
    'title': title,
    'date': date == null ? null : dayText(date!),
    'time': time,
    'quadrant': quadrant.name,
    'note': note,
    'category': category,
    'courseId': courseId,
    'courseName': courseName,
    'subtasks': [
      for (final s in subtasks) {'id': s.id, 'title': s.title, 'done': s.done},
    ],
    'repeat': repeat == null
        ? null
        : {
            'kind': repeat!.kind.name,
            'weekdays': repeat!.weekdays.toList(),
            'until': repeat!.until == null ? null : dayText(repeat!.until!),
          },
    'reminderMinutes': reminderMinutes,
    'isCountdown': isCountdown,
    'done': done,
    'doneAt': doneAt,
    'createdAt': createdAt,
    'doneDates': doneDates.map(dayText).toList(),
  };

  factory ScheduleTask.fromJson(Map<String, dynamic> j) {
    final dateRaw = j['date'] as String?;
    final timeRaw = j['time'] as String?;
    final ScheduleWhen when;
    if (dateRaw == null) {
      if (timeRaw != null) {
        throw const FormatException('Unscheduled task cannot have time');
      }
      when = const ScheduleUnscheduled();
    } else {
      when = ScheduleOnDay(parseDay(dateRaw), time: timeRaw);
    }
    final rule = j['repeat'] as Map<String, dynamic>?;
    final untilRaw = rule?['until'] as String?;
    return ScheduleTask(
      id: j['id'] as String,
      title: j['title'] as String,
      when: when,
      quadrant: Quadrant.values.byName(j['quadrant'] as String? ?? 'important'),
      note: j['note'] as String? ?? '',
      category: j['category'] as String? ?? '其他',
      courseId: j['courseId'] as String? ?? '',
      courseName: j['courseName'] as String? ?? '',
      repeat: rule == null
          ? null
          : RepeatRule(
              RepeatKind.values.byName(rule['kind'] as String),
              (rule['weekdays'] as List? ?? const []).cast<int>().toSet(),
              untilRaw == null ? null : parseDay(untilRaw),
            ),
      subtasks: [
        for (final s in (j['subtasks'] as List? ?? const []))
          (
            id: s['id'] as String,
            title: s['title'] as String,
            done: s['done'] as bool,
          ),
      ],
      reminderMinutes: j['reminderMinutes'] as int?,
      isCountdown: j['isCountdown'] as bool? ?? false,
      done: j['done'] as bool? ?? false,
      doneAt: j['doneAt'] as int? ?? 0,
      createdAt: j['createdAt'] as int? ?? 0,
      doneDates: (j['doneDates'] as List? ?? const [])
          .cast<String>()
          .map(parseDay)
          .toSet(),
    );
  }
}

enum HomeworkOverlayDisposition { normal, manuallyDone, ignored }

/// 作业在日程、闹钟和通知中的同一标识。逐段编码避免分隔符与 Android XML 冲突。
String homeworkScheduleKey(String pluginId, String courseId, String taskId) {
  final parts = [pluginId.trim(), courseId.trim(), taskId.trim()];
  if (parts.any((part) => part.isEmpty)) {
    throw const FormatException('Invalid homework schedule id');
  }
  return 'hw:${parts.map(Uri.encodeComponent).join(':')}';
}

/// 一等公民平台作业覆盖层：仅保存用户在日程中对外部作业排期、提醒或手动标记态，不篡改上游平台源状态。
class HomeworkScheduleOverlay {
  HomeworkScheduleOverlay({
    required String pluginId,
    required String courseId,
    required String taskId,
    DateTime? plannedDate,
    this.plannedTime,
    this.reminderMinutes,
    this.disposition = HomeworkOverlayDisposition.normal,
    this.titleSnapshot = '',
    this.courseSnapshot = '',
    this.deadlineMillis,
    this.updatedAt = 0,
    DateTime? doneDate,
  }) : pluginId = pluginId.trim(),
       courseId = courseId.trim(),
       taskId = taskId.trim(),
       plannedDate = plannedDate == null ? null : calendarDay(plannedDate),
       doneDate = doneDate == null ? null : calendarDay(doneDate) {
    if (this.pluginId.isEmpty || this.courseId.isEmpty || this.taskId.isEmpty) {
      throw const FormatException('Invalid homework overlay id');
    }
    if (plannedTime != null &&
        (!_clockPattern.hasMatch(plannedTime!) || this.plannedDate == null)) {
      throw const FormatException('Invalid homework overlay plannedTime');
    }
    if (reminderMinutes != null &&
        this.plannedDate == null &&
        deadlineMillis == null) {
      throw const FormatException(
        'Homework overlay reminder requires plannedDate or deadlineMillis',
      );
    }
  }

  final String pluginId;
  final String courseId;
  final String taskId;
  final DateTime? plannedDate;
  final String? plannedTime;
  final int? reminderMinutes;
  final HomeworkOverlayDisposition disposition;
  final String titleSnapshot;
  final String courseSnapshot;
  final int? deadlineMillis;
  final int updatedAt;
  final DateTime? doneDate;

  String get key => homeworkScheduleKey(pluginId, courseId, taskId);

  HomeworkScheduleOverlay copyWith({
    DateTime? plannedDate,
    bool clearPlannedDate = false,
    String? plannedTime,
    bool clearPlannedTime = false,
    int? reminderMinutes,
    bool clearReminderMinutes = false,
    HomeworkOverlayDisposition? disposition,
    String? titleSnapshot,
    String? courseSnapshot,
    int? deadlineMillis,
    bool clearDeadlineMillis = false,
    int? updatedAt,
    DateTime? doneDate,
    bool clearDoneDate = false,
  }) => HomeworkScheduleOverlay(
    pluginId: pluginId,
    courseId: courseId,
    taskId: taskId,
    plannedDate: clearPlannedDate ? null : (plannedDate ?? this.plannedDate),
    plannedTime: clearPlannedTime ? null : (plannedTime ?? this.plannedTime),
    reminderMinutes: clearReminderMinutes
        ? null
        : (reminderMinutes ?? this.reminderMinutes),
    disposition: disposition ?? this.disposition,
    titleSnapshot: titleSnapshot ?? this.titleSnapshot,
    courseSnapshot: courseSnapshot ?? this.courseSnapshot,
    deadlineMillis: clearDeadlineMillis
        ? null
        : (deadlineMillis ?? this.deadlineMillis),
    updatedAt: updatedAt ?? this.updatedAt,
    doneDate: clearDoneDate ? null : (doneDate ?? this.doneDate),
  );

  Map<String, Object?> toJson() => {
    'pluginId': pluginId,
    'courseId': courseId,
    'taskId': taskId,
    'plannedDate': plannedDate == null ? null : dayText(plannedDate!),
    'plannedTime': plannedTime,
    'reminderMinutes': reminderMinutes,
    'disposition': disposition.name,
    'titleSnapshot': titleSnapshot,
    'courseSnapshot': courseSnapshot,
    'deadlineMillis': deadlineMillis,
    'updatedAt': updatedAt,
    'doneDate': doneDate == null ? null : dayText(doneDate!),
  };

  factory HomeworkScheduleOverlay.fromJson(Map<String, dynamic> j) {
    if (j case {
      'pluginId': final String pluginId,
      'courseId': final String courseId,
      'taskId': final String taskId,
    }) {
      final plannedDateRaw = j['plannedDate'] as String?;
      final doneDateRaw = j['doneDate'] as String?;
      return HomeworkScheduleOverlay(
        pluginId: pluginId,
        courseId: courseId,
        taskId: taskId,
        plannedDate: plannedDateRaw == null ? null : parseDay(plannedDateRaw),
        plannedTime: j['plannedTime'] as String?,
        reminderMinutes: j['reminderMinutes'] as int?,
        disposition: HomeworkOverlayDisposition.values.byName(
          j['disposition'] as String? ?? 'normal',
        ),
        titleSnapshot: j['titleSnapshot'] as String? ?? '',
        courseSnapshot: j['courseSnapshot'] as String? ?? '',
        deadlineMillis: j['deadlineMillis'] as int?,
        updatedAt: j['updatedAt'] as int? ?? 0,
        doneDate: doneDateRaw == null ? null : parseDay(doneDateRaw),
      );
    }
    throw const FormatException('Invalid homework overlay id');
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is HomeworkScheduleOverlay &&
          pluginId == other.pluginId &&
          courseId == other.courseId &&
          taskId == other.taskId &&
          plannedDate == other.plannedDate &&
          plannedTime == other.plannedTime &&
          reminderMinutes == other.reminderMinutes &&
          disposition == other.disposition &&
          titleSnapshot == other.titleSnapshot &&
          courseSnapshot == other.courseSnapshot &&
          deadlineMillis == other.deadlineMillis &&
          updatedAt == other.updatedAt &&
          doneDate == other.doneDate;

  @override
  int get hashCode => Object.hash(
    HomeworkScheduleOverlay,
    pluginId,
    courseId,
    taskId,
    plannedDate,
    plannedTime,
    reminderMinutes,
    disposition,
    titleSnapshot,
    courseSnapshot,
    deadlineMillis,
    updatedAt,
    doneDate,
  );
}

class ScheduleData {
  ScheduleData([
    Iterable<ScheduleTask> tasks = const [],
    Iterable<String> categories = const [],
    Iterable<HomeworkScheduleOverlay> homeworkOverlays = const [],
  ]) : tasks = List.unmodifiable(tasks),
       customCategories = List.unmodifiable({
         for (final c in categories)
           if (c.trim().isNotEmpty && !builtInCategories.contains(c.trim()))
             c.trim(),
       }),
       homeworkOverlays = Map.unmodifiable({
         for (final o in homeworkOverlays) o.key: o,
       }) {
    if (this.tasks.map((t) => t.id).toSet().length != this.tasks.length) {
      throw const FormatException('Duplicate schedule id');
    }
  }

  final List<ScheduleTask> tasks;
  final List<String> customCategories;
  final Map<String, HomeworkScheduleOverlay> homeworkOverlays;

  late final _orderedTasks = tasks.toList()
    ..sort((a, b) {
      final clock = (a.time ?? '00:00').compareTo(b.time ?? '00:00');
      if (clock != 0) return clock;
      final created = a.createdAt.compareTo(b.createdAt);
      return created == 0 ? a.id.compareTo(b.id) : created;
    });

  List<String> get categories => [...builtInCategories, ...customCategories];

  List<ScheduleOccurrence> occurrencesOn(DateTime day, {Quadrant? quadrant}) {
    final date = calendarDay(day);
    return [
      for (final task in _orderedTasks)
        if ((quadrant == null || task.quadrant == quadrant) &&
            task.occursOn(date))
          (task: task, date: date, overdueDays: 0),
    ];
  }

  List<ScheduleOccurrence> overdueBefore(DateTime today, {Quadrant? quadrant}) {
    final target = calendarDay(today);
    final overdueTasks =
        <ScheduleTask>[
          for (final task in tasks)
            if ((quadrant == null || task.quadrant == quadrant) &&
                task.when is ScheduleOnDay &&
                task.repeat == null &&
                !task.done &&
                task.date!.isBefore(target))
              task,
        ]..sort((a, b) {
          final dateCmp = a.date!.compareTo(b.date!);
          if (dateCmp != 0) return dateCmp;
          final clockCmp = (a.time ?? '00:00').compareTo(b.time ?? '00:00');
          if (clockCmp != 0) return clockCmp;
          final createdCmp = a.createdAt.compareTo(b.createdAt);
          return createdCmp == 0 ? a.id.compareTo(b.id) : createdCmp;
        });
    return [
      for (final task in overdueTasks)
        (
          task: task,
          date: task.date!,
          overdueDays: target.difference(task.date!).inDays,
        ),
    ];
  }

  List<ScheduleTask> unscheduledTasks({Quadrant? quadrant}) {
    final items =
        <ScheduleTask>[
          for (final task in tasks)
            if (task.isUnscheduled &&
                (quadrant == null || task.quadrant == quadrant))
              task,
        ]..sort((a, b) {
          if (a.done != b.done) return a.done ? 1 : -1;
          final quadrantCmp = a.quadrant.index.compareTo(b.quadrant.index);
          if (quadrantCmp != 0) return quadrantCmp;
          final createdCmp = a.createdAt.compareTo(b.createdAt);
          return createdCmp == 0 ? a.id.compareTo(b.id) : createdCmp;
        });
    return List.unmodifiable(items);
  }

  List<({ScheduleTask task, int daysLeft})> upcomingCountdowns(DateTime today) {
    final base = calendarDay(today);
    final items =
        <({ScheduleTask task, int daysLeft})>[
          for (final task in _orderedTasks)
            if (task.isCountdown &&
                !task.done &&
                task.date != null &&
                !task.date!.isBefore(base))
              (task: task, daysLeft: task.date!.difference(base).inDays),
        ]..sort((a, b) {
          final daysCmp = a.daysLeft.compareTo(b.daysLeft);
          if (daysCmp != 0) return daysCmp;
          final clockCmp = (a.task.time ?? '00:00').compareTo(
            b.task.time ?? '00:00',
          );
          if (clockCmp != 0) return clockCmp;
          final createdCmp = a.task.createdAt.compareTo(b.task.createdAt);
          return createdCmp == 0 ? a.task.id.compareTo(b.task.id) : createdCmp;
        });
    return List.unmodifiable(items);
  }

  List<ScheduleOccurrence> occurrences(
    DateTime day, {
    bool includeOverdue = false,
    Quadrant? quadrant,
  }) {
    final date = calendarDay(day);
    return [
      ...occurrencesOn(date, quadrant: quadrant),
      if (includeOverdue) ...overdueBefore(date, quadrant: quadrant),
    ];
  }

  // 快照不可变，按需建立标记索引。重复任务沿用原规则，不展开无限日期。
  late final _calendarIndex = _buildCalendarIndex();

  ({Set<DateTime> dates, List<ScheduleTask> repeats, DateTime? earliestPending})
  _buildCalendarIndex() {
    final dates = <DateTime>{};
    final repeats = <ScheduleTask>[];
    DateTime? earliestPending;
    for (final task in tasks) {
      final date = task.date;
      if (date == null) continue;
      if (task.repeat != null) {
        repeats.add(task);
        continue;
      }
      dates.add(date);
      if (!task.done &&
          (earliestPending == null || date.isBefore(earliestPending))) {
        earliestPending = date;
      }
    }
    return (dates: dates, repeats: repeats, earliestPending: earliestPending);
  }

  bool hasOverdueBefore(DateTime day) =>
      _calendarIndex.earliestPending?.isBefore(calendarDay(day)) ?? false;

  bool hasScheduledOrOverdueOn(DateTime day, DateTime today) {
    final date = calendarDay(day);
    return _calendarIndex.dates.contains(date) ||
        _calendarIndex.repeats.any((task) => task.occursOn(date)) ||
        (date == calendarDay(today) && hasOverdueBefore(date));
  }

  ({List<ScheduleTask> tasks, List<HomeworkScheduleOverlay> overlays})
  searchTasks(String query) {
    final q = query.trim().toLowerCase();
    if (q.isEmpty) {
      return (tasks: const [], overlays: const []);
    }
    final matchedTasks = [
      for (final task in _orderedTasks)
        if (task.title.toLowerCase().contains(q) ||
            task.note.toLowerCase().contains(q) ||
            task.courseName.toLowerCase().contains(q) ||
            task.category.toLowerCase().contains(q) ||
            (task.time != null && task.time!.toLowerCase().contains(q)) ||
            task.subtasks.any((s) => s.title.toLowerCase().contains(q)))
          task,
    ];
    final matchedOverlays = [
      for (final overlay in homeworkOverlays.values)
        if (overlay.disposition != HomeworkOverlayDisposition.ignored &&
            (overlay.titleSnapshot.toLowerCase().contains(q) ||
                overlay.courseSnapshot.toLowerCase().contains(q) ||
                overlay.pluginId.toLowerCase().contains(q)))
          overlay,
    ];
    return (
      tasks: List.unmodifiable(matchedTasks),
      overlays: List.unmodifiable(matchedOverlays),
    );
  }
}
