import 'dart:convert';

import '../core/school_cache_database.dart';
import 'schedule_models.dart';

typedef ScheduleSnapshot = ({int revision, ScheduleData data});

class ScheduleStore {
  ScheduleStore(this._database);

  final SchoolCacheDatabase _database;

  Future<ScheduleSnapshot> read(ScheduleOwner owner) async {
    final entry = await _database.readEntry(
      owner.storageAccount,
      owner.storageKey,
    );
    if (entry.body == null) {
      return (revision: entry.revision, data: ScheduleData());
    }
    final json = jsonDecode(entry.body!);
    if (json
        case {
          'schema': 2,
          'owner': final String ownerTag,
          'tasks': final List tasks,
          'categories': final List categories,
          'homeworkOverlays': final List overlays,
        }
        when ownerTag == owner.snapshotOwnerTag) {
      return (
        revision: entry.revision,
        data: ScheduleData(
          tasks.cast<Map<String, dynamic>>().map(ScheduleTask.fromJson),
          categories.cast<String>(),
          overlays.cast<Map<String, dynamic>>().map(
            HomeworkScheduleOverlay.fromJson,
          ),
        ),
      );
    }
    throw const FormatException('Invalid schedule snapshot');
  }

  Future<int> save(
    ScheduleOwner owner,
    int revision,
    ScheduleData data,
    bool Function() current,
  ) => _database.transaction(() async {
    final currentRevision = await _database.readRevision(
      owner.storageAccount,
      owner.storageKey,
    );
    if (currentRevision != revision || !current()) {
      throw StateError('Stale schedule snapshot');
    }
    final nextRevision = revision + 1;
    await _writeInTx(owner, nextRevision, data);
    return nextRevision;
  });

  Future<void> _writeInTx(
    ScheduleOwner owner,
    int nextRevision,
    ScheduleData data,
  ) async {
    await _database.replaceEntry(
      owner.storageAccount,
      owner.storageKey,
      jsonEncode({
        'schema': 2,
        'owner': owner.snapshotOwnerTag,
        'tasks': data.tasks.map((t) => t.toJson()).toList(),
        'categories': data.customCategories,
        'homeworkOverlays': data.homeworkOverlays.values
            .map((o) => o.toJson())
            .toList(),
      }),
    );
    await _database.replaceEntry(
      owner.storageAccount,
      owner.reminderRevisionKey,
      nextRevision.toString(),
    );
  }

  Future<void> _clearInTx(ScheduleOwner owner) async {
    await _database.replaceEntry(owner.storageAccount, owner.storageKey, null);
    await _database.replaceEntry(
      owner.storageAccount,
      owner.reminderRevisionKey,
      null,
    );
  }

  Future<int?> reminderRevision(ScheduleOwner owner) async => int.tryParse(
    (await _database.readEntry(
          owner.storageAccount,
          owner.reminderRevisionKey,
        )).body ??
        '',
  );

  Future<void> clear(ScheduleOwner owner) =>
      _database.transaction(() => _clearInTx(owner));

  Future<int> guestContentCount() async {
    try {
      final snapshot = await read(const GuestScheduleOwner());
      return snapshot.data.tasks.length + snapshot.data.homeworkOverlays.length;
    } on FormatException {
      return 0;
    }
  }

  Future<ScheduleSnapshot> mergeGuestIntoAccount(
    String account, {
    required bool discardOnly,
    required bool Function() current,
  }) {
    final trimmed = account.trim();
    if (trimmed.isEmpty) {
      throw ArgumentError.value(account, 'account', 'Account cannot be empty');
    }
    final targetOwner = AccountScheduleOwner(trimmed);
    const guestOwner = GuestScheduleOwner();
    return _database.transaction(() async {
      if (!current()) {
        throw StateError('Stale schedule session');
      }
      final accountSnapshot = await read(targetOwner);
      ScheduleData? guestData;
      try {
        guestData = (await read(guestOwner)).data;
      } on FormatException {
        guestData = null;
      }

      final hasGuestContent =
          guestData != null &&
          (guestData.tasks.isNotEmpty ||
              guestData.customCategories.isNotEmpty ||
              guestData.homeworkOverlays.isNotEmpty);

      if (discardOnly || !hasGuestContent) {
        final guestEntry = await _database.readEntry(
          guestOwner.storageAccount,
          guestOwner.storageKey,
        );
        final guestRevEntry = await _database.readEntry(
          guestOwner.storageAccount,
          guestOwner.reminderRevisionKey,
        );
        if (guestEntry.body != null || guestRevEntry.body != null) {
          await _clearInTx(guestOwner);
        }
        return accountSnapshot;
      }

      final existingIds = {for (final t in accountSnapshot.data.tasks) t.id};
      final mergedTasks = [...accountSnapshot.data.tasks];
      for (final guestTask in guestData.tasks) {
        var nextTask = guestTask;
        if (!existingIds.add(nextTask.id)) {
          var suffix = 1;
          var candidate = '${guestTask.id}-guest';
          while (!existingIds.add(candidate)) {
            candidate = '${guestTask.id}-guest-${++suffix}';
          }
          nextTask = guestTask.withId(candidate);
        }
        mergedTasks.add(nextTask);
      }

      final mergedOverlays = <String, HomeworkScheduleOverlay>{
        ...accountSnapshot.data.homeworkOverlays,
      };
      for (final entry in guestData.homeworkOverlays.entries) {
        final existingOverlay = mergedOverlays[entry.key];
        if (existingOverlay == null ||
            entry.value.updatedAt > existingOverlay.updatedAt) {
          mergedOverlays[entry.key] = entry.value;
        }
      }

      final mergedData = ScheduleData(mergedTasks, [
        ...accountSnapshot.data.customCategories,
        ...guestData.customCategories,
      ], mergedOverlays.values);

      if (!current()) {
        throw StateError('Stale schedule session');
      }
      final nextRevision = accountSnapshot.revision + 1;
      await _writeInTx(targetOwner, nextRevision, mergedData);
      await _clearInTx(guestOwner);
      return (revision: nextRevision, data: mergedData);
    });
  }
}
