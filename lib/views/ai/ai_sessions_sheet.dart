import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hatucampushub/data/ai/ai_assistant_controller.dart';
import 'package:hatucampushub/data/ai/ai_assistant_models.dart';
import 'package:hatucampushub/l10n/l10n.dart';
import 'package:hatucampushub/ui/feedback/app_message.dart';
import 'package:hatucampushub/ui/icons/icons.dart';
import 'package:hatucampushub/ui/page/page_scaffold.dart';
import 'package:prism_ui/prism_ui.dart';

/// 打开 AI 历史会话管理弹窗。
Future<void> showAiSessionsSheet(BuildContext context) => showSheet<void>(
  context: context,
  props: const SheetProps(detents: [0.68, 0.92]),
  builder: (_) => const _AiSessionsSheet(),
);

Future<void> confirmDeleteAiSession(
  BuildContext context,
  AiAssistantController controller,
  AiChatSessionSummary session,
) async {
  final l10n = context.l10n;
  final displayTitle = session.title.trim().isEmpty
      ? l10n.aiHubSessionUntitled
      : session.title.trim();
  final confirmed = await showFloatingDialog<bool>(
    context: context,
    child: Builder(
      builder: (dialogContext) => AlertDialog(
        title: l10n.aiHubSessionDeleteTitle,
        destructive: true,
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text(l10n.aiHubCancelAction),
          ),
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text(l10n.aiHubDeleteAction),
          ),
        ],
        child: Text(
          l10n.aiHubSessionDeleteMessage(displayTitle),
          style: AppTextStyle.body.of(dialogContext),
        ),
      ),
    ),
  );
  if (confirmed != true || !context.mounted) return;
  await controller.deleteSession(session.id);
  if (context.mounted) {
    showAppToast(context, l10n.aiHubSessionDeletedToast);
  }
}

class _AiSessionsSheet extends ConsumerWidget {
  const _AiSessionsSheet();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final colorScheme = context.colorScheme;
    final (summaries, currentId, personaId) = ref.watch(
      aiAssistantControllerProvider.select(
        (snapshot) => (
          snapshot.value?.sessions,
          snapshot.value?.currentSession.id ?? '',
          snapshot.value?.selectedPersonaId,
        ),
      ),
    );
    final sessions = (summaries ?? const <AiChatSessionSummary>[])
        .where((session) => session.personaId == personaId)
        .toList(growable: false);

    return PageScaffold(
      title: l10n.aiHubSessionsSheetTitle,
      iconActions: [
        IconButtonData(
          glyph: AppGlyphs.compose,
          tooltip: l10n.aiHubNewChatTooltip,
          onPressed: () {
            unawaited(
              ref
                  .read(aiAssistantControllerProvider.notifier)
                  .startNewSession(),
            );
            Navigator.of(context).pop();
          },
        ),
        if (sessions.isNotEmpty)
          IconButtonData(
            glyph: AppGlyphs.clearAll,
            tooltip: l10n.aiHubSessionsClearAll,
            onPressed: () => unawaited(_confirmClearAll(context, ref)),
          ),
      ],
      body: Builder(
        builder: (context) {
          if (sessions.isEmpty) {
            return Center(
              child: Padding(
                padding: context.listInsets.page(
                  top: context.contentTopPadding,
                  bottom: 24 + context.bottomInset,
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  spacing: 12,
                  children: [
                    GlyphIcon(
                      HatuGlyphs.history,
                      size: 36,
                      color: colorScheme.onSurfaceVariant,
                    ),
                    Text(
                      l10n.aiHubSessionsEmpty,
                      textAlign: TextAlign.center,
                      style: AppTextStyle.subheadline
                          .of(context)
                          .copyWith(color: colorScheme.onSurfaceVariant),
                    ),
                  ],
                ),
              ),
            );
          }

          return ListView(
            padding: context.listInsets.page(
              top: context.contentTopPadding,
              bottom: 24 + context.bottomInset,
            ),
            children: [
              generateGroup([
                for (final session in sessions)
                  _buildSessionRow(
                    context,
                    ref,
                    session: session,
                    isActive: session.id == currentId,
                  ),
              ]),
            ],
          );
        },
      ),
    );
  }

  Widget _buildSessionRow(
    BuildContext context,
    WidgetRef ref, {
    required AiChatSessionSummary session,
    required bool isActive,
  }) {
    final l10n = context.l10n;
    final colorScheme = context.colorScheme;
    final displayTitle = session.title.trim().isEmpty
        ? l10n.aiHubSessionUntitled
        : session.title.trim();
    final timeLabel = _formatUpdatedAt(session.updatedAt);

    return DecorationListItem(
      isSelected: isActive,
      leading: GlyphIcon(
        HatuGlyphs.bot,
        size: 20,
        color: isActive ? colorScheme.primary : colorScheme.onSurfaceVariant,
      ),
      title: Row(
        spacing: 6,
        children: [
          Flexible(
            child: Text(
              displayTitle,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          if (isActive)
            TonalChip(
              label: l10n.aiHubSessionActiveTag,
              color: colorScheme.primaryContainer,
              foregroundColor: colorScheme.onPrimaryContainer,
            ),
        ],
      ),
      subtitle: Text(
        '${l10n.aiHubSessionMessageCount(session.messageCount)} · $timeLabel',
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: AppTextStyle.footnote
            .of(context)
            .toTabular
            .copyWith(color: colorScheme.onSurfaceVariant),
      ),
      trailing: IconButton(
        key: ValueKey('ai_session_delete_${session.id}'),
        tooltip: l10n.aiHubDeleteAction,
        iconSize: 18,
        padding: const EdgeInsets.all(6),
        icon: GlyphIcon(
          AppGlyphs.delete,
          size: 18,
          color: colorScheme.onSurfaceVariant,
        ),
        onPressed: () => unawaited(
          confirmDeleteAiSession(
            context,
            ref.read(aiAssistantControllerProvider.notifier),
            session,
          ),
        ),
      ),
      onPressed: () {
        unawaited(
          ref
              .read(aiAssistantControllerProvider.notifier)
              .selectSession(session.id),
        );
        Navigator.of(context).pop();
      },
    );
  }

  Future<void> _confirmClearAll(BuildContext context, WidgetRef ref) async {
    final l10n = context.l10n;
    final confirmed = await showFloatingDialog<bool>(
      context: context,
      child: Builder(
        builder: (dialogContext) => AlertDialog(
          title: l10n.aiHubSessionsClearConfirmTitle,
          destructive: true,
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: Text(l10n.aiHubCancelAction),
            ),
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: Text(l10n.aiHubConfirmAction),
            ),
          ],
          child: Text(
            l10n.aiHubSessionsClearConfirmMessage,
            style: AppTextStyle.body.of(dialogContext),
          ),
        ),
      ),
    );
    if (confirmed != true) return;
    await ref.read(aiAssistantControllerProvider.notifier).clearAllSessions();
    if (context.mounted) {
      showAppToast(context, l10n.aiHubSessionsClearedToast);
    }
  }

  String _formatUpdatedAt(int epochMs) {
    final dt = DateTime.fromMillisecondsSinceEpoch(epochMs).toLocal();
    final month = dt.month.toString().padLeft(2, '0');
    final day = dt.day.toString().padLeft(2, '0');
    final hour = dt.hour.toString().padLeft(2, '0');
    final minute = dt.minute.toString().padLeft(2, '0');
    return '$month/$day $hour:$minute';
  }
}
