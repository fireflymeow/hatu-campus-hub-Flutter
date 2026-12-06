import 'dart:io';
import 'dart:isolate';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hatucampushub/data/core/school_cache_database.dart';
import 'package:hatucampushub/data/core/student_profile.dart';
import 'package:hatucampushub/data/core/timetable_cache.dart';
import 'package:hatucampushub/data/core/timetable_cache_codec.dart';
import 'package:hatucampushub/data/core/week_date.dart';
import 'package:hatucampushub/data/core/week_timetable.dart';

const _account = 'synthetic-account';
const _semester = '2099-2100-1';

WeekTimetable table({
  int week = 2,
  int syncedAt = 1000,
  String semester = _semester,
  String notes = '备注',
}) {
  final monday = WeekDate.parse('2099-10-05');
  return WeekTimetable(
    semesterId: semester,
    week: week,
    currentWeek: 2,
    maxWeek: 18,
    dates: List.generate(7, monday.addDays),
    periods: [1, 2],
    courses: const [],
    notes: notes,
    syncedAt: syncedAt,
  );
}

CachedSchoolData sample() => CachedSchoolData(
  profile: const StudentProfile(account: _account),
  semesterId: _semester,
  timetables: {2: table()},
);

void main() {
  test('cachedWeekRoundTripPreservesDateAndSyncTime', () {
    final original = sample();
    final decoded = TimetableCacheCodec.decode(
      TimetableCacheCodec.encode(_account, original),
      _account,
    );
    expect(decoded.profile, original.profile);
    expect(decoded.semesterId, original.semesterId);
    expect(decoded.timetables, original.timetables);
    expect(decoded.timetables[2]!.dates.first.date, '2099-10-05');
    expect(decoded.timetables[2]!.syncedAt, 1000);
    expect(decoded.schoolWeeks, isNull);
  });

  test('storesExactSchoolWeeksWithinTheMatchingSemester', () async {
    final db = SchoolCacheDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    final cache = TimetableCache(db);
    await cache.saveBatch(_account, [table(week: 2), table(week: 3)]);
    final before = await cache.snapshot(_account);
    expect(await cache.saveSchoolWeeks(_account, _semester, [2, 5, 9]), isTrue);
    expect(
      await cache.saveSchoolWeeks(_account, _semester, [
        2,
        6,
      ], expectedRevision: before.revision),
      isFalse,
    );
    await cache.saveProfile(_account, sample().profile!);
    await cache.save(_account, table(week: 5));
    final saved = (await cache.load(_account))!;
    expect(saved.schoolWeeks, [2, 5, 9]);
    expect(saved.timetables.keys, [2, 5]);
    await cache.save(_account, table(week: 1, semester: 'other-semester'));
    expect((await cache.load(_account))!.schoolWeeks, isNull);
  });

  test('rejectsCacheFromDifferentAccount', () {
    final encoded = TimetableCacheCodec.encode(_account, sample());
    expect(
      () => TimetableCacheCodec.decode(encoded, 'other-account'),
      throwsFormatException,
    );
  });

  test('rejectsWeekFromDifferentSemester', () {
    final encoded = TimetableCacheCodec.encode(_account, sample());
    encoded['semester'] = '2100-2101-1';
    expect(
      () => TimetableCacheCodec.decode(encoded, _account),
      throwsFormatException,
    );
  });

  test('separateConnectionsMergeWritesAndRejectStaleRevisions', () async {
    final directory = await Directory.systemTemp.createTemp('hatu_cache_');
    addTearDown(() => directory.delete(recursive: true));
    final file = File.fromUri(directory.uri.resolve('data.sqlite'));
    final first = SchoolCacheDatabase.file(file);
    addTearDown(first.close);
    final cache = TimetableCache(first);

    expect(
      await Future.wait([
        cache.save(_account, table(week: 1)),
        _saveInAnotherIsolate(file),
      ]),
      everyElement(isTrue),
    );
    expect(
      (await cache.load(_account))!.timetables.keys,
      unorderedEquals([1, 2]),
    );
    final original = await cache.snapshot(_account);
    expect(await cache.save(_account, table(syncedAt: 9999)), isFalse);
    expect((await cache.load(_account))!.timetables[2]!.syncedAt, 1000);
    await cache.clear(_account);
    expect(
      await _saveInAnotherIsolate(file, expectedRevision: original.revision),
      isFalse,
    );
    expect(await cache.load(_account), isNull);
  });

  test('failedBatchRetainsCommittedDataAndNewSemesterKeepsProfile', () async {
    final db = SchoolCacheDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    final cache = TimetableCache(db);
    final profile = sample().profile!;
    await cache.saveProfile(_account, profile);
    await cache.save(_account, table());
    final revision = (await cache.snapshot(_account)).revision;
    await expectLater(
      cache.saveBatch(_account, [
        table(week: 1),
        table(week: 3, semester: 'other-semester'),
      ]),
      throwsArgumentError,
    );
    expect((await cache.snapshot(_account)).revision, revision);
    expect((await cache.load(_account))!.timetables, {2: table()});

    await db.customStatement('''
      CREATE TRIGGER fail_cache BEFORE UPDATE ON cache_entries
      BEGIN SELECT RAISE(ABORT, 'synthetic failure'); END
    ''');
    await expectLater(
      cache.saveBatch(_account, [table(week: 1), table(week: 3)]),
      throwsException,
    );
    expect((await cache.snapshot(_account)).revision, revision);
    expect((await cache.load(_account))!.timetables, {2: table()});
    await db.customStatement('DROP TRIGGER fail_cache');

    await cache.save(_account, table(week: 1, semester: 'other-semester'));
    final snapshot = await cache.load(_account);
    expect(snapshot!.profile, profile);
    expect(snapshot.timetables.keys, [1]);
    expect(await cache.load('other-account'), isNull);
  });
}

Future<bool> _saveInAnotherIsolate(File file, {int? expectedRevision}) =>
    Isolate.run(() async {
      final db = SchoolCacheDatabase.file(file);
      try {
        return await TimetableCache(db)
            .save(_account, table(), expectedRevision: expectedRevision);
      } finally {
        await db.close();
      }
    });
