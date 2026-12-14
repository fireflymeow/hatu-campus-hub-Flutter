import 'dart:convert';

import 'package:flutter/foundation.dart';

import 'feature_response.dart';
import 'school_cache_database.dart';
import 'student_profile.dart';
import 'timetable_cache_codec.dart';
import 'week_timetable.dart';

typedef TimetableUpdate = CachedSchoolData? Function(
  CachedSchoolData? existing,
);

class TimetableCache {
  const TimetableCache(this._database);

  static const _key = 'timetable';

  final SchoolCacheEntries _database;

  Future<int> revision(String account) {
    if (account.trim().isEmpty) {
      throw ArgumentError('Missing timetable account');
    }
    return _database.readRevision(account, _key);
  }

  Future<({int revision, CachedSchoolData? data})> snapshot(
    String account,
  ) async {
    if (account.trim().isEmpty) {
      throw ArgumentError('Missing timetable account');
    }
    final entry = await _database.readEntry(account, _key);
    return (revision: entry.revision, data: _decode(entry.body, account));
  }

  Future<CachedSchoolData?> load(String account) async {
    try {
      return (await snapshot(account)).data;
    } on Exception {
      return null;
    }
  }

  TimetableUpdate profileUpdate(String account, StudentProfile profile) {
    if (profile.account != account) {
      throw ArgumentError('Profile account mismatch');
    }
    return (existing) {
      if (profile == existing?.profile) return null;
      return CachedSchoolData(
        profile: profile,
        semesterId: existing?.semesterId ?? '',
        timetables: existing?.timetables ?? const {},
        schoolWeeks: existing?.schoolWeeks,
      );
    };
  }

  Future<bool> saveProfile(
    String account,
    StudentProfile profile, {
    int? expectedRevision,
  }) => _update(account, expectedRevision, profileUpdate(account, profile));

  Future<bool> save(
    String account,
    WeekTimetable timetable, {
    int? expectedRevision,
  }) => saveBatch(account, [timetable], expectedRevision: expectedRevision);

  TimetableUpdate batchUpdate(Iterable<WeekTimetable> timetables) {
    final batch = timetables.toList();
    if (batch.isEmpty) return (_) => null;
    final semester = batch.first.semesterId;
    if (semester.trim().isEmpty ||
        batch.any(
          (week) =>
              week.semesterId != semester ||
              week.week < 1 ||
              week.week > week.maxWeek,
        )) {
      throw ArgumentError('Invalid timetable batch');
    }
    return (existing) {
      final weeks = existing?.semesterId == semester
          ? existing!.timetables
          : const <int, WeekTimetable>{};
      final changes = {
        for (final week in batch)
          if (!(weeks[week.week]?.sameContentAs(week) ?? false))
            week.week: week,
      };
      if (changes.isEmpty) return null;
      return CachedSchoolData(
        profile: existing?.profile,
        semesterId: semester,
        timetables: {...weeks, ...changes},
        schoolWeeks: existing?.semesterId == semester
            ? existing?.schoolWeeks
            : null,
      );
    };
  }

  Future<bool> saveBatch(
    String account,
    Iterable<WeekTimetable> timetables, {
    int? expectedRevision,
  }) async {
    final batch = timetables.toList();
    if (batch.isEmpty) return false;
    return _update(account, expectedRevision, batchUpdate(batch));
  }

  TimetableUpdate schoolWeeksUpdate(String semester, List<int> weeks) =>
      (existing) {
        if (existing == null || existing.semesterId != semester) {
          throw StateError('School weeks do not match the cached semester');
        }
        final timetables = {
          for (final week in weeks) week: ?existing.timetables[week],
        };
        if (listEquals(existing.schoolWeeks, weeks) &&
            timetables.length == existing.timetables.length) {
          return null;
        }
        return CachedSchoolData(
          profile: existing.profile,
          semesterId: semester,
          timetables: timetables,
          schoolWeeks: weeks,
        );
      };

  Future<bool> saveSchoolWeeks(
    String account,
    String semester,
    List<int> weeks, {
    int? expectedRevision,
  }) => _update(account, expectedRevision, schoolWeeksUpdate(semester, weeks));

  Future<({int revision, CachedSchoolData? data})> commit(
    String account, {
    required int expectedRevision,
    required bool Function() isCurrent,
    required Exception Function() onStale,
    required TimetableUpdate update,
  }) => _database.transaction(() async {
    final existing = await snapshot(account);
    if (!isCurrent() || existing.revision != expectedRevision) {
      throw onStale();
    }
    final changed = update(existing.data);
    if (changed == null) return existing;
    final encoded = TimetableCacheCodec.encode(account, changed);
    // 解码校验和提交处于同一事务，坏数据不会替换现有快照。
    final validated = TimetableCacheCodec.decode(encoded, account);
    await _database.replaceEntry(account, _key, jsonEncode(encoded));
    return (revision: existing.revision + 1, data: validated);
  });

  Future<void> clear(String account) {
    if (account.trim().isEmpty) {
      throw ArgumentError('Missing timetable account');
    }
    // 置空 body 并递增 revision 墓碑，防止并发旧写入回填，载荷字节由 secure_delete 与 WAL 截断擦除。
    return _database.replaceEntry(account, _key, null);
  }

  Future<bool> _update(
    String account,
    int? expectedRevision,
    TimetableUpdate update,
  ) => _database.transaction(() async {
    final existing = await snapshot(account);
    if (expectedRevision != null && existing.revision != expectedRevision) {
      return false;
    }
    final changed = update(existing.data);
    if (changed == null) return false;
    final encoded = TimetableCacheCodec.encode(account, changed);
    // 解码校验和提交处于同一事务，坏数据不会替换现有快照。
    TimetableCacheCodec.decode(encoded, account);
    await _database.replaceEntry(account, _key, jsonEncode(encoded));
    return true;
  });

  static CachedSchoolData? _decode(String? body, String account) {
    if (body == null) return null;
    try {
      return TimetableCacheCodec.decode(
        jsonDecode(body) as JsonObject,
        account,
      );
    } on FormatException {
      return null;
    } on TypeError {
      return null;
    }
  }
}
