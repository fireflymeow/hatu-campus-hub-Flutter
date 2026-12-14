import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hatucampushub/data/core/school_cache_database.dart';

void main() {
  test('文件库启用 secure_delete 且 truncateWal 可截断 WAL 日志', () async {
    final dir = await Directory.systemTemp.createTemp('hatu_db_sec_');
    addTearDown(() => dir.delete(recursive: true));
    final file = File.fromUri(dir.uri.resolve('cache.sqlite'));
    final wal = File('${file.path}-wal');

    final db = SchoolCacheDatabase.file(file);
    addTearDown(db.close);

    final secureDeleteRow = await db
        .customSelect('PRAGMA secure_delete')
        .getSingle();
    expect(secureDeleteRow.data.values.first, 1);

    await db.replaceEntry('acc', 'feature:test', 'x' * 16384);
    await db.clearFeatureEntries('acc');
    await db.truncateWal();

    if (wal.existsSync()) {
      expect(wal.lengthSync(), 0);
    }
  });

  test('内存库调用 truncateWal 可安全完成不抛异常', () async {
    final memoryDb = SchoolCacheDatabase(NativeDatabase.memory());
    addTearDown(memoryDb.close);
    await expectLater(memoryDb.truncateWal(), completes);
  });
}
