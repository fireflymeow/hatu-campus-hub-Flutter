import 'dart:math' as math;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:hatucampushub/data/schedule/schedule_models.dart';
import 'package:hatucampushub/l10n/l10n.dart';
import 'package:hatucampushub/l10n/schedule_localizations.dart';
import 'package:hatucampushub/views/schedule/schedule_task_tile.dart';
import 'package:prism_ui/prism_ui.dart';

const _quadrantPriorityOrder = [
  Quadrant.importantUrgent,
  Quadrant.important,
  Quadrant.urgent,
  Quadrant.neither,
];

class ScheduleQuadrantView extends StatefulWidget {
  const ScheduleQuadrantView({
    super.key,
    required this.data,
    required this.today,
    required this.selectedDay,
    required this.onJumpToday,
    required this.onToggleDone,
    required this.onEditTask,
    required this.onDeleteTask,
    this.onToggleSubtask,
    this.onRescheduleTask,
    this.highlightedTaskId,
    this.scrollController,
    this.topNotice,
    this.topExtraPadding = 0,
    this.bottomExtraPadding = 0,
  });

  final ScheduleData data;
  final DateTime today;
  final DateTime selectedDay;
  final VoidCallback onJumpToday;
  final void Function(ScheduleTask task, DateTime occurrenceDate) onToggleDone;
  final ValueChanged<ScheduleTask> onEditTask;
  final ValueChanged<ScheduleTask> onDeleteTask;
  final void Function(ScheduleTask task, String subtaskId)? onToggleSubtask;
  final ValueChanged<ScheduleTask>? onRescheduleTask;
  final String? highlightedTaskId;
  final ScrollController? scrollController;
  final Widget? topNotice;
  final double topExtraPadding;
  final double bottomExtraPadding;

  @override
  State<ScheduleQuadrantView> createState() => _ScheduleQuadrantViewState();
}

class _ScheduleQuadrantViewState extends State<ScheduleQuadrantView> {
  (ScheduleData, DateTime, DateTime)? _partitionKey;
  late Map<Quadrant, List<ScheduleOccurrence>> _byQuadrant;

  Map<Quadrant, List<ScheduleOccurrence>> _partitioned() {
    final key = (widget.data, widget.today, widget.selectedDay);
    if (_partitionKey == key) {
      return _byQuadrant;
    }
    final pending = {
      for (final q in _quadrantPriorityOrder) q: <ScheduleOccurrence>[],
    };
    final done = {
      for (final q in _quadrantPriorityOrder) q: <ScheduleOccurrence>[],
    };
    final all = widget.data.occurrences(
      widget.selectedDay,
      includeOverdue: widget.selectedDay == widget.today,
    );
    for (final item in all) {
      final bucket = item.done ? done : pending;
      bucket[item.task.quadrant]!.add(item);
    }
    _byQuadrant = {
      for (final q in _quadrantPriorityOrder) q: [...pending[q]!, ...done[q]!],
    };
    _partitionKey = key;
    return _byQuadrant;
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final byQuadrant = _partitioned();
    final dateTitle = l10n.scheduleDateWithWeekdayTemplate(
      l10n.formatScheduleDate(widget.selectedDay, widget.today),
      l10n.timetableWeekdayTemplate(
        l10n.scheduleWeekdayShort(widget.selectedDay.weekday),
      ),
    );
    final textScale = MediaQuery.textScalerOf(context).scale(1.0);

    return LayoutBuilder(
      builder: (context, constraints) {
        final singleColumn = textScale >= 1.25 || constraints.maxWidth < 360;
        return ListView(
          controller: widget.scrollController,
          padding: context.listInsets.page(
            top: context.contentTopPadding + widget.topExtraPadding,
            bottom: context.bottomInset + widget.bottomExtraPadding + 24,
          ),
          children: [
            if (widget.topNotice case final notice?) ...[
              notice,
              const SizedBox(height: 12),
            ],
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Row(
                spacing: 12,
                children: [
                  Expanded(
                    child: Text(
                      dateTitle,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: AppTextStyle.title3
                          .of(context, emphasized: true)
                          .copyWith(color: context.colorScheme.onSurface),
                    ),
                  ),
                  if (widget.selectedDay != widget.today)
                    TonalButton(
                      size: TonalButtonSize.compact,
                      label: l10n.scheduleBackToToday,
                      onPressed: widget.onJumpToday,
                    ),
                ],
              ),
            ),
            if (singleColumn)
              Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: 12,
                children: [
                  for (final quadrant in _quadrantPriorityOrder)
                    _QuadrantCard(
                      key: ValueKey('quadrant:${quadrant.name}'),
                      quadrant: quadrant,
                      today: widget.today,
                      occurrences: byQuadrant[quadrant]!,
                      compact: false,
                      highlightedTaskId: widget.highlightedTaskId,
                      onToggleDone: widget.onToggleDone,
                      onEditTask: widget.onEditTask,
                      onDeleteTask: widget.onDeleteTask,
                      onToggleSubtask: widget.onToggleSubtask,
                      onRescheduleTask: widget.onRescheduleTask,
                    ),
                ],
              )
            else
              Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: 12,
                children: [
                  for (var row = 0; row < 2; row++)
                    _EqualHeightRow(
                      spacing: 12,
                      first: _QuadrantCard(
                        key: ValueKey(
                          'quadrant:${_quadrantPriorityOrder[row * 2].name}',
                        ),
                        quadrant: _quadrantPriorityOrder[row * 2],
                        today: widget.today,
                        occurrences:
                            byQuadrant[_quadrantPriorityOrder[row * 2]]!,
                        compact: true,
                        highlightedTaskId: widget.highlightedTaskId,
                        onToggleDone: widget.onToggleDone,
                        onEditTask: widget.onEditTask,
                        onDeleteTask: widget.onDeleteTask,
                        onToggleSubtask: widget.onToggleSubtask,
                        onRescheduleTask: widget.onRescheduleTask,
                      ),
                      second: _QuadrantCard(
                        key: ValueKey(
                          'quadrant:${_quadrantPriorityOrder[row * 2 + 1].name}',
                        ),
                        quadrant: _quadrantPriorityOrder[row * 2 + 1],
                        today: widget.today,
                        occurrences:
                            byQuadrant[_quadrantPriorityOrder[row * 2 + 1]]!,
                        compact: true,
                        highlightedTaskId: widget.highlightedTaskId,
                        onToggleDone: widget.onToggleDone,
                        onEditTask: widget.onEditTask,
                        onDeleteTask: widget.onDeleteTask,
                        onToggleSubtask: widget.onToggleSubtask,
                        onRescheduleTask: widget.onRescheduleTask,
                      ),
                    ),
                ],
              ),
          ],
        );
      },
    );
  }
}

class _EqualHeightRowParentData extends ContainerBoxParentData<RenderBox> {}

/// 双列等高单趟布局：直接测量两张卡片高度后只拉齐较矮一侧，避开 IntrinsicHeight 遍历 Wrap。
class _EqualHeightRow extends MultiChildRenderObjectWidget {
  _EqualHeightRow({
    required this.spacing,
    required Widget first,
    required Widget second,
  }) : super(children: [first, second]);

  final double spacing;

  @override
  _RenderEqualHeightRow createRenderObject(BuildContext context) =>
      _RenderEqualHeightRow(spacing, Directionality.of(context));

  @override
  void updateRenderObject(
    BuildContext context,
    _RenderEqualHeightRow renderObject,
  ) {
    renderObject
      ..spacing = spacing
      ..textDirection = Directionality.of(context);
  }
}

class _RenderEqualHeightRow extends RenderBox
    with
        ContainerRenderObjectMixin<RenderBox, _EqualHeightRowParentData>,
        RenderBoxContainerDefaultsMixin<RenderBox, _EqualHeightRowParentData> {
  _RenderEqualHeightRow(this._spacing, this._textDirection);

  double _spacing;
  set spacing(double value) {
    if (_spacing == value) return;
    _spacing = value;
    markNeedsLayout();
  }

  TextDirection _textDirection;
  set textDirection(TextDirection value) {
    if (_textDirection == value) return;
    _textDirection = value;
    markNeedsLayout();
  }

  @override
  void setupParentData(RenderBox child) {
    if (child.parentData is! _EqualHeightRowParentData) {
      child.parentData = _EqualHeightRowParentData();
    }
  }

  @override
  void performLayout() {
    final first = firstChild!;
    final second = childAfter(first)!;
    final maxWidth = constraints.maxWidth;
    final childWidth = math.max(0.0, (maxWidth - _spacing) / 2);
    final loose = BoxConstraints(
      minWidth: childWidth,
      maxWidth: childWidth,
      minHeight: 0,
      maxHeight: constraints.maxHeight,
    );
    first.layout(loose, parentUsesSize: true);
    second.layout(loose, parentUsesSize: true);
    final rowHeight = math.max(first.size.height, second.size.height);
    if (first.size.height < rowHeight) {
      first.layout(
        BoxConstraints.tightFor(width: childWidth, height: rowHeight),
        parentUsesSize: true,
      );
    } else if (second.size.height < rowHeight) {
      second.layout(
        BoxConstraints.tightFor(width: childWidth, height: rowHeight),
        parentUsesSize: true,
      );
    }

    final firstData = first.parentData! as _EqualHeightRowParentData;
    final secondData = second.parentData! as _EqualHeightRowParentData;
    if (_textDirection == TextDirection.rtl) {
      secondData.offset = Offset.zero;
      firstData.offset = Offset(childWidth + _spacing, 0);
    } else {
      firstData.offset = Offset.zero;
      secondData.offset = Offset(childWidth + _spacing, 0);
    }
    size = constraints.constrain(Size(maxWidth, rowHeight));
  }

  @override
  Size computeDryLayout(covariant BoxConstraints constraints) {
    final first = firstChild!;
    final second = childAfter(first)!;
    final maxWidth = constraints.maxWidth;
    final childWidth = math.max(0.0, (maxWidth - _spacing) / 2);
    final loose = BoxConstraints(
      minWidth: childWidth,
      maxWidth: childWidth,
      minHeight: 0,
      maxHeight: constraints.maxHeight,
    );
    final firstSize = first.getDryLayout(loose);
    final secondSize = second.getDryLayout(loose);
    return constraints.constrain(
      Size(maxWidth, math.max(firstSize.height, secondSize.height)),
    );
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    defaultPaint(context, offset);
  }

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) {
    return defaultHitTestChildren(result, position: position);
  }
}

class _QuadrantCard extends StatelessWidget {
  const _QuadrantCard({
    super.key,
    required this.quadrant,
    required this.today,
    required this.occurrences,
    required this.compact,
    this.highlightedTaskId,
    required this.onToggleDone,
    required this.onEditTask,
    required this.onDeleteTask,
    this.onToggleSubtask,
    this.onRescheduleTask,
  });

  final Quadrant quadrant;
  final DateTime today;
  final List<ScheduleOccurrence> occurrences;
  final bool compact;
  final String? highlightedTaskId;
  final void Function(ScheduleTask task, DateTime occurrenceDate) onToggleDone;
  final ValueChanged<ScheduleTask> onEditTask;
  final ValueChanged<ScheduleTask> onDeleteTask;
  final void Function(ScheduleTask task, String subtaskId)? onToggleSubtask;
  final ValueChanged<ScheduleTask>? onRescheduleTask;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final colorScheme = context.colorScheme;
    final pendingCount = occurrences.where((item) => !item.done).length;
    final tone = quadrantStatusTone(colorScheme, quadrant);

    return Card(
      radius: AppCorner.lg,
      inert: true,
      padding: EdgeInsets.all(compact ? 10 : 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 10,
        children: [
          Row(
            spacing: 6,
            children: [
              SizedBox.square(
                dimension: 8,
                child: DecoratedBox(
                  decoration: ShapeDecoration(
                    color: tone?.marker ?? colorScheme.onSurfaceVariant,
                    shape: AppShape.full,
                  ),
                ),
              ),
              Expanded(
                child: Text(
                  l10n.scheduleQuadrantLabel(quadrant),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTextStyle.subheadline
                      .of(context, emphasized: true)
                      .copyWith(
                        color: pendingCount == 0
                            ? colorScheme.onSurfaceVariant
                            : colorScheme.onSurface,
                      ),
                ),
              ),
              if (pendingCount > 0)
                QuadrantBadge(quadrant: quadrant, label: '$pendingCount'),
            ],
          ),
          if (occurrences.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: Text(
                l10n.scheduleQuadrantEmpty,
                style: AppTextStyle.footnote
                    .of(context)
                    .copyWith(color: colorScheme.onSurfaceVariant),
              ),
            )
          else
            Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 8,
              children: [
                for (final occurrence in occurrences)
                  ScheduleTaskTile(
                    key: ValueKey(
                      'quad:${quadrant.name}:${occurrence.task.id}:${occurrence.date}',
                    ),
                    occurrence: occurrence,
                    today: today,
                    compact: compact,
                    highlighted: highlightedTaskId == occurrence.task.id,
                    onToggleDone: () =>
                        onToggleDone(occurrence.task, occurrence.date),
                    onEdit: () => onEditTask(occurrence.task),
                    onDelete: () => onDeleteTask(occurrence.task),
                    onToggleSubtask: onToggleSubtask == null
                        ? null
                        : (subtaskId) =>
                              onToggleSubtask!(occurrence.task, subtaskId),
                    onReschedule: onRescheduleTask == null
                        ? null
                        : () => onRescheduleTask!(occurrence.task),
                  ),
              ],
            ),
        ],
      ),
    );
  }
}
