import 'package:flutter/foundation.dart';

import 'ai_assistant_models.dart';
import 'ai_memory_engine.dart';

/// 对话纠错计划：命中唯一候选后由调用方按 revision 安全写入。
@immutable
class AiMemoryCorrectionPlan {
  const AiMemoryCorrectionPlan({
    required this.memoryId,
    required this.expectedRevision,
    required this.reason,
    this.updatedContent,
    this.archiveOnly = false,
  });

  final String memoryId;
  final int expectedRevision;
  final String reason;
  final String? updatedContent;
  final bool archiveOnly;
}

/// 从自然语言里识别「不是，是……」「我改到……」「别再用……」等更正意图。
///
/// 只在能唯一定位候选记忆时给出计划；模糊或多候选时返回 null，交给对话模型
/// 通过 `save_user_memory` 的 memory_id 处理，避免误删多条。
class AiMemoryCorrectionDetector {
  const AiMemoryCorrectionDetector();

  static final RegExp _negation = RegExp(
    r'不是\s*([^，,。；;\n]{1,24})\s*[，,；;]?\s*(?:而是|是|应该是|应该是吧?)\s*([^。！？!?，,\n]{1,60})',
  );
  static final RegExp _change = RegExp(
    r'(?:改到|改成|改为|换成|调整到|应该是)\s*([^。！？!?\n]{1,60})',
  );
  static final RegExp _stopUsing = RegExp(r'(?:别再用|不要再用|别再提|不要再提|别再拿|不要再拿)');
  static final RegExp _trailingParticles = RegExp(r'(?:了|啦|吧|呀|哦|噢|呢)+$');

  AiMemoryCorrectionPlan? detect({
    required String text,
    required List<AiMemoryItem> memories,
    required String personaId,
    String context = '',
  }) {
    final trimmed = text.trim();
    if (trimmed.isEmpty || isSensitiveMemoryContent(trimmed)) return null;
    final visible = [
      for (final item in memories)
        if (item.status == AiMemoryStatus.active &&
            item.enabled &&
            item.isVisibleTo(personaId) &&
            !isSensitiveMemoryContent(item.content))
          item,
    ];
    if (visible.isEmpty) return null;

    final negation = _negation.firstMatch(trimmed);
    if (negation != null) {
      final wrong = negation.group(1)!.trim();
      final right = _clean(negation.group(2)!);
      if (wrong.isEmpty || right.isEmpty) return null;
      final candidates = [
        for (final item in visible)
          if (item.content.contains(wrong)) item,
      ];
      if (candidates.length != 1) return null;
      final target = candidates.single;
      final updated = target.content.replaceFirst(wrong, right);
      if (updated.trim() == target.content.trim()) return null;
      return AiMemoryCorrectionPlan(
        memoryId: target.id,
        expectedRevision: target.revision,
        updatedContent: updated,
        reason: '用户纠正：$wrong → $right',
      );
    }

    if (_stopUsing.hasMatch(trimmed)) {
      final topic = trimmed
          .replaceFirst(_stopUsing, '')
          .replaceAll(RegExp(r'[，,。；;！!？?\s]'), ' ')
          .trim();
      final preferred = [
        for (final item in visible)
          if (item.category == AiMemoryCategory.profile ||
              item.category == AiMemoryCategory.assistantHabit)
            item,
      ];
      final candidates = preferred.length == 1
          ? preferred
          : [
              for (final item in preferred)
                if (topic.isNotEmpty &&
                    memorySimilarity(topic, item.content) >= 0.2)
                  item,
            ];
      if (candidates.length != 1) return null;
      return AiMemoryCorrectionPlan(
        memoryId: candidates.single.id,
        expectedRevision: candidates.single.revision,
        archiveOnly: true,
        reason: '用户要求不再沿用旧偏好',
      );
    }

    final change = _change.firstMatch(trimmed);
    if (change != null) {
      final right = _clean(change.group(1)!);
      if (right.isEmpty || right.length > 24) return null;
      final topic = [
        trimmed.replaceFirst(change.group(0)!, '').trim(),
        context.trim(),
      ].where((part) => part.isNotEmpty).join(' ');
      final scored = [
        for (final item in visible)
          (item: item, score: memorySimilarity(topic, item.content)),
      ]..sort((a, b) => b.score.compareTo(a.score));
      if (scored.isEmpty || scored.first.score < 0.3) return null;
      if (scored.length > 1 && scored[0].score - scored[1].score < 0.1) {
        return null;
      }
      final target = scored.first.item;
      final updated = _replaceTimeLikeSegment(target.content, right);
      if (updated == null || updated.trim() == target.content.trim()) {
        return null;
      }
      return AiMemoryCorrectionPlan(
        memoryId: target.id,
        expectedRevision: target.revision,
        updatedContent: updated,
        reason: '用户更新说法：$right',
      );
    }
    return null;
  }

  static final RegExp _timeLike = RegExp(
    r'(?:周[一二三四五六日天]|星期[一二三四五六日天]|每(?:天|周|月)|'
    r'上午|下午|晚上|早上|中午|凌晨|深夜|'
    r'\d{1,2}\s*[:：]\s*\d{2}|\d{1,2}\s*点(?:半|\d{1,2}分)?)',
  );

  /// 用最新说法替换旧内容中的时间/星期片段；找不到时替换最后一个逗号分句。
  String? _replaceTimeLikeSegment(String content, String replacement) {
    final match = _timeLike.firstMatch(content);
    if (match != null) {
      return content.replaceRange(match.start, match.end, replacement);
    }
    final index = content.lastIndexOf(RegExp(r'[，,；;]'));
    if (index < 0) return null;
    return '${content.substring(0, index)}，$replacement';
  }

  String _clean(String raw) =>
      raw.trim().replaceAll(_trailingParticles, '').trim();
}
