import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hatucampushub/data/core/course.dart';
import 'package:hatucampushub/data/schedule/schedule_controller.dart';
import 'package:hatucampushub/data/schedule/schedule_models.dart';
import 'package:hatucampushub/data/schedule/schedule_provider.dart';
import 'package:hatucampushub/l10n/l10n.dart';
import 'package:hatucampushub/l10n/schedule_localizations.dart';
import 'package:hatucampushub/ui/feedback/app_message.dart';
import 'package:hatucampushub/ui/icons/icons.dart';
import 'package:hatucampushub/ui/page/page_scaffold.dart';
import 'package:hatucampushub/views/ai/ai_composer_bar.dart';
import 'package:prism_ui/prism_ui.dart';

import 'schedule_form_sheet.dart';

class ScheduleAiImportView extends ConsumerStatefulWidget {
  const ScheduleAiImportView({
    super.key,
    required this.controller,
    required this.now,
    required this.courses,
    required this.onOpenSettings,
  });

  final ScheduleController controller;
  final DateTime Function() now;
  final List<Course> courses;
  final Future<void> Function() onOpenSettings;

  @override
  ConsumerState<ScheduleAiImportView> createState() =>
      _ScheduleAiImportViewState();
}

class _ScheduleAiImportViewState extends ConsumerState<ScheduleAiImportView> {
  final _excluded = <String>{};
  var _saving = false;
  var _exampleSelection = 0;

  ScheduleController get _controller => widget.controller;
  DateTime get _today => scheduleDay(widget.now());

  @override
  void dispose() {
    _controller.cancelImport();
    scheduleMicrotask(_controller.dismissPreview);
    super.dispose();
  }

  Future<void> _parse(String text) async {
    if (_saving || _controller.importing) return;
    _excluded.clear();
    _controller.dismissPreview();
    FocusScope.of(context).unfocus();
    await _controller.runImport(
      text,
      courseNames: [for (final course in widget.courses) course.name],
    );
  }

  Future<void> _edit(ScheduleTask task) async {
    final outcome = await showScheduleFormSheet(
      context,
      initial: task,
      defaultDate: task.date ?? _today,
      today: _today,
      now: widget.now,
      categories: _controller.data.categories,
      courses: widget.courses,
    );
    if (!mounted) return;
    switch (outcome) {
      case ScheduleFormSaved(:final task):
        _controller.editPreview(task);
      case ScheduleFormDeleted(:final id):
        _controller.deletePreview(id);
      case null:
        break;
    }
  }

  Future<void> _save(List<ScheduleTask> tasks) async {
    if (_saving || tasks.isEmpty) return;
    setState(() => _saving = true);
    try {
      await _controller.confirmImport(
        selectedIds: tasks.map((task) => task.id).toSet(),
      );
      if (mounted) Navigator.of(context).pop();
    } on Object {
      if (mounted) {
        showAppToast(
          context,
          context.l10n.scheduleAiImportSaveFailed,
          level: BannerLevel.error,
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  bool _conflicts(ScheduleTask task, List<ScheduleTask> selected) {
    final date = task.date;
    final time = task.time;
    if (date == null || time == null) return false;
    return _controller.data
            .occurrencesOn(date)
            .any((item) => !item.done && item.task.time == time) ||
        selected.any(
          (item) =>
              item.id != task.id && item.occursOn(date) && item.time == time,
        );
  }

  @override
  Widget build(BuildContext context) {
    final configured = ref.watch(scheduleAiConfiguredProvider);
    final l10n = context.l10n;
    return ListenableBuilder(
      listenable: _controller,
      builder: (context, _) {
        final tasks = _controller.preview ?? const <ScheduleTask>[];
        final selected = tasks
            .where((task) => !_excluded.contains(task.id))
            .toList();
        final canSave = selected.isNotEmpty && !_saving;
        final failure = _controller.importError;
        return PageScaffold(
          title: l10n.scheduleAiImportTitle,
          floatingBar: false,
          isLoading: _controller.importing || _saving || configured.isLoading,
          body: Builder(
            builder: (context) => Padding(
              padding: context.listInsets.page(
                top: context.contentTopPadding + 8,
                bottom: context.bottomInset + 12,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(
                    child: ListView(
                      padding: EdgeInsets.zero,
                      children: [
                        if (configured.value != true && !configured.isLoading)
                          Column(
                            spacing: 12,
                            children: [
                              Text(l10n.scheduleImportErrorMissingKey),
                              TonalButton(
                                label: l10n.scheduleAiImportSettings,
                                onPressed: () =>
                                    unawaited(widget.onOpenSettings()),
                              ),
                            ],
                          )
                        else if (_controller.importing)
                          Text(l10n.scheduleImportingHint)
                        else if (configured.value == true && tasks.isEmpty) ...[
                          Text(
                            failure == null
                                ? l10n.scheduleAiImportHint
                                : l10n.formatImportFailure(failure),
                          ),
                          const SizedBox(height: 12),
                          Card(
                            onPressed: () =>
                                setState(() => _exampleSelection++),
                            padding: const EdgeInsets.all(12),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              spacing: 4,
                              children: [
                                Text(
                                  l10n.scheduleAiImportUseExample,
                                  style: AppTextStyle.caption1.of(context),
                                ),
                                Text(
                                  l10n.scheduleAiImportExample,
                                  style: AppTextStyle.body.of(context),
                                ),
                              ],
                            ),
                          ),
                        ] else ...[
                          if (tasks.isNotEmpty)
                            Text(
                              l10n.scheduleImportPreviewHint,
                              style: AppTextStyle.footnote
                                  .of(context, emphasized: true)
                                  .copyWith(
                                    color: context.colorScheme.onSurfaceVariant,
                                  ),
                            ),
                          for (final task in tasks)
                            Padding(
                              padding: const EdgeInsets.only(top: 8),
                              child: _DraftCard(
                                key: ValueKey('preview:${task.id}'),
                                task: task,
                                today: _today,
                                selected: !_excluded.contains(task.id),
                                conflict: _conflicts(task, selected),
                                onToggle: _saving
                                    ? null
                                    : (checked) => setState(() {
                                        if (checked == true) {
                                          _excluded.remove(task.id);
                                        } else {
                                          _excluded.add(task.id);
                                        }
                                      }),
                                onEdit: _saving
                                    ? null
                                    : () => unawaited(_edit(task)),
                                onDelete: _saving
                                    ? null
                                    : () => _controller.deletePreview(task.id),
                              ),
                            ),
                        ],
                      ],
                    ),
                  ),
                  if (tasks.isNotEmpty)
                    FilledButton(
                      key: ValueKey(canSave),
                      onPressed: canSave
                          ? () => unawaited(_save(selected))
                          : null,
                      child: Text(l10n.scheduleImportConfirm),
                    ),
                  if (configured.value == true)
                    AiComposerBar(
                      key: ValueKey(_exampleSelection),
                      compact: true,
                      autofocus: _exampleSelection > 0,
                      initialText: _exampleSelection == 0
                          ? ''
                          : l10n.scheduleAiImportExample,
                      onOpenAiSettings: () =>
                          unawaited(widget.onOpenSettings()),
                      onSubmitText: (text) => unawaited(_parse(text)),
                      submitBusy: _controller.importing || _saving,
                      inputPlaceholder: l10n.scheduleImportInputHint,
                    ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

class _DraftCard extends StatelessWidget {
  const _DraftCard({
    super.key,
    required this.task,
    required this.today,
    required this.selected,
    required this.conflict,
    required this.onToggle,
    required this.onEdit,
    required this.onDelete,
  });

  final ScheduleTask task;
  final DateTime today;
  final bool selected;
  final bool conflict;
  final ValueChanged<bool?>? onToggle;
  final VoidCallback? onEdit;
  final VoidCallback? onDelete;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final title = task.title;
    final details = [
      l10n.formatScheduleDateOrUnscheduled(task.date, today),
      l10n.formatScheduleTime(task.time),
      if (task.reminderMinutes != null)
        l10n.formatScheduleReminder(task.reminderMinutes),
    ].join(' · ');
    final warnings = [
      if (task.date == null) l10n.scheduleAiImportNoDate,
      if (task.time == null) l10n.scheduleAiImportNoTime,
      if (conflict) l10n.scheduleAiImportConflict,
    ];
    return Card(
      radius: AppCorner.md,
      inert: onEdit == null,
      onPressed: onEdit,
      child: Row(
        children: [
          Semantics(
            label: l10n.scheduleAiImportSelect(title),
            child: Checkbox(value: selected, onChanged: onToggle),
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 4,
              children: [
                Text(
                  title,
                  style: AppTextStyle.body.of(context, emphasized: true),
                ),
                Text(details, style: AppTextStyle.footnote.of(context)),
                if (task.note.isNotEmpty)
                  Text(task.note, maxLines: 2, overflow: TextOverflow.ellipsis),
                if (warnings.isNotEmpty)
                  Text(
                    warnings.join(' · '),
                    style: AppTextStyle.footnote
                        .of(context)
                        .copyWith(color: context.colorScheme.warning),
                  ),
              ],
            ),
          ),
          IconButton(
            key: ValueKey(onDelete != null),
            tooltip: l10n.scheduleDeleteTaskSemantics(title),
            onPressed: onDelete,
            icon: const GlyphIcon(Glyphs.close),
          ),
        ],
      ),
    );
  }
}
