import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hatucampushub/data/ai/ai_assistant_controller.dart';
import 'package:hatucampushub/data/ai/ai_assistant_models.dart';
import 'package:hatucampushub/data/plugins/extension_executor.dart';
import 'package:hatucampushub/data/schedule/schedule_models.dart';
import 'package:hatucampushub/data/schedule/schedule_provider.dart';
import 'package:hatucampushub/l10n/l10n.dart';
import 'package:hatucampushub/l10n/schedule_localizations.dart';
import 'package:hatucampushub/ui/feedback/app_message.dart';
import 'package:hatucampushub/ui/icons/icons.dart';
import 'package:hatucampushub/ui/page/page_scaffold.dart';
import 'package:hatucampushub/views/schedule/schedule_form_sheet.dart';
import 'package:prism_ui/prism_ui.dart';

/// 助手消息下方挂载的 6 类多态交互服务卡片渲染器。
class AiServiceCardView extends StatelessWidget {
  const AiServiceCardView({
    super.key,
    required this.messageId,
    required this.cards,
    required this.onNavigateDeepLink,
    required this.onInvokePluginAction,
    this.compact = false,
  });

  final String messageId;
  final List<AiServiceCard> cards;
  final ValueChanged<AiDeepLinkCard> onNavigateDeepLink;
  final ValueChanged<AiPluginActionCard> onInvokePluginAction;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    if (cards.isEmpty) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      spacing: 8,
      children: [
        for (final card in cards)
          switch (card) {
            AiHarnessCard() => const SizedBox.shrink(),
            AiScheduleCreateProposalCard() => _ScheduleCreateProposalCard(
              key: ValueKey('card_${card.cardId}'),
              messageId: messageId,
              card: card,
              compact: compact,
            ),
            AiScheduleMutationProposalCard() => _ScheduleMutationProposalCard(
              key: ValueKey('card_${card.cardId}'),
              messageId: messageId,
              card: card,
            ),
            AiMemorySavedCard() => _MemorySavedCard(
              key: ValueKey('card_${card.cardId}'),
              messageId: messageId,
              card: card,
            ),
            AiClientControlCard() => _ClientControlCard(
              key: ValueKey('card_${card.cardId}'),
              card: card,
            ),
            AiDeepLinkCard() => _DeepLinkCard(
              key: ValueKey('card_${card.cardId}'),
              card: card,
              onPressed: () => onNavigateDeepLink(card),
            ),
            AiPluginActionCard() => _PluginActionCard(
              key: ValueKey('card_${card.cardId}'),
              card: card,
              onPressed: () => onInvokePluginAction(card),
            ),
          },
      ],
    );
  }
}

class _ScheduleCreateProposalCard extends ConsumerStatefulWidget {
  const _ScheduleCreateProposalCard({
    super.key,
    required this.messageId,
    required this.card,
    required this.compact,
  });

  final String messageId;
  final AiScheduleCreateProposalCard card;
  final bool compact;

  @override
  ConsumerState<_ScheduleCreateProposalCard> createState() =>
      _ScheduleCreateProposalCardState();
}

class _ScheduleCreateProposalCardState
    extends ConsumerState<_ScheduleCreateProposalCard> {
  bool _submitting = false;
  bool _togglingAll = false;

  Future<void> _toggleSelectAll() async {
    final card = widget.card;
    if (card.committed || _submitting || _togglingAll || card.tasks.isEmpty) {
      return;
    }
    setState(() => _togglingAll = true);
    try {
      final notifier = ref.read(aiAssistantControllerProvider.notifier);
      final allSelected = card.tasks.every(
        (task) => card.selectedIds.contains(task.id),
      );
      for (final task in card.tasks) {
        final currentlySelected = card.selectedIds.contains(task.id);
        if (allSelected ? currentlySelected : !currentlySelected) {
          await notifier.toggleProposalSelection(
            widget.messageId,
            card.cardId,
            task.id,
          );
          if (!mounted) return;
        }
      }
    } finally {
      if (mounted) {
        setState(() => _togglingAll = false);
      }
    }
  }

  Future<void> _editItem(AiScheduleProposalItem item) async {
    if (_submitting) return;
    if (widget.card.committed) {
      await _editSavedItem(item.id);
      return;
    }
    final now = ref.read(aiAssistantClockProvider)();
    final today = scheduleDay(now);
    final edited = await showFormSheet<AiScheduleProposalItem>(
      context: context,
      props: const SheetProps(detents: [0.84, 0.94]),
      builder: (_) => _ProposalItemEditSheet(item: item, today: today),
    );
    if (!mounted || edited == null) return;
    await ref
        .read(aiAssistantControllerProvider.notifier)
        .updateProposalItem(widget.messageId, widget.card.cardId, edited);
  }

  Future<void> _editSavedItem(String id) async {
    final provider = scheduleControllerProvider;
    final controller = ref.read(provider).value;
    final initial = controller?.data.tasks
        .where((task) => task.id == id)
        .firstOrNull;
    if (controller == null || initial == null) return;
    final now = ref.read(aiAssistantClockProvider);
    final today = scheduleDay(now());
    final outcome = await showScheduleFormSheet(
      context,
      initial: initial,
      defaultDate: initial.date ?? today,
      today: today,
      now: now,
      categories: controller.data.categories,
      courses: const [],
    );
    if (!mounted ||
        !identical(ref.read(provider).value, controller) ||
        !controller.data.tasks.any((task) => identical(task, initial))) {
      return;
    }
    final notifier = ref.read(aiAssistantControllerProvider.notifier);
    try {
      switch (outcome) {
        case ScheduleFormSaved(:final task):
          await controller.saveTask(task);
          if (!mounted) return;
          await notifier.updateSavedScheduleCard(
            widget.messageId,
            widget.card.cardId,
            id,
            task,
          );
        case ScheduleFormDeleted():
          await controller.delete(id);
          if (!mounted) return;
          await notifier.updateSavedScheduleCard(
            widget.messageId,
            widget.card.cardId,
            id,
            null,
          );
        default:
          break;
      }
    } on Exception {
      if (!mounted) return;
      showAppToast(
        context,
        context.l10n.aiHubCardScheduleMutationFailed,
        level: BannerLevel.error,
      );
    }
  }

  Future<void> _confirm(int selectedCount) async {
    if (widget.card.committed || _submitting || selectedCount <= 0) return;
    final l10n = context.l10n;
    setState(() => _submitting = true);
    try {
      final ok = await ref
          .read(aiAssistantControllerProvider.notifier)
          .confirmScheduleProposal(widget.messageId, widget.card.cardId);
      if (!mounted) return;
      showAppToast(
        context,
        ok
            ? l10n.aiHubCardScheduleWritten(selectedCount)
            : l10n.aiHubCardScheduleWriteFailed,
        level: ok ? BannerLevel.success : BannerLevel.error,
      );
    } finally {
      if (mounted) {
        setState(() => _submitting = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final colorScheme = context.colorScheme;
    final card = widget.card;
    final generating = ref.watch(
      aiAssistantControllerProvider.select(
        (state) => state.value?.isGenerating ?? false,
      ),
    );
    final today = scheduleDay(ref.read(aiAssistantClockProvider)());
    final selectedCount = card.tasks
        .where((task) => card.selectedIds.contains(task.id))
        .length;
    final allSelected =
        card.tasks.isNotEmpty && selectedCount == card.tasks.length;
    final canSubmit =
        !generating && !card.committed && !_submitting && selectedCount > 0;
    final canToggleAll = !card.committed && !_submitting && !_togglingAll;

    return Card(
      radius: AppCorner.lg,
      inert: true,
      padding: figureCardPadding,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 10,
        children: [
          Row(
            spacing: 8,
            children: [
              GlyphIcon(
                HatuGlyphs.calendarCheck,
                size: 18,
                color: colorScheme.primary,
              ),
              Expanded(
                child: Text(
                  card.committed
                      ? l10n.aiHarnessScheduleSaved
                      : l10n.aiHubCardScheduleCreateTitle(card.tasks.length),
                  style: AppTextStyle.subheadline
                      .of(context, emphasized: true)
                      .copyWith(color: colorScheme.onSurface),
                ),
              ),
            ],
          ),
          if (!card.committed && card.tasks.isNotEmpty)
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: TonalButton(
                key: ValueKey('select_all_${card.cardId}_$canToggleAll'),
                size: TonalButtonSize.compact,
                label:
                    '${l10n.aiHubCardScheduleSelectedCount(selectedCount, card.tasks.length)} · ${allSelected ? l10n.aiHubCardScheduleDeselectAll : l10n.aiHubCardScheduleSelectAll}',
                onPressed: canToggleAll
                    ? () => unawaited(_toggleSelectAll())
                    : null,
              ),
            ),
          for (final item in card.tasks)
            _ProposalTaskRow(
              key: ValueKey('proposal_${card.cardId}_${item.id}'),
              item: item,
              today: today,
              selected: card.selectedIds.contains(item.id),
              committed: card.committed,
              onToggle: card.committed || _submitting
                  ? null
                  : () => unawaited(
                      ref
                          .read(aiAssistantControllerProvider.notifier)
                          .toggleProposalSelection(
                            widget.messageId,
                            card.cardId,
                            item.id,
                          ),
                    ),
              onEdit: generating || _submitting
                  ? null
                  : () => unawaited(_editItem(item)),
            ),
          if (!card.committed && selectedCount == 0 && card.tasks.isNotEmpty)
            Text(
              l10n.aiHubCardScheduleNoSelection,
              style: AppTextStyle.caption1
                  .of(context)
                  .copyWith(color: colorScheme.warning),
            ),
          if (card.committed)
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: DecoratedBox(
                decoration: ShapeDecoration(
                  color: colorScheme.successContainer,
                  shape: AppShape.full,
                ),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 6,
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    spacing: 6,
                    children: [
                      GlyphIcon(
                        AppGlyphs.checkCircle,
                        size: 16,
                        color: colorScheme.onSuccessContainer,
                      ),
                      Text(
                        l10n.aiHubCardScheduleWritten(card.committedCount),
                        style: AppTextStyle.footnote
                            .of(context, emphasized: true)
                            .copyWith(color: colorScheme.onSuccessContainer),
                      ),
                    ],
                  ),
                ),
              ),
            )
          else
            FilledButton(
              key: ValueKey('confirm_schedule_${card.cardId}_$canSubmit'),
              onPressed: canSubmit
                  ? () => unawaited(_confirm(selectedCount))
                  : null,
              child: _submitting
                  ? Row(
                      mainAxisSize: MainAxisSize.min,
                      spacing: 8,
                      children: [
                        ActivityIndicator(
                          size: 16,
                          color: colorScheme.onPrimary,
                        ),
                        Text(l10n.aiHubCardScheduleConfirmWrite),
                      ],
                    )
                  : Text(l10n.aiHubCardScheduleConfirmWrite),
            ),
        ],
      ),
    );
  }
}

class _ProposalTaskRow extends StatelessWidget {
  const _ProposalTaskRow({
    super.key,
    required this.item,
    required this.today,
    required this.selected,
    required this.committed,
    required this.onToggle,
    required this.onEdit,
  });

  final AiScheduleProposalItem item;
  final DateTime today;
  final bool selected;
  final bool committed;
  final VoidCallback? onToggle;
  final VoidCallback? onEdit;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final colorScheme = context.colorScheme;
    final surfaceLevel = context.raisedSurfaceLevel;

    String dateLabel;
    try {
      dateLabel = l10n.formatScheduleDate(parseDay(item.date), today);
    } on FormatException {
      dateLabel = item.date;
    }
    final timeLabel = (item.time != null && item.time!.trim().isNotEmpty)
        ? item.time!.trim()
        : l10n.aiHubCardScheduleTimeUnknown;

    final metaParts = <String>[
      '$dateLabel $timeLabel',
      if (item.reminderMinutes != null)
        l10n.formatScheduleReminder(item.reminderMinutes),
      if (item.courseName.trim().isNotEmpty) item.courseName.trim(),
    ];

    return DecoratedBox(
      decoration: ShapeDecoration(
        color: surfaceLevel.colorOf(colorScheme),
        shape: AppShape.md,
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(4, 8, 8, 8),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 4,
          children: [
            Checkbox(
              value: selected,
              onChanged: onToggle == null ? null : (_) => onToggle!(),
            ),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: 4,
                  children: [
                    Text(
                      item.title,
                      style: AppTextStyle.subheadline
                          .of(context, emphasized: true)
                          .copyWith(
                            color: selected || !committed
                                ? colorScheme.onSurface
                                : colorScheme.onSurfaceVariant,
                          ),
                    ),
                    Wrap(
                      spacing: 6,
                      runSpacing: 4,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        _QuadrantChip(quadrant: item.quadrant),
                        Text(
                          metaParts.join(' · '),
                          style: AppTextStyle.caption1
                              .of(context)
                              .toTabular
                              .copyWith(color: colorScheme.onSurfaceVariant),
                        ),
                      ],
                    ),
                    if (item.note.trim().isNotEmpty)
                      Text(
                        item.note.trim(),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: AppTextStyle.caption1
                            .of(context)
                            .copyWith(color: colorScheme.onSurfaceVariant),
                      ),
                  ],
                ),
              ),
            ),
            if (!committed || onEdit != null)
              TonalButton(
                key: ValueKey('edit_${item.id}_${onEdit != null}'),
                size: TonalButtonSize.compact,
                label: l10n.aiHubCardScheduleEditItem,
                onPressed: onEdit,
              ),
          ],
        ),
      ),
    );
  }
}

class _QuadrantChip extends StatelessWidget {
  const _QuadrantChip({required this.quadrant});

  final Quadrant quadrant;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final colorScheme = context.colorScheme;
    final label = l10n.scheduleQuadrantLabel(quadrant);
    final (Color fill, Color fg)? tone = switch (quadrant) {
      Quadrant.importantUrgent => (
        colorScheme.errorContainer,
        colorScheme.onErrorContainer,
      ),
      Quadrant.important => (
        colorScheme.successContainer,
        colorScheme.onSuccessContainer,
      ),
      Quadrant.urgent => (
        colorScheme.warningContainer,
        colorScheme.onWarningContainer,
      ),
      Quadrant.neither => null,
    };
    if (tone == null) {
      return MetaChip(label: label);
    }
    return TonalChip(label: label, color: tone.$1, foregroundColor: tone.$2);
  }
}

class _ProposalItemEditSheet extends StatefulWidget {
  const _ProposalItemEditSheet({required this.item, required this.today});

  final AiScheduleProposalItem item;
  final DateTime today;

  @override
  State<_ProposalItemEditSheet> createState() => _ProposalItemEditSheetState();
}

class _ProposalItemEditSheetState extends State<_ProposalItemEditSheet> {
  static const _timeQuickPresets = [
    '08:00',
    '12:00',
    '14:00',
    '18:00',
    '20:00',
  ];
  static const _reminderPresets = <int?>[null, 0, 15, 30, 60];

  late final TextEditingController _titleController;
  late final TextEditingController _noteController;
  late final TextEditingController _hourController;
  late final TextEditingController _minuteController;

  late DateTime _date;
  late DateTime _calendarMonth;
  String? _time;
  int? _reminderMinutes;
  late Quadrant _quadrant;
  bool _datePickerOpen = false;
  bool _timePickerOpen = false;
  bool _customTimeOpen = false;
  bool _customTimeInvalid = false;

  @override
  void initState() {
    super.initState();
    final item = widget.item;
    _titleController = TextEditingController(text: item.title);
    _noteController = TextEditingController(text: item.note);
    try {
      _date = parseDay(item.date);
    } on FormatException {
      _date = widget.today;
    }
    _calendarMonth = DateTime.utc(_date.year, _date.month, 1);
    _time = item.time;
    _reminderMinutes = item.reminderMinutes;
    _quadrant = item.quadrant;

    final parsedHour = _time == null || _time!.length < 2
        ? 9
        : int.tryParse(_time!.substring(0, 2)) ?? 9;
    final parsedMinute = _time == null || _time!.length < 5
        ? 0
        : int.tryParse(_time!.substring(3, 5)) ?? 0;
    _hourController = TextEditingController(
      text: parsedHour.toString().padLeft(2, '0'),
    );
    _minuteController = TextEditingController(
      text: parsedMinute.toString().padLeft(2, '0'),
    );
  }

  @override
  void dispose() {
    _titleController.dispose();
    _noteController.dispose();
    _hourController.dispose();
    _minuteController.dispose();
    super.dispose();
  }

  bool _applyCustomTime() {
    final hour = int.tryParse(_hourController.text.trim());
    final minute = int.tryParse(_minuteController.text.trim());
    if (hour == null ||
        minute == null ||
        hour < 0 ||
        hour > 23 ||
        minute < 0 ||
        minute > 59) {
      setState(() => _customTimeInvalid = true);
      return false;
    }
    setState(() {
      _time =
          '${hour.toString().padLeft(2, '0')}:${minute.toString().padLeft(2, '0')}';
      _customTimeInvalid = false;
      _customTimeOpen = false;
    });
    return true;
  }

  void _stepTimeField(TextEditingController controller, int delta, int max) {
    final current = int.tryParse(controller.text) ?? 0;
    final next = (current + delta) % (max + 1);
    final wrapped = next < 0 ? next + max + 1 : next;
    setState(() {
      controller.text = wrapped.toString().padLeft(2, '0');
      _customTimeInvalid = false;
    });
  }

  void _shiftPickerMonth(int delta) {
    var year = _calendarMonth.year;
    var month = _calendarMonth.month + delta;
    while (month < 1) {
      year--;
      month += 12;
    }
    while (month > 12) {
      year++;
      month -= 12;
    }
    setState(() => _calendarMonth = DateTime.utc(year, month, 1));
  }

  void _save() {
    final title = _titleController.text.trim();
    if (title.isEmpty) return;
    if (_customTimeOpen && !_applyCustomTime()) return;
    final updated = widget.item.copyWith(
      title: title,
      date: dayText(_date),
      time: _time,
      clearTime: _time == null,
      quadrant: _quadrant,
      reminderMinutes: _reminderMinutes,
      clearReminder: _reminderMinutes == null,
      note: _noteController.text.trim(),
    );
    Navigator.of(context).pop(updated);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final colorScheme = context.colorScheme;
    final reminderOptions = <int?>[
      ..._reminderPresets,
      if (_reminderMinutes != null &&
          !_reminderPresets.contains(_reminderMinutes))
        _reminderMinutes,
    ];

    return PageScaffold(
      title: l10n.aiHubCardScheduleEditItem,
      resizeToAvoidBottomInset: true,
      actions: [
        ValueListenableBuilder<TextEditingValue>(
          valueListenable: _titleController,
          builder: (context, value, _) {
            final canSave = value.text.trim().isNotEmpty;
            return ElasticPress(
              key: ValueKey('header_save_$canSave'),
              enabled: canSave,
              child: AppBarActionButton(
                data: IconButtonData(
                  glyph: AppGlyphs.check,
                  tooltip: l10n.aiHubSaveAction,
                  onPressed: canSave ? _save : null,
                ),
              ),
            );
          },
        ),
      ],
      body: Builder(
        builder: (context) => SingleChildScrollView(
          padding: context.listInsets.page(
            top: context.contentTopPadding,
            bottom: 24 + context.bottomInset,
          ),
          child: FilledInputTheme(
            borderRadius: AppRadius.md,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 12,
              children: [
                _SheetFieldLabel(
                  label: l10n.aiHubCardScheduleTitleLabel,
                  child: TextField(
                    controller: _titleController,
                    textInputAction: TextInputAction.next,
                    decoration: InputDecoration(
                      hintText: l10n.scheduleTitleHint,
                    ),
                  ),
                ),
                generateGroup([
                  DecorationListItem(
                    leading: const GlyphIcon(HatuGlyphs.calendar),
                    title: Text(l10n.aiHubCardScheduleDateLabel),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      spacing: 4,
                      children: [
                        Text(
                          l10n.formatScheduleDate(_date, widget.today),
                          style: AppTextStyle.subheadline
                              .of(context)
                              .toTabular
                              .copyWith(color: colorScheme.onSurfaceVariant),
                        ),
                        GlyphIcon(
                          _datePickerOpen
                              ? AppGlyphs.chevronUp
                              : AppGlyphs.chevronDown,
                          size: 16,
                          color: colorScheme.onSurfaceVariant,
                        ),
                      ],
                    ),
                    onPressed: () =>
                        setState(() => _datePickerOpen = !_datePickerOpen),
                  ),
                  DecorationListItem(
                    leading: const GlyphIcon(AppGlyphs.clock),
                    title: Text(l10n.aiHubCardScheduleTimeLabel),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      spacing: 4,
                      children: [
                        Text(
                          _time ?? l10n.aiHubCardScheduleTimeUnknown,
                          style: AppTextStyle.subheadline
                              .of(context)
                              .toTabular
                              .copyWith(color: colorScheme.onSurfaceVariant),
                        ),
                        GlyphIcon(
                          _timePickerOpen
                              ? AppGlyphs.chevronUp
                              : AppGlyphs.chevronDown,
                          size: 16,
                          color: colorScheme.onSurfaceVariant,
                        ),
                      ],
                    ),
                    onPressed: () =>
                        setState(() => _timePickerOpen = !_timePickerOpen),
                  ),
                ]),
                if (_datePickerOpen) _buildDatePicker(context),
                if (_timePickerOpen) _buildTimePicker(context),
                _SheetFieldLabel(
                  label: l10n.aiHubCardScheduleReminderLabel,
                  child: Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final minutes in reminderOptions)
                        Chip(
                          label: l10n.formatScheduleReminder(minutes),
                          selected: _reminderMinutes == minutes,
                          onPressed: () =>
                              setState(() => _reminderMinutes = minutes),
                        ),
                    ],
                  ),
                ),
                _SheetFieldLabel(
                  label: l10n.scheduleFieldQuadrant,
                  child: Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final q in Quadrant.values)
                        Chip(
                          label: l10n.scheduleQuadrantLabel(q),
                          selected: _quadrant == q,
                          onPressed: () => setState(() => _quadrant = q),
                        ),
                    ],
                  ),
                ),
                _SheetFieldLabel(
                  label: l10n.aiHubCardScheduleNoteLabel,
                  child: TextField(
                    controller: _noteController,
                    minLines: 2,
                    maxLines: 4,
                    keyboardType: TextInputType.multiline,
                    decoration: InputDecoration(
                      hintText: l10n.scheduleNoteHint,
                    ),
                  ),
                ),
                const SizedBox(height: 4),
                ValueListenableBuilder<TextEditingValue>(
                  valueListenable: _titleController,
                  builder: (context, value, _) {
                    final canSave = value.text.trim().isNotEmpty;
                    return Row(
                      spacing: 10,
                      children: [
                        Expanded(
                          child: TonalButton(
                            size: TonalButtonSize.section,
                            label: l10n.aiHubCancelAction,
                            onPressed: () => Navigator.of(context).pop(),
                          ),
                        ),
                        Expanded(
                          child: FilledButton(
                            key: ValueKey(
                              'save_proposal_${widget.item.id}_$canSave',
                            ),
                            onPressed: canSave ? _save : null,
                            child: Text(l10n.aiHubSaveAction),
                          ),
                        ),
                      ],
                    );
                  },
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildDatePicker(BuildContext context) {
    final l10n = context.l10n;
    final colorScheme = context.colorScheme;
    final firstOfMonth = DateTime.utc(
      _calendarMonth.year,
      _calendarMonth.month,
      1,
    );
    final gridStart = firstOfMonth.subtract(
      Duration(days: firstOfMonth.weekday - 1),
    );
    final quickDates = <(String, DateTime)>[
      (l10n.classroomDateToday, widget.today),
      (l10n.classroomDateTomorrow, widget.today.add(const Duration(days: 1))),
      (
        l10n.classroomDateAfterTomorrow,
        widget.today.add(const Duration(days: 2)),
      ),
    ];

    return Card(
      radius: AppCorner.lg,
      inert: true,
      padding: figureCardPadding,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 10,
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final (label, day) in quickDates)
                Chip(
                  label: label,
                  selected: _date == day,
                  onPressed: () => setState(() {
                    _date = day;
                    _calendarMonth = DateTime.utc(day.year, day.month, 1);
                  }),
                ),
            ],
          ),
          Row(
            children: [
              IconButton(
                tooltip: l10n.classroomDatePrevMonth,
                onPressed: () => _shiftPickerMonth(-1),
                icon: const GlyphIcon(AppGlyphs.chevronBack),
              ),
              Expanded(
                child: Text(
                  l10n.classroomDateMonthYearTemplate(
                    _calendarMonth.year,
                    _calendarMonth.month,
                  ),
                  textAlign: TextAlign.center,
                  style: AppTextStyle.subheadline
                      .of(context, emphasized: true)
                      .toTabular
                      .copyWith(color: colorScheme.onSurface),
                ),
              ),
              IconButton(
                tooltip: l10n.classroomDateNextMonth,
                onPressed: () => _shiftPickerMonth(1),
                icon: const GlyphIcon(AppGlyphs.chevronForward),
              ),
            ],
          ),
          Row(
            children: [
              for (var day = DateTime.monday; day <= DateTime.sunday; day++)
                Expanded(
                  child: Text(
                    l10n.scheduleWeekdayShort(day),
                    textAlign: TextAlign.center,
                    style: AppTextStyle.caption1
                        .of(context, emphasized: true)
                        .copyWith(color: colorScheme.onSurfaceVariant),
                  ),
                ),
            ],
          ),
          for (var week = 0; week < 6; week++)
            Row(
              children: [
                for (var col = 0; col < 7; col++)
                  Expanded(
                    child: _buildDateCell(
                      context,
                      gridStart.add(Duration(days: week * 7 + col)),
                    ),
                  ),
              ],
            ),
        ],
      ),
    );
  }

  Widget _buildDateCell(BuildContext context, DateTime date) {
    final colorScheme = context.colorScheme;
    final inMonth =
        date.year == _calendarMonth.year && date.month == _calendarMonth.month;
    final isSelected = date == _date;
    final isToday = date == widget.today;
    return Padding(
      padding: const EdgeInsets.all(2),
      child: SizedBox(
        height: 36,
        child: PressSurface(
          fill: isSelected
              ? colorScheme.primary
              : isToday
              ? context.raisedSurfaceLevel.colorOf(colorScheme)
              : Colors.transparent,
          shape: AppShape.full,
          selected: isSelected,
          onPressed: () => setState(() {
            _date = date;
            _calendarMonth = DateTime.utc(date.year, date.month, 1);
          }),
          child: Center(
            child: Text(
              '${date.day}',
              style: AppTextStyle.footnote
                  .of(context, emphasized: isSelected || isToday)
                  .toTabular
                  .copyWith(
                    color: isSelected
                        ? colorScheme.onPrimary
                        : isToday
                        ? colorScheme.primary
                        : inMonth
                        ? colorScheme.onSurface
                        : colorScheme.onSurfaceVariant.withValues(alpha: 0.42),
                  ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildTimePicker(BuildContext context) {
    final l10n = context.l10n;
    final colorScheme = context.colorScheme;
    final isCustomSelected =
        _customTimeOpen ||
        (_time != null && !_timeQuickPresets.contains(_time));

    return Card(
      radius: AppCorner.lg,
      inert: true,
      padding: figureCardPadding,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 10,
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              Chip(
                label: l10n.classroomQuickAllday,
                selected: _time == null,
                onPressed: () => setState(() {
                  _time = null;
                  _customTimeOpen = false;
                  _customTimeInvalid = false;
                }),
              ),
              for (final preset in _timeQuickPresets)
                Chip(
                  label: preset,
                  selected: _time == preset,
                  onPressed: () => setState(() {
                    _time = preset;
                    _hourController.text = preset.substring(0, 2);
                    _minuteController.text = preset.substring(3, 5);
                    _customTimeOpen = false;
                    _customTimeInvalid = false;
                  }),
                ),
              Chip(
                label: l10n.aiHubPersonaCustomTag,
                selected: isCustomSelected,
                onPressed: () => setState(() {
                  _customTimeOpen = !_customTimeOpen;
                  _customTimeInvalid = false;
                }),
              ),
            ],
          ),
          if (_customTimeOpen) ...[
            Row(
              spacing: 8,
              children: [
                Expanded(
                  child: _TimeNumberControl(
                    label: l10n.scheduleTimeHour,
                    controller: _hourController,
                    onDecrement: () => _stepTimeField(_hourController, -1, 23),
                    onIncrement: () => _stepTimeField(_hourController, 1, 23),
                  ),
                ),
                Text(
                  ':',
                  style: AppTextStyle.headline
                      .of(context)
                      .toTabular
                      .copyWith(color: colorScheme.onSurfaceVariant),
                ),
                Expanded(
                  child: _TimeNumberControl(
                    label: l10n.scheduleTimeMinute,
                    controller: _minuteController,
                    onDecrement: () =>
                        _stepTimeField(_minuteController, -5, 59),
                    onIncrement: () => _stepTimeField(_minuteController, 5, 59),
                  ),
                ),
              ],
            ),
            if (_customTimeInvalid)
              Text(
                l10n.scheduleTimeInvalid,
                style: AppTextStyle.footnote
                    .of(context, emphasized: true)
                    .copyWith(color: colorScheme.error),
              ),
            TonalButton(
              size: TonalButtonSize.section,
              label: l10n.scheduleTimeApply,
              onPressed: _applyCustomTime,
            ),
          ],
        ],
      ),
    );
  }
}

class _SheetFieldLabel extends StatelessWidget {
  const _SheetFieldLabel({required this.label, required this.child});

  final String label;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 6,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4),
          child: Text(
            label,
            style: AppTextStyle.footnote
                .of(context, emphasized: true)
                .copyWith(color: context.colorScheme.onSurfaceVariant),
          ),
        ),
        child,
      ],
    );
  }
}

class _TimeNumberControl extends StatelessWidget {
  const _TimeNumberControl({
    required this.label,
    required this.controller,
    required this.onDecrement,
    required this.onIncrement,
  });

  final String label;
  final TextEditingController controller;
  final VoidCallback onDecrement;
  final VoidCallback onIncrement;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 4,
      children: [
        Text(
          label,
          textAlign: TextAlign.center,
          style: AppTextStyle.caption1
              .of(context)
              .copyWith(color: context.colorScheme.onSurfaceVariant),
        ),
        Row(
          spacing: 4,
          children: [
            IconButton(
              onPressed: onDecrement,
              icon: const GlyphIcon(AppGlyphs.remove, size: 18),
            ),
            Expanded(
              child: TextField(
                controller: controller,
                textAlign: TextAlign.center,
                keyboardType: TextInputType.number,
                inputFormatters: [
                  FilteringTextInputFormatter.digitsOnly,
                  LengthLimitingTextInputFormatter(2),
                ],
                decoration: InputDecoration(hintText: label),
              ),
            ),
            IconButton(
              onPressed: onIncrement,
              icon: const GlyphIcon(AppGlyphs.add, size: 18),
            ),
          ],
        ),
      ],
    );
  }
}

class _ScheduleMutationProposalCard extends ConsumerStatefulWidget {
  const _ScheduleMutationProposalCard({
    super.key,
    required this.messageId,
    required this.card,
  });

  final String messageId;
  final AiScheduleMutationProposalCard card;

  @override
  ConsumerState<_ScheduleMutationProposalCard> createState() =>
      _ScheduleMutationProposalCardState();
}

class _ScheduleMutationProposalCardState
    extends ConsumerState<_ScheduleMutationProposalCard> {
  bool _submitting = false;

  Future<void> _apply() async {
    if (widget.card.applied || _submitting) return;
    final l10n = context.l10n;
    setState(() => _submitting = true);
    try {
      final ok = await ref
          .read(aiAssistantControllerProvider.notifier)
          .applyScheduleMutation(widget.messageId, widget.card.cardId);
      if (!mounted) return;
      showAppToast(
        context,
        ok
            ? l10n.aiHubCardScheduleMutationApplied
            : l10n.aiHubCardScheduleMutationFailed,
        level: ok ? BannerLevel.success : BannerLevel.error,
      );
    } finally {
      if (mounted) {
        setState(() => _submitting = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final colorScheme = context.colorScheme;
    final card = widget.card;
    final canApply = !card.applied && !_submitting;

    final actionLabel = switch (card.action) {
      AiScheduleMutationAction.complete =>
        l10n.aiHubCardScheduleMutationComplete,
      AiScheduleMutationAction.reschedule =>
        l10n.aiHubCardScheduleMutationUpdate,
      AiScheduleMutationAction.delete => l10n.aiHubCardScheduleMutationDelete,
    };
    final (Color fill, Color fg) = switch (card.action) {
      AiScheduleMutationAction.complete => (
        colorScheme.successContainer,
        colorScheme.onSuccessContainer,
      ),
      AiScheduleMutationAction.reschedule => (
        colorScheme.warningContainer,
        colorScheme.onWarningContainer,
      ),
      AiScheduleMutationAction.delete => (
        colorScheme.errorContainer,
        colorScheme.onErrorContainer,
      ),
    };

    final targetParts = <String>[
      if (card.targetDate != null && card.targetDate!.trim().isNotEmpty)
        card.targetDate!.trim(),
      if (card.targetTime != null && card.targetTime!.trim().isNotEmpty)
        card.targetTime!.trim(),
    ];

    return Card(
      radius: AppCorner.lg,
      inert: true,
      padding: figureCardPadding,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 8,
        children: [
          Row(
            spacing: 8,
            children: [
              GlyphIcon(
                HatuGlyphs.calendarCheck,
                size: 18,
                color: colorScheme.primary,
              ),
              Expanded(
                child: Text(
                  l10n.aiHubCardScheduleMutationTitle,
                  style: AppTextStyle.subheadline
                      .of(context, emphasized: true)
                      .copyWith(color: colorScheme.onSurface),
                ),
              ),
              TonalChip(label: actionLabel, color: fill, foregroundColor: fg),
            ],
          ),
          Text(
            card.taskTitle,
            style: AppTextStyle.body
                .of(context, emphasized: true)
                .copyWith(color: colorScheme.onSurface),
          ),
          if (targetParts.isNotEmpty)
            Text(
              targetParts.join(' '),
              style: AppTextStyle.footnote
                  .of(context)
                  .toTabular
                  .copyWith(color: colorScheme.onSurfaceVariant),
            ),
          if (card.applied)
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: DecoratedBox(
                decoration: ShapeDecoration(
                  color: colorScheme.successContainer,
                  shape: AppShape.full,
                ),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 6,
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    spacing: 6,
                    children: [
                      GlyphIcon(
                        AppGlyphs.checkCircle,
                        size: 16,
                        color: colorScheme.onSuccessContainer,
                      ),
                      Text(
                        l10n.aiHubCardScheduleMutationApplied,
                        style: AppTextStyle.footnote
                            .of(context, emphasized: true)
                            .copyWith(color: colorScheme.onSuccessContainer),
                      ),
                    ],
                  ),
                ),
              ),
            )
          else
            FilledButton(
              key: ValueKey('apply_mutation_${card.cardId}_$canApply'),
              onPressed: canApply ? () => unawaited(_apply()) : null,
              child: Text(l10n.aiHubCardScheduleMutationApply),
            ),
        ],
      ),
    );
  }
}

class _MemorySavedCard extends ConsumerStatefulWidget {
  const _MemorySavedCard({
    super.key,
    required this.messageId,
    required this.card,
  });

  final String messageId;
  final AiMemorySavedCard card;

  @override
  ConsumerState<_MemorySavedCard> createState() => _MemorySavedCardState();
}

class _MemorySavedCardState extends ConsumerState<_MemorySavedCard> {
  bool _undoing = false;

  Future<void> _undo() async {
    if (widget.card.undone || _undoing) return;
    final l10n = context.l10n;
    setState(() => _undoing = true);
    try {
      await ref
          .read(aiAssistantControllerProvider.notifier)
          .undoMemoryCard(widget.messageId, widget.card.cardId);
      if (!mounted) return;
      showAppToast(
        context,
        l10n.aiHubCardMemoryUndone,
        level: BannerLevel.info,
      );
    } finally {
      if (mounted) {
        setState(() => _undoing = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final colorScheme = context.colorScheme;
    final card = widget.card;
    final canUndo = !card.undone && !_undoing;
    final categoryLabel = switch (card.category) {
      AiMemoryCategory.study => l10n.aiHubMemoryCategoryAcademic,
      AiMemoryCategory.life => l10n.scheduleCategoryLife,
      AiMemoryCategory.task => l10n.aiHubMemoryCategoryTask,
      AiMemoryCategory.profile => l10n.aiHubMemoryCategoryProfile,
      AiMemoryCategory.assistantHabit => l10n.aiHubMemoryCategoryHabit,
    };

    return Card(
      radius: AppCorner.lg,
      inert: true,
      padding: figureCardPadding,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 8,
        children: [
          Row(
            spacing: 8,
            children: [
              GlyphIcon(
                AppGlyphs.sparkle,
                size: 18,
                color: card.undone
                    ? colorScheme.onSurfaceVariant
                    : colorScheme.primary,
              ),
              Expanded(
                child: Wrap(
                  spacing: 6,
                  runSpacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(
                      l10n.aiHubCardMemorySavedTitle,
                      style: AppTextStyle.subheadline
                          .of(context, emphasized: true)
                          .copyWith(color: colorScheme.onSurface),
                    ),
                    MetaChip(label: categoryLabel),
                  ],
                ),
              ),
              if (card.undone)
                MetaChip(label: l10n.aiHubCardMemoryUndone)
              else
                TonalButton(
                  key: ValueKey('undo_memory_${card.cardId}_$canUndo'),
                  size: TonalButtonSize.compact,
                  glyph: AppGlyphs.undo,
                  label: l10n.aiHubCardMemoryUndo,
                  onPressed: canUndo ? () => unawaited(_undo()) : null,
                ),
            ],
          ),
          Text(
            card.content,
            style: AppTextStyle.footnote
                .of(context)
                .copyWith(
                  color: card.undone
                      ? colorScheme.onSurfaceVariant
                      : colorScheme.onSurface,
                  decoration: card.undone ? TextDecoration.lineThrough : null,
                ),
          ),
        ],
      ),
    );
  }
}

class _ClientControlCard extends StatelessWidget {
  const _ClientControlCard({super.key, required this.card});

  final AiClientControlCard card;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final colorScheme = context.colorScheme;
    final accent = card.succeeded ? colorScheme.success : colorScheme.warning;
    final icon = card.succeeded ? AppGlyphs.checkCircle : AppGlyphs.warning;

    return Card(
      radius: AppCorner.lg,
      inert: true,
      padding: figureCardPadding,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 6,
        children: [
          Row(
            spacing: 8,
            children: [
              GlyphIcon(icon, size: 18, color: accent),
              Expanded(
                child: Text(
                  l10n.aiHubCardControlTitle,
                  style: AppTextStyle.subheadline
                      .of(context, emphasized: true)
                      .copyWith(color: colorScheme.onSurface),
                ),
              ),
              if (card.actionName.trim().isNotEmpty)
                MetaChip(label: card.actionName.trim()),
            ],
          ),
          Text(
            card.summary,
            style: AppTextStyle.footnote
                .of(context)
                .copyWith(color: colorScheme.onSurfaceVariant),
          ),
        ],
      ),
    );
  }
}

class _DeepLinkCard extends StatelessWidget {
  const _DeepLinkCard({super.key, required this.card, required this.onPressed});

  final AiDeepLinkCard card;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final colorScheme = context.colorScheme;

    return Card(
      radius: AppCorner.lg,
      padding: figureCardPadding,
      onPressed: onPressed,
      child: Row(
        spacing: 10,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 3,
              children: [
                Text(
                  card.title,
                  style: AppTextStyle.subheadline
                      .of(context, emphasized: true)
                      .copyWith(color: colorScheme.onSurface),
                ),
                if (card.subtitle.trim().isNotEmpty)
                  Text(
                    card.subtitle.trim(),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: AppTextStyle.footnote
                        .of(context)
                        .copyWith(color: colorScheme.onSurfaceVariant),
                  ),
              ],
            ),
          ),
          TonalButton(
            size: TonalButtonSize.compact,
            label: l10n.aiHubCardDeepLinkAction,
            onPressed: onPressed,
          ),
          GlyphIcon(
            AppGlyphs.chevronForward,
            size: 16,
            color: colorScheme.onSurfaceVariant,
          ),
        ],
      ),
    );
  }
}

class _PluginActionCard extends StatelessWidget {
  const _PluginActionCard({
    super.key,
    required this.card,
    required this.onPressed,
  });

  final AiPluginActionCard card;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final colorScheme = context.colorScheme;
    final glyph = PluginExtensionExecutor.glyphFor(card.iconName);
    final badgeLabel = switch (card.actionKind) {
      AiPluginActionKind.openFeatureNode => l10n.aiHubCardPluginFeatureTag,
      AiPluginActionKind.runExtension => l10n.aiHubCardPluginExtensionTag,
      AiPluginActionKind.openPluginCenter => l10n.aiHubCardPluginCenterTag,
    };
    final actionLabel = switch (card.actionKind) {
      AiPluginActionKind.openFeatureNode => l10n.aiHubCardPluginOpenNodeAction,
      AiPluginActionKind.runExtension => l10n.aiHubCardPluginRunExtensionAction,
      AiPluginActionKind.openPluginCenter =>
        l10n.aiHubCardPluginOpenCenterAction,
    };

    return Card(
      radius: AppCorner.lg,
      padding: figureCardPadding,
      onPressed: onPressed,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 8,
        children: [
          Row(
            spacing: 8,
            children: [
              DecoratedBox(
                decoration: ShapeDecoration(
                  color: colorScheme.primary.withValues(alpha: 0.12),
                  shape: AppShape.sm,
                ),
                child: Padding(
                  padding: const EdgeInsets.all(6),
                  child: GlyphIcon(glyph, size: 18, color: colorScheme.primary),
                ),
              ),
              Expanded(
                child: Wrap(
                  spacing: 6,
                  runSpacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    TonalChip(
                      label: badgeLabel,
                      color: colorScheme.primary.withValues(alpha: 0.12),
                      foregroundColor: colorScheme.primary,
                    ),
                    if (card.suiteName != null &&
                        card.suiteName!.trim().isNotEmpty)
                      MetaChip(label: card.suiteName!.trim()),
                  ],
                ),
              ),
            ],
          ),
          Row(
            spacing: 10,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: 3,
                  children: [
                    Text(
                      card.title,
                      style: AppTextStyle.subheadline
                          .of(context, emphasized: true)
                          .copyWith(color: colorScheme.onSurface),
                    ),
                    if (card.subtitle.trim().isNotEmpty)
                      Text(
                        card.subtitle.trim(),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: AppTextStyle.footnote
                            .of(context)
                            .copyWith(color: colorScheme.onSurfaceVariant),
                      ),
                  ],
                ),
              ),
              TonalButton(
                size: TonalButtonSize.compact,
                label: actionLabel,
                onPressed: onPressed,
              ),
            ],
          ),
        ],
      ),
    );
  }
}
