import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hatucampushub/app/ui_localizations.dart';
import 'package:hatucampushub/data/app/app_controller.dart';
import 'package:hatucampushub/data/app/app_providers.dart';
import 'package:hatucampushub/data/app/app_state.dart';
import 'package:hatucampushub/data/core/feature_cache.dart';
import 'package:hatucampushub/data/core/feature_response.dart';
import 'package:hatucampushub/l10n/l10n.dart';
import 'package:hatucampushub/views/features/announcement_view.dart';
import 'package:hatucampushub/views/features/cultivate_plan_view.dart';
import 'package:hatucampushub/views/features/grade_ranking_view.dart';
import 'package:hatucampushub/views/features/level_exam_view.dart';
import 'package:hatucampushub/views/features/status_alerts_view.dart';
import 'package:prism_ui/prism_ui.dart';

class _RecordingAppController implements AppController {
  final requestedPaths = <String>[];
  final _changes = StreamController<AppState>.broadcast();

  @override
  AppState state = const AppState(
    restoring: false,
    authenticated: true,
    account: 'TEST-STU-0001',
  );

  @override
  Stream<AppState> get changes => _changes.stream;

  @override
  int get featureGeneration => 1;

  @override
  bool get accountTransitioning => false;

  @override
  Future<FeatureResponse?> cachedFeature(
    String path,
    Map<String, String> params, {
    required ValidateFeature validate,
  }) async => null;

  @override
  Future<FeatureResponse> requestFeature(
    String path,
    Map<String, String> params, {
    required ValidateFeature validate,
    bool allowFallback = true,
    CancelToken? cancelToken,
  }) async {
    requestedPaths.add(path);
    final body = switch (path) {
      '/msgCenter' => <String, Object?>{
        'code': '1',
        'Msg': 'success',
        'gglyNbData': 0,
        'data': [
          {'unReadNum': '0', 'readNum': '0'},
        ],
      },
      _ => <String, Object?>{
        'code': '1',
        'Msg': 'success',
        'data': <Object?>[],
      },
    };
    validate(body);
    return FeatureResponse(body);
  }

  Future<void> close() => _changes.close();

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 6; i++) {
    await tester.pump(const Duration(milliseconds: 50));
  }
}

Future<_RecordingAppController> _pumpFeaturePage(
  WidgetTester tester,
  Widget page,
) async {
  tester.view.physicalSize = const Size(390, 844);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);

  final app = _RecordingAppController();
  addTearDown(() async {
    await tester.pumpWidget(const SizedBox.shrink());
    await app.close();
  });

  await tester.pumpWidget(
    ProviderScope(
      overrides: [appControllerProvider.overrideWith((_) async => app)],
      child: PrismApp(
        locale: const Locale('zh'),
        supportedLocales: AppLocalizations.supportedLocales,
        localizationsDelegates: const [
          AppLocalizations.delegate,
          AppUiLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
        ],
        builder: (context, child) {
          final size = MediaQuery.sizeOf(context);
          return ViewScope(
            size: size,
            isMobile: size.width < 600,
            child: child!,
          );
        },
        home: page,
      ),
    ),
  );
  await _settle(tester);
  return app;
}

void main() {
  final l10n = lookupAppLocalizations(const Locale('zh'));

  testWidgets('教务公告页按需加载：首屏不请求 /msgCenter 与 /sys/getYfggck，切到消息汇总才请求', (
    tester,
  ) async {
    final app = await _pumpFeaturePage(tester, const AnnouncementView());
    expect(app.requestedPaths, contains('/sys/getYfgggd'));
    expect(app.requestedPaths, isNot(contains('/msgCenter')));
    expect(app.requestedPaths, isNot(contains('/sys/getYfggck')));

    await tester.tap(find.text(l10n.announcementTabSummary));
    await _settle(tester);
    expect(app.requestedPaths, contains('/msgCenter'));
    expect(app.requestedPaths, isNot(contains('/sys/getYfggck')));
  });

  testWidgets('预警与异动页按需加载：首屏不请求 /student/statueAlienation，切页才请求', (
    tester,
  ) async {
    final app = await _pumpFeaturePage(tester, const StatusAlertsView());
    expect(app.requestedPaths, contains('/student/statueWaring'));
    expect(app.requestedPaths, isNot(contains('/student/statueAlienation')));

    await tester.tap(find.text(l10n.statusAlertsAlienationsTab));
    await _settle(tester);
    expect(app.requestedPaths, contains('/student/statueAlienation'));
  });

  testWidgets('培养方案页按需加载：首屏不请求 /student/targetAndExplain，切页才请求', (
    tester,
  ) async {
    final app = await _pumpFeaturePage(tester, const CultivatePlanView());
    expect(app.requestedPaths, contains('/student/guidanceTeaching'));
    expect(app.requestedPaths, isNot(contains('/student/targetAndExplain')));

    await tester.tap(find.text(l10n.cultivateOverviewTab));
    await _settle(tester);
    expect(app.requestedPaths, contains('/student/targetAndExplain'));
  });

  testWidgets('成绩排名页按需加载：首屏不请求 /student/additionalPoints，切页才请求', (
    tester,
  ) async {
    final app = await _pumpFeaturePage(tester, const GradeRankingView());
    expect(app.requestedPaths, contains('/student/ScoreRanking'));
    expect(app.requestedPaths, isNot(contains('/student/additionalPoints')));

    await tester.tap(find.text(l10n.gradeRankingPointsTab));
    await _settle(tester);
    expect(app.requestedPaths, contains('/student/additionalPoints'));
  });

  testWidgets('等级考试页按需加载：首屏不请求 /student/myExamination，切页才请求', (tester) async {
    final app = await _pumpFeaturePage(tester, const LevelExamView());
    expect(app.requestedPaths, contains('/student/socialTestScores'));
    expect(app.requestedPaths, isNot(contains('/student/myExamination')));

    await tester.tap(find.text(l10n.levelExamAppsTab));
    await _settle(tester);
    expect(app.requestedPaths, contains('/student/myExamination'));
  });
}
