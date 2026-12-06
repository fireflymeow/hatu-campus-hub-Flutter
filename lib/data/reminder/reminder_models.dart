import '../core/week_date.dart';

enum ReminderSettingsIssue { emptyNodes, minuteRange, tooManyNodes }

class ReminderSettings {
  const ReminderSettings.defaults()
    : enabled = true,
      nodesMinutes = const [15],
      liveUpdatesEnabled = true,
      hideLockScreenDetails = false;

  factory ReminderSettings({
    bool enabled = true,
    Iterable<int> nodesMinutes = const [15],
    bool liveUpdatesEnabled = true,
    bool hideLockScreenDetails = false,
  }) {
    final nodes = nodesMinutes.toSet().toList()..sort((a, b) => b.compareTo(a));
    final issue = switch (nodes) {
      [] => ReminderSettingsIssue.emptyNodes,
      _ when nodes.any((n) => n < 1 || n > 120) =>
        ReminderSettingsIssue.minuteRange,
      _ when nodes.length > 4 => ReminderSettingsIssue.tooManyNodes,
      _ => null,
    };
    if (issue != null) throw ArgumentError.value(issue, 'nodesMinutes');
    return ReminderSettings._(
      enabled,
      List.unmodifiable(nodes),
      liveUpdatesEnabled,
      hideLockScreenDetails,
    );
  }

  const ReminderSettings._(
    this.enabled,
    this.nodesMinutes,
    this.liveUpdatesEnabled,
    this.hideLockScreenDetails,
  );

  final bool enabled;
  final List<int> nodesMinutes;
  final bool liveUpdatesEnabled;
  final bool hideLockScreenDetails;
}

class ReminderPeriodClock {
  const ReminderPeriodClock(this.period, this.start, this.end);
  final int period;
  final String start, end;
}

class ReminderSchoolClock {
  const ReminderSchoolClock({
    this.periods = const [],
    this.continuousPairs = const {},
  });
  final List<ReminderPeriodClock> periods;
  final Set<(int, int)> continuousPairs;
}

class ReminderCourse {
  ReminderCourse({
    required this.id,
    required this.name,
    required this.location,
    required this.startMillis,
    required this.endMillis,
    required Iterable<int> periods,
    required this.occurrenceKey,
    Iterable<String>? sourceCourseIds,
  }) : periods = List.unmodifiable(periods),
       sourceCourseIds = Set.unmodifiable(sourceCourseIds ?? {id});

  final String id, name, location, occurrenceKey;
  final int startMillis, endMillis;
  final List<int> periods;
  final Set<String> sourceCourseIds;

  ReminderCourse copyWith({
    int? endMillis,
    List<int>? periods,
    String? occurrenceKey,
    Iterable<String>? sourceCourseIds,
  }) => ReminderCourse(
    id: id,
    name: name,
    location: location,
    startMillis: startMillis,
    endMillis: endMillis ?? this.endMillis,
    periods: periods ?? this.periods,
    occurrenceKey: occurrenceKey ?? this.occurrenceKey,
    sourceCourseIds: sourceCourseIds ?? this.sourceCourseIds,
  );
}

class ReminderInstance {
  ReminderInstance({
    required this.key,
    required this.account,
    required this.semesterId,
    required this.date,
    required this.week,
    required this.startMillis,
    required Iterable<ReminderCourse> courses,
  }) : courses = List.unmodifiable(courses);

  final String key, account, semesterId;
  final WeekDate date;
  final int week, startMillis;
  final List<ReminderCourse> courses;

  int get endMillis =>
      courses.map((course) => course.endMillis).reduce((a, b) => a > b ? a : b);
  Set<String> get occurrenceKeys => {
    for (final course in courses) course.occurrenceKey,
  };

  ReminderInstance withCourses(List<ReminderCourse> courses) =>
      ReminderInstance(
        key: key,
        account: account,
        semesterId: semesterId,
        date: date,
        week: week,
        startMillis: startMillis,
        courses: courses,
      );
}

class ReminderInstanceState {
  ReminderInstanceState({
    Iterable<int> sentNodes = const [],
    this.stopped = false,
    this.liveStartedAtMillis,
  }) : sentNodes = Set.unmodifiable(sentNodes);

  final Set<int> sentNodes;
  final bool stopped;
  final int? liveStartedAtMillis;
}

enum ReminderEventType { node, promote, start }

class ReminderEvent {
  const ReminderEvent(
    this.instanceKey,
    this.atMillis,
    this.type, [
    this.minutesBefore,
  ]);
  final String instanceKey;
  final int atMillis;
  final ReminderEventType type;
  final int? minutesBefore;
}

class ReminderDecision {
  const ReminderDecision({
    this.deliver = false,
    this.alert = false,
    this.cancel = false,
    this.promote = false,
    this.rescheduleAtMillis,
    this.liveStartedAtMillis,
  });
  final bool deliver, alert, cancel, promote;
  final int? rescheduleAtMillis, liveStartedAtMillis;
}

enum ReminderDataIssue { noAccount, noSnapshot, noSemester, todayNotCovered }

class ReminderResolution {
  const ReminderResolution(
    this.instances, {
    this.missingTimeCount = 0,
    this.dataIssue,
  });
  final List<ReminderInstance> instances;
  final int missingTimeCount;
  final ReminderDataIssue? dataIssue;
}

class ReminderDiagnostics {
  const ReminderDiagnostics({
    this.notificationsAllowed = false,
    this.channelEnabled = false,
    this.scheduleChannelEnabled = true,
    this.exactAlarmsAllowed = false,
    this.promotionSupported = false,
    this.promotionAllowed = false,
    this.promotable,
    this.actuallyPromoted = false,
    this.missingTimeCount = 0,
    this.dataIssue,
  });

  final bool notificationsAllowed,
      channelEnabled,
      scheduleChannelEnabled,
      exactAlarmsAllowed;
  final bool promotionSupported, promotionAllowed, actuallyPromoted;
  final bool? promotable;
  final int missingTimeCount;
  final ReminderDataIssue? dataIssue;
}
