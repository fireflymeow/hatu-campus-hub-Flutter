import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hatucampushub/app/ui_localizations.dart';
import 'package:hatucampushub/data/ai/ai_assistant_models.dart';
import 'package:hatucampushub/data/ai/ai_p0_card_data.dart';
import 'package:hatucampushub/l10n/l10n.dart';
import 'package:hatucampushub/views/ai/ai_p0_cards.dart';
import 'package:prism_ui/prism_ui.dart';

Widget _host(Widget child) => ProviderScope(
  child: ViewScope(
    size: const Size(390, 844),
    isMobile: true,
    child: PrismApp(
      locale: const Locale('zh'),
      localizationsDelegates: const [
        ...AppLocalizations.localizationsDelegates,
        AppUiLocalizations.delegate,
      ],
      supportedLocales: AppLocalizations.supportedLocales,
      home: SingleChildScrollView(child: SizedBox(width: 360, child: child)),
    ),
  ),
);

Map<String, Object?> _course(String id, String name, String start) => {
  'id': id,
  'courseId': 'C-$id',
  'name': name,
  'teacher': '王老师',
  'location': '3-105',
  'dayOfWeek': 5,
  'periods': [1, 2],
  'startTime': start,
  'endTime': '10:05',
  'teachingWeeks': '1-16',
};

Map<String, Object?> _term(String id, String name, String gpa, int count) => {
  'id': id,
  'name': name,
  'status': 'ok',
  'fromCache': false,
  'rows': const <String>[],
  'averageGpa': gpa,
  'totalCount': count,
  'courses': [
    for (var i = 0; i < count; i++)
      {'name': '$name 课程 $i', 'score': '${80 + i}', 'credit': '2'},
  ],
};

void main() {
  final l10n = lookupAppLocalizations(const Locale('zh'));

  testWidgets('限制可见条数的菜单允许混排标签按实际高度布局', (tester) async {
    await tester.pumpWidget(
      _host(
        MediaQuery(
          data: const MediaQueryData(textScaler: TextScaler.linear(1.6)),
          child: PopupMenu(
            maxVisibleItems: 3,
            items: [
              for (var i = 0; i < 12; i++)
                PopupMenuItem(label: '2025-2026 第 ${i + 1} 学期'),
            ],
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.text('2025-2026 第 12 学期'), findsNothing);
    await tester.scrollUntilVisible(
      find.text('2025-2026 第 12 学期'),
      70,
      scrollable: find.descendant(
        of: find.byType(PopupMenu),
        matching: find.byType(Scrollable),
      ),
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('今日课表标出下一节课，点课程打开详情', (tester) async {
    await tester.pumpWidget(
      _host(
        AiP0CardView(
          card: AiHarnessCard(
            cardId: 'tt',
            kind: AiHarnessCardKind.timetable,
            data: {
              'date': '2026-11-27',
              'week': 8,
              'dates': const [],
              'nextCourseId': 'b',
              'courses': [
                _course('a', '软件体系结构', '08:30'),
                _course('b', '编译原理', '10:25'),
              ],
            },
          ),
        ),
      ),
    );
    expect(find.text(l10n.aiButlerTodayCoursesTitle), findsOneWidget);
    expect(find.text(l10n.aiButlerNextBadge), findsOneWidget);
    expect(
      find.text(l10n.aiButlerTimetableSubtitle('2026-11-27', 8)),
      findsOneWidget,
    );

    await tester.tap(find.byKey(const ValueKey('ai_course_b')));
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 60));
    }
    expect(find.text('王老师'), findsWidgets);
    expect(tester.takeException(), isNull);
  });

  testWidgets('下一节课以单卡突出展示', (tester) async {
    await tester.pumpWidget(
      _host(
        AiP0CardView(
          card: AiHarnessCard(
            cardId: 'next',
            kind: AiHarnessCardKind.timetable,
            stale: true,
            data: {
              'date': '2026-11-28',
              'week': 8,
              'nextCourseId': 'a',
              'courses': [_course('a', '软件体系结构', '08:30')],
            },
          ),
        ),
      ),
    );
    expect(find.text(l10n.aiButlerNextCourseTitle), findsOneWidget);
    expect(find.text(l10n.aiButlerCachedPill), findsOneWidget);
    expect(find.text('08:30'), findsOneWidget);
  });

  testWidgets('作业按紧急度提示，临期只染文字与小标签，去提交带回平台与作业 ID', (tester) async {
    final opened = <String>[];
    await tester.pumpWidget(
      _host(
        AiP0CardView(
          onOpenHomeworkTask: (platform, course, task) =>
              opened.add('$platform/$course/$task'),
          card: const AiHarnessCard(
            cardId: 'hw',
            kind: AiHarnessCardKind.homework,
            data: {
              'totalCount': 2,
              'tasks': [
                {
                  'platformId': 'chaoxing',
                  'platformName': '学习通',
                  'courseId': 'c1',
                  'courseName': '高等数学',
                  'taskId': 't1',
                  'title': '第三章习题',
                  'status': 'pending',
                  'deadline': '2026-11-28 23:59',
                  'isDueSoon48h': true,
                },
                {
                  'platformId': 'ityxb',
                  'platformName': '传智',
                  'courseId': 'c2',
                  'courseName': 'Java',
                  'taskId': 't2',
                  'title': '实验报告',
                  'status': 'submitted',
                  'deadline': '2026-12-10 12:00',
                  'isDueSoon48h': false,
                },
              ],
            },
          ),
        ),
      ),
    );
    expect(find.text(l10n.aiButlerHomeworkDueSoon), findsOneWidget);
    expect(find.text(l10n.aiButlerHomeworkSubmitted), findsOneWidget);
    expect(
      find.textContaining(l10n.aiButlerHomeworkSoonSummary(1)),
      findsOneWidget,
    );
    expect(find.byKey(const ValueKey('ai_homework_submit_t2')), findsNothing);
    await tester.tap(find.byKey(const ValueKey('ai_homework_submit_t1')));
    expect(opened, ['chaoxing/c1/t1']);
  });

  testWidgets('成绩卡切换学期后绩点与课程随之变化', (tester) async {
    var card = AiHarnessCard(
      cardId: 'grades',
      kind: AiHarnessCardKind.grades,
      accountScope: 'stu',
      data: {
        'averageGpa': '3.20',
        'semesterFilter': '',
        'totalCount': 7,
        'courses': (_term('all', '全部', '3.20', 7)['courses'])!,
        'semesters': [
          _term('2025-2026-1', '2025-2026 第一学期', '3.00', 3),
          _term('2025-2026-2', '2025-2026 第二学期', '3.40', 4),
        ],
        'allGrades': _term('all', '全部', '3.20', 7),
        'trend': const [
          {'semester': '2025-2026-1', 'gpa': 3.0},
          {'semester': '2025-2026-2', 'gpa': 3.4},
        ],
      },
    );
    late StateSetter update;
    await tester.pumpWidget(
      _host(
        StatefulBuilder(
          builder: (context, setState) {
            update = setState;
            return AiP0CardView(
              card: card,
              onSelectSemester: (semester) =>
                  update(() => card = aiGradeCardForSemester(card, semester)!),
            );
          },
        ),
      ),
    );
    final gpa = find.byKey(const ValueKey('ai_grades_gpa_grades'));
    expect(tester.widget<Text>(gpa).data, '3.20');
    expect(find.text(l10n.aiButlerGpaTrend), findsOneWidget);
    expect(find.text(l10n.aiButlerShowAllGrades(7)), findsOneWidget);

    await tester.tap(find.text(l10n.aiButlerAllSemesters));
    await tester.pumpAndSettle();
    await tester.tap(find.text('2025-2026 第一学期').last);
    await tester.pumpAndSettle();

    expect(tester.widget<Text>(gpa).data, '3.00');
    expect(find.text('2025-2026 第一学期'), findsOneWidget);
    expect(find.text('2025-2026 第一学期 课程 0'), findsOneWidget);
    expect(find.text('全部 课程 0'), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
