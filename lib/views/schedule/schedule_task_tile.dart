import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:hatucampushub/data/homework/homework_time.dart';
import 'package:hatucampushub/data/schedule/schedule_homework_projection.dart';
import 'package:hatucampushub/data/schedule/schedule_models.dart';
import 'package:hatucampushub/l10n/l10n.dart';
import 'package:hatucampushub/l10n/schedule_localizations.dart';
import 'package:hatucampushub/ui/icons/icons.dart';
import 'package:prism_ui/prism_ui.dart';

class ScheduleIllustration implements Illustration {
  const ScheduleIllustration({
    this.glyph = HatuGlyphs.calendarCheck,
    this.isError = false,
  });

  @override
  final Glyph glyph;

  @override
  final bool isError;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ScheduleIllustration &&
          glyph == other.glyph &&
          isError == other.isError;

  @override
  int get hashCode => Object.hash(ScheduleIllustration, glyph, isError);
}

({Color marker, Color chipFill, Color chipForeground})? quadrantStatusTone(
  ColorScheme colorScheme,
  Quadrant quadrant,
) => switch (quadrant) {
  Quadrant.importantUrgent => (
    marker: colorScheme.error,
    chipFill: colorScheme.errorContainer,
    chipForeground: colorScheme.onErrorContainer,
  ),
  Quadrant.important => (
    marker: colorScheme.success,
    chipFill: colorScheme.successContainer,
    chipForeground: colorScheme.onSuccessContainer,
  ),
  Quadrant.urgent => (
    marker: colorScheme.warning,
    chipFill: colorScheme.warningContainer,
    chipForeground: colorScheme.onWarningContainer,
  ),
  Quadrant.neither => null,
};

class QuadrantBadge extends StatelessWidget {
  const QuadrantBadge({super.key, required this.quadrant, this.label});

  final Quadrant quadrant;
  final String? label;

  @override
  Widget build(BuildContext context) {
    final text = label ?? context.l10n.scheduleQuadrantLabel(quadrant);
    final tone = quadrantStatusTone(context.colorScheme, quadrant);
    if (tone == null) {
      return MetaChip(label: text);
    }
    return TonalChip(
      label: text,
      color: tone.chipFill,
      foregroundColor: tone.chipForeground,
    );
  }
}

class ScheduleTaskTile extends StatefulWidget {
  const ScheduleTaskTile({
    super.key,
    required this.occurrence,
    required this.onToggleDone,
    required this.onEdit,
    required this.onDelete,
    this.today,
    this.onReschedule,
    this.onToggleSubtask,
    this.highlighted = false,
    this.showQuadrantBadge = false,
    this.compact = false,
  });

  final ScheduleOccurrence occurrence;
  final DateTime? today;
  final VoidCallback onToggleDone;
  final VoidCallback onEdit;
  final VoidCallback onDelete;
  final VoidCallback? onReschedule;
  final ValueChanged<String>? onToggleSubtask;
  final bool highlighted;
  final bool showQuadrantBadge;
  final bool compact;

  @override
  State<ScheduleTaskTile> createState() => _ScheduleTaskTileState();
}

class _ScheduleTaskTileState extends State<ScheduleTaskTile> {
  static const _rightTrigger = 56.0;
  static const _maxRightDrag = 92.0;
  static const _leftSnapThreshold = -56.0;
  static const _flingVelocity = 400.0;

  final _dragOffset = ValueNotifier<double>(0.0);
  var _dragIgnored = false;
  var _rightThresholdCrossed = false;

  double get _leftOpenWidth => widget.compact
      ? (widget.onReschedule != null ? 98.0 : 50.0)
      : (widget.onReschedule != null ? 136.0 : 72.0);

  @override
  void didUpdateWidget(ScheduleTaskTile oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.occurrence.task.id != widget.occurrence.task.id &&
        _dragOffset.value != 0) {
      _dragOffset.value = 0;
    }
  }

  @override
  void dispose() {
    _dragOffset.dispose();
    super.dispose();
  }

  void _handleDragStart(DragStartDetails details) {
    final insets = MediaQuery.systemGestureInsetsOf(context);
    final width = MediaQuery.sizeOf(context).width;
    final x = details.globalPosition.dx;
    if (x <= insets.left || x >= width - insets.right) {
      _dragIgnored = true;
      return;
    }
    _dragIgnored = false;
    _rightThresholdCrossed = _dragOffset.value >= _rightTrigger;
  }

  void _handleDragUpdate(DragUpdateDetails details) {
    if (_dragIgnored) {
      return;
    }
    final next = (_dragOffset.value + details.delta.dx).clamp(
      -_leftOpenWidth - 16.0,
      _maxRightDrag,
    );
    if (next != _dragOffset.value) {
      _dragOffset.value = next;
    }
    final crossed = next >= _rightTrigger;
    if (crossed && !_rightThresholdCrossed) {
      _rightThresholdCrossed = true;
      unawaited(HapticFeedback.lightImpact());
    } else if (!crossed && _rightThresholdCrossed) {
      _rightThresholdCrossed = false;
    }
  }

  void _handleDragEnd(DragEndDetails details) {
    if (_dragIgnored) {
      _dragIgnored = false;
      return;
    }
    final current = _dragOffset.value;
    final velocity = details.primaryVelocity ?? 0;
    if (current >= _rightTrigger ||
        (current > 20 && velocity >= _flingVelocity)) {
      if (!_rightThresholdCrossed) {
        unawaited(HapticFeedback.lightImpact());
      }
      _dragOffset.value = 0;
      widget.onToggleDone();
      return;
    }
    final leftSnap = widget.compact ? -40.0 : _leftSnapThreshold;
    if (current <= leftSnap || (current < -20 && velocity <= -_flingVelocity)) {
      _dragOffset.value = -_leftOpenWidth;
      return;
    }
    if (current != 0) {
      _dragOffset.value = 0;
    }
  }

  void _handleDragCancel() {
    _dragIgnored = false;
    _rightThresholdCrossed = false;
    if (_dragOffset.value != 0) {
      _dragOffset.value = 0;
    }
  }

  void _closeTray() {
    if (_dragOffset.value != 0) {
      _dragOffset.value = 0;
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final colorScheme = context.colorScheme;
    final task = widget.occurrence.task;
    final done = widget.occurrence.done;
    final referenceToday = widget.today ?? widget.occurrence.date;
    final overdue = !done && widget.occurrence.overdueDays > 0;
    final tone = quadrantStatusTone(colorScheme, task.quadrant);

    final cardRadius = widget.compact ? AppCorner.md : AppCorner.lg;
    final cardPadding = widget.compact
        ? const EdgeInsets.symmetric(horizontal: 8, vertical: 4)
        : const EdgeInsets.symmetric(horizontal: 12, vertical: 6);
    final metaChips = <Widget>[
      if (overdue && task.date != null)
        TonalChip(
          label: l10n.formatScheduleDateOrUnscheduled(
            task.date,
            referenceToday,
          ),
          color: colorScheme.errorContainer,
          foregroundColor: colorScheme.onErrorContainer,
        )
      else if (task.isUnscheduled)
        MetaChip(label: l10n.scheduleDateUnscheduled),
      if (task.time != null)
        MetaChip(label: l10n.formatScheduleTime(task.time)),
      if (task.isCountdown && task.date != null)
        TonalChip(
          label: l10n.scheduleFieldCountdown,
          color: colorScheme.primary.withValues(alpha: 0.14),
          foregroundColor: colorScheme.primary,
        ),
      if (task.courseName.isNotEmpty) MetaChip(label: task.courseName),
      if (!widget.compact && task.category.isNotEmpty)
        MetaChip(label: l10n.scheduleCategoryLabel(task.category)),
      if (!widget.compact && task.repeat != null)
        MetaChip(label: l10n.formatRepeatRule(task.repeat!)),
      if (!widget.compact && task.reminderMinutes != null)
        Row(
          mainAxisSize: MainAxisSize.min,
          spacing: 3,
          children: [
            GlyphIcon(
              HatuGlyphs.bell,
              size: 12,
              color: colorScheme.onSurfaceVariant,
            ),
            Text(
              l10n.formatScheduleReminder(task.reminderMinutes),
              style: AppTextStyle.caption2
                  .of(context)
                  .copyWith(color: colorScheme.onSurfaceVariant),
            ),
          ],
        ),
      if (widget.compact && task.subtasks.isNotEmpty)
        MetaChip(
          label:
              '${task.subtasks.where((s) => s.done).length}/${task.subtasks.length}',
        ),
      if (widget.showQuadrantBadge) QuadrantBadge(quadrant: task.quadrant),
    ];
    final hasSubtasks = !widget.compact && task.subtasks.isNotEmpty;
    final hasSecondary = metaChips.isNotEmpty || hasSubtasks;
    final titleText = Text(
      task.title,
      maxLines: widget.compact ? 2 : 3,
      overflow: TextOverflow.ellipsis,
      style: (widget.compact ? AppTextStyle.footnote : AppTextStyle.subheadline)
          .of(context, emphasized: !done)
          .copyWith(
            color: done ? colorScheme.onSurfaceVariant : colorScheme.onSurface,
            decoration: done ? TextDecoration.lineThrough : null,
          ),
    );

    final fg = Card(
      radius: cardRadius,
      padding: cardPadding,
      isSelected: widget.highlighted,
      isError: overdue,
      onPressed: () {
        if (_dragOffset.value != 0) {
          _closeTray();
          return;
        }
        widget.onEdit();
      },
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: widget.compact ? 0 : 2,
        children: [
          Padding(
            padding: EdgeInsets.only(top: widget.compact ? 15 : 13),
            child: SizedBox(
              width: 4,
              height: widget.compact ? 18 : 22,
              child: tone == null
                  ? null
                  : DecoratedBox(
                      decoration: ShapeDecoration(
                        color: done
                            ? colorScheme.onSurfaceVariant.withValues(
                                alpha: 0.3,
                              )
                            : tone.marker,
                        shape: const StadiumBorder(),
                      ),
                    ),
            ),
          ),
          Checkbox(
            value: done,
            isCircle: true,
            onChanged: (_) {
              _closeTray();
              widget.onToggleDone();
            },
          ),
          Expanded(
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 48),
              child: hasSecondary
                  ? Padding(
                      padding: const EdgeInsets.symmetric(vertical: 6),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        spacing: 4,
                        children: [
                          titleText,
                          if (metaChips.isNotEmpty)
                            Wrap(
                              spacing: 6,
                              runSpacing: 4,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              children: metaChips,
                            ),
                          if (hasSubtasks)
                            Padding(
                              padding: const EdgeInsets.only(top: 4),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                spacing: 2,
                                children: [
                                  for (final subtask in task.subtasks)
                                    GestureDetector(
                                      behavior: HitTestBehavior.opaque,
                                      onTap: widget.onToggleSubtask == null
                                          ? null
                                          : () => widget.onToggleSubtask!(
                                              subtask.id,
                                            ),
                                      child: Row(
                                        children: [
                                          Checkbox(
                                            value: subtask.done,
                                            isCircle: true,
                                            onChanged:
                                                widget.onToggleSubtask == null
                                                ? null
                                                : (_) =>
                                                      widget.onToggleSubtask!(
                                                        subtask.id,
                                                      ),
                                          ),
                                          Expanded(
                                            child: Text(
                                              subtask.title,
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: AppTextStyle.footnote
                                                  .of(context)
                                                  .copyWith(
                                                    color: subtask.done
                                                        ? colorScheme
                                                              .onSurfaceVariant
                                                        : colorScheme.onSurface,
                                                    decoration: subtask.done
                                                        ? TextDecoration
                                                              .lineThrough
                                                        : null,
                                                  ),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                ],
                              ),
                            ),
                        ],
                      ),
                    )
                  : Align(
                      alignment: AlignmentDirectional.centerStart,
                      child: titleText,
                    ),
            ),
          ),
          if (!widget.compact)
            Padding(
              padding: const EdgeInsets.only(top: 16),
              child: GlyphIcon(
                Glyphs.chevronForward,
                size: 16,
                color: colorScheme.onSurfaceVariant,
              ),
            ),
        ],
      ),
    );

    final tileShape = widget.compact ? AppShape.md : AppShape.lg;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onHorizontalDragStart: _handleDragStart,
      onHorizontalDragUpdate: _handleDragUpdate,
      onHorizontalDragEnd: _handleDragEnd,
      onHorizontalDragCancel: _handleDragCancel,
      child: ClipPath(
        clipper: ShapeBorderClipper(shape: tileShape),
        child: Stack(
          alignment: Alignment.center,
          children: [
            Positioned.fill(
              child: ValueListenableBuilder<double>(
                valueListenable: _dragOffset,
                builder: (context, offset, _) {
                  if (offset == 0) {
                    return const SizedBox.shrink();
                  }
                  if (offset > 0) {
                    final ready = offset >= _rightTrigger;
                    return DecoratedBox(
                      decoration: ShapeDecoration(
                        color: ready
                            ? colorScheme.primary.withValues(alpha: 0.16)
                            : context.raisedSurfaceLevel.colorOf(colorScheme),
                        shape: tileShape,
                      ),
                      child: Align(
                        alignment: Alignment.centerLeft,
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 16),
                          child: GlyphIcon(
                            Glyphs.check,
                            size: 20,
                            color: ready
                                ? colorScheme.primary
                                : colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ),
                    );
                  }
                  return Align(
                    alignment: Alignment.centerRight,
                    child: Padding(
                      padding: EdgeInsets.only(right: widget.compact ? 2 : 4),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        spacing: 6,
                        children: [
                          if (widget.onReschedule != null)
                            _SwipeActionPill(
                              label: l10n.scheduleSwipeRescheduleAction,
                              glyph: HatuGlyphs.calendar,
                              fill: colorScheme.primary.withValues(alpha: 0.14),
                              foreground: colorScheme.primary,
                              shape: tileShape,
                              compact: widget.compact,
                              onPressed: () {
                                _closeTray();
                                widget.onReschedule!();
                              },
                            ),
                          _SwipeActionPill(
                            label: l10n.scheduleDeleteAction,
                            glyph: AppGlyphs.delete,
                            fill: colorScheme.errorContainer,
                            foreground: colorScheme.onErrorContainer,
                            shape: tileShape,
                            compact: widget.compact,
                            onPressed: () {
                              _closeTray();
                              widget.onDelete();
                            },
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
            ValueListenableBuilder<double>(
              valueListenable: _dragOffset,
              builder: (context, offset, child) =>
                  Transform.translate(offset: Offset(offset, 0), child: child),
              child: fg,
            ),
          ],
        ),
      ),
    );
  }
}

class _SwipeActionPill extends StatelessWidget {
  const _SwipeActionPill({
    required this.label,
    required this.glyph,
    required this.fill,
    required this.foreground,
    required this.shape,
    required this.compact,
    required this.onPressed,
  });

  final String label;
  final Glyph glyph;
  final Color fill;
  final Color foreground;
  final OutlinedBorder shape;
  final bool compact;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return ConstrainedBox(
      constraints: BoxConstraints(maxHeight: compact ? 44 : 52),
      child: SizedBox(
        width: compact ? 44 : 60,
        height: double.infinity,
        child: PressSurface(
          fill: fill,
          shape: shape,
          onPressed: onPressed,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            spacing: compact ? 1 : 2,
            children: [
              GlyphIcon(glyph, size: compact ? 14 : 16, color: foreground),
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTextStyle.caption2
                    .of(context, emphasized: true)
                    .copyWith(color: foreground),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 日程中的平台作业一等公民卡片。
class ScheduleHomeworkTile extends StatelessWidget {
  const ScheduleHomeworkTile({
    super.key,
    required this.item,
    required this.today,
    required this.now,
    required this.onToggleDone,
    required this.onOpen,
    required this.onPlan,
    this.onClearPlan,
    required this.onIgnore,
    this.highlighted = false,
  });

  final ProjectedHomeworkItem item;
  final DateTime today;
  final DateTime now;
  final VoidCallback onToggleDone;
  final VoidCallback onOpen;
  final VoidCallback onPlan;
  final VoidCallback? onClearPlan;
  final VoidCallback onIgnore;
  final bool highlighted;

  String _formatDeadlineLabel(BuildContext context) {
    final l10n = context.l10n;
    final rawDeadline = item.todo.task.deadline;
    if (rawDeadline == null) {
      return '';
    }
    final deadlineWall = wallTime(rawDeadline);
    final wallNow = schoolWallTime(now);
    final mmDdHhMm =
        '${deadlineWall.month.toString().padLeft(2, '0')}-'
        '${deadlineWall.day.toString().padLeft(2, '0')} '
        '${deadlineWall.hour.toString().padLeft(2, '0')}:'
        '${deadlineWall.minute.toString().padLeft(2, '0')}';
    final hm =
        '${deadlineWall.hour.toString().padLeft(2, '0')}:'
        '${deadlineWall.minute.toString().padLeft(2, '0')}';

    final diff = deadlineWall.difference(wallNow);
    if (diff.isNegative) {
      return l10n.homeworkExpiredAt(mmDdHhMm);
    }
    if (diff.inMinutes < 60) {
      return l10n.scheduleHomeworkDueSoonMinutesTemplate(
        math.max(1, diff.inMinutes),
      );
    }
    if (calendarDay(deadlineWall) == today) {
      return l10n.scheduleHomeworkDueTodayTemplate(hm);
    }
    if (diff.inHours <= 72) {
      return l10n.scheduleHomeworkDueHoursTemplate(math.max(1, diff.inHours));
    }
    return l10n.homeworkDueAt(mmDdHhMm);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final colorScheme = context.colorScheme;
    final done = item.isManuallyDone;
    final deadlineLabel = _formatDeadlineLabel(context);
    final urgentTone = !done && (item.isOverdue || item.isUrgent72h);
    final plannedDate = item.overlay?.plannedDate;
    final plannedTime = item.overlay?.plannedTime;
    final plannedText = plannedDate == null
        ? null
        : plannedTime == null
        ? l10n.formatScheduleDate(plannedDate, today)
        : '${l10n.formatScheduleDate(plannedDate, today)} $plannedTime';

    final metaChips = <Widget>[
      if (item.todo.course.title.isNotEmpty)
        MetaChip(label: item.todo.course.title),
      if (plannedText != null)
        TonalChip(
          label: l10n.scheduleHomeworkPlannedTagTemplate(plannedText),
          color: colorScheme.primary.withValues(alpha: 0.14),
          foregroundColor: colorScheme.primary,
        ),
      if (deadlineLabel.isNotEmpty)
        urgentTone
            ? TonalChip(
                label: deadlineLabel,
                color: colorScheme.errorContainer,
                foregroundColor: colorScheme.onErrorContainer,
              )
            : MetaChip(label: deadlineLabel),
      if (item.overlay?.reminderMinutes != null && !done)
        Row(
          mainAxisSize: MainAxisSize.min,
          spacing: 3,
          children: [
            GlyphIcon(
              HatuGlyphs.bell,
              size: 12,
              color: colorScheme.onSurfaceVariant,
            ),
            Text(
              l10n.formatScheduleReminder(item.overlay!.reminderMinutes),
              style: AppTextStyle.caption2
                  .of(context)
                  .copyWith(color: colorScheme.onSurfaceVariant),
            ),
          ],
        ),
    ];
    final titleText = Text(
      item.todo.task.title,
      maxLines: 3,
      overflow: TextOverflow.ellipsis,
      style: AppTextStyle.subheadline
          .of(context, emphasized: !done)
          .copyWith(
            color: done ? colorScheme.onSurfaceVariant : colorScheme.onSurface,
            decoration: done ? TextDecoration.lineThrough : null,
          ),
    );

    return Card(
      radius: AppCorner.lg,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      isSelected: highlighted,
      isError: !done && item.isOverdue,
      onPressed: onOpen,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 2,
        children: [
          Checkbox(
            value: done,
            isCircle: true,
            onChanged: (_) => onToggleDone(),
          ),
          Expanded(
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 48),
              child: metaChips.isNotEmpty
                  ? Padding(
                      padding: const EdgeInsets.symmetric(vertical: 6),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        spacing: 4,
                        children: [
                          titleText,
                          Wrap(
                            spacing: 6,
                            runSpacing: 4,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: metaChips,
                          ),
                        ],
                      ),
                    )
                  : Align(
                      alignment: AlignmentDirectional.centerStart,
                      child: titleText,
                    ),
            ),
          ),
          PopupAnchor(
            targetBuilder: (open) => IconButton(
              tooltip: l10n.uiMore,
              onPressed: open,
              icon: const GlyphIcon(Glyphs.more),
            ),
            popupBuilder: (_) => PopupMenu(
              items: [
                PopupMenuItem(
                  glyph: HatuGlyphs.calendar,
                  label: l10n.scheduleHomeworkPlanAction,
                  onPressed: onPlan,
                ),
                if (onClearPlan != null)
                  PopupMenuItem(
                    glyph: Glyphs.close,
                    label: l10n.scheduleHomeworkClearPlanAction,
                    onPressed: onClearPlan!,
                  ),
                PopupMenuItem(
                  glyph: AppGlyphs.openExternal,
                  label: l10n.scheduleHomeworkGoSubmit,
                  onPressed: onOpen,
                ),
                PopupMenuItem(
                  glyph: Glyphs.eyeOff,
                  label: l10n.scheduleHomeworkIgnoreAction,
                  danger: true,
                  onPressed: onIgnore,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
