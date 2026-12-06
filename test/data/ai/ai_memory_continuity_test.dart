import 'package:flutter_test/flutter_test.dart';
import 'package:hatucampushub/data/ai/ai_assistant_models.dart';
import 'package:hatucampushub/data/ai/ai_conversation_models.dart';
import 'package:hatucampushub/data/ai/ai_memory_compactor.dart';
import 'package:hatucampushub/data/ai/ai_memory_correction.dart';

const _persona = 'owner';

AiMemoryItem _item(
  String id,
  String content, {
  AiMemoryCategory category = AiMemoryCategory.life,
  String owner = _persona,
  bool enabled = true,
  AiMemoryStatus status = AiMemoryStatus.active,
  List<String> shared = const [],
}) => AiMemoryItem(
  id: id,
  content: content,
  category: category,
  createdAt: 1,
  updatedAt: 1,
  ownerPersonaId: owner,
  enabled: enabled,
  status: status,
  sharedPersonaIds: shared,
);

void main() {
  const detector = AiMemoryCorrectionDetector();

  group('对话纠错识别', () {
    test('「不是X，是Y」唯一定位旧条目并原位替换', () {
      final plan = detector.detect(
        text: '不是周三，是周四，我记错了',
        memories: [_item('a', '我周三下午有实验课'), _item('b', '我喜欢在图书馆自习')],
        personaId: _persona,
      );
      expect(plan, isNotNull);
      expect(plan!.memoryId, 'a');
      expect(plan.updatedContent, '我周四下午有实验课');
      expect(plan.archiveOnly, isFalse);
    });

    test('多候选时拒绝猜测，避免误删多条', () {
      final plan = detector.detect(
        text: '不是周三，是周四',
        memories: [_item('a', '我周三下午有实验课'), _item('b', '我周三晚上有班会')],
        personaId: _persona,
      );
      expect(plan, isNull);
    });

    test('「改到周二」按主题相似度替换时间片段', () {
      final plan = detector.detect(
        text: '我改到周二了',
        context: '实验课安排',
        memories: [_item('a', '我周三下午有实验课'), _item('b', '我喜欢在图书馆自习')],
        personaId: _persona,
      );
      expect(plan, isNotNull);
      expect(plan!.memoryId, 'a');
      expect(plan.updatedContent, '我周二下午有实验课');
    });

    test('「别再用以前的偏好」只归档画像/助手习惯条目', () {
      final plan = detector.detect(
        text: '别再用以前的偏好回复我',
        memories: [
          _item('a', '喜欢用表格回复', category: AiMemoryCategory.assistantHabit),
          _item('b', '我周三有实验课', category: AiMemoryCategory.study),
        ],
        personaId: _persona,
      );
      expect(plan, isNotNull);
      expect(plan!.memoryId, 'a');
      expect(plan.archiveOnly, isTrue);
    });

    test('不可见、禁用、归档与敏感内容不参与纠错', () {
      expect(
        detector.detect(
          text: '不是周三，是周四',
          memories: [
            _item('a', '我周三下午有实验课', owner: 'other'),
            _item('b', '我周三晚上有班会', enabled: false),
            _item('c', '我周三中午有值班', status: AiMemoryStatus.archived),
          ],
          personaId: _persona,
        ),
        isNull,
      );
      expect(
        detector.detect(
          text: '不是 123456，是 654321',
          memories: [_item('a', '我的密码是 123456')],
          personaId: _persona,
        ),
        isNull,
      );
    });
  });

  group('上下文压缩前提炼', () {
    const compactor = AiContextCompactor(maxCandidates: 3);

    AiChatTurnMessage message(
      String id,
      String text, {
      AiConversationRole role = AiConversationRole.user,
    }) => AiChatTurnMessage(id: id, role: role, text: text, createdAt: 1);

    test('只保留用户稳定表述，忽略一次性、助手与工具内容', () {
      final session = AiChatSession(
        id: 's1',
        title: '会话',
        personaId: _persona,
        createdAt: 1,
        updatedAt: 1,
        messages: [
          message('m1', '我习惯晚上去图书馆三楼自习'),
          message('m2', '今天好累，不想学习'),
          message('m3', '我的密码是 abc123'),
          message('m4', '已为你查询课表', role: AiConversationRole.assistant),
          message('m5', '我每周三下午有实验课'),
          for (var i = 6; i <= 30; i++) message('m$i', '普通对话 $i'),
        ],
      );
      final result = compactor.compact(
        session: session,
        personaId: _persona,
        keepRecent: 24,
      );
      expect(result, isNotNull);
      expect(result!.summarizedMessageCount, 6);
      expect(
        result.candidates.map((draft) => draft.content),
        containsAll(['我习惯晚上去图书馆三楼自习', '我每周三下午有实验课']),
      );
      expect(
        result.candidates.any((draft) => draft.content.contains('今天好累')),
        isFalse,
      );
      expect(
        result.candidates.any((draft) => draft.content.contains('密码')),
        isFalse,
      );
      expect(result.summary, contains('图书馆三楼'));
      expect(result.summary, isNot(contains('abc123')));
      expect(result.candidates.length, lessThanOrEqualTo(3));
    });

    test('已折叠消息不重复提炼，摘要持续累积且长度有界', () {
      final session = AiChatSession(
        id: 's2',
        title: '会话',
        personaId: _persona,
        createdAt: 1,
        updatedAt: 1,
        contextSummary: '- [生活] 旧摘要内容',
        summarizedMessageCount: 4,
        messages: [
          for (var i = 1; i <= 40; i++) message('m$i', '我习惯每天学习 $i 小时'),
        ],
      );
      final result = compactor.compact(
        session: session,
        personaId: _persona,
        keepRecent: 24,
      );
      expect(result, isNotNull);
      expect(result!.summarizedMessageCount, 16);
      expect(result.summary, contains('旧摘要内容'));
      expect(result.summary.length, lessThanOrEqualTo(900));
    });

    test('没有新消息离开上下文时不产生压缩结果', () {
      final session = AiChatSession(
        id: 's3',
        title: '会话',
        personaId: _persona,
        createdAt: 1,
        updatedAt: 1,
        messages: [message('m1', '我习惯早上跑步')],
      );
      expect(
        compactor.compact(
          session: session,
          personaId: _persona,
          keepRecent: 24,
        ),
        isNull,
      );
    });
  });
}
