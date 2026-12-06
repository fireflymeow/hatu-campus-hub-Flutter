import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hatucampushub/app/ui_localizations.dart';
import 'package:hatucampushub/data/ai/ai_assistant_controller.dart';
import 'package:hatucampushub/data/ai/ai_assistant_models.dart';
import 'package:hatucampushub/data/ai/ai_memory_recall.dart';
import 'package:hatucampushub/data/ai/ai_models.dart';
import 'package:hatucampushub/data/ai/ai_providers.dart';
import 'package:hatucampushub/l10n/l10n.dart';
import 'package:hatucampushub/views/ai/ai_persona_memory_sheet.dart';
import 'package:prism_ui/prism_ui.dart';

const _ownerId = 'study';

const _owner = AiPersona(
  id: _ownerId,
  name: '学习助手',
  tagline: '',
  greeting: '',
  systemPrompt: '# 学习',
  avatar: 'book',
);

const _shared = AiMemoryItem(
  id: 'shared',
  content: '共享的学习偏好',
  category: AiMemoryCategory.study,
  createdAt: 0,
  ownerPersonaId: _ownerId,
  sharedPersonaIds: [AiPersona.defaultPersonaId],
);

const _private = AiMemoryItem(
  id: 'private',
  content: '未共享的学习偏好',
  category: AiMemoryCategory.study,
  createdAt: 0,
  ownerPersonaId: _ownerId,
);

class _TestAssistant extends AiAssistantController {
  @override
  Future<AiAssistantState> build() async => AiAssistantState(
    personas: [AiPersona.defaultPersona, _owner],
    selectedPersonaId: AiPersona.defaultPersonaId,
    memories: const [_shared, _private],
    sessions: const [],
    currentSession: AiChatSession(
      id: 'current',
      title: '',
      personaId: AiPersona.defaultPersonaId,
      createdAt: 0,
      updatedAt: 0,
    ),
  );

  @override
  Future<void> selectPersona(String id) async {
    state = AsyncData(state.requireValue.copyWith(selectedPersonaId: id));
  }

  @override
  Future<AiAssistantBackupSettings> readBackupSettings() async =>
      const AiAssistantBackupSettings();

  @override
  Future<List<AiAssistantBackup>> readBackups() async => const [];
}

class _TestSettings extends AiSettingsNotifier {
  @override
  Future<AiSettingsState> build() async => const AiSettingsState();
}

const _activeTask = AiMemoryItem(
  id: 'task-active',
  content: '准备数据结构实验报告',
  category: AiMemoryCategory.task,
  createdAt: 0,
  ownerPersonaId: AiPersona.defaultPersonaId,
  automaticCore: true,
);

const _archivedStudy = AiMemoryItem(
  id: 'study-archived',
  content: '上学期的高数复习笔记',
  category: AiMemoryCategory.study,
  createdAt: 0,
  ownerPersonaId: AiPersona.defaultPersonaId,
  status: AiMemoryStatus.archived,
);

const _profileShared = AiMemoryItem(
  id: 'profile-shared',
  content: '我是软件工程专业的学生',
  category: AiMemoryCategory.profile,
  createdAt: 0,
  ownerPersonaId: AiPersona.defaultPersonaId,
  automaticCore: true,
);

class _FilterAssistant extends AiAssistantController {
  @override
  Future<AiAssistantState> build() async => AiAssistantState(
    personas: [AiPersona.defaultPersona],
    selectedPersonaId: AiPersona.defaultPersonaId,
    memories: const [_activeTask, _archivedStudy, _profileShared],
    memoryData: AiMemoryData(
      memories: const [_activeTask, _archivedStudy, _profileShared],
      revisions: const [],
      operations: const [
        AiMemoryOperation(
          id: 'op-1',
          kind: AiMemoryOperationKind.curation,
          actor: AiMemoryOperationActor.background,
          memoryIds: ['task-active'],
          result: 'applied',
          createdAt: 1700000000000,
          reason: '自动整理',
        ),
      ],
      lastCurationAt: 1700000000000,
    ),
    lastRecall: const AiMemoryRecallStatus(
      at: 1700000000000,
      usedSemantic: false,
      degradation: AiMemoryRecallDegradation.noEmbeddingRoute,
      hitCount: 2,
    ),
    sessions: const [],
    currentSession: AiChatSession(
      id: 'current',
      title: '',
      personaId: AiPersona.defaultPersonaId,
      createdAt: 0,
      updatedAt: 0,
    ),
  );
}

void main() {
  testWidgets('共享对象只能查看，切换到拥有者后才出现编辑与清空入口', (tester) async {
    tester.view.physicalSize = const Size(390, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    const openKey = ValueKey('open_persona_memory_sheet');
    final l10n = lookupAppLocalizations(const Locale('zh'));
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          aiAssistantControllerProvider.overrideWith(_TestAssistant.new),
          aiSettingsProvider.overrideWith(_TestSettings.new),
        ],
        child: PrismApp(
          locale: const Locale('zh'),
          supportedLocales: AppLocalizations.supportedLocales,
          localizationsDelegates: const [
            AppLocalizations.delegate,
            AppUiLocalizations.delegate,
          ],
          builder: (context, child) => ViewScope(
            size: MediaQuery.sizeOf(context),
            isMobile: true,
            child: child!,
          ),
          onGenerateRoute: (settings) => HomeRoute(
            settings: settings,
            builder: (context) => Center(
              child: TextButton(
                key: openKey,
                onPressed: () => unawaited(showAiPersonaMemorySheet(context)),
                child: Text(l10n.aiHubCapPersonaMemoryTitle),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(openKey));
    await tester.pumpAndSettle();
    await tester.tap(find.text(l10n.aiHubSheetMemoryTab));
    await tester.pumpAndSettle();

    const menuKey = ValueKey('ai_memory_menu_shared');
    expect(find.text(_shared.content), findsOneWidget);
    expect(find.text(l10n.aiHubMemoryOwnerBadge(_owner.name)), findsOneWidget);
    expect(find.text(_private.content), findsNothing);
    expect(find.byKey(menuKey), findsNothing);
    expect(find.byTooltip(l10n.aiHubMemoryClearAllButton), findsNothing);

    await tester.tap(find.text(l10n.aiHubSheetPersonaTab));
    await tester.pumpAndSettle();
    await tester.tap(find.text(_owner.name));
    await tester.pumpAndSettle();
    await tester.tap(find.text(l10n.aiHubSheetMemoryTab));
    await tester.pumpAndSettle();

    expect(find.text(_private.content), findsOneWidget);
    expect(find.byKey(menuKey), findsOneWidget);
    expect(find.byTooltip(l10n.aiHubMemoryClearAllButton), findsOneWidget);
    expect(find.text(l10n.aiHubMemoryBudgetTitle), findsOneWidget);
    expect(find.text(l10n.aiHubMemorySemanticTitle), findsOneWidget);

    await tester.tap(find.byTooltip(l10n.aiHubBackupTitle));
    await tester.pumpAndSettle();
    expect(find.text(l10n.aiHubBackupExportAction), findsOneWidget);
    expect(find.text(l10n.aiHubBackupImportAction), findsOneWidget);
    expect(find.text(l10n.aiHubBackupExportSubtitle), findsOneWidget);
    await tester.tap(find.text(l10n.aiHubBackupExportAction));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('ai_backup_password')), findsOneWidget);
    expect(
      find.byKey(const ValueKey('ai_backup_password_confirm')),
      findsOneWidget,
    );
    await tester.tap(find.text(l10n.uiCancel));
    await tester.pumpAndSettle();
    await tester.pump(const Duration(seconds: 3));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets('记忆页支持分类筛选、状态切换、搜索与整理记录入口', (tester) async {
    tester.view.physicalSize = const Size(390, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    const openKey = ValueKey('open_persona_memory_sheet_filter');
    final l10n = lookupAppLocalizations(const Locale('zh'));
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          aiAssistantControllerProvider.overrideWith(_FilterAssistant.new),
          aiSettingsProvider.overrideWith(_TestSettings.new),
        ],
        child: PrismApp(
          locale: const Locale('zh'),
          supportedLocales: AppLocalizations.supportedLocales,
          localizationsDelegates: const [
            AppLocalizations.delegate,
            AppUiLocalizations.delegate,
          ],
          builder: (context, child) => ViewScope(
            size: MediaQuery.sizeOf(context),
            isMobile: true,
            child: child!,
          ),
          onGenerateRoute: (settings) => HomeRoute(
            settings: settings,
            builder: (context) => Center(
              child: TextButton(
                key: openKey,
                onPressed: () => unawaited(showAiPersonaMemorySheet(context)),
                child: Text(l10n.aiHubCapPersonaMemoryTitle),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(openKey));
    await tester.pumpAndSettle();
    await tester.tap(find.text(l10n.aiHubSheetMemoryTab));
    await tester.pumpAndSettle();

    expect(find.text(_activeTask.content), findsOneWidget);
    expect(find.text(_profileShared.content), findsOneWidget);
    expect(find.text(_archivedStudy.content), findsNothing);
    expect(find.text(l10n.aiHubMemoryBudgetTitle), findsOneWidget);
    expect(find.text(l10n.aiHubMemorySemanticTitle), findsOneWidget);
    expect(
      find.text(
        l10n.aiHubMemorySemanticDegraded(l10n.aiHubMemoryDegradationNoRoute),
      ),
      findsOneWidget,
    );

    final taskFilter = find.byKey(const ValueKey('ai_memory_filter_task'));
    await tester.ensureVisible(taskFilter);
    await tester.pumpAndSettle();
    await tester.tap(taskFilter);
    await tester.pumpAndSettle();
    expect(find.text(_activeTask.content), findsOneWidget);
    expect(find.text(_profileShared.content), findsNothing);

    final allFilter = find.byKey(const ValueKey('ai_memory_filter_all'));
    await tester.ensureVisible(allFilter);
    await tester.pumpAndSettle();
    await tester.tap(allFilter);
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('ai_memory_search')),
      '软件工程',
    );
    await tester.pumpAndSettle();
    expect(find.text(_profileShared.content), findsOneWidget);
    expect(find.text(_activeTask.content), findsNothing);

    await tester.enterText(find.byKey(const ValueKey('ai_memory_search')), '');
    await tester.pumpAndSettle();
    final archivedFilter = find.byKey(
      const ValueKey('ai_memory_status_archived'),
    );
    await tester.ensureVisible(archivedFilter);
    await tester.pumpAndSettle();
    await tester.tap(archivedFilter);
    await tester.pumpAndSettle();
    expect(find.text(_archivedStudy.content), findsOneWidget);
    expect(find.text(_activeTask.content), findsNothing);

    await tester.tap(find.text(l10n.aiHubMemoryOperationsEntry));
    await tester.pumpAndSettle();
    expect(find.text(l10n.aiHubMemoryOperationsTitle), findsWidgets);
    expect(
      find.text(
        l10n.aiHubMemoryOperationResult(
          l10n.aiHubMemoryOperationCuration,
          l10n.aiHubMemoryActorBackground,
        ),
      ),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });
}
