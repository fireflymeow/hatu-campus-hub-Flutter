import 'package:flutter_test/flutter_test.dart';
import 'package:hatucampushub/data/schedule/schedule_models.dart';
import 'package:hatucampushub/data/schedule/schedule_quick_parser.dart';

void main() {
  // 上海时间 2026-09-28 周一 10:00 (02:00 UTC)
  final now = DateTime.utc(2026, 9, 28, 2, 0);

  test('相对日期与待定收集箱识别', () {
    expect(
      parseQuickScheduleInput('今天交物理实验报告', now: now).when,
      ScheduleOnDay(DateTime.utc(2026, 9, 28)),
    );
    expect(
      parseQuickScheduleInput('今日复习', now: now).when,
      ScheduleOnDay(DateTime.utc(2026, 9, 28)),
    );
    expect(
      parseQuickScheduleInput('明天交英语作文', now: now).when,
      ScheduleOnDay(DateTime.utc(2026, 9, 29)),
    );
    expect(
      parseQuickScheduleInput('后天去图书馆', now: now).when,
      ScheduleOnDay(DateTime.utc(2026, 9, 30)),
    );
    expect(
      parseQuickScheduleInput('大后天答疑', now: now).when,
      ScheduleOnDay(DateTime.utc(2026, 10, 1)),
    );
    for (final text in ['待定 整理错题本', '未安排 买耳机', '收集箱 读完这章']) {
      final draft = parseQuickScheduleInput(text, now: now);
      expect(draft.when, const ScheduleUnscheduled());
      expect(draft.title, isNot(contains('待定')));
      expect(draft.title, isNot(contains('未安排')));
      expect(draft.title, isNot(contains('收集箱')));
    }
  });

  test('周几、绝对日期与中文月日识别', () {
    expect(
      parseQuickScheduleInput('周五交作业', now: now).when,
      ScheduleOnDay(DateTime.utc(2026, 10, 2)),
    );
    expect(
      parseQuickScheduleInput('下周三开组会', now: now).when,
      ScheduleOnDay(DateTime.utc(2026, 10, 7)),
    );
    expect(
      parseQuickScheduleInput('下星期日休息', now: now).when,
      ScheduleOnDay(DateTime.utc(2026, 10, 11)),
    );
    expect(
      parseQuickScheduleInput('本周二测验', now: now).when,
      ScheduleOnDay(DateTime.utc(2026, 9, 29)),
    );
    expect(
      parseQuickScheduleInput('2026-10-15 14:30 开班会', now: now).when,
      ScheduleOnDay(DateTime.utc(2026, 10, 15), time: '14:30'),
    );
    expect(
      parseQuickScheduleInput('2026/11/02 体检', now: now).when,
      ScheduleOnDay(DateTime.utc(2026, 11, 2)),
    );
    expect(
      parseQuickScheduleInput('10月18号 校运会', now: now).when,
      ScheduleOnDay(DateTime.utc(2026, 10, 18)),
    );
  });

  test('时刻识别含中文数字、上下午折算与默认时段', () {
    expect(
      parseQuickScheduleInput('明天下午三点半交实验报告', now: now).when,
      ScheduleOnDay(DateTime.utc(2026, 9, 29), time: '15:30'),
    );
    expect(
      parseQuickScheduleInput('晚上十一点十五分熄灯', now: now).when,
      ScheduleOnDay(DateTime.utc(2026, 9, 28), time: '23:15'),
    );
    expect(
      parseQuickScheduleInput('今天中午12点吃饭', now: now).when,
      ScheduleOnDay(DateTime.utc(2026, 9, 28), time: '12:00'),
    );
    expect(
      parseQuickScheduleInput('明天凌晨12点30分抢票', now: now).when,
      ScheduleOnDay(DateTime.utc(2026, 9, 29), time: '00:30'),
    );
    expect(
      parseQuickScheduleInput('明早8点起床', now: now).when,
      ScheduleOnDay(DateTime.utc(2026, 9, 29), time: '08:00'),
    );
    expect(
      parseQuickScheduleInput('今晚9点跑步', now: now).when,
      ScheduleOnDay(DateTime.utc(2026, 9, 28), time: '21:00'),
    );
    // 仅时段无具体数字：明早 -> 08:00，今晚 -> 19:00
    expect(
      parseQuickScheduleInput('明早去自习', now: now).when,
      ScheduleOnDay(DateTime.utc(2026, 9, 29), time: '08:00'),
    );
    expect(
      parseQuickScheduleInput('今晚复习线代', now: now).when,
      ScheduleOnDay(DateTime.utc(2026, 9, 28), time: '19:00'),
    );
  });

  test('非时间数字表达与越界时刻不误触发', () {
    final idea = parseQuickScheduleInput('有一点想法要记录', now: now);
    expect(idea.when, isNull);
    expect(idea.title, '有一点想法要记录');

    final score = parseQuickScheduleInput('拿100点积分', now: now);
    expect(score.when, isNull);

    final invalidClock = parseQuickScheduleInput('25:99 异常时间', now: now);
    expect(invalidClock.when, isNull);
  });

  test('标签、课程最长匹配、象限与标题剥离', () {
    final draft = parseQuickScheduleInput(
      '!! 明天下午2点 @高数 #社团 排练节目',
      now: now,
      courseNames: const ['高数', '高等数学'],
      categories: const ['社团'],
    );
    expect(draft.quadrant, Quadrant.importantUrgent);
    expect(draft.category, '社团');
    expect(draft.courseName, '高数');
    expect(draft.when, ScheduleOnDay(DateTime.utc(2026, 9, 29), time: '14:00'));
    expect(draft.title, '排练节目');

    final inlineCourse = parseQuickScheduleInput(
      '后天高等数学导论期末考试 !重要',
      now: now,
      courseNames: const ['高等数学', '高等数学导论'],
    );
    expect(inlineCourse.courseName, '高等数学导论');
    expect(inlineCourse.category, '考试');
    expect(inlineCourse.quadrant, Quadrant.important);
    expect(inlineCourse.title, '高等数学导论期末考试');

    final urgent = parseQuickScheduleInput('!紧急 交材料', now: now);
    expect(urgent.quadrant, Quadrant.urgent);
    final neither = parseQuickScheduleInput('！不重要 买零食 #生活', now: now);
    expect(neither.quadrant, Quadrant.neither);
    expect(neither.category, '生活');

    // 未预设的自定义标签同样识别为分类并剥离出标题
    final customTag = parseQuickScheduleInput(
      '明天 09:00 图书馆复习概率论 #学习 !重要',
      now: now,
    );
    expect(customTag.category, '学习');
    expect(customTag.quadrant, Quadrant.important);
    expect(
      customTag.when,
      ScheduleOnDay(DateTime.utc(2026, 9, 29), time: '09:00'),
    );
    expect(customTag.title, '图书馆复习概率论');

    // 全句皆为时间 token 时回退原句
    final fallback = parseQuickScheduleInput('明天 15:00', now: now);
    expect(fallback.title, '明天 15:00');
  });

  test('通知转日程优先提取正文线索窗并支持无日期回退待定', () {
    final bodyMatched = extractNoticeScheduleDraft(
      title: '关于2026年秋季四级报名的通知',
      plainBody: '请各位同学于2026年10月15日17:00前登录系统完成缴费。',
      now: now,
    );
    expect(
      bodyMatched.when,
      ScheduleOnDay(DateTime.utc(2026, 10, 15), time: '17:00'),
    );
    expect(bodyMatched.category, '考试');
    expect(bodyMatched.title, '关于2026年秋季四级报名的通知');
    expect(bodyMatched.note, contains('完成缴费'));

    final titleFallback = extractNoticeScheduleDraft(
      title: '10月20日图书馆讲座通知',
      plainBody: '欢迎全校师生参加，无需提前报名。',
      now: now,
    );
    expect(titleFallback.when, ScheduleOnDay(DateTime.utc(2026, 10, 20)));

    final longTitle = '通' * 80;
    final longBody = '摘' * 240;
    final noDate = extractNoticeScheduleDraft(
      title: longTitle,
      plainBody: longBody,
      now: now,
    );
    expect(noDate.when, const ScheduleUnscheduled());
    expect(noDate.title.length, 60);
    expect(noDate.note.length, 200);
  });
}
