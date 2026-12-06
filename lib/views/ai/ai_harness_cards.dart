import 'package:flutter/widgets.dart';
import 'package:hatucampushub/data/ai/ai_assistant_models.dart';
import 'package:hatucampushub/l10n/l10n.dart';
import 'package:hatucampushub/ui/icons/icons.dart';
import 'package:intl/intl.dart';
import 'package:prism_ui/prism_ui.dart';

final _courseTime = RegExp(r'^\d{1,2}:\d{2}$');

final _fetchedAtFormat = DateFormat('yyyy-MM-dd HH:mm');

/// 工具结果只用于原生卡片。审批和补问通过当前对话的动作入口回传。
class AiHarnessCardView extends StatelessWidget {
  const AiHarnessCardView({super.key, required this.card, this.onAction});

  final AiHarnessCard card;
  final ValueChanged<String>? onAction;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final colorScheme = context.colorScheme;
    final (glyph, title) = switch (card.kind) {
      AiHarnessCardKind.account => (
        HatuGlyphs.circleUserRound,
        l10n.aiHarnessAccountTitle,
      ),
      AiHarnessCardKind.grades => (
        HatuGlyphs.clipboardCheck,
        l10n.aiHarnessGradesTitle,
      ),
      AiHarnessCardKind.schedules => (
        HatuGlyphs.calendarCheck,
        l10n.aiHarnessScheduleSaved,
      ),
      AiHarnessCardKind.timetable => (
        HatuGlyphs.calendarCheck,
        l10n.aiHarnessTimetable,
      ),
      AiHarnessCardKind.homework => (
        HatuGlyphs.clipboardCheck,
        l10n.aiHarnessHomework,
      ),
      AiHarnessCardKind.executionPlan => (
        HatuGlyphs.clipboardCheck,
        l10n.aiHarnessExecutionPlan,
      ),
      AiHarnessCardKind.notices => (AppGlyphs.warning, l10n.aiHarnessNotices),
      AiHarnessCardKind.classrooms => (
        HatuGlyphs.grid2x2,
        l10n.aiHarnessClassrooms,
      ),
      AiHarnessCardKind.borrowRecords => (
        HatuGlyphs.calendarCheck,
        l10n.aiHarnessBorrowRecords,
      ),
      AiHarnessCardKind.libraryDatabases => (
        HatuGlyphs.grid2x2,
        l10n.aiHarnessLibraryDatabases,
      ),
      AiHarnessCardKind.settings => (
        HatuGlyphs.grid2x2,
        l10n.aiHarnessSettings,
      ),
      AiHarnessCardKind.history => (AppGlyphs.clock, l10n.aiHarnessHistory),
      AiHarnessCardKind.approval => (
        AppGlyphs.warning,
        l10n.aiHarnessApprovalTitle,
      ),
      AiHarnessCardKind.timeQuestion => (
        AppGlyphs.clock,
        l10n.aiHarnessTimeQuestion,
      ),
    };
    final handleAction = onAction;
    final bodyStyle = AppTextStyle.subheadline
        .of(context)
        .copyWith(color: colorScheme.onSurface);

    final metadataStyle = AppTextStyle.footnote
        .of(context)
        .copyWith(color: colorScheme.onSurfaceVariant);

    return Card(
      inert: true,
      radius: AppCorner.lg,
      padding: figureCardPadding,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        spacing: 8,
        children: [
          Row(
            spacing: 8,
            children: [
              GlyphIcon(glyph, size: 18, color: colorScheme.primary),
              Expanded(
                child: Semantics(
                  header: true,
                  liveRegion:
                      handleAction != null &&
                      (card.kind == AiHarnessCardKind.approval ||
                          card.kind == AiHarnessCardKind.timeQuestion),
                  child: Text(title, style: AppTextStyle.headline.of(context)),
                ),
              ),
            ],
          ),
          for (final (index, row) in card.rows.indexed) ...[
            if (index > 0 && card.kind == AiHarnessCardKind.timetable)
              const Divider(height: 1, thickness: 0),
            if (card.kind == AiHarnessCardKind.timetable)
              _TimetableRow(row: row)
            else
              Text(row, style: bodyStyle),
          ],
          if (card.isLocalData && card.rows.isEmpty)
            Text(switch (card.kind) {
              AiHarnessCardKind.account => l10n.aiHarnessNoAccountData,
              AiHarnessCardKind.grades => l10n.aiHarnessNoGradesData,
              AiHarnessCardKind.schedules => l10n.aiHubPulseScheduleEmpty,
              _ => l10n.aiHarnessNoResultData,
            }, style: metadataStyle),
          if (card.fetchedAt != null || card.stale) ...[
            const Divider(height: 1, thickness: 0),
            Wrap(
              spacing: 8,
              runSpacing: 4,
              children: [
                if (card.fetchedAt case final fetchedAt?)
                  Text(
                    l10n.aiHarnessFetchedAt(
                      _fetchedAtFormat.format(fetchedAt.toLocal()),
                    ),
                    style: metadataStyle,
                  ),
                if (card.stale) Text(l10n.aiHarnessStale, style: metadataStyle),
              ],
            ),
          ],
          if (handleAction != null && card.kind == AiHarnessCardKind.approval)
            Wrap(
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 8,
              runSpacing: 8,
              children: [
                TonalButton(
                  key: ValueKey('harness_reject_${card.cardId}'),
                  size: TonalButtonSize.compact,
                  label: l10n.aiHarnessReject,
                  onPressed: () => handleAction('reject'),
                ),
                FilledButton(
                  key: ValueKey('harness_continue_${card.cardId}'),
                  onPressed: () => handleAction('continue'),
                  child: Text(l10n.aiHarnessContinue),
                ),
              ],
            ),
          if (handleAction != null &&
              card.kind == AiHarnessCardKind.timeQuestion &&
              card.options.isNotEmpty)
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final option in card.options)
                  TonalButton(
                    key: ValueKey('harness_time_${card.cardId}_$option'),
                    size: TonalButtonSize.compact,
                    label: option,
                    onPressed: () => handleAction(option),
                  ),
              ],
            ),
        ],
      ),
    );
  }
}

class _TimetableRow extends StatelessWidget {
  const _TimetableRow({required this.row});

  final String row;

  @override
  Widget build(BuildContext context) {
    final parts = row.split(' · ');
    final title = parts.first;
    final detail = parts.skip(1).where((part) => !_courseTime.hasMatch(part));
    final times = parts.skip(1).where(_courseTime.hasMatch).join('–');
    final style = AppTextStyle.footnote
        .of(context)
        .copyWith(color: context.colorScheme.onSurfaceVariant);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 3,
      children: [
        Text(
          title,
          style: AppTextStyle.subheadline.of(context, emphasized: true),
        ),
        if (times.isNotEmpty || detail.isNotEmpty)
          Wrap(
            spacing: 12,
            runSpacing: 3,
            children: [
              if (times.isNotEmpty) Text(times, style: style.toTabular),
              if (detail.isNotEmpty) Text(detail.join(' · '), style: style),
            ],
          ),
      ],
    );
  }
}
