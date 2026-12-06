import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:hatucampushub/data/core/course.dart';
import 'package:hatucampushub/data/schedule/schedule_homework_projection.dart';
import 'package:hatucampushub/data/schedule/schedule_models.dart';
import 'package:hatucampushub/l10n/l10n.dart';
import 'package:hatucampushub/l10n/schedule_localizations.dart';
import 'package:hatucampushub/ui/icons/icons.dart';
import 'package:hatucampushub/ui/page/page_scaffold.dart';
import 'package:prism_ui/prism_ui.dart';

final _idRandom = math.Random.secure();
var _idSequence = 0;

String _nextScheduleId(String prefix, DateTime now) =>
    '${prefix}_${now.microsecondsSinceEpoch}_${_idSequence++}_${_idRandom.nextInt(1 << 20)}';

const _timeQuickPresets = ['08:00', '12:00', '14:00', '18:00', '20:00'];
const _reminderPresets = <int?>[null, 0, 15, 30, 60];
const _repeatOptions = <RepeatKind?>[
  null,
  RepeatKind.daily,
  RepeatKind.weekly,
  RepeatKind.biweekly,
  RepeatKind.monthly,
  RepeatKind.yearly,
];

sealed class ScheduleFormOutcome {
  const ScheduleFormOutcome();
}

final class ScheduleFormSaved extends ScheduleFormOutcome {
  const ScheduleFormSaved(this.task);
  final ScheduleTask task;
}

final class ScheduleFormDeleted extends ScheduleFormOutcome {
  const ScheduleFormDeleted(this.id);
  final String id;
}

Future<ScheduleFormOutcome?> showScheduleFormSheet(
  BuildContext context, {
  ScheduleTask? initial,
  required DateTime defaultDate,
  required DateTime today,
  required DateTime Function() now,
  required List<String> categories,
  required List<Course> courses,
  String? initialTitle,
  ScheduleWhen? initialWhen,
  Quadrant? initialQuadrant,
  String? initialCategory,
  String? initialCourseId,
  String? initialCourseName,
  String? initialNote,
  bool? initialCountdown,
}) {
  return showFormSheet<ScheduleFormOutcome>(
    context: context,
    props: const SheetProps(detents: [0.88, 0.95]),
    builder: (_) => ScheduleFormSheet(
      initial: initial,
      defaultDate: defaultDate,
      today: today,
      now: now,
      categories: categories,
      courses: courses,
      initialTitle: initialTitle,
      initialWhen: initialWhen,
      initialQuadrant: initialQuadrant,
      initialCategory: initialCategory,
      initialCourseId: initialCourseId,
      initialCourseName: initialCourseName,
      initialNote: initialNote,
      initialCountdown: initialCountdown,
    ),
  );
}

class ScheduleFormSheet extends StatefulWidget {
  const ScheduleFormSheet({
    super.key,
    this.initial,
    required this.defaultDate,
    required this.today,
    required this.now,
    required this.categories,
    required this.courses,
    this.initialTitle,
    this.initialWhen,
    this.initialQuadrant,
    this.initialCategory,
    this.initialCourseId,
    this.initialCourseName,
    this.initialNote,
    this.initialCountdown,
  });

  final ScheduleTask? initial;
  final DateTime defaultDate;
  final DateTime today;
  final DateTime Function() now;
  final List<String> categories;
  final List<Course> courses;
  final String? initialTitle;
  final ScheduleWhen? initialWhen;
  final Quadrant? initialQuadrant;
  final String? initialCategory;
  final String? initialCourseId;
  final String? initialCourseName;
  final String? initialNote;
  final bool? initialCountdown;

  @override
  State<ScheduleFormSheet> createState() => _ScheduleFormSheetState();
}

class _ScheduleFormSheetState extends State<ScheduleFormSheet> {
  late final TextEditingController _titleController;
  late final TextEditingController _noteController;
  late final TextEditingController _newCategoryController;
  late final TextEditingController _subtaskController;
  late final TextEditingController _hourController;
  late final TextEditingController _minuteController;

  late bool _isUnscheduled;
  late bool _isCountdown;
  late DateTime _date;
  late DateTime _calendarMonth;
  String? _time;
  late Quadrant _quadrant;
  int? _reminderMinutes;
  late String _category;
  RepeatRule? _repeat;
  DateTime? _repeatUntil;
  late DateTime _repeatUntilMonth;
  late String _courseId;
  late String _courseName;
  late List<ScheduleSubtask> _subtasks;

  var _datePickerOpen = false;
  var _timePickerOpen = false;
  var _repeatUntilPickerOpen = false;
  var _customTimeOpen = false;
  var _customTimeInvalid = false;
  var _newCategoryOpen = false;

  late List<(String, String)> _baseCourseEntries;
  late Set<String> _baseCourseIds;

  void _rebuildCourseEntries() {
    final entries = <(String, String)>[];
    final seen = <String>{};
    for (final course in widget.courses) {
      final key = scheduleCourseId(course).trim();
      final name = course.name.trim();
      if (key.isEmpty || name.isEmpty || !seen.add(key)) {
        continue;
      }
      entries.add((key, name));
    }
    _baseCourseEntries = entries;
    _baseCourseIds = seen;
  }

  @override
  void initState() {
    super.initState();
    final initial = widget.initial;
    final initialWhen = initial?.when ?? widget.initialWhen;
    _titleController = TextEditingController(
      text: initial?.title ?? widget.initialTitle ?? '',
    );
    _noteController = TextEditingController(
      text: initial?.note ?? widget.initialNote ?? '',
    );
    _newCategoryController = TextEditingController();
    _subtaskController = TextEditingController();

    _isUnscheduled = initialWhen is ScheduleUnscheduled;
    _date = switch (initialWhen) {
      ScheduleOnDay(:final date) => calendarDay(date),
      ScheduleUnscheduled() || null => calendarDay(widget.defaultDate),
    };
    _calendarMonth = DateTime.utc(_date.year, _date.month, 1);
    _time = switch (initialWhen) {
      ScheduleOnDay(:final time) => time,
      ScheduleUnscheduled() || null => null,
    };
    _quadrant =
        initial?.quadrant ?? widget.initialQuadrant ?? Quadrant.important;
    _reminderMinutes = _isUnscheduled ? null : initial?.reminderMinutes;
    _category =
        initial?.category ?? widget.initialCategory ?? builtInCategories.last;
    _isCountdown =
        !_isUnscheduled &&
        (initial?.isCountdown ?? widget.initialCountdown ?? false);
    _repeat = (_isUnscheduled || _isCountdown) ? null : initial?.repeat;
    _repeatUntil = _repeat?.until;
    final untilAnchor = _repeatUntil ?? _date;
    _repeatUntilMonth = DateTime.utc(untilAnchor.year, untilAnchor.month, 1);
    _courseId = initial?.courseId ?? widget.initialCourseId ?? '';
    _courseName = initial?.courseName ?? widget.initialCourseName ?? '';
    _subtasks = [...(initial?.subtasks ?? const <ScheduleSubtask>[])];
    _rebuildCourseEntries();

    final parsedHour = _time == null ? 9 : int.parse(_time!.substring(0, 2));
    final parsedMinute = _time == null ? 0 : int.parse(_time!.substring(3, 5));
    _hourController = TextEditingController(
      text: parsedHour.toString().padLeft(2, '0'),
    );
    _minuteController = TextEditingController(
      text: parsedMinute.toString().padLeft(2, '0'),
    );
  }

  @override
  void didUpdateWidget(ScheduleFormSheet oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.courses, widget.courses)) {
      _rebuildCourseEntries();
    }
  }

  @override
  void dispose() {
    _titleController.dispose();
    _noteController.dispose();
    _newCategoryController.dispose();
    _subtaskController.dispose();
    _hourController.dispose();
    _minuteController.dispose();
    super.dispose();
  }

  void _save() {
    final title = _titleController.text.trim();
    if (title.isEmpty) {
      return;
    }
    // 自定义时间面板展开却没点「应用」：按同样规则解析校验，非法就留在表单。
    if (!_isUnscheduled && _customTimeOpen && !_applyCustomTime()) {
      return;
    }
    final existing = widget.initial;
    final moment = widget.now();
    final when = _isUnscheduled
        ? const ScheduleUnscheduled()
        : ScheduleOnDay(_date, time: _time);
    final repeat = (_isUnscheduled || _isCountdown)
        ? null
        : switch (_repeat) {
            final rule?
                when rule.kind == RepeatKind.weekly && rule.weekdays.isEmpty =>
              RepeatRule(RepeatKind.weekly, {_date.weekday}, _repeatUntil),
            final rule? => RepeatRule(rule.kind, rule.weekdays, _repeatUntil),
            null => null,
          };
    final task = ScheduleTask(
      id: existing?.id ?? _nextScheduleId('task', moment),
      title: title,
      when: when,
      quadrant: _quadrant,
      note: _noteController.text.trim(),
      courseId: _courseId,
      courseName: _courseName,
      category: _category.trim().isEmpty
          ? builtInCategories.last
          : _category.trim(),
      repeat: repeat,
      subtasks: _subtasks,
      reminderMinutes: _isUnscheduled ? null : _reminderMinutes,
      isCountdown: !_isUnscheduled && _isCountdown,
      done: existing?.done ?? false,
      doneAt: existing?.doneAt ?? 0,
      createdAt: existing?.createdAt ?? moment.millisecondsSinceEpoch,
      doneDates: existing?.doneDates ?? const {},
    );
    Navigator.of(context).pop(ScheduleFormSaved(task));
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

  void _selectDate(DateTime next) {
    final day = calendarDay(next);
    setState(() {
      _isUnscheduled = false;
      _date = day;
      _calendarMonth = DateTime.utc(day.year, day.month, 1);
    });
  }

  void _selectUnscheduled() {
    setState(() {
      _isUnscheduled = true;
      _time = null;
      _reminderMinutes = null;
      _repeat = null;
      _repeatUntil = null;
      _isCountdown = false;
      _datePickerOpen = false;
      _timePickerOpen = false;
      _customTimeOpen = false;
      _repeatUntilPickerOpen = false;
    });
  }

  void _shiftRepeatUntilMonth(int delta) {
    var year = _repeatUntilMonth.year;
    var month = _repeatUntilMonth.month + delta;
    while (month < 1) {
      month += 12;
      year--;
    }
    while (month > 12) {
      month -= 12;
      year++;
    }
    setState(() => _repeatUntilMonth = DateTime.utc(year, month, 1));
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

  void _addCustomCategory() {
    final name = _newCategoryController.text.trim();
    if (name.isEmpty) {
      return;
    }
    setState(() {
      _category = name;
      _newCategoryController.clear();
      _newCategoryOpen = false;
    });
  }

  void _addSubtask() {
    final title = _subtaskController.text.trim();
    if (title.isEmpty) {
      return;
    }
    final moment = widget.now();
    setState(() {
      _subtasks = [
        ..._subtasks,
        (id: _nextScheduleId('sub', moment), title: title, done: false),
      ];
      _subtaskController.clear();
    });
  }

  void _toggleSubtask(int index) {
    final target = _subtasks[index];
    setState(() {
      _subtasks = [
        for (var i = 0; i < _subtasks.length; i++)
          if (i == index)
            (id: target.id, title: target.title, done: !target.done)
          else
            _subtasks[i],
      ];
    });
  }

  void _deleteSubtask(int index) {
    setState(() {
      _subtasks = [
        for (var i = 0; i < _subtasks.length; i++)
          if (i != index) _subtasks[i],
      ];
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final colorScheme = context.colorScheme;
    final initial = widget.initial;

    final categoryOptions = <String>{
      ...widget.categories.map((item) => item.trim()),
      _category.trim(),
    }.where((item) => item.isNotEmpty).toList();

    final reminderOptions = <int?>[
      ..._reminderPresets,
      if (_reminderMinutes != null &&
          !_reminderPresets.contains(_reminderMinutes))
        _reminderMinutes,
    ];

    final courseEntries =
        _courseId.isNotEmpty &&
            _courseName.isNotEmpty &&
            !_baseCourseIds.contains(_courseId)
        ? [(_courseId, _courseName), ..._baseCourseEntries]
        : _baseCourseEntries;

    return PageScaffold(
      title: initial == null ? l10n.scheduleAddAction : l10n.scheduleEditTitle,
      resizeToAvoidBottomInset: true,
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
                _FormFieldLabel(
                  label: l10n.scheduleFieldTitle,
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
                    title: Text(l10n.scheduleFieldDate),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      spacing: 4,
                      children: [
                        Text(
                          _isUnscheduled
                              ? l10n.scheduleDateUnscheduled
                              : l10n.formatScheduleDate(_date, widget.today),
                          style: AppTextStyle.subheadline
                              .of(context)
                              .toTabular
                              .copyWith(color: colorScheme.onSurfaceVariant),
                        ),
                        GlyphIcon(
                          _datePickerOpen
                              ? AppGlyphs.chevronUp
                              : Glyphs.chevronDown,
                          size: 16,
                          color: colorScheme.onSurfaceVariant,
                        ),
                      ],
                    ),
                    onPressed: () =>
                        setState(() => _datePickerOpen = !_datePickerOpen),
                  ),
                  if (!_isUnscheduled)
                    DecorationListItem(
                      leading: const GlyphIcon(AppGlyphs.clock),
                      title: Text(l10n.scheduleFieldTime),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        spacing: 4,
                        children: [
                          Text(
                            l10n.formatScheduleTime(_time),
                            style: AppTextStyle.subheadline
                                .of(context)
                                .toTabular
                                .copyWith(color: colorScheme.onSurfaceVariant),
                          ),
                          GlyphIcon(
                            _timePickerOpen
                                ? AppGlyphs.chevronUp
                                : Glyphs.chevronDown,
                            size: 16,
                            color: colorScheme.onSurfaceVariant,
                          ),
                        ],
                      ),
                      onPressed: () =>
                          setState(() => _timePickerOpen = !_timePickerOpen),
                    ),
                  if (!_isUnscheduled)
                    DecorationListItem(
                      leading: const GlyphIcon(HatuGlyphs.calendarDays),
                      title: Text(l10n.scheduleFieldCountdown),
                      subtitle: Text(l10n.scheduleFieldCountdownHint),
                      trailing: Switch(
                        value: _isCountdown,
                        semanticLabel: l10n.scheduleFieldCountdown,
                        onChanged: (enabled) => setState(() {
                          _isCountdown = enabled;
                          if (enabled) {
                            _repeat = null;
                            _repeatUntil = null;
                            _repeatUntilPickerOpen = false;
                          }
                        }),
                      ),
                    ),
                ]),
                if (_datePickerOpen) _buildInlineDatePicker(context),
                if (!_isUnscheduled && _timePickerOpen)
                  _buildInlineTimePicker(context),
                _FormFieldLabel(
                  label: l10n.scheduleFieldQuadrant,
                  child: Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final quadrant in Quadrant.values)
                        Chip(
                          label: l10n.scheduleQuadrantLabel(quadrant),
                          selected: _quadrant == quadrant,
                          onPressed: () => setState(() => _quadrant = quadrant),
                        ),
                    ],
                  ),
                ),
                if (!_isUnscheduled)
                  _FormFieldLabel(
                    label: l10n.scheduleFieldReminder,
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
                _FormFieldLabel(
                  label: l10n.scheduleFieldCategory,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    spacing: 8,
                    children: [
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          for (final name in categoryOptions)
                            Chip(
                              label: l10n.scheduleCategoryLabel(name),
                              selected: _category == name,
                              onPressed: () => setState(() => _category = name),
                            ),
                          Chip(
                            label: l10n.scheduleCategoryAdd,
                            selected: _newCategoryOpen,
                            onPressed: () => setState(
                              () => _newCategoryOpen = !_newCategoryOpen,
                            ),
                          ),
                        ],
                      ),
                      if (_newCategoryOpen)
                        Row(
                          spacing: 8,
                          children: [
                            Expanded(
                              child: TextField(
                                controller: _newCategoryController,
                                textInputAction: TextInputAction.done,
                                decoration: InputDecoration(
                                  hintText: l10n.scheduleCategoryInputHint,
                                ),
                                onSubmitted: (_) => _addCustomCategory(),
                              ),
                            ),
                            ValueListenableBuilder<TextEditingValue>(
                              valueListenable: _newCategoryController,
                              builder: (context, value, _) {
                                final hasText = value.text.trim().isNotEmpty;
                                return TonalButton(
                                  key: ValueKey(hasText),
                                  size: TonalButtonSize.section,
                                  label: l10n.scheduleCategoryAddConfirm,
                                  onPressed: hasText
                                      ? _addCustomCategory
                                      : null,
                                );
                              },
                            ),
                          ],
                        ),
                    ],
                  ),
                ),
                if (!_isUnscheduled)
                  _FormFieldLabel(
                    label: l10n.scheduleFieldRepeat,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      spacing: 8,
                      children: [
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            for (final kind in _repeatOptions)
                              Chip(
                                label: kind == null
                                    ? l10n.scheduleRepeatNone
                                    : l10n.formatRepeatRule(RepeatRule(kind)),
                                selected: _repeat?.kind == kind,
                                onPressed: () => setState(() {
                                  if (kind == null) {
                                    _repeat = null;
                                    _repeatUntil = null;
                                    _repeatUntilPickerOpen = false;
                                    return;
                                  }
                                  _isCountdown = false;
                                  _repeat = switch (kind) {
                                    RepeatKind.weekly =>
                                      _repeat?.kind == RepeatKind.weekly
                                          ? RepeatRule(
                                              RepeatKind.weekly,
                                              _repeat!.weekdays,
                                              _repeatUntil,
                                            )
                                          : RepeatRule(RepeatKind.weekly, {
                                              _date.weekday,
                                            }, _repeatUntil),
                                    _ => RepeatRule(
                                      kind,
                                      const {},
                                      _repeatUntil,
                                    ),
                                  };
                                }),
                              ),
                          ],
                        ),
                        if (_repeat?.kind == RepeatKind.weekly)
                          Wrap(
                            spacing: 6,
                            runSpacing: 6,
                            children: [
                              for (
                                var day = DateTime.monday;
                                day <= DateTime.sunday;
                                day++
                              )
                                Chip(
                                  label: l10n.scheduleWeekdayShort(day),
                                  selected: _repeat!.weekdays.contains(day),
                                  onPressed: () {
                                    final days = {..._repeat!.weekdays};
                                    // 每周重复至少保留一天。
                                    if (days.length == 1 &&
                                        days.contains(day)) {
                                      return;
                                    }
                                    setState(() {
                                      if (!days.remove(day)) days.add(day);
                                      _repeat = RepeatRule(
                                        RepeatKind.weekly,
                                        days,
                                        _repeatUntil,
                                      );
                                    });
                                  },
                                ),
                            ],
                          ),
                        if (_repeat != null)
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              Text(
                                l10n.scheduleRepeatUntilLabel,
                                style: AppTextStyle.caption1
                                    .of(context, emphasized: true)
                                    .copyWith(
                                      color: colorScheme.onSurfaceVariant,
                                    ),
                              ),
                              Chip(
                                label: l10n.scheduleRepeatNoEnd,
                                selected:
                                    _repeatUntil == null &&
                                    !_repeatUntilPickerOpen,
                                onPressed: () => setState(() {
                                  _repeatUntil = null;
                                  _repeatUntilPickerOpen = false;
                                }),
                              ),
                              Chip(
                                label: _repeatUntil == null
                                    ? l10n.scheduleFieldDate
                                    : l10n.formatScheduleDate(
                                        _repeatUntil!,
                                        widget.today,
                                      ),
                                selected:
                                    _repeatUntil != null ||
                                    _repeatUntilPickerOpen,
                                onPressed: () => setState(
                                  () => _repeatUntilPickerOpen =
                                      !_repeatUntilPickerOpen,
                                ),
                              ),
                            ],
                          ),
                        if (_repeat != null && _repeatUntilPickerOpen)
                          _buildRepeatUntilPicker(context),
                      ],
                    ),
                  ),
                if (courseEntries.isNotEmpty)
                  _FormFieldLabel(
                    label: l10n.scheduleFieldCourse,
                    child: Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (final (id, name) in courseEntries)
                          Chip(
                            label: name,
                            selected: _courseId == id,
                            onPressed: () => setState(() {
                              if (_courseId == id) {
                                _courseId = '';
                                _courseName = '';
                              } else {
                                _courseId = id;
                                _courseName = name;
                              }
                            }),
                          ),
                      ],
                    ),
                  ),
                _FormFieldLabel(
                  label: l10n.scheduleFieldNote,
                  child: TextField(
                    controller: _noteController,
                    minLines: 2,
                    maxLines: 5,
                    keyboardType: TextInputType.multiline,
                    decoration: InputDecoration(
                      hintText: l10n.scheduleNoteHint,
                    ),
                  ),
                ),
                _FormFieldLabel(
                  label: l10n.scheduleFieldSubtasks,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    spacing: 8,
                    children: [
                      if (_subtasks.isNotEmpty)
                        Card(
                          radius: AppCorner.lg,
                          inert: true,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 4,
                          ),
                          child: Column(
                            children: [
                              for (var i = 0; i < _subtasks.length; i++)
                                Row(
                                  children: [
                                    Semantics(
                                      label: l10n
                                          .scheduleSubtaskToggleSemantics(
                                            _subtasks[i].title,
                                          ),
                                      child: Checkbox(
                                        value: _subtasks[i].done,
                                        isCircle: true,
                                        onChanged: (_) => _toggleSubtask(i),
                                      ),
                                    ),
                                    Expanded(
                                      child: Text(
                                        _subtasks[i].title,
                                        style: AppTextStyle.subheadline
                                            .of(context)
                                            .copyWith(
                                              color: _subtasks[i].done
                                                  ? colorScheme.onSurfaceVariant
                                                  : colorScheme.onSurface,
                                              decoration: _subtasks[i].done
                                                  ? TextDecoration.lineThrough
                                                  : null,
                                            ),
                                      ),
                                    ),
                                    IconButton(
                                      tooltip: l10n
                                          .scheduleSubtaskDeleteSemantics(
                                            _subtasks[i].title,
                                          ),
                                      onPressed: () => _deleteSubtask(i),
                                      icon: const GlyphIcon(
                                        Glyphs.close,
                                        size: 18,
                                      ),
                                    ),
                                  ],
                                ),
                            ],
                          ),
                        ),
                      Row(
                        spacing: 8,
                        children: [
                          Expanded(
                            child: TextField(
                              controller: _subtaskController,
                              textInputAction: TextInputAction.done,
                              decoration: InputDecoration(
                                hintText: l10n.scheduleSubtaskHint,
                              ),
                              onSubmitted: (_) => _addSubtask(),
                            ),
                          ),
                          ValueListenableBuilder<TextEditingValue>(
                            valueListenable: _subtaskController,
                            builder: (context, value, _) {
                              final hasText = value.text.trim().isNotEmpty;
                              return TonalButton(
                                key: ValueKey(hasText),
                                size: TonalButtonSize.section,
                                label: l10n.scheduleCategoryAddConfirm,
                                onPressed: hasText ? _addSubtask : null,
                              );
                            },
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 4),
                ValueListenableBuilder<TextEditingValue>(
                  valueListenable: _titleController,
                  builder: (context, value, _) {
                    final canSave = value.text.trim().isNotEmpty;
                    return FilledButton(
                      key: ValueKey(canSave),
                      onPressed: canSave ? _save : null,
                      child: Text(l10n.coreActionSave),
                    );
                  },
                ),
                if (initial != null) _buildDeleteSection(context, initial.id),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildInlineDatePicker(BuildContext context) {
    final l10n = context.l10n;
    final quickDates = <(String, DateTime)>[
      (l10n.classroomDateToday, widget.today),
      (l10n.classroomDateTomorrow, widget.today.add(const Duration(days: 1))),
      (
        l10n.classroomDateAfterTomorrow,
        widget.today.add(const Duration(days: 2)),
      ),
    ];

    return _ScheduleMonthPickerCard(
      month: _calendarMonth,
      today: widget.today,
      selectedDay: _isUnscheduled ? null : _date,
      keyPrefix: 'form-day',
      onShiftMonth: _shiftPickerMonth,
      onSelectDay: _selectDate,
      headerActions: Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          for (final (label, day) in quickDates)
            Chip(
              label: label,
              selected: !_isUnscheduled && _date == day,
              onPressed: () => _selectDate(day),
            ),
          Chip(
            label: l10n.scheduleDateUnscheduled,
            selected: _isUnscheduled,
            onPressed: _selectUnscheduled,
          ),
        ],
      ),
    );
  }

  Widget _buildRepeatUntilPicker(BuildContext context) {
    return _ScheduleMonthPickerCard(
      month: _repeatUntilMonth,
      today: widget.today,
      selectedDay: _repeatUntil,
      keyPrefix: 'repeat-until-day',
      onShiftMonth: _shiftRepeatUntilMonth,
      onSelectDay: (day) {
        final normalized = calendarDay(day);
        setState(() {
          _repeatUntil = normalized;
          _repeatUntilMonth = DateTime.utc(
            normalized.year,
            normalized.month,
            1,
          );
          _repeatUntilPickerOpen = false;
        });
      },
    );
  }

  Widget _buildInlineTimePicker(BuildContext context) {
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
                label: l10n.loginUaCustom,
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

  Widget _buildDeleteSection(BuildContext context, String taskId) {
    final l10n = context.l10n;
    final colorScheme = context.colorScheme;
    return TextButton(
      style: ButtonStyle.from(
        foregroundColor: colorScheme.destructive,
        minimumSize: const Size(48, 48),
      ),
      onPressed: () async {
        final confirmed = await showFloatingDialog<bool>(
          context: context,
          child: Builder(
            builder: (dialogContext) => AlertDialog(
              title: l10n.scheduleDeleteTaskButton,
              destructive: true,
              actions: [
                TextButton(
                  style: ButtonStyle.from(minimumSize: const Size(48, 48)),
                  onPressed: () => Navigator.of(dialogContext).pop(false),
                  child: Text(l10n.coreActionCancel),
                ),
                TextButton(
                  style: ButtonStyle.from(minimumSize: const Size(48, 48)),
                  onPressed: () => Navigator.of(dialogContext).pop(true),
                  child: Text(l10n.scheduleDeleteConfirmAction),
                ),
              ],
              child: Text(l10n.scheduleDeleteConfirmBody),
            ),
          ),
        );
        if (!context.mounted || confirmed != true) return;
        Navigator.of(context).pop(ScheduleFormDeleted(taskId));
      },
      child: Text(l10n.scheduleDeleteTaskButton),
    );
  }
}

class _FormFieldLabel extends StatelessWidget {
  const _FormFieldLabel({required this.label, required this.child});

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

/// 共用的月历网格选择卡片，用于日期与重复截止日期选择。
class _ScheduleMonthPickerCard extends StatelessWidget {
  const _ScheduleMonthPickerCard({
    required this.month,
    required this.today,
    required this.selectedDay,
    required this.keyPrefix,
    required this.onShiftMonth,
    required this.onSelectDay,
    this.headerActions,
  });

  final DateTime month;
  final DateTime today;
  final DateTime? selectedDay;
  final String keyPrefix;
  final ValueChanged<int> onShiftMonth;
  final ValueChanged<DateTime> onSelectDay;
  final Widget? headerActions;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final colorScheme = context.colorScheme;
    final firstOfMonth = DateTime.utc(month.year, month.month, 1);
    final gridStart = firstOfMonth.subtract(
      Duration(days: firstOfMonth.weekday - 1),
    );
    final lastOfMonth = DateTime.utc(month.year, month.month + 1, 0);
    final gridEnd = lastOfMonth.add(
      Duration(days: DateTime.sunday - lastOfMonth.weekday),
    );
    final rowCount = (gridEnd.difference(gridStart).inDays + 1) ~/ 7;

    return Card(
      radius: AppCorner.lg,
      inert: true,
      padding: figureCardPadding,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 10,
        children: [
          ?headerActions,
          Row(
            children: [
              IconButton(
                tooltip: l10n.classroomDatePrevMonth,
                onPressed: () => onShiftMonth(-1),
                icon: const GlyphIcon(Glyphs.chevronBack),
              ),
              Expanded(
                child: Text(
                  l10n.classroomDateMonthYearTemplate(month.year, month.month),
                  textAlign: TextAlign.center,
                  style: AppTextStyle.subheadline
                      .of(context, emphasized: true)
                      .toTabular
                      .copyWith(color: colorScheme.onSurface),
                ),
              ),
              IconButton(
                tooltip: l10n.classroomDateNextMonth,
                onPressed: () => onShiftMonth(1),
                icon: const GlyphIcon(Glyphs.chevronForward),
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
          for (var week = 0; week < rowCount; week++)
            Row(
              children: [
                for (var col = 0; col < 7; col++)
                  Expanded(
                    child: _buildCell(
                      context,
                      date: gridStart.add(Duration(days: week * 7 + col)),
                    ),
                  ),
              ],
            ),
        ],
      ),
    );
  }

  Widget _buildCell(BuildContext context, {required DateTime date}) {
    final colorScheme = context.colorScheme;
    final inMonth = date.year == month.year && date.month == month.month;
    final isSelected = selectedDay != null && date == selectedDay;
    final isToday = date == today;

    return Padding(
      padding: const EdgeInsets.all(2),
      child: SizedBox(
        height: 36,
        child: PressSurface(
          key: ValueKey('$keyPrefix:${dayText(date)}'),
          fill: isSelected
              ? colorScheme.primary
              : isToday
              ? context.raisedSurfaceLevel.colorOf(colorScheme)
              : Colors.transparent,
          shape: AppShape.full,
          selected: isSelected,
          onPressed: () => onSelectDay(date),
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
}

/// 个人任务改期底栏：支持今天、明天、下周一、自选日期与待定（未安排）。
Future<ScheduleWhen?> showScheduleRescheduleSheet(
  BuildContext context, {
  required ScheduleTask task,
  required DateTime today,
}) {
  return showFormSheet<ScheduleWhen>(
    context: context,
    props: const SheetProps(detents: [0.62, 0.85]),
    builder: (_) => _ScheduleRescheduleSheet(task: task, today: today),
  );
}

class _ScheduleRescheduleSheet extends StatefulWidget {
  const _ScheduleRescheduleSheet({required this.task, required this.today});

  final ScheduleTask task;
  final DateTime today;

  @override
  State<_ScheduleRescheduleSheet> createState() =>
      _ScheduleRescheduleSheetState();
}

class _ScheduleRescheduleSheetState extends State<_ScheduleRescheduleSheet> {
  late DateTime _calendarMonth;

  @override
  void initState() {
    super.initState();
    final base = widget.task.date ?? widget.today;
    _calendarMonth = DateTime.utc(base.year, base.month, 1);
  }

  void _shiftMonth(int delta) {
    var year = _calendarMonth.year;
    var month = _calendarMonth.month + delta;
    while (month < 1) {
      month += 12;
      year--;
    }
    while (month > 12) {
      month -= 12;
      year++;
    }
    setState(() => _calendarMonth = DateTime.utc(year, month, 1));
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final tomorrow = widget.today.add(const Duration(days: 1));
    final nextMonday = widget.today.add(
      Duration(days: DateTime.monday - widget.today.weekday + 7),
    );
    final selectedDay = widget.task.date;
    final taskTime = widget.task.time;

    return PageScaffold(
      title: l10n.scheduleRescheduleSheetTitle,
      body: Builder(
        builder: (context) => SingleChildScrollView(
          padding: context.listInsets.page(
            top: context.contentTopPadding,
            bottom: 24 + context.bottomInset,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 12,
            children: [
              Text(
                widget.task.title,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: AppTextStyle.subheadline
                    .of(context, emphasized: true)
                    .copyWith(color: context.colorScheme.onSurface),
              ),
              _ScheduleMonthPickerCard(
                month: _calendarMonth,
                today: widget.today,
                selectedDay: selectedDay,
                keyPrefix: 'reschedule-day',
                onShiftMonth: _shiftMonth,
                onSelectDay: (day) =>
                    Navigator.of(context)
                        .pop(ScheduleOnDay(day, time: taskTime)),
                headerActions: Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    Chip(
                      label: l10n.classroomDateToday,
                      selected: selectedDay == widget.today,
                      onPressed: () =>
                          Navigator.of(context)
                              .pop(ScheduleOnDay(widget.today, time: taskTime)),
                    ),
                    Chip(
                      label: l10n.classroomDateTomorrow,
                      selected: selectedDay == tomorrow,
                      onPressed: () =>
                          Navigator.of(context)
                              .pop(ScheduleOnDay(tomorrow, time: taskTime)),
                    ),
                    Chip(
                      label: l10n.scheduleDateNextMonday,
                      selected: selectedDay == nextMonday,
                      onPressed: () =>
                          Navigator.of(context)
                              .pop(ScheduleOnDay(nextMonday, time: taskTime)),
                    ),
                    Chip(
                      label: l10n.scheduleDateUnscheduled,
                      selected: widget.task.isUnscheduled,
                      onPressed: () =>
                          Navigator.of(context)
                              .pop(const ScheduleUnscheduled()),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 平台作业排期底栏：设置计划完成日、计划时刻与提前提醒分钟数。
Future<({DateTime plannedDate, String? plannedTime, int? reminderMinutes})?>
showHomeworkPlanSheet(
  BuildContext context, {
  required ProjectedHomeworkItem item,
  required DateTime today,
}) {
  return showFormSheet<
    ({DateTime plannedDate, String? plannedTime, int? reminderMinutes})
  >(
    context: context,
    props: const SheetProps(detents: [0.72, 0.92]),
    builder: (_) => _HomeworkPlanSheet(item: item, today: today),
  );
}

class _HomeworkPlanSheet extends StatefulWidget {
  const _HomeworkPlanSheet({required this.item, required this.today});

  final ProjectedHomeworkItem item;
  final DateTime today;

  @override
  State<_HomeworkPlanSheet> createState() => _HomeworkPlanSheetState();
}

class _HomeworkPlanSheetState extends State<_HomeworkPlanSheet> {
  late DateTime _plannedDate;
  late DateTime _calendarMonth;
  String? _plannedTime;
  int? _reminderMinutes;

  @override
  void initState() {
    super.initState();
    final initialDay =
        widget.item.overlay?.plannedDate ??
        widget.item.effectiveDay ??
        widget.today;
    _plannedDate = calendarDay(
      initialDay.isBefore(widget.today) ? widget.today : initialDay,
    );
    _calendarMonth = DateTime.utc(_plannedDate.year, _plannedDate.month, 1);
    _plannedTime = widget.item.overlay?.plannedTime;
    _reminderMinutes = widget.item.overlay?.reminderMinutes;
  }

  void _shiftMonth(int delta) {
    var year = _calendarMonth.year;
    var month = _calendarMonth.month + delta;
    while (month < 1) {
      month += 12;
      year--;
    }
    while (month > 12) {
      month -= 12;
      year++;
    }
    setState(() => _calendarMonth = DateTime.utc(year, month, 1));
  }

  void _selectDay(DateTime day) {
    final normalized = calendarDay(day);
    setState(() {
      _plannedDate = normalized;
      _calendarMonth = DateTime.utc(normalized.year, normalized.month, 1);
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final colorScheme = context.colorScheme;
    final tomorrow = widget.today.add(const Duration(days: 1));
    final nextMonday = widget.today.add(
      Duration(days: DateTime.monday - widget.today.weekday + 7),
    );
    final reminderOptions = <int?>[
      ..._reminderPresets,
      if (_reminderMinutes != null &&
          !_reminderPresets.contains(_reminderMinutes))
        _reminderMinutes,
    ];

    return PageScaffold(
      title: l10n.scheduleHomeworkPlanSheetTitle,
      actions: [
        AppBarActionButton(
          data: IconButtonData(
            glyph: Glyphs.check,
            tooltip: l10n.coreActionSave,
            onPressed: () => Navigator.of(context).pop((
              plannedDate: _plannedDate,
              plannedTime: _plannedTime,
              reminderMinutes: _reminderMinutes,
            )),
          ),
        ),
      ],
      body: Builder(
        builder: (context) => SingleChildScrollView(
          padding: context.listInsets.page(
            top: context.contentTopPadding,
            bottom: 24 + context.bottomInset,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 14,
            children: [
              Text(
                widget.item.todo.task.title,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: AppTextStyle.subheadline
                    .of(context, emphasized: true)
                    .copyWith(color: colorScheme.onSurface),
              ),
              _FormFieldLabel(
                label: l10n.scheduleFieldDate,
                child: _ScheduleMonthPickerCard(
                  month: _calendarMonth,
                  today: widget.today,
                  selectedDay: _plannedDate,
                  keyPrefix: 'hw-plan-day',
                  onShiftMonth: _shiftMonth,
                  onSelectDay: _selectDay,
                  headerActions: Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      Chip(
                        label: l10n.classroomDateToday,
                        selected: _plannedDate == widget.today,
                        onPressed: () => _selectDay(widget.today),
                      ),
                      Chip(
                        label: l10n.classroomDateTomorrow,
                        selected: _plannedDate == tomorrow,
                        onPressed: () => _selectDay(tomorrow),
                      ),
                      Chip(
                        label: l10n.scheduleDateNextMonday,
                        selected: _plannedDate == nextMonday,
                        onPressed: () => _selectDay(nextMonday),
                      ),
                    ],
                  ),
                ),
              ),
              _FormFieldLabel(
                label: l10n.scheduleFieldTime,
                child: Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    Chip(
                      label: l10n.classroomQuickAllday,
                      selected: _plannedTime == null,
                      onPressed: () => setState(() => _plannedTime = null),
                    ),
                    for (final preset in _timeQuickPresets)
                      Chip(
                        label: preset,
                        selected: _plannedTime == preset,
                        onPressed: () => setState(() => _plannedTime = preset),
                      ),
                  ],
                ),
              ),
              _FormFieldLabel(
                label: l10n.scheduleFieldReminder,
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
            ],
          ),
        ),
      ),
    );
  }
}
