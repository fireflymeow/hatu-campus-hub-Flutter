import 'package:flutter_test/flutter_test.dart';
import 'package:hatucampushub/data/ai/ai_assistant_models.dart';
import 'package:hatucampushub/data/ai/ai_client.dart';
import 'package:hatucampushub/data/ai/ai_conversation_models.dart';
import 'package:hatucampushub/data/ai/ai_models.dart';
import 'package:hatucampushub/data/ai/ai_p0_card_data.dart';
import 'package:hatucampushub/data/ai/ai_reply_blocks.dart';

void main() {
  test('同一回复合并 Markdown 与思考增量，按 ID 替换预制卡片', () {
    final blocks = AiReplyBlocks()
      ..add(const AiThinkingBlock('thinking', '计划'))
      ..add(const AiMarkdownBlock('text', '第一句'))
      ..add(const AiThinkingBlock('thinking', '完成'))
      ..add(const AiMarkdownBlock('text', '第二句'))
      ..add(
        AiPresetCardBlock(
          const AiHarnessCard(cardId: 'card', kind: AiHarnessCardKind.grades),
        ),
      )
      ..add(
        AiPresetCardBlock(
          const AiHarnessCard(
            cardId: 'card',
            kind: AiHarnessCardKind.grades,
            rows: ['3.9'],
          ),
        ),
      );
    expect(blocks.blocks, hasLength(3));
    expect((blocks.blocks[0] as AiThinkingBlock).text, '计划完成');
    expect((blocks.blocks[1] as AiMarkdownBlock).text, '第一句第二句');
    expect(
      ((blocks.blocks[2] as AiPresetCardBlock).card as AiHarnessCard).rows,
      ['3.9'],
    );
  });

  testWidgets('节流按渲染耗时加倍，连续增量合并，最长两秒', (tester) async {
    var latest = '';
    final frames = <String>[];
    final throttle = AiMarkdownThrottle(publish: () => frames.add(latest));
    addTearDown(throttle.dispose);
    latest = '一';
    throttle.request();
    throttle.recordRenderTime(const Duration(seconds: 3));
    latest += '二';
    throttle.request();
    latest += '三';
    throttle.request();
    await tester.pump(const Duration(seconds: 1));
    expect(frames, ['一']);
    await tester.pump(const Duration(seconds: 1));
    expect(frames, ['一', '一二三']);
    throttle.recordRenderTime(const Duration(milliseconds: 120));
    latest += '四';
    throttle.request();
    await tester.pump(const Duration(milliseconds: 160));
    expect(frames, hasLength(2));
    await tester.pump(const Duration(milliseconds: 80));
    expect(frames.last, '一二三四');
  });

  test('型号能力持久化，供应商明确拒绝工具时可降级', () {
    const model = AiModelConfig(
      id: 'text',
      displayName: 'Text',
      providerId: 'vendor',
      supportsTools: false,
    );
    expect(AiModelConfig.fromJson(model.toJson()), model);
    expect(aiToolCapabilityRejected(400, 'Tools are not supported'), isTrue);
    expect(aiToolCapabilityRejected(401, 'Tools are not supported'), isFalse);
    expect(aiToolCapabilityRejected(400, 'Invalid tool name'), isFalse);
  });

  test('学校墙钟读取下一节课，忽略非法时间', () {
    final now = DateTime.utc(2026, 12, 2, 1, 15);
    final courses = [
      <String, Object?>{'id': 'invalid', 'startTime': '09:70'},
      <String, Object?>{'id': 'past', 'startTime': '09:00'},
      <String, Object?>{'id': 'late', 'startTime': '13:00'},
      <String, Object?>{'id': 'next', 'startTime': '09:20'},
    ];
    expect(aiNextCourseId(courses, now), 'next');
    expect(aiNextCourseId(courses, now, futureDay: true), 'past');
    expect(
      aiP0ListCardData(AiHarnessCardKind.timetable, {'courses': courses}),
      isNull,
    );
  });

  test('成绩选择随会话往返，损坏数据仍保留行文本', () {
    const card = AiHarnessCard(
      cardId: 'grades',
      kind: AiHarnessCardKind.grades,
      rows: ['数学'],
      data: {
        'semesterFilter': '2025-2026-1',
        'semesters': [
          {
            'id': '2025-2026-1',
            'name': '第一学期',
            'rows': ['数学'],
          },
        ],
        'courses': [
          {'name': '数学'},
        ],
      },
    );
    expect(aiGradeSemesterAllowed(card, '2025-2026-1'), isTrue);
    expect(aiGradeSemesterAllowed(card, '2025-2026-2'), isFalse);
    final message = AiChatTurnMessage(
      id: 'a',
      role: AiConversationRole.assistant,
      createdAt: 1,
      cards: [card],
    ).copyWith(gradeSelections: {'grades': '2025-2026-1'});
    final restored = AiChatTurnMessage.fromJson(message.toJson());
    expect((restored.cards.single as AiHarnessCard).data, card.data);
    expect(restored.gradeSelections, message.gradeSelections);
    expect(aiGradeSelectionContext([restored]), '2025-2026-1');
    final broken = AiHarnessCard.fromJson({
      ...card.toJson(),
      'data': {...card.data, 'totalCount': 'broken'},
    });
    expect(broken.rows, card.rows);
    expect(broken.data, isEmpty);
    expect(
      sanitizeAiGradeSemester(' 20\n25\r-\u20282026-1\u007f '),
      '2025-2026-1',
    );
    expect(sanitizeAiGradeSemester('x' * 70), 'x' * 64);
    expect(
      aiGradeSelectionContext([
        message.copyWith(gradeSelectionRevision: 2),
        restored.copyWith(
          gradeSelectionRevision: 1,
          gradeSelections: {'other': '2025-2026-2'},
        ),
      ]),
      '2025-2026-1',
    );
  });
}
