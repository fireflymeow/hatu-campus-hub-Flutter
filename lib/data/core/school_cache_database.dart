import 'dart:io';

import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:path_provider/path_provider.dart';

class SchoolCacheDatabase extends GeneratedDatabase
    implements SchoolCacheEntries {
  SchoolCacheDatabase(super.executor);

  factory SchoolCacheDatabase.file(File file) => SchoolCacheDatabase(
    NativeDatabase.createInBackground(
      file,
      setup: (db) {
        db.execute('PRAGMA busy_timeout = 5000');
        // 并发首次建库切换 WAL 可能立即触发 SQLITE_BUSY，短暂退避重试即可。
        for (var attempt = 0; attempt < 10; attempt++) {
          try {
            final mode = db.select('PRAGMA journal_mode').first.values.first;
            if (mode != 'wal') {
              db.execute('PRAGMA journal_mode = WAL');
            }
            break;
          } on Exception {
            if (attempt == 9) rethrow;
            sleep(Duration(milliseconds: 10 * (attempt + 1)));
          }
        }
        db.execute('PRAGMA secure_delete = ON');
        db.execute('PRAGMA synchronous = NORMAL');
        db.execute('PRAGMA temp_store = MEMORY');
        db.execute('PRAGMA cache_size = -4000');
      },
    ),
  );

  static Future<SchoolCacheDatabase> open() async {
    final support = await getApplicationSupportDirectory();
    final folder = Directory.fromUri(support.uri.resolve('school-data/'));
    await folder.create(recursive: true);
    return SchoolCacheDatabase.file(
      File.fromUri(folder.uri.resolve('cache.sqlite')),
    );
  }

  @override
  int get schemaVersion => 1;

  @override
  Iterable<TableInfo<Table, Object?>> get allTables => const [];

  @override
  MigrationStrategy get migration => MigrationStrategy(
    onCreate: (_) => customStatement('''
      CREATE TABLE IF NOT EXISTS cache_entries (
        scope TEXT NOT NULL,
        account TEXT NOT NULL,
        entry_key TEXT NOT NULL,
        revision INTEGER NOT NULL,
        body TEXT,
        PRIMARY KEY (scope, account, entry_key)
      )
    '''),
  );

  Future<void> clearAcademicSuite(String suiteId) => customStatement(
    'DELETE FROM cache_entries WHERE scope = ?',
    [AcademicCacheEntries.prefixFor(suiteId)],
  );

  /// 将 WAL 日志截断回主库，缩短清理缓存后旧页面在 `-wal` 中残留的窗口。
  Future<void> truncateWal() async {
    try {
      await customSelect('PRAGMA wal_checkpoint(TRUNCATE)').get();
    } on Object {
      // 内存库或未启用 WAL 的连接安全忽略。
    }
  }

  @override
  Future<int> readRevision(
    String account,
    String key, {
    String scope = '',
  }) async {
    final row = await customSelect(
      'SELECT revision FROM cache_entries WHERE scope = ? AND account = ? AND entry_key = ?',
      variables: [Variable(scope), Variable(account), Variable(key)],
    ).getSingleOrNull();
    return row?.read<int>('revision') ?? 0;
  }

  @override
  Future<({int revision, String? body})> readEntry(
    String account,
    String key, {
    String scope = '',
  }) async {
    final row = await customSelect(
      'SELECT revision, body FROM cache_entries WHERE scope = ? AND account = ? AND entry_key = ?',
      variables: [Variable(scope), Variable(account), Variable(key)],
    ).getSingleOrNull();
    return (
      revision: row?.read<int>('revision') ?? 0,
      body: row?.readNullable<String>('body'),
    );
  }

  @override
  Future<void> replaceEntry(
    String account,
    String key,
    String? body, {
    String scope = '',
  }) => customStatement(
    '''
        INSERT INTO cache_entries (scope, account, entry_key, revision, body)
        VALUES (?, ?, ?, 1, ?)
        ON CONFLICT (scope, account, entry_key) DO UPDATE SET
          body = excluded.body, revision = cache_entries.revision + 1
        ''',
    [scope, account, key, body],
  );

  @override
  Future<void> clearFeatureEntries(String account, {String scope = ''}) =>
      customStatement(
        "DELETE FROM cache_entries WHERE scope = ? AND account = ? AND entry_key LIKE 'feature:%'",
        [scope, account],
      );
}

abstract interface class SchoolCacheEntries {
  Future<T> transaction<T>(Future<T> Function() operation);
  Future<int> readRevision(String account, String key);
  Future<({int revision, String? body})> readEntry(String account, String key);
  Future<void> replaceEntry(String account, String key, String? body);
  Future<void> clearFeatureEntries(String account);
}

/// 长度前缀确保相近套组 ID 不会匹配同一分区。
class AcademicCacheEntries implements SchoolCacheEntries {
  AcademicCacheEntries(this.database, String suiteId)
    : prefix = prefixFor(suiteId);
  final SchoolCacheDatabase database;
  final String prefix;
  static String prefixFor(String id) => 'academic:${id.length}:$id:';

  @override
  Future<T> transaction<T>(Future<T> Function() operation) =>
      database.transaction(operation);
  @override
  Future<int> readRevision(String account, String key) =>
      database.readRevision(account, key, scope: prefix);
  @override
  Future<({int revision, String? body})> readEntry(
    String account,
    String key,
  ) => database.readEntry(account, key, scope: prefix);
  @override
  Future<void> replaceEntry(String account, String key, String? body) =>
      database.replaceEntry(account, key, body, scope: prefix);
  @override
  Future<void> clearFeatureEntries(String account) =>
      database.clearFeatureEntries(account, scope: prefix);
}
