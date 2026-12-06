import 'package:flutter/foundation.dart';

import 'ai_assistant_models.dart';
import 'ai_conversation_models.dart';
import 'ai_memory_engine.dart';

/// 压缩结果：摘要、已折叠消息数与可安全写入的长期记忆候选。
@immutable
class AiContextCompaction {
  const AiContextCompaction({
    required this.summary,
    required this.summarizedMessageCount,
    required this.candidates,
  });

  final String summary;
  final int summarizedMessageCount;
  final List<AiMemoryDraft> candidates;
}

/// 在旧消息离开有效上下文前做本地、可审计的提炼。
///
/// 只读取用户亲口说出的稳定事实，忽略工具结果、网页与模型推断；失败或没有
/// 可保留内容时返回 null，不阻断正常回答。
class AiContextCompactor {
  const AiContextCompactor({
    this.maxSummaryChars = 900,
    this.maxCandidates = 4,
    this.maxSourceMessages = 40,
  });

  final int maxSummaryChars;
  final int maxCandidates;
  final int maxSourceMessages;

  static final RegExp _stableCue = RegExp(
    r'我是|我在|我住|我有|我养|我学|我读|我通常|我一般|我习惯|我喜欢|我不喜欢|我更喜欢|'
    r'我讨厌|我每(?:天|周|月)|以后|今后|往后|记住|帮我记|请记|'
    r'我的(?:专业|目标|计划|课|老师|室友|生日)|'
    r'\b(?:i am|i live|i usually|i prefer|remember)\b',
    caseSensitive: false,
  );
  static final RegExp _temporaryCue = RegExp(
    r'今天|明天|后天|这次|这回|这一轮|刚刚|刚才|临时|暂时|'
    r'\b(?:today|tomorrow|this time|just now)\b',
    caseSensitive: false,
  );

  AiContextCompaction? compact({
    required AiChatSession session,
    required String personaId,
    required int keepRecent,
  }) {
    final targetCount = session.messages.length - keepRecent;
    if (targetCount <= session.summarizedMessageCount) return null;
    final end = targetCount.clamp(0, session.messages.length);
    final start = session.summarizedMessageCount.clamp(0, end);
    final source = session.messages
        .sublist(start, end)
        .where((message) => !message.isError && !message.containsLocalAnalysis)
        .take(maxSourceMessages)
        .toList();
    if (source.isEmpty) {
      return AiContextCompaction(
        summary: session.contextSummary,
        summarizedMessageCount: end,
        candidates: const [],
      );
    }

    final candidates = <AiMemoryDraft>[];
    final seen = <String>{};
    final summaryLines = <String>[];
    for (final message in source) {
      if (message.role != AiConversationRole.user) continue;
      final text = message.text.trim();
      if (text.isEmpty || isSensitiveMemoryContent(text)) continue;
      final sentences = text
          .split(RegExp(r'[。！？!?\n]'))
          .map((line) => line.trim())
          .where((line) => line.isNotEmpty);
      for (final sentence in sentences) {
        if (sentence.length < 4 || sentence.length > 120) continue;
        if (!_stableCue.hasMatch(sentence)) continue;
        if (_temporaryCue.hasMatch(sentence)) continue;
        final fingerprint = memoryContentFingerprint(sentence);
        if (!seen.add(fingerprint)) continue;
        final category = _categoryFor(sentence);
        summaryLines.add('- [${category.label}] $sentence');
        if (candidates.length < maxCandidates) {
          candidates.add(
            AiMemoryDraft(
              content: sentence,
              category: category,
              sourceSessionId: session.id,
              sourceMessageId: message.id,
              actor: AiMemoryOperationActor.background,
              reason: '上下文压缩前提炼',
              retentionHint: category == AiMemoryCategory.task
                  ? AiMemoryRetention.untilCompleted
                  : AiMemoryRetention.durable,
            ),
          );
        }
        if (summaryLines.length >= 12) break;
      }
      if (summaryLines.length >= 12) break;
    }

    final blocks = <String>[
      if (session.contextSummary.trim().isNotEmpty) session.contextSummary,
      if (summaryLines.isNotEmpty) summaryLines.join('\n'),
    ];
    var summary = blocks.join('\n');
    if (summary.length > maxSummaryChars) {
      summary = summary.substring(summary.length - maxSummaryChars);
      final newline = summary.indexOf('\n');
      if (newline >= 0) summary = summary.substring(newline + 1);
    }
    return AiContextCompaction(
      summary: summary,
      summarizedMessageCount: end,
      candidates: List.unmodifiable(candidates),
    );
  }

  AiMemoryCategory _categoryFor(String sentence) {
    if (RegExp(r'课|学习|考试|专业|成绩|老师|作业|论文|复习').hasMatch(sentence)) {
      return AiMemoryCategory.study;
    }
    if (RegExp(r'任务|约定|计划|截止|完成|提醒|安排').hasMatch(sentence)) {
      return AiMemoryCategory.task;
    }
    if (RegExp(r'助手|回答|称呼|格式|语气|别用|不要用').hasMatch(sentence)) {
      return AiMemoryCategory.assistantHabit;
    }
    if (RegExp(r'我是|我住|我通常|我一般|我习惯|我喜欢|我不喜欢|我更').hasMatch(sentence)) {
      return AiMemoryCategory.profile;
    }
    return AiMemoryCategory.life;
  }
}
