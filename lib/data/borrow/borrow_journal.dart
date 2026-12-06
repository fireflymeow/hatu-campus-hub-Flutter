import 'dart:convert';
import 'dart:typed_data';

import 'package:pointycastle/digests/sha256.dart';

import '../core/school_cache_database.dart';

/// The account hash and attempt time survive normal sign-out data cleanup.
/// Revisions fence clearing operations even if two attempts share a timestamp.
class BorrowJournal {
  BorrowJournal(this._database);

  final SchoolCacheEntries _database;
  static const _key = 'borrow-pending';

  String _namespace(String account) {
    if (account.trim().isEmpty) throw ArgumentError('Missing borrow account');
    final hash = SHA256Digest().process(
      Uint8List.fromList(utf8.encode(account)),
    );
    return 'borrow:${base64Url.encode(hash)}';
  }

  Future<bool> pending(String account) async => await revision(account) != null;

  Future<int?> revision(String account) async {
    final entry = await _database.readEntry(_namespace(account), _key);
    return entry.body == null ? null : entry.revision;
  }

  Future<int?> begin(
    String account,
    int epochMillis, {
    required bool Function() isCurrent,
  }) => _database.transaction(() async {
    final namespace = _namespace(account);
    final entry = await _database.readEntry(namespace, _key);
    if (!isCurrent() || entry.body != null) return null;
    await _database.replaceEntry(namespace, _key, epochMillis.toString());
    return entry.revision + 1;
  });

  /// 已知结果的清锁不夹带其他写入。记录缓存失效放在事务外，失败也不许把锁留住。
  Future<bool> clear(
    String account,
    int revision, {
    bool Function()? isCurrent,
  }) => _database.transaction(() async {
    final namespace = _namespace(account);
    final entry = await _database.readEntry(namespace, _key);
    if (entry.body == null || entry.revision != revision) return false;
    if (!(isCurrent?.call() ?? true)) return false;
    await _database.replaceEntry(namespace, _key, null);
    return true;
  });
}
