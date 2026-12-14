import '../schedule/schedule_store.dart';
import '../core/academic_suite_data.dart' as academic;
import '../reminder/course_reminder_scheduler.dart';
import '../reminder/reminder_ports.dart';
import '../borrow/borrow_journal.dart';
import '../core/feature_cache.dart';
import '../core/school_cache_database.dart';
import '../core/timetable_cache.dart';
import '../core/timetable_cache_codec.dart';
import '../reminder/reminder_store.dart';
import 'automatic_refresh_policy.dart';

typedef TimetableSnapshot = ({int revision, CachedSchoolData? data});

class AppStore {
  AppStore(
    this._database, {
    DateTime Function()? now,
    AcademicCacheEntries? academicEntries,
  }) : _academic = academicEntries ?? _database,
       timetable = TimetableCache(academicEntries ?? _database),
       features = FeatureCache(academicEntries ?? _database, now: now),
       borrows = BorrowJournal(academicEntries ?? _database),
       schedules = ScheduleStore(_database),
       reminders = ReminderStore(_database, academicEntries: academicEntries);

  final SchoolCacheDatabase _database;
  final SchoolCacheEntries _academic;
  AppStore forAcademicSuite(String id) =>
      AppStore(_database, academicEntries: AcademicCacheEntries(_database, id));
  Future<void> clearAcademicSuiteData(String id, ReminderPlatform platform) {
    final scoped = forAcademicSuite(id);
    return academic.clearAcademicSuiteData(
      id,
      database: _database,
      retireCourses: CourseReminderScheduler(
        store: scoped.reminders,
        platform: platform,
        activeAccount: scoped.activeAccount,
        readTimetable: scoped.timetable.load,
      ).suspend,
    );
  }

  Future<String?> readAcademicPreference(String key) async =>
      (await _academic.readEntry('', 'preference:$key')).body;
  Future<void> writeAcademicPreference(String key, String value) =>
      _academic.replaceEntry('', 'preference:$key', value);

  final TimetableCache timetable;
  final FeatureCache features;
  final BorrowJournal borrows;
  final ScheduleStore schedules;
  final ReminderStore reminders;

  static const _account = 'active-account';
  static const _attempt = 'refresh-attempt';
  static const _success = 'refresh-success';
  static const timetableSyncIntervalKey = 'timetable-sync-interval';

  Future<String?> readDevicePreference(String key) async =>
      (await _database.readEntry('', 'preference:$key')).body;

  Future<void> writeDevicePreference(String key, String value) =>
      _database.replaceEntry('', 'preference:$key', value);

  Future<void> deleteDevicePreference(String key) =>
      _database.replaceEntry('', 'preference:$key', null);

  Future<int> timetableSyncIntervalMinutes() async {
    final raw = await readDevicePreference(timetableSyncIntervalKey);
    return AutomaticRefreshPolicy.normalizeIntervalMinutes(
      raw == null ? null : int.tryParse(raw.trim()),
    );
  }

  Future<void> setTimetableSyncIntervalMinutes(int minutes) =>
      writeDevicePreference(
        timetableSyncIntervalKey,
        AutomaticRefreshPolicy.normalizeIntervalMinutes(minutes).toString(),
      );

  Future<String> activeAccount() async =>
      (await _academic.readEntry('', _account)).body ?? '';

  Future<void> setActiveAccount(String account) =>
      _academic.replaceEntry('', _account, account.isEmpty ? null : account);

  Future<int> lastAttempt(String account) => _readTime(account, _attempt);
  Future<int> lastSuccess(String account) => _readTime(account, _success);

  Future<int> _readTime(String account, String key) async =>
      int.tryParse((await _academic.readEntry(account, key)).body ?? '') ?? 0;

  Future<void> recordAttempt(String account, int time) =>
      _academic.replaceEntry(account, _attempt, time.toString());

  Future<TimetableSnapshot> commitTimetable(
    String account,
    int revision,
    bool Function() isCurrent,
    TimetableUpdate update,
  ) => timetable.commit(
    account,
    expectedRevision: revision,
    isCurrent: isCurrent,
    onStale: () => const StaleTimetableWrite(),
    update: update,
  );

  Future<void> recordSuccess(
    String account,
    int time,
    int revision,
    bool Function() isCurrent,
  ) => _academic.transaction(() async {
    final currentRevision = await timetable.revision(account);
    if (!isCurrent() || currentRevision != revision) {
      throw const StaleTimetableWrite();
    }
    await _academic.replaceEntry(account, _success, time.toString());
  });

  Future<void> clearAccount(String account) async {
    await _academic.transaction(() async {
      // 借用未确认锁在独立命名空间，退出和换号按 D03 保留，等人工二次确认。
      // 个人日程与作业覆盖层跨退登保留，仅由 ReminderController 撤销系统闹钟，不在此处清理快照。
      await timetable.clear(account);
      await features.clear(account);
      await _academic.replaceEntry(account, _attempt, null);
      await _academic.replaceEntry(account, _success, null);
    });
    try {
      await _database.truncateWal();
    } on Object {
      // WAL 截断为非关键收尾动作，避免在锁争用时阻塞退出或切号流程。
    }
  }
}

final class StaleTimetableWrite implements Exception {
  const StaleTimetableWrite();
}
