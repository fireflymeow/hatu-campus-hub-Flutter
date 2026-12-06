import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:hatucampushub/data/core/course.dart';
import 'package:hatucampushub/data/schedule/schedule_controller.dart';
import 'package:hatucampushub/data/schedule/schedule_models.dart';
import 'package:hatucampushub/data/schedule/schedule_quick_parser.dart';
import 'package:hatucampushub/l10n/l10n.dart';
import 'package:hatucampushub/l10n/schedule_localizations.dart';
import 'package:hatucampushub/ui/feedback/app_message.dart';
import 'package:hatucampushub/ui/icons/icons.dart';
import 'package:hatucampushub/ui/page/page_scaffold.dart';
import 'package:hatucampushub/views/schedule/schedule_form_sheet.dart';
import 'package:prism_ui/prism_ui.dart';

/// 一句话离线快录底栏（支持实时解析胶囊、快捷日期切换与无缝展开完整表单）。
Future<void> showScheduleQuickAddSheet(
  BuildContext context, {
  required ScheduleController controller,
  required DateTime defaultDate,
  required DateTime today,
  required DateTime Function() now,
  required List<String> categories,
  required List<Course> courses,
  String? initialTitle,
  ScheduleWhen? initialWhen,
  String? initialCategory,
  String? initialCourseId,
  String? initialCourseName,
  String? initialNote,
}) async {
  final outcome = await showFormSheet<_QuickAddOutcome>(
    context: context,
    props: const SheetProps(detents: [0.46, 0.72]),
    builder: (_) => _ScheduleQuickAddSheet(
      controller: controller,
      defaultDate: defaultDate,
      today: today,
      now: now,
      categories: categories,
      courses: courses,
      initialTitle: initialTitle,
      initialWhen: initialWhen,
      initialCategory: initialCategory,
      initialCourseId: initialCourseId,
      initialCourseName: initialCourseName,
      initialNote: initialNote,
    ),
  );
  if (!context.mounted || outcome == null) {
    return;
  }
  switch (outcome) {
    case _QuickAddSaved():
      showAppToast(
        context,
        context.l10n.scheduleAddedToast,
        level: BannerLevel.success,
      );
    case _QuickAddExpand():
      final formOutcome = await showScheduleFormSheet(
        context,
        defaultDate: switch (outcome.when) {
          ScheduleOnDay(:final date) => date,
          ScheduleUnscheduled() => calendarDay(defaultDate),
        },
        today: today,
        now: now,
        categories: categories,
        courses: courses,
        initialTitle: outcome.title,
        initialWhen: outcome.when,
        initialQuadrant: outcome.quadrant,
        initialCategory: outcome.category,
        initialCourseId: outcome.courseId,
        initialCourseName: outcome.courseName,
        initialNote: outcome.note,
        initialCountdown: outcome.isCountdown,
      );
      if (!context.mounted || formOutcome == null) {
        return;
      }
      if (formOutcome case ScheduleFormSaved(:final task)) {
        try {
          await controller.saveTask(task);
          if (context.mounted) {
            showAppToast(
              context,
              context.l10n.scheduleAddedToast,
              level: BannerLevel.success,
            );
          }
        } catch (_) {
          if (context.mounted) {
            showAppToast(
              context,
              context.l10n.scheduleSaveFailed,
              level: BannerLevel.error,
            );
          }
        }
      }
  }
}

sealed class _QuickAddOutcome {
  const _QuickAddOutcome();
}

final class _QuickAddSaved extends _QuickAddOutcome {
  const _QuickAddSaved();
}

final class _QuickAddExpand extends _QuickAddOutcome {
  const _QuickAddExpand({
    required this.title,
    required this.when,
    required this.quadrant,
    required this.category,
    required this.courseId,
    required this.courseName,
    required this.note,
    required this.isCountdown,
  });

  final String title;
  final ScheduleWhen when;
  final Quadrant quadrant;
  final String category;
  final String courseId;
  final String courseName;
  final String note;
  final bool isCountdown;
}

sealed class _DateChoice {
  const _DateChoice();
}

final class _AutoDateChoice extends _DateChoice {
  const _AutoDateChoice();
}

final class _UnscheduledDateChoice extends _DateChoice {
  const _UnscheduledDateChoice();
}

final class _FixedDayChoice extends _DateChoice {
  const _FixedDayChoice(this.day);
  final DateTime day;
}

class _ScheduleQuickAddSheet extends StatefulWidget {
  const _ScheduleQuickAddSheet({
    required this.controller,
    required this.defaultDate,
    required this.today,
    required this.now,
    required this.categories,
    required this.courses,
    this.initialTitle,
    this.initialWhen,
    this.initialCategory,
    this.initialCourseId,
    this.initialCourseName,
    this.initialNote,
  });

  final ScheduleController controller;
  final DateTime defaultDate;
  final DateTime today;
  final DateTime Function() now;
  final List<String> categories;
  final List<Course> courses;
  final String? initialTitle;
  final ScheduleWhen? initialWhen;
  final String? initialCategory;
  final String? initialCourseId;
  final String? initialCourseName;
  final String? initialNote;

  @override
  State<_ScheduleQuickAddSheet> createState() => _ScheduleQuickAddSheetState();
}

class _ScheduleQuickAddSheetState extends State<_ScheduleQuickAddSheet> {
  late final TextEditingController _inputController;
  late final List<String> _courseNames;
  late QuickScheduleDraft _draft;
  _DateChoice _dateChoice = const _AutoDateChoice();
  var _isCountdown = false;
  var _saving = false;

  @override
  void initState() {
    super.initState();
    final seenNames = <String>{};
    _courseNames = [
      for (final course in widget.courses)
        if (course.name.trim().isNotEmpty && seenNames.add(course.name.trim()))
          course.name.trim(),
    ];
    _inputController = TextEditingController(text: widget.initialTitle ?? '');
    _draft = _parseCurrent(_inputController.text);
    _inputController.addListener(_handleInputChanged);
  }

  @override
  void dispose() {
    _inputController
      ..removeListener(_handleInputChanged)
      ..dispose();
    super.dispose();
  }

  QuickScheduleDraft _parseCurrent(String text) => parseQuickScheduleInput(
    text,
    now: widget.now(),
    courseNames: _courseNames,
    categories: widget.categories,
  );

  void _handleInputChanged() {
    setState(() {
      _draft = _parseCurrent(_inputController.text);
    });
  }

  ScheduleWhen _resolveWhen() {
    final parsedWhen = _draft.when;
    final parsedTime = switch (parsedWhen) {
      ScheduleOnDay(:final time) => time,
      _ => switch (widget.initialWhen) {
        ScheduleOnDay(:final time) => time,
        _ => null,
      },
    };
    return switch (_dateChoice) {
      _UnscheduledDateChoice() => const ScheduleUnscheduled(),
      _FixedDayChoice(:final day) => ScheduleOnDay(day, time: parsedTime),
      _AutoDateChoice() =>
        parsedWhen ??
            widget.initialWhen ??
            ScheduleOnDay(calendarDay(widget.defaultDate)),
    };
  }

  ({String id, String name}) _resolveCourse() {
    final parsedName = _draft.courseName;
    if (parsedName != null && parsedName.isNotEmpty) {
      for (final course in widget.courses) {
        if (course.name.trim() == parsedName) {
          return (id: scheduleCourseId(course), name: parsedName);
        }
      }
      return (id: '', name: parsedName);
    }
    final fallbackName = widget.initialCourseName?.trim() ?? '';
    final fallbackId = widget.initialCourseId?.trim() ?? '';
    if (fallbackName.isEmpty && fallbackId.isEmpty) {
      return (id: '', name: '');
    }
    return (id: fallbackId, name: fallbackName);
  }

  String _resolveTitle() {
    final parsed = _draft.title.trim();
    if (parsed.isNotEmpty) {
      return parsed;
    }
    return _inputController.text.trim();
  }

  String _resolveCategory() {
    final candidate =
        _draft.category?.trim() ?? widget.initialCategory?.trim() ?? '';
    return candidate.isNotEmpty ? candidate : builtInCategories.last;
  }

  Quadrant _resolveQuadrant() => _draft.quadrant ?? Quadrant.important;

  String _resolveNote() {
    final parsed = _draft.note.trim();
    if (parsed.isNotEmpty) {
      return parsed;
    }
    return widget.initialNote?.trim() ?? '';
  }

  DateTime _nextMonday(DateTime today) {
    final daysUntilMonday = DateTime.monday - today.weekday + 7;
    return today.add(Duration(days: daysUntilMonday));
  }

  Future<void> _save() async {
    if (_saving) {
      return;
    }
    final title = _resolveTitle();
    if (title.isEmpty) {
      return;
    }
    final when = _resolveWhen();
    final course = _resolveCourse();
    final moment = widget.now();
    final task = ScheduleTask(
      id: 'task_${moment.millisecondsSinceEpoch}_${moment.microsecond}',
      title: title,
      when: when,
      quadrant: _resolveQuadrant(),
      note: _resolveNote(),
      courseId: course.id,
      courseName: course.name,
      category: _resolveCategory(),
      isCountdown: when is ScheduleOnDay && _isCountdown,
      createdAt: moment.millisecondsSinceEpoch,
    );
    setState(() => _saving = true);
    try {
      await widget.controller.saveTask(task);
      if (mounted) {
        Navigator.of(context).pop(const _QuickAddSaved());
      }
    } catch (_) {
      if (mounted) {
        setState(() => _saving = false);
        showAppToast(
          context,
          context.l10n.scheduleSaveFailed,
          level: BannerLevel.error,
        );
      }
    }
  }

  void _expandForm() {
    final course = _resolveCourse();
    final when = _resolveWhen();
    Navigator.of(context).pop(
      _QuickAddExpand(
        title: _resolveTitle(),
        when: when,
        quadrant: _resolveQuadrant(),
        category: _resolveCategory(),
        courseId: course.id,
        courseName: course.name,
        note: _resolveNote(),
        isCountdown: when is ScheduleOnDay && _isCountdown,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final colorScheme = context.colorScheme;
    final resolvedWhen = _resolveWhen();
    final resolvedDate = switch (resolvedWhen) {
      ScheduleOnDay(:final date) => date,
      ScheduleUnscheduled() => null,
    };
    final tomorrow = widget.today.add(const Duration(days: 1));
    final nextMonday = _nextMonday(widget.today);
    final tokens = _draft.tokens;

    return PageScaffold(
      title: l10n.scheduleAddAction,
      resizeToAvoidBottomInset: true,
      body: Builder(
        builder: (context) => SingleChildScrollView(
          padding: context.listInsets.page(
            top: context.contentTopPadding,
            bottom: 20 + context.bottomInset,
          ),
          child: FilledInputTheme(
            borderRadius: AppRadius.md,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 12,
              children: [
                TextField(
                  controller: _inputController,
                  autofocus: true,
                  maxLines: 1,
                  textInputAction: TextInputAction.done,
                  onSubmitted: (_) => unawaited(_save()),
                  decoration: InputDecoration(
                    hintText: l10n.scheduleQuickAddHint,
                  ),
                ),
                if (tokens.isNotEmpty)
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      for (final token in tokens)
                        _QuickTokenPill(
                          token: token,
                          resolvedDate: resolvedDate,
                          today: widget.today,
                          resolvedQuadrant: _resolveQuadrant(),
                        ),
                    ],
                  ),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    Chip(
                      label: l10n.classroomDateToday,
                      selected: resolvedDate == widget.today,
                      onPressed: () => setState(
                        () => _dateChoice = _FixedDayChoice(widget.today),
                      ),
                    ),
                    Chip(
                      label: l10n.classroomDateTomorrow,
                      selected: resolvedDate == tomorrow,
                      onPressed: () => setState(
                        () => _dateChoice = _FixedDayChoice(tomorrow),
                      ),
                    ),
                    Chip(
                      label: l10n.scheduleDateNextMonday,
                      selected: resolvedDate == nextMonday,
                      onPressed: () => setState(
                        () => _dateChoice = _FixedDayChoice(nextMonday),
                      ),
                    ),
                    Chip(
                      label: l10n.scheduleDateUnscheduled,
                      selected: resolvedWhen is ScheduleUnscheduled,
                      onPressed: () => setState(() {
                        _dateChoice = const _UnscheduledDateChoice();
                        _isCountdown = false;
                      }),
                    ),
                    if (resolvedWhen is ScheduleOnDay)
                      Chip(
                        label: l10n.scheduleFieldCountdown,
                        selected: _isCountdown,
                        onPressed: () =>
                            setState(() => _isCountdown = !_isCountdown),
                      ),
                  ],
                ),
                Row(
                  children: [
                    TonalButton(
                      glyph: AppGlyphs.edit,
                      label: l10n.scheduleQuickAddExpandForm,
                      onPressed: _expandForm,
                    ),
                    const Spacer(),
                    ValueListenableBuilder<TextEditingValue>(
                      valueListenable: _inputController,
                      builder: (context, value, _) {
                        final canSave =
                            !_saving && value.text.trim().isNotEmpty;
                        return FilledButton(
                          key: ValueKey(canSave),
                          onPressed: canSave ? () => unawaited(_save()) : null,
                          child: Text(
                            l10n.coreActionSave,
                            style: AppTextStyle.subheadline
                                .of(context, emphasized: true)
                                .copyWith(
                                  color: canSave
                                      ? colorScheme.onPrimary
                                      : colorScheme.onSurfaceVariant,
                                ),
                          ),
                        );
                      },
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _QuickTokenPill extends StatelessWidget {
  const _QuickTokenPill({
    required this.token,
    required this.resolvedDate,
    required this.today,
    required this.resolvedQuadrant,
  });

  final QuickParsedToken token;
  final DateTime? resolvedDate;
  final DateTime today;
  final Quadrant resolvedQuadrant;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final colorScheme = context.colorScheme;
    final (glyph, label) = switch (token.kind) {
      QuickTokenKind.date => (
        HatuGlyphs.calendar,
        l10n.formatScheduleDateOrUnscheduled(resolvedDate, today),
      ),
      QuickTokenKind.time => (
        AppGlyphs.clock,
        l10n.formatScheduleTime(token.label),
      ),
      QuickTokenKind.category => (
        AppGlyphs.layers,
        l10n.scheduleCategoryLabel(token.label),
      ),
      QuickTokenKind.course => (HatuGlyphs.bookOpen, token.label),
      QuickTokenKind.quadrant => (
        HatuGlyphs.grid2x2,
        l10n.scheduleQuadrantLabel(resolvedQuadrant),
      ),
    };
    return DecoratedBox(
      decoration: ShapeDecoration(
        color: colorScheme.primary.withValues(alpha: 0.12),
        shape: AppShape.sm,
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          spacing: 4,
          children: [
            GlyphIcon(glyph, size: 13, color: colorScheme.primary),
            Text(
              label,
              style: AppTextStyle.caption1
                  .of(context, emphasized: true)
                  .copyWith(color: colorScheme.primary),
            ),
          ],
        ),
      ),
    );
  }
}
