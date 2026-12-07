import 'dart:convert';

import '../core/school_cache_database.dart';
import '../core/timetable_cache_codec.dart';
import 'reminder_identity.dart';
import 'reminder_models.dart';

enum ReminderPermissionGuide { unoffered, pending, consumed }

class ReminderLedger {
  ReminderLedger({
    Map<String, ReminderInstanceState>? states,
    Set<String>? dormant,
    Map<String, int>? posted,
    this.promotedKey,
  }) : states = states ?? {},
       dormant = dormant ?? {},
       posted = posted ?? {};

  final Map<String, ReminderInstanceState> states;
  final Set<String> dormant;
  final Map<String, int> posted;
  String? promotedKey;
}

class ReminderStore {
  ReminderStore(this._database, {AcademicCacheEntries? academicEntries})
    : _academic = academicEntries ?? _database,
      _prefix = academicEntries?.prefix ?? '';
  final SchoolCacheEntries _academic;
  final String _prefix;

  String courseAccountKey(String account) =>
      reminderAccountKey('$_prefix$account');

  Future<String?> _readAcademic(String account, String key) async =>
      (await _academic.readEntry(account, key)).body;
  final SchoolCacheDatabase _database;
  static final _queues = Expando<Future<void>>('reminder operations');
  static const _settings = 'reminder:settings';
  static const _snapshot = 'reminder:successful-timetable';
  static const _ledger = 'reminder:course-ledger';
  static const _guide = 'reminder:guide';
  static const _courseOwner = 'reminder:course-owner';
  static const _scheduleAlarms = 'reminder:schedule-alarms';
  static const _scheduleNotices = 'reminder:schedule-notices';
  static const _inactive = 'reminder:inactive';

  Future<T> runExclusive<T>(Future<T> Function() operation) {
    final result = (_queues[_database] ?? Future<void>.value()).then(
      (_) => operation(),
    );
    _queues[_database] = result.then<void>(
      (_) {},
      onError: (Object _, StackTrace _) {},
    );
    return result;
  }

  Future<T> transaction<T>(Future<T> Function() operation) =>
      _database.transaction(operation);

  Future<String?> _read(String accountKey, String key) async =>
      (await _database.readEntry(accountKey, key)).body;

  Future<ReminderSettings> settings() async {
    final raw = await _read('', _settings);
    if (raw != null) {
      try {
        final json = jsonDecode(raw) as Map<String, dynamic>;
        return ReminderSettings(
          enabled: json['enabled'] as bool? ?? true,
          nodesMinutes: (json['nodes'] as List?)?.cast<int>() ?? const [15],
          liveUpdatesEnabled: json['live'] as bool? ?? true,
          hideLockScreenDetails: json['private'] as bool? ?? false,
        );
      } on FormatException {
        return const ReminderSettings.defaults();
      } on TypeError {
        return const ReminderSettings.defaults();
      } on ArgumentError {
        return const ReminderSettings.defaults();
      }
    }
    return const ReminderSettings.defaults();
  }

  Future<void> saveSettings(ReminderSettings value) => _database.replaceEntry(
    '',
    _settings,
    jsonEncode({
      'enabled': value.enabled,
      'nodes': value.nodesMinutes,
      'live': value.liveUpdatesEnabled,
      'private': value.hideLockScreenDetails,
    }),
  );

  Future<CachedSchoolData?> successfulSnapshot(String account) async {
    final key = courseAccountKey(account);
    final raw = await _readAcademic(key, _snapshot);
    if (raw == null) return null;
    try {
      return TimetableCacheCodec.decode(
        jsonDecode(raw) as Map<String, dynamic>,
        key,
      );
    } on FormatException {
      return null;
    } on TypeError {
      return null;
    }
  }

  Future<void> saveSuccessfulSnapshot(String account, CachedSchoolData data) {
    final key = courseAccountKey(account);
    return _academic.replaceEntry(
      key,
      _snapshot,
      jsonEncode(
        TimetableCacheCodec.encode(
          key,
          CachedSchoolData(
            profile: null,
            semesterId: data.semesterId,
            timetables: data.timetables,
            schoolWeeks: data.schoolWeeks,
          ),
        ),
      ),
    );
  }

  Future<bool> isInactive(String accountKey) async =>
      await _readAcademic(accountKey, _inactive) != null;

  Future<void> activate(String accountKey) =>
      _academic.replaceEntry(accountKey, _inactive, null);

  Future<void> deactivate(String accountKey) => transaction(() async {
    await _academic.replaceEntry(accountKey, _inactive, '1');
    await _academic.replaceEntry(accountKey, _snapshot, null);
  });

  Future<String?> courseOwner() => _read('', _courseOwner);

  Future<void> saveCourseOwner(String? accountKey) =>
      _database.replaceEntry('', _courseOwner, accountKey);

  Future<({String? accountKey, Map<String, int> times})>
  scheduleAlarms() async {
    final raw = await _read('', _scheduleAlarms);
    if (raw == null) {
      return (accountKey: null, times: <String, int>{});
    }
    try {
      final json = jsonDecode(raw) as Map<String, dynamic>;
      return (
        accountKey: json['accountKey'] as String,
        times: Map<String, int>.from(json['times'] as Map),
      );
    } on FormatException {
      return (accountKey: null, times: <String, int>{});
    } on TypeError {
      return (accountKey: null, times: <String, int>{});
    }
  }

  Future<void> saveScheduleAlarms(String? accountKey, Map<String, int> times) =>
      _database.replaceEntry(
        '',
        _scheduleAlarms,
        accountKey == null
            ? null
            : jsonEncode({'accountKey': accountKey, 'times': times}),
      );

  Future<
    ({String? accountKey, Map<String, int> posted, Map<String, int> pending})
  >
  scheduleNotices() async {
    final raw = await _read('', _scheduleNotices);
    if (raw != null) {
      try {
        final json = jsonDecode(raw) as Map<String, dynamic>;
        return (
          accountKey: json['accountKey'] as String,
          posted: Map<String, int>.from(json['posted'] as Map),
          pending: Map<String, int>.from(json['pending'] as Map),
        );
      } on FormatException {
        // 无法读取的通知索引按空账本处理。
      } on TypeError {
        // 无法读取的通知索引按空账本处理。
      }
    }
    return (
      accountKey: null,
      posted: <String, int>{},
      pending: <String, int>{},
    );
  }

  Future<void> saveScheduleNotices(
    String? accountKey,
    Map<String, int> posted,
    Map<String, int> pending,
  ) => _database.replaceEntry(
    '',
    _scheduleNotices,
    accountKey == null || (posted.isEmpty && pending.isEmpty)
        ? null
        : jsonEncode({
            'accountKey': accountKey,
            'posted': posted,
            'pending': pending,
          }),
  );

  Future<ReminderPermissionGuide> permissionGuide(String accountKey) async =>
      switch (await _readAcademic(accountKey, _guide)) {
        'pending' => ReminderPermissionGuide.pending,
        'consumed' => ReminderPermissionGuide.consumed,
        _ => ReminderPermissionGuide.unoffered,
      };

  Future<void> savePermissionGuide(
    String accountKey,
    ReminderPermissionGuide value,
  ) => _academic.replaceEntry(accountKey, _guide, value.name);

  Future<ReminderLedger> ledger(String accountKey) async {
    final raw = await _readAcademic(accountKey, _ledger);
    if (raw == null) return ReminderLedger();
    try {
      final json = jsonDecode(raw) as Map<String, dynamic>;
      return ReminderLedger(
        states: (json['states'] as Map<String, dynamic>).map(
          (key, value) => MapEntry(
            key,
            ReminderInstanceState(
              sentNodes: (value['sent'] as List).cast<int>(),
              stopped: value['stopped'] as bool,
              liveStartedAtMillis: value['live'] as int?,
            ),
          ),
        ),
        dormant: (json['dormant'] as List).cast<String>().toSet(),
        posted: Map<String, int>.from(json['posted'] as Map),
        promotedKey: json['promoted'] as String?,
      );
    } on FormatException {
      return ReminderLedger();
    } on TypeError {
      return ReminderLedger();
    }
  }

  Future<void> saveLedger(String accountKey, ReminderLedger ledger) =>
      _academic.replaceEntry(
        accountKey,
        _ledger,
        jsonEncode({
          'states': {
            for (final entry in ledger.states.entries)
              entry.key: {
                'sent': entry.value.sentNodes.toList(),
                'stopped': entry.value.stopped,
                'live': entry.value.liveStartedAtMillis,
              },
          },
          'dormant': ledger.dormant.toList(),
          'posted': ledger.posted,
          'promoted': ledger.promotedKey,
        }),
      );
}
