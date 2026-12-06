import 'dart:io';

import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:path_provider/path_provider.dart';

import 'ai_assistant_models.dart';

/// 记忆本地检索索引抽象；实现不可用时由调用方降级为有界关键词扫描。
abstract interface class AiMemorySearchIndex {
  /// 用当前有效记忆重建索引（只包含可注入条目）。
  Future<void> sync(Iterable<AiMemoryItem> memories);

  /// 返回命中的记忆 ID，按相关度从高到低排列。
  Future<Set<String>> search(String query, {int limit = 24});

  Future<void> close();
}

/// 基于 SQLite FTS5 的本地关键词索引。
///
/// 中文按二字切片写入，查询同样切片后用 OR 组合，避免 unicode61 把整段中文
/// 视作单个词元导致无法命中；FTS5 不可用时 [open] 返回 null，由调用方降级。
class AiMemoryFtsIndex implements AiMemorySearchIndex {
  AiMemoryFtsIndex._(this._database);

  final _AiMemoryIndexDatabase _database;

  static Future<AiMemoryFtsIndex?> open() async {
    try {
      final support = await getApplicationSupportDirectory();
      final folder = Directory.fromUri(support.uri.resolve('school-data/'));
      await folder.create(recursive: true);
      final file = File.fromUri(folder.uri.resolve('ai-memory-index.sqlite'));
      return await openFile(file);
    } on Object {
      return null;
    }
  }

  static Future<AiMemoryFtsIndex?> openFile(File file) async {
    try {
      final index = AiMemoryFtsIndex._(
        _AiMemoryIndexDatabase(NativeDatabase.createInBackground(file)),
      );
      await index._database.ensureReady();
      return index;
    } on Object {
      return null;
    }
  }

  static Future<AiMemoryFtsIndex?> openMemory() async {
    try {
      final index = AiMemoryFtsIndex._(
        _AiMemoryIndexDatabase(NativeDatabase.memory()),
      );
      await index._database.ensureReady();
      return index;
    } on Object {
      return null;
    }
  }

  @override
  Future<void> sync(Iterable<AiMemoryItem> memories) async {
    final entries = [
      for (final item in memories)
        if (item.isInjectable) (id: item.id, tokens: _indexTokens(item)),
    ];
    await _database.transaction(() async {
      await _database.customStatement('DELETE FROM memory_fts');
      for (final entry in entries) {
        await _database.customStatement(
          'INSERT INTO memory_fts (memory_id, tokens) VALUES (?, ?)',
          [entry.id, entry.tokens],
        );
      }
    });
  }

  @override
  Future<Set<String>> search(String query, {int limit = 24}) async {
    final tokens = memorySearchTokens(query).take(12).toList();
    if (tokens.isEmpty) return const {};
    final match = tokens
        .map((token) => '"${token.replaceAll('"', '""')}"')
        .join(' OR ');
    final rows = await _database
        .customSelect(
          'SELECT memory_id FROM memory_fts WHERE memory_fts MATCH ? '
          'ORDER BY bm25(memory_fts) LIMIT ?',
          variables: [Variable.withString(match), Variable.withInt(limit)],
        )
        .get();
    return {
      for (final row in rows)
        if ((row.readNullable<String>('memory_id')?.trim() ?? '').isNotEmpty)
          row.readNullable<String>('memory_id')!.trim(),
    };
  }

  @override
  Future<void> close() => _database.close();

  String _indexTokens(AiMemoryItem item) {
    final tokens = memorySearchTokens('${item.content} ${item.category.label}');
    return tokens.join(' ');
  }
}

class _AiMemoryIndexDatabase extends GeneratedDatabase {
  _AiMemoryIndexDatabase(super.executor);

  static const schemaVersionNumber = 1;

  Future<void>? _ready;

  Future<void> ensureReady() => _ready ??= _prepare();

  Future<void> _prepare() async {
    await customStatement(
      'CREATE VIRTUAL TABLE IF NOT EXISTS memory_fts USING fts5('
      'memory_id UNINDEXED, tokens, tokenize = "unicode61")',
    );
  }

  @override
  int get schemaVersion => schemaVersionNumber;

  @override
  Iterable<TableInfo<Table, Object?>> get allTables => const [];

  @override
  MigrationStrategy get migration => MigrationStrategy(onCreate: (_) async {});
}
