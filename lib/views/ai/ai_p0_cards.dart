import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/widgets.dart';
import 'package:hatucampushub/data/ai/ai_assistant_models.dart';
import 'package:hatucampushub/data/core/course.dart';
import 'package:hatucampushub/data/core/week_date.dart';
import 'package:hatucampushub/l10n/l10n.dart';
import 'package:hatucampushub/ui/icons/icons.dart';
import 'package:hatucampushub/views/timetable/timetable_modals.dart';
import 'package:intl/intl.dart';
import 'package:prism_ui/prism_ui.dart';

final _fetchedAtFormat = DateFormat('MM-dd HH:mm');

const _collapsedGradeRows = 5;

typedef AiHomeworkTaskOpener = void Function(
  String platformId,
  String? courseId,
  String taskId,
);

/// 校园管家 P0 预制卡片：课表、作业截止与成绩绩点。
class AiP0CardView extends StatelessWidget {
  const AiP0CardView({
    super.key,
    required this.card,
    this.onSelectSemester,
    this.onOpenHomeworkTask,
  });

  final AiHarnessCard card;
  final ValueChanged<String>? onSelectSemester;
  final AiHomeworkTaskOpener? onOpenHomeworkTask;

  static bool supports(AiHarnessCard card) =>
      card.data.isNotEmpty &&
      switch (card.kind) {
        AiHarnessCardKind.timetable ||
        AiHarnessCardKind.homework ||
        AiHarnessCardKind.grades => true,
        _ => false,
      };

  @override
  Widget build(BuildContext context) {
    return Card(
      inert: true,
      radius: AppCorner.lg,
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        spacing: 10,
        children: [
          ...switch (card.kind) {
            AiHarnessCardKind.timetable => _timetable(context),
            AiHarnessCardKind.homework => _homework(context),
            _ => _grades(context),
          },
          if (card.fetchedAt case final fetchedAt?)
            Text(
              context.l10n.aiHarnessFetchedAt(
                _fetchedAtFormat.format(fetchedAt.toLocal()),
              ),
              style: AppTextStyle.caption2
                  .of(context)
                  .copyWith(color: context.colorScheme.onSurfaceVariant),
            ),
        ],
      ),
    );
  }

  List<Map<String, Object?>> _list(String key) => [
    if (card.data[key] case final List items)
      ...items.whereType<Map<String, Object?>>(),
  ];

  List<Widget> _timetable(BuildContext context) {
    final l10n = context.l10n;
    final next = !card.data.containsKey('dates');
    final courses = _list('courses');
    final nextId = card.data['nextCourseId'];
    final date = card.data['date'] as String?;
    final week = card.data['week'] as int?;
    return [
      _CardHeader(
        glyph: next ? AppGlyphs.clock : HatuGlyphs.calendarDays,
        title: next
            ? l10n.aiButlerNextCourseTitle
            : l10n.aiButlerTodayCoursesTitle,
        subtitle: date != null && week != null
            ? l10n.aiButlerTimetableSubtitle(date, week)
            : date,
        stale: card.stale,
      ),
      if (courses.isEmpty)
        _EmptyLine(next ? l10n.aiButlerNoNextCourse : l10n.aiButlerNoCourses)
      else if (next)
        _NextCourseHero(course: courses.first, date: date)
      else
        for (final course in courses)
          _CourseRow(
            course: course,
            date: date,
            isNext: course['id'] == nextId,
          ),
      if (card.data['truncated'] == true)
        _EmptyLine(l10n.aiButlerTruncated(courses.length)),
    ];
  }

  List<Widget> _homework(BuildContext context) {
    final l10n = context.l10n;
    final tasks = _list('tasks');
    final total = card.data['totalCount'] as int? ?? tasks.length;
    final soon = tasks.where((task) => task['isDueSoon48h'] == true).length;
    return [
      _CardHeader(
        glyph: HatuGlyphs.listChecks,
        title: l10n.aiButlerHomeworkTitle,
        subtitle: l10n.aiButlerHomeworkSummary(total),
        trailing: soon > 0 ? l10n.aiButlerHomeworkSoonSummary(soon) : null,
        stale: card.stale,
      ),
      if (tasks.isEmpty)
        _EmptyLine(l10n.aiButlerHomeworkEmpty)
      else
        for (final (index, task) in tasks.indexed) ...[
          if (index > 0) const Divider(height: 1, thickness: 0),
          _HomeworkRow(task: task, onOpen: onOpenHomeworkTask),
        ],
      if (card.data['truncated'] == true)
        _EmptyLine(l10n.aiButlerTruncated(tasks.length)),
    ];
  }

  List<Widget> _grades(BuildContext context) => [
    _GradesBody(card: card, onSelectSemester: onSelectSemester),
  ];
}

class _CardHeader extends StatelessWidget {
  const _CardHeader({
    required this.glyph,
    required this.title,
    required this.stale,
    this.subtitle,
    this.trailing,
  });

  final Glyph glyph;
  final String title;
  final String? subtitle;
  final String? trailing;
  final bool stale;

  @override
  Widget build(BuildContext context) {
    final colors = context.colorScheme;
    final caption = AppTextStyle.caption1
        .of(context)
        .copyWith(color: colors.onSurfaceVariant);
    return Row(
      spacing: 10,
      children: [
        SizedBox.square(
          dimension: 32,
          child: DecoratedBox(
            decoration: ShapeDecoration(
              color: colors.primary.withValues(alpha: 0.12),
              shape: AppShape.md,
            ),
            child: Center(
              child: GlyphIcon(glyph, size: 17, color: colors.primary),
            ),
          ),
        ),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Semantics(
                header: true,
                child: Text(title, style: AppTextStyle.headline.of(context)),
              ),
              if (subtitle != null || trailing != null)
                Text.rich(
                  TextSpan(
                    children: [
                      if (subtitle != null) TextSpan(text: subtitle),
                      if (subtitle != null && trailing != null)
                        const TextSpan(text: ' · '),
                      if (trailing != null)
                        TextSpan(
                          text: trailing,
                          style: AppTextStyle.caption1
                              .of(context, emphasized: true)
                              .copyWith(color: colors.warning),
                        ),
                    ],
                  ),
                  style: caption,
                ),
            ],
          ),
        ),
        if (stale) MetaChip(label: context.l10n.aiButlerCachedPill),
      ],
    );
  }
}

class _EmptyLine extends StatelessWidget {
  const _EmptyLine(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Text(
    text,
    style: AppTextStyle.footnote
        .of(context)
        .copyWith(color: context.colorScheme.onSurfaceVariant),
  );
}

Course _courseOf(Map<String, Object?> data) => Course(
  id: data['id'] as String? ?? '',
  courseId: data['courseId'] as String? ?? '',
  name: data['name'] as String? ?? '',
  teacher: data['teacher'] as String? ?? '',
  location: data['location'] as String? ?? '',
  dayOfWeek: data['dayOfWeek'] as int? ?? 0,
  periods: [
    if (data['periods'] case final List periods) ...periods.whereType<int>(),
  ],
  startTime: data['startTime'] as String? ?? '',
  endTime: data['endTime'] as String? ?? '',
  teachingWeeks: data['teachingWeeks'] as String? ?? '',
);

WeekDate? _weekDate(String? date) {
  if (date == null) return null;
  try {
    return WeekDate.parse(date);
  } on FormatException {
    return null;
  }
}

void _openCourse(
  BuildContext context,
  Map<String, Object?> data,
  String? date,
) => unawaited(
  showCourseDetailSheet(
    context,
    course: _courseOf(data),
    date: _weekDate(date),
  ),
);

String _periodText(BuildContext context, Course course) =>
    course.periods.isEmpty
    ? ''
    : context.l10n.aiButlerPeriods(
        course.periods.length == 1
            ? '${course.periods.first}'
            : '${course.periods.first}-${course.periods.last}',
      );

class _NextCourseHero extends StatelessWidget {
  const _NextCourseHero({required this.course, required this.date});

  final Map<String, Object?> course;
  final String? date;

  @override
  Widget build(BuildContext context) {
    final colors = context.colorScheme;
    final value = _courseOf(course);
    final caption = AppTextStyle.footnote
        .of(context)
        .copyWith(color: colors.onSurfaceVariant);
    final time = '${value.startTime}–${value.endTime}';
    return Semantics(
      button: true,
      label: context.l10n.aiButlerCourseSemantics(
        value.name,
        time,
        value.location,
      ),
      excludeSemantics: true,
      child: PressRegion(
        key: ValueKey('ai_course_${value.id}'),
        onTap: () => _openCourse(context, course, date),
        shape: AppShape.md,
        fill: context.raisedSurfaceLevel.colorOf(colors),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            spacing: 12,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    value.startTime,
                    style: AppTextStyle.title2
                        .of(context, emphasized: true)
                        .copyWith(color: colors.primary)
                        .toTabular,
                  ),
                  Text(value.endTime, style: caption.toTabular),
                ],
              ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: 2,
                  children: [
                    Text(
                      value.name,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: AppTextStyle.headline.of(context),
                    ),
                    Text(
                      [
                        if (value.location.isNotEmpty) value.location,
                        if (value.teacher.isNotEmpty) value.teacher,
                        _periodText(context, value),
                      ].where((part) => part.isNotEmpty).join(' · '),
                      style: caption,
                    ),
                  ],
                ),
              ),
              GlyphIcon(
                AppGlyphs.chevronForward,
                size: 16,
                color: colors.onSurfaceVariant,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CourseRow extends StatelessWidget {
  const _CourseRow({
    required this.course,
    required this.date,
    required this.isNext,
  });

  final Map<String, Object?> course;
  final String? date;
  final bool isNext;

  @override
  Widget build(BuildContext context) {
    final colors = context.colorScheme;
    final value = _courseOf(course);
    final caption = AppTextStyle.caption1
        .of(context)
        .copyWith(color: colors.onSurfaceVariant);
    return Semantics(
      button: true,
      label: context.l10n.aiButlerCourseSemantics(
        value.name,
        '${value.startTime}–${value.endTime}',
        value.location,
      ),
      excludeSemantics: true,
      child: PressRegion(
        key: ValueKey('ai_course_${value.id}'),
        onTap: () => _openCourse(context, course, date),
        shape: AppShape.md,
        fill: isNext ? colors.primary.withValues(alpha: 0.08) : null,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
          child: Row(
            spacing: 12,
            children: [
              SizedBox(
                width: 44,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      value.startTime,
                      style: AppTextStyle.subheadline
                          .of(context, emphasized: true)
                          .copyWith(
                            color: isNext ? colors.primary : colors.onSurface,
                          )
                          .toTabular,
                    ),
                    Text(value.endTime, style: caption.toTabular),
                  ],
                ),
              ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: 2,
                  children: [
                    Text(
                      value.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTextStyle.subheadline.of(
                        context,
                        emphasized: true,
                      ),
                    ),
                    Text(
                      [
                        if (value.location.isNotEmpty) value.location,
                        _periodText(context, value),
                      ].where((part) => part.isNotEmpty).join(' · '),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: caption,
                    ),
                  ],
                ),
              ),
              if (isNext)
                TonalChip(
                  label: context.l10n.aiButlerNextBadge,
                  color: colors.primary.withValues(alpha: 0.14),
                  foregroundColor: colors.primary,
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _HomeworkRow extends StatelessWidget {
  const _HomeworkRow({required this.task, required this.onOpen});

  final Map<String, Object?> task;
  final AiHomeworkTaskOpener? onOpen;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final colors = context.colorScheme;
    final soon = task['isDueSoon48h'] == true;
    final status = task['status'] as String?;
    final deadline = (task['deadline'] as String?)?.trim() ?? '';
    final pending = status == 'pending' || status == 'unknown';
    final (String? pill, Color? tone) = switch (status) {
      'expired' => (l10n.aiButlerHomeworkExpired, colors.error),
      'submitted' ||
      'graded' => (l10n.aiButlerHomeworkSubmitted, colors.success),
      _ when soon => (l10n.aiButlerHomeworkDueSoon, colors.warning),
      _ => (null, null),
    };
    final caption = AppTextStyle.caption1
        .of(context)
        .copyWith(color: colors.onSurfaceVariant);
    final platformId = task['platformId'] as String;
    final taskId = task['taskId'] as String;
    final open = onOpen;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        spacing: 10,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 3,
              children: [
                Text(
                  task['title'] as String,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: AppTextStyle.subheadline.of(context, emphasized: true),
                ),
                Text(
                  [
                    if (task['courseName'] case final String name
                        when name.isNotEmpty)
                      name,
                    task['platformName'] as String,
                  ].join(' · '),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: caption,
                ),
                Wrap(
                  spacing: 6,
                  runSpacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    if (pill != null && tone != null)
                      TonalChip(
                        label: pill,
                        color: tone.withValues(alpha: 0.14),
                        foregroundColor: tone,
                      ),
                    Text(
                      deadline.isEmpty
                          ? l10n.aiButlerHomeworkNoDeadline
                          : deadline,
                      style: AppTextStyle.caption1
                          .of(context, emphasized: soon && pending)
                          .copyWith(
                            color: soon && pending
                                ? colors.warning
                                : colors.onSurfaceVariant,
                          )
                          .toTabular,
                    ),
                  ],
                ),
              ],
            ),
          ),
          if (pending && open != null)
            TonalButton(
              key: ValueKey('ai_homework_submit_$taskId'),
              size: TonalButtonSize.compact,
              label: l10n.aiButlerHomeworkSubmit,
              onPressed: () =>
                  open(platformId, task['courseId'] as String?, taskId),
            ),
        ],
      ),
    );
  }
}

class _GradesBody extends StatefulWidget {
  const _GradesBody({required this.card, required this.onSelectSemester});

  final AiHarnessCard card;
  final ValueChanged<String>? onSelectSemester;

  @override
  State<_GradesBody> createState() => _GradesBodyState();
}

class _GradesBodyState extends State<_GradesBody> {
  bool _expanded = false;

  @override
  void didUpdateWidget(covariant _GradesBody oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.card.data['semesterFilter'] !=
        widget.card.data['semesterFilter']) {
      _expanded = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final colors = context.colorScheme;
    final card = widget.card;
    final data = card.data;
    final semesters = [
      if (data['semesters'] case final List items)
        for (final item in items.whereType<Map<String, Object?>>())
          if (item case {'id': final String id, 'name': final String name})
            (id: id, name: name),
    ];
    final selected = data['semesterFilter'] as String? ?? '';
    final selectedName = selected.isEmpty
        ? l10n.aiButlerAllSemesters
        : semesters.where((term) => term.id == selected).firstOrNull?.name ??
              selected;
    final courses = [
      if (data['courses'] case final List items)
        ...items.whereType<Map<String, Object?>>(),
    ];
    final trend = [
      if (data['trend'] case final List items)
        for (final item in items.whereType<Map<String, Object?>>())
          if (item case {'semester': final String id, 'gpa': final num gpa})
            (id: id, gpa: gpa.toDouble()),
    ];
    final gpa = data['averageGpa'];
    final visible = _expanded
        ? courses
        : courses.take(_collapsedGradeRows).toList(growable: false);
    final select = widget.onSelectSemester;
    final caption = AppTextStyle.caption1
        .of(context)
        .copyWith(color: colors.onSurfaceVariant);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      spacing: 10,
      children: [
        _CardHeader(
          glyph: HatuGlyphs.graduationCap,
          title: l10n.aiButlerGradesTitle,
          subtitle: l10n.aiButlerGradeCount(
            data['totalCount'] as int? ?? courses.length,
          ),
          stale: card.stale,
        ),
        Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          spacing: 12,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(l10n.aiButlerGpaLabel, style: caption),
                  Text(
                    gpa == null || '$gpa'.isEmpty ? '—' : '$gpa',
                    key: ValueKey('ai_grades_gpa_${card.cardId}'),
                    style: AppTextStyle.title1
                        .of(context, emphasized: true)
                        .copyWith(color: colors.primary)
                        .toTabular,
                  ),
                ],
              ),
            ),
            if (semesters.isNotEmpty)
              PopupAnchor(
                key: ValueKey('ai_grades_semester_${card.cardId}'),
                placement: PopupPlacement.belowPoint,
                targetBuilder: (open) => Semantics(
                  label: l10n.aiButlerSemesterPicker,
                  child: TonalButton(
                    key: ValueKey(select != null),
                    size: TonalButtonSize.compact,
                    glyph: AppGlyphs.chevronDown,
                    label: selectedName,
                    onPressed: select == null ? null : open,
                  ),
                ),
                popupBuilder: (_) => PopupMenu(
                  maxVisibleItems: 8,
                  items: [
                    PopupMenuItem(
                      label: l10n.aiButlerAllSemesters,
                      checked: selected.isEmpty,
                      onPressed: () => select?.call(''),
                    ),
                    for (final term in semesters.reversed)
                      PopupMenuItem(
                        label: term.name,
                        checked: term.id == selected,
                        onPressed: () => select?.call(term.id),
                      ),
                  ],
                ),
              ),
          ],
        ),
        if (trend.length >= 2)
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 4,
            children: [
              Text(l10n.aiButlerGpaTrend, style: caption),
              SizedBox(
                height: 64,
                child: CustomPaint(
                  painter: _TrendPainter(
                    values: [for (final point in trend) point.gpa],
                    selected: trend.indexWhere((point) => point.id == selected),
                    line: colors.primary,
                    muted: colors.onSurfaceVariant.withValues(alpha: 0.35),
                  ),
                ),
              ),
              Row(
                children: [
                  for (final (index, point) in trend.indexed)
                    Expanded(
                      child: Text(
                        point.gpa.toStringAsFixed(2),
                        textAlign: index == 0
                            ? TextAlign.start
                            : index == trend.length - 1
                            ? TextAlign.end
                            : TextAlign.center,
                        style: AppTextStyle.caption2
                            .of(context, emphasized: point.id == selected)
                            .copyWith(
                              color: point.id == selected
                                  ? colors.primary
                                  : colors.onSurfaceVariant,
                            )
                            .toTabular,
                      ),
                    ),
                ],
              ),
            ],
          ),
        if (courses.isEmpty)
          _EmptyLine(l10n.aiHarnessNoGradesData)
        else ...[
          const Divider(height: 1, thickness: 0),
          for (final course in visible) _GradeRow(course: course),
          if (courses.length > _collapsedGradeRows)
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: TextButton(
                key: ValueKey('ai_grades_expand_${card.cardId}'),
                onPressed: () => setState(() => _expanded = !_expanded),
                child: Text(
                  _expanded
                      ? l10n.aiHubCollapseAction
                      : l10n.aiButlerShowAllGrades(courses.length),
                ),
              ),
            ),
        ],
      ],
    );
  }
}

class _GradeRow extends StatelessWidget {
  const _GradeRow({required this.course});

  final Map<String, Object?> course;

  @override
  Widget build(BuildContext context) {
    final colors = context.colorScheme;
    final score = '${course['score'] ?? ''}';
    final numeric = double.tryParse(score);
    final credit = '${course['credit'] ?? ''}';
    return Row(
      spacing: 10,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '${course['name'] ?? ''}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTextStyle.subheadline.of(context),
              ),
              if (credit.isNotEmpty)
                Text(
                  context.l10n.gradesCreditTemplate(credit),
                  style: AppTextStyle.caption1
                      .of(context)
                      .copyWith(color: colors.onSurfaceVariant),
                ),
            ],
          ),
        ),
        Text(
          score,
          style: AppTextStyle.headline
              .of(context)
              .copyWith(
                color: numeric != null && numeric < 60
                    ? colors.error
                    : colors.onSurface,
              )
              .toTabular,
        ),
      ],
    );
  }
}

class _TrendPainter extends CustomPainter {
  const _TrendPainter({
    required this.values,
    required this.selected,
    required this.line,
    required this.muted,
  });

  final List<double> values;
  final int selected;
  final Color line;
  final Color muted;

  @override
  void paint(Canvas canvas, Size size) {
    final low = values.reduce(math.min);
    final high = values.reduce(math.max);
    final span = math.max(high - low, 0.2);
    const inset = 6.0;
    final step = (size.width - inset * 2) / (values.length - 1);
    final points = [
      for (final (index, value) in values.indexed)
        Offset(
          inset + step * index,
          inset + (size.height - inset * 2) * (1 - (value - low) / span),
        ),
    ];
    final path = Path()..addPolygon(points, false);
    final area = Path.from(path)
      ..lineTo(points.last.dx, size.height)
      ..lineTo(points.first.dx, size.height)
      ..close();
    canvas
      ..drawPath(
        area,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [line.withValues(alpha: 0.18), line.withValues(alpha: 0)],
          ).createShader(Offset.zero & size),
      )
      ..drawPath(
        path,
        Paint()
          ..color = line
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2
          ..strokeJoin = StrokeJoin.round
          ..strokeCap = StrokeCap.round,
      );
    for (final (index, point) in points.indexed) {
      final active = index == selected;
      canvas.drawCircle(
        point,
        active ? 5 : 3,
        Paint()..color = active || selected < 0 ? line : muted,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _TrendPainter oldDelegate) =>
      oldDelegate.selected != selected ||
      oldDelegate.line != line ||
      oldDelegate.muted != muted ||
      !_sameValues(oldDelegate.values, values);

  static bool _sameValues(List<double> a, List<double> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }
}
