import 'dart:async';
import 'dart:math';

import 'package:flutter/foundation.dart';

import 'ai_assistant_models.dart';
import 'ai_client.dart';
import 'ai_embedding_gateway.dart';
import 'ai_memory_engine.dart';
import 'ai_memory_index.dart';
import 'ai_models.dart';

/// 自动召回降级原因（用于记忆页展示与诊断，不含正文）。
enum AiMemoryRecallDegradation {
  none,
  noEmbeddingRoute,
  embeddingDisabled,
  embeddingTimeout,
  embeddingFailed,
  embeddingRateLimited,
  sensitiveQuery,
  noSemanticSignal,
}

/// 自动召回预算与超时。
@immutable
class AiMemoryRecallOptions {
  const AiMemoryRecallOptions({
    this.maxHits = 8,
    this.maxChars = 1200,
    this.semanticTimeout = const Duration(seconds: 4),
    this.minScore = 0.12,
    this.includeArchived = false,
  });

  final int maxHits;
  final int maxChars;
  final Duration semanticTimeout;
  final double minScore;
  final bool includeArchived;
}

/// 单条召回命中及其来源解释。
@immutable
class AiMemoryRecallHit {
  const AiMemoryRecallHit({
    required this.item,
    required this.score,
    required this.keywordScore,
    required this.semanticScore,
    required this.reason,
  });

  final AiMemoryItem item;
  final double score;
  final double keywordScore;
  final double semanticScore;
  final String reason;
}

/// 自动召回结果。
@immutable
class AiMemoryRecallResult {
  const AiMemoryRecallResult({
    required this.hits,
    required this.usedSemantic,
    required this.degradation,
    this.degradationDetail = '',
    this.elapsed = Duration.zero,
    this.candidateCount = 0,
  });

  static const empty = AiMemoryRecallResult(
    hits: [],
    usedSemantic: false,
    degradation: AiMemoryRecallDegradation.none,
  );

  final List<AiMemoryRecallHit> hits;
  final bool usedSemantic;
  final AiMemoryRecallDegradation degradation;
  final String degradationDetail;
  final Duration elapsed;
  final int candidateCount;

  bool get degraded => degradation != AiMemoryRecallDegradation.none;
}

/// 最近一次自动召回的状态快照，供记忆页展示预算与语义可用性。
@immutable
class AiMemoryRecallStatus {
  const AiMemoryRecallStatus({
    required this.at,
    required this.usedSemantic,
    required this.degradation,
    this.degradationDetail = '',
    this.hitCount = 0,
  });

  final int at;
  final bool usedSemantic;
  final AiMemoryRecallDegradation degradation;
  final String degradationDetail;
  final int hitCount;

  bool get degraded => degradation != AiMemoryRecallDegradation.none;

  AiMemoryRecallStatus copyWith({int? hitCount}) => AiMemoryRecallStatus(
    at: at,
    usedSemantic: usedSemantic,
    degradation: degradation,
    degradationDetail: degradationDetail,
    hitCount: hitCount ?? this.hitCount,
  );
}

typedef AiEmbeddingCredentialsReader =
    Future<({AiProviderConfig provider, AiModelConfig model, String apiKey})?>
    Function();

/// 混合召回：本地关键词（优先 FTS5）+ 当前在线 AI 的 embedding，可降级。
class AiMemoryRecallService {
  AiMemoryRecallService({
    required this.repository,
    this.index,
    this.gateway,
    this.readCredentials,
    this.semanticEnabled = _alwaysFalse,
    DateTime Function()? now,
  }) : _now = now ?? DateTime.now;

  final AiMemoryRepository repository;
  final AiMemorySearchIndex? index;
  final AiEmbeddingGateway? gateway;
  final AiEmbeddingCredentialsReader? readCredentials;
  final bool Function() semanticEnabled;
  final DateTime Function() _now;

  static bool _alwaysFalse() => false;

  static final RegExp _noSemanticSignal = RegExp(
    r'^(?:你好|您好|hi|hello|hey|嗨|哈喽|在吗|在不在|谢谢|多谢|好的|好|嗯|嗯嗯|收到|ok|okay|明白了|知道了|'
    r'早|早上好|晚安|再见|拜拜|哈哈|测试)[!！?？。.,，\s]*$',
    caseSensitive: false,
  );

  static final RegExp _pastTaskSignal = RegExp(
    r'上次|之前|以前|过去|历史|任务|约定|决定|完成|进展|归档|当时|'
    r'\b(?:last time|previous|earlier|decision|task|agreed)\b',
    caseSensitive: false,
  );

  String _lastIndexSignature = '';
  DateTime? _semanticCooldownUntil;
  AiMemoryRecallDegradation _semanticCooldownReason =
      AiMemoryRecallDegradation.none;

  /// 自动召回入口；失败一律返回空结果并记录可诊断降级原因，不阻断对话。
  Future<AiMemoryRecallResult> recall({
    required String personaId,
    required String query,
    AiMemoryRecallOptions options = const AiMemoryRecallOptions(),
  }) async {
    final stopwatch = Stopwatch()..start();
    final trimmed = query.trim();
    if (trimmed.isEmpty || _noSemanticSignal.hasMatch(trimmed)) {
      return AiMemoryRecallResult(
        hits: const [],
        usedSemantic: false,
        degradation: AiMemoryRecallDegradation.noSemanticSignal,
        elapsed: stopwatch.elapsed,
      );
    }

    final data = await repository.read();
    final includeArchived =
        options.includeArchived || _pastTaskSignal.hasMatch(trimmed);
    final pool = [
      for (final item in data.memories)
        if (_eligible(item, includeArchived) && item.isVisibleTo(personaId))
          item,
    ];
    if (pool.isEmpty) {
      return AiMemoryRecallResult(
        hits: const [],
        usedSemantic: false,
        degradation: AiMemoryRecallDegradation.none,
        elapsed: stopwatch.elapsed,
      );
    }

    final ftsHits = await _searchIndex(pool, trimmed);
    final keywordScores = <String, double>{};
    for (final item in pool) {
      final score = keywordScore(trimmed, item.content);
      if (score <= 0 && !ftsHits.contains(item.id)) continue;
      keywordScores[item.id] = ftsHits.contains(item.id)
          ? (score + 0.15).clamp(0.0, 1.0)
          : score;
    }

    var usedSemantic = false;
    var degradation = AiMemoryRecallDegradation.none;
    var degradationDetail = '';
    var semanticScores = <String, double>{};
    if (!semanticEnabled()) {
      degradation = AiMemoryRecallDegradation.embeddingDisabled;
    } else if (isSensitiveMemoryContent(trimmed)) {
      degradation = AiMemoryRecallDegradation.sensitiveQuery;
    } else {
      final outcome = await _semanticScores(
        pool: pool,
        query: trimmed,
        timeout: options.semanticTimeout,
      );
      semanticScores = outcome.scores;
      usedSemantic = outcome.used;
      degradation = outcome.degradation;
      degradationDetail = outcome.detail;
    }

    final nowMs = _now().millisecondsSinceEpoch;
    final hits = <AiMemoryRecallHit>[];
    for (final item in pool) {
      final keyword = keywordScores[item.id] ?? 0;
      final semantic = semanticScores[item.id] ?? 0;
      final importance = item.importance / 100;
      final ageDays = max(0, nowMs - item.effectiveUpdatedAt) / 86400000;
      final recency = exp(-ageDays / 180);
      final score = usedSemantic
          ? semantic * 0.6 + keyword * 0.3 + importance * 0.06 + recency * 0.04
          : keyword * 0.8 + importance * 0.12 + recency * 0.08;
      if (score < options.minScore) continue;
      if (semantic == 0 && keyword == 0) continue;
      hits.add(
        AiMemoryRecallHit(
          item: item,
          score: score,
          keywordScore: keyword,
          semanticScore: semantic,
          reason: _reason(keyword: keyword, semantic: semantic),
        ),
      );
    }
    hits.sort((a, b) => b.score.compareTo(a.score));

    final selected = _diversify(hits, options);
    if (selected.isNotEmpty) {
      // 召回信号只用于整理排序，失败不影响回答。
      try {
        await repository.markRecalled([
          for (final hit in selected) hit.item.id,
        ]);
      } on Object {
        // 统计写入失败不影响本轮召回。
      }
    }
    stopwatch.stop();
    return AiMemoryRecallResult(
      hits: List.unmodifiable(selected),
      usedSemantic: usedSemantic,
      degradation: degradation,
      degradationDetail: degradationDetail,
      elapsed: stopwatch.elapsed,
      candidateCount: pool.length,
    );
  }

  /// 为缺少向量的记忆补算 embedding（有界、可跳过）。
  Future<int> embedPendingMemories({int limit = 8}) async {
    if (!semanticEnabled() || gateway == null) return 0;
    final credentials = await readCredentials?.call();
    if (credentials == null) return 0;
    final data = await repository.read();
    final pending = [
      for (final item in data.memories)
        if (item.isInjectable &&
            !isSensitiveMemoryContent(item.content) &&
            (item.embedding == null ||
                item.embeddingModel != credentials.model.id))
          item,
    ].take(limit).toList();
    if (pending.isEmpty) return 0;
    try {
      final vectors = await gateway!.embedTexts(
        provider: credentials.provider,
        model: credentials.model,
        apiKey: credentials.apiKey,
        inputs: [for (final item in pending) item.content],
      );
      if (vectors.length != pending.length) return 0;
      await repository.cacheEmbeddings({
        for (var i = 0; i < pending.length; i++) pending[i].id: vectors[i],
      }, model: credentials.model.id);
      return pending.length;
    } on Object {
      return 0;
    }
  }

  bool _eligible(AiMemoryItem item, bool includeArchived) =>
      switch (item.status) {
        AiMemoryStatus.active => item.isInjectable,
        AiMemoryStatus.archived => includeArchived && item.enabled,
        AiMemoryStatus.deleted => false,
      };

  Future<Set<String>> _searchIndex(
    List<AiMemoryItem> pool,
    String query,
  ) async {
    final target = index;
    if (target == null) return const {};
    final signature = [for (final item in pool) '${item.id}:${item.revision}']
        .join(',');
    try {
      if (signature != _lastIndexSignature) {
        await target.sync(pool);
        _lastIndexSignature = signature;
      }
      return await target.search(query);
    } on Object {
      _lastIndexSignature = '';
      return const {};
    }
  }

  Future<
    ({
      Map<String, double> scores,
      bool used,
      AiMemoryRecallDegradation degradation,
      String detail,
    })
  >
  _semanticScores({
    required List<AiMemoryItem> pool,
    required String query,
    required Duration timeout,
  }) async {
    final cooldownUntil = _semanticCooldownUntil;
    if (cooldownUntil != null && _now().isBefore(cooldownUntil)) {
      return (
        scores: const <String, double>{},
        used: false,
        degradation: _semanticCooldownReason,
        detail: 'cooldown',
      );
    }
    final embed = gateway;
    final credentials = await readCredentials?.call();
    if (embed == null || credentials == null) {
      return (
        scores: const <String, double>{},
        used: false,
        degradation: AiMemoryRecallDegradation.noEmbeddingRoute,
        detail: '',
      );
    }
    final cached = <String, List<double>>{
      for (final item in pool)
        if (item.embedding != null &&
            item.embeddingModel == credentials.model.id &&
            item.embedding!.isNotEmpty)
          item.id: decodeVector(item.embedding!),
    };
    if (cached.isEmpty) {
      return (
        scores: const <String, double>{},
        used: false,
        degradation: AiMemoryRecallDegradation.noEmbeddingRoute,
        detail: 'no-cached-vectors',
      );
    }
    try {
      final vectors = await embed
          .embedTexts(
            provider: credentials.provider,
            model: credentials.model,
            apiKey: credentials.apiKey,
            inputs: [query],
          )
          .timeout(timeout);
      if (vectors.isEmpty || vectors.first.isEmpty) {
        return (
          scores: const <String, double>{},
          used: false,
          degradation: AiMemoryRecallDegradation.embeddingFailed,
          detail: 'empty-vector',
        );
      }
      final queryVector = vectors.first;
      _semanticCooldownUntil = null;
      _semanticCooldownReason = AiMemoryRecallDegradation.none;
      return (
        scores: {
          for (final entry in cached.entries)
            if (cosineSimilarity(queryVector, entry.value) > 0)
              entry.key: cosineSimilarity(queryVector, entry.value),
        },
        used: true,
        degradation: AiMemoryRecallDegradation.none,
        detail: '',
      );
    } on AiClientException catch (error) {
      final degradation = error.kind == AiClientErrorKind.quota
          ? AiMemoryRecallDegradation.embeddingRateLimited
          : AiMemoryRecallDegradation.embeddingFailed;
      _startSemanticCooldown(degradation);
      return (
        scores: const <String, double>{},
        used: false,
        degradation: degradation,
        detail: error.kind.name,
      );
    } on TimeoutException {
      _startSemanticCooldown(AiMemoryRecallDegradation.embeddingTimeout);
      return (
        scores: const <String, double>{},
        used: false,
        degradation: AiMemoryRecallDegradation.embeddingTimeout,
        detail: '',
      );
    } on Object catch (error) {
      _startSemanticCooldown(AiMemoryRecallDegradation.embeddingFailed);
      return (
        scores: const <String, double>{},
        used: false,
        degradation: AiMemoryRecallDegradation.embeddingFailed,
        detail: error.runtimeType.toString(),
      );
    }
  }

  void _startSemanticCooldown(AiMemoryRecallDegradation reason) {
    _semanticCooldownReason = reason;
    _semanticCooldownUntil = _now().add(
      reason == AiMemoryRecallDegradation.embeddingRateLimited
          ? const Duration(minutes: 15)
          : const Duration(minutes: 5),
    );
  }

  List<AiMemoryRecallHit> _diversify(
    List<AiMemoryRecallHit> hits,
    AiMemoryRecallOptions options,
  ) {
    final selected = <AiMemoryRecallHit>[];
    final seenFingerprints = <String>{};
    final perCategory = <AiMemoryCategory, int>{};
    var chars = 0;
    for (final hit in hits) {
      if (selected.length >= options.maxHits) break;
      final fingerprint = hit.item.contentFingerprint;
      if (fingerprint.isNotEmpty && !seenFingerprints.add(fingerprint)) {
        continue;
      }
      final count = perCategory[hit.item.category] ?? 0;
      if (count >= 3) continue;
      final cost = hit.item.content.length + 1;
      if (chars + cost > options.maxChars) continue;
      perCategory[hit.item.category] = count + 1;
      chars += cost;
      selected.add(hit);
    }
    return selected;
  }

  String _reason({required double keyword, required double semantic}) {
    if (semantic > 0 && keyword > 0) return 'semantic+keyword';
    if (semantic > 0) return 'semantic';
    return 'keyword';
  }
}

/// 本地关键词相关度（0..1）：精确短语优先，其次中文二字切片与拉丁词元重合。
double keywordScore(String query, String content) {
  final needle = query.trim().toLowerCase();
  final haystack = content.toLowerCase();
  if (needle.length < 2 || haystack.isEmpty) return 0;
  if (haystack.contains(needle)) return 1;
  final queryTokens = memorySearchTokens(needle);
  if (queryTokens.isEmpty) return 0;
  final contentTokens = memorySearchTokens(haystack);
  if (contentTokens.isEmpty) return 0;
  final overlap = queryTokens.intersection(contentTokens).length;
  return (overlap / queryTokens.length * 0.9).clamp(0.0, 1.0);
}

/// 余弦相似度；维度不一致或零向量返回 0。
double cosineSimilarity(List<double> a, List<double> b) {
  if (a.isEmpty || a.length != b.length) return 0;
  var dot = 0.0;
  var normA = 0.0;
  var normB = 0.0;
  for (var i = 0; i < a.length; i++) {
    dot += a[i] * b[i];
    normA += a[i] * a[i];
    normB += b[i] * b[i];
  }
  if (normA == 0 || normB == 0) return 0;
  return dot / (sqrt(normA) * sqrt(normB));
}
