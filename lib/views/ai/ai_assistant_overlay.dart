import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/physics.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hatucampushub/data/ai/ai_assistant_controller.dart';
import 'package:hatucampushub/data/ai/ai_assistant_models.dart';
import 'package:hatucampushub/data/ai/ai_document_text.dart';
import 'package:hatucampushub/data/ai/ai_shared_import.dart';
import 'package:hatucampushub/data/ai/ai_today_pulse_provider.dart';
import 'package:hatucampushub/data/app/app_providers.dart';
import 'package:hatucampushub/data/homework/homework_aggregator.dart';
import 'package:hatucampushub/data/homework/homework_registry.dart';
import 'package:hatucampushub/data/plugins/extension_executor.dart';
import 'package:hatucampushub/data/plugins/plugin_manager.dart';
import 'package:hatucampushub/data/plugins/specs/feature_node_spec.dart';
import 'package:hatucampushub/l10n/l10n.dart';
import 'package:hatucampushub/ui/feedback/app_message.dart';
import 'package:hatucampushub/ui/icons/icons.dart';
import 'package:hatucampushub/ui/shell/destination.dart';
import 'package:hatucampushub/ui/shell/navigation_state.dart';
import 'package:hatucampushub/views/ai/ai_chat_timeline.dart';
import 'package:hatucampushub/views/ai/ai_composer_bar.dart';
import 'package:hatucampushub/views/ai/ai_minus_one_dashboard.dart';

import 'ai_harness_navigation.dart';

import 'package:hatucampushub/views/ai/ai_sessions_sheet.dart';
import 'package:hatucampushub/views/features/features_view.dart';
import 'package:hatucampushub/views/features/notice_view.dart';
import 'package:hatucampushub/views/homework/homework_web_port.dart';
import 'package:hatucampushub/views/homework/homework_web_view.dart';
import 'package:hatucampushub/views/schedule/schedule_view.dart';
import 'package:hatucampushub/views/settings/ai_settings_view.dart';
import 'package:hatucampushub/views/settings/plugins_view.dart';
import 'package:hatucampushub/views/timetable/timetable_modals.dart';
import 'package:prism_ui/prism_ui.dart';

/// 两段式 AI 助手浮层：半屏轻问卡片 ↔ 平滑形变全屏负一屏看板 / 对话视图。
class AiAssistantOverlay extends ConsumerStatefulWidget {
  const AiAssistantOverlay({super.key});

  @override
  ConsumerState<AiAssistantOverlay> createState() => _AiAssistantOverlayState();
}

class _AiAssistantOverlayState extends ConsumerState<AiAssistantOverlay>
    with TickerProviderStateMixin {
  late final AnimationController _visibilityController;
  late final AnimationController _morphController;
  late AiOverlayState _exitingOverlay;

  @override
  void initState() {
    super.initState();
    final initial = ref.read(aiOverlayControllerProvider);
    _visibilityController = AnimationController(
      vsync: this,
      value: initial.isOpen ? 1.0 : 0.0,
    );
    _morphController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 320),
      value: initial.isFullScreen ? 1.0 : 0.0,
    );
  }

  @override
  void dispose() {
    _visibilityController.dispose();
    _morphController.dispose();
    super.dispose();
  }

  void _handleHarnessAction(AiHarnessCard card, String action) {
    final controller = ref.read(aiAssistantControllerProvider.notifier);
    switch (card.kind) {
      case AiHarnessCardKind.approval:
        controller.resolveHarnessApproval(
          card.cardId,
          allow: action == 'continue',
        );
      case AiHarnessCardKind.timeQuestion:
        unawaited(controller.answerHarnessTime(card, action));
      default:
        break;
    }
  }

  void _syncOverlayAnimation(AiOverlayState? previous, AiOverlayState next) {
    final instant = context.disableAnimations;
    final wasOpen = previous?.isOpen ?? false;

    if (!wasOpen && next.isOpen) {
      final targetMorph = next.isFullScreen ? 1.0 : 0.0;
      _morphController.value = targetMorph;
      _animateVisibility(opening: true);
      return;
    }

    if (wasOpen && !next.isOpen) {
      _exitingOverlay = previous!;
      _animateVisibility(opening: false);
      return;
    }

    if (next.isOpen) {
      final targetMorph = next.isFullScreen ? 1.0 : 0.0;
      if (instant) {
        _morphController.value = targetMorph;
      } else if (next.isFullScreen) {
        unawaited(_morphController.animateTo(1.0, curve: Curves.easeOutCubic));
      } else {
        unawaited(
          _morphController.animateBack(0.0, curve: Curves.easeOutCubic),
        );
      }
    }
  }

  void _animateVisibility({required bool opening}) {
    final target = opening ? 1.0 : 0.0;
    if (context.disableAnimations) {
      _visibilityController.value = target;
      return;
    }
    final spring = SpringSimulation(
      // 与 prism_ui 的 SnapSheetRoute 使用相同的临界阻尼参数。
      SpringDescription.withDampingRatio(mass: 3, stiffness: 1000),
      _visibilityController.value,
      target,
      0.0,
      snapToEnd: true,
      tolerance: const Tolerance(distance: 0.001, velocity: 0.02),
    );
    unawaited(
      opening
          ? _visibilityController.animateWith(spring)
          : _visibilityController.animateBackWith(spring),
    );
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<AiOverlayState>(
      aiOverlayControllerProvider,
      _syncOverlayAnimation,
    );
    final overlay = ref.watch(aiOverlayControllerProvider);
    final l10n = context.l10n;
    final colorScheme = context.colorScheme;

    return AnimatedBuilder(
      animation: Listenable.merge([_visibilityController, _morphController]),
      builder: (context, _) {
        if (!overlay.isOpen && _visibilityController.value == 0.0) {
          return const SizedBox.shrink();
        }

        final visibleFraction = _visibilityController.value;
        final morphT = _morphController.value;
        final sheetContent = _buildSheetSurface(
          context,
          overlay: overlay.isOpen ? overlay : _exitingOverlay,
          l10n: l10n,
          colorScheme: colorScheme,
          morphT: morphT,
          visibleFraction: visibleFraction,
        );

        if (!overlay.isOpen) {
          return IgnorePointer(child: sheetContent);
        }

        return BlockSemantics(
          blocking: true,
          child: BackLayerScope(
            key: ValueKey(overlay.mode),
            onBack: () {
              final current = ref.read(aiOverlayControllerProvider);
              final controller = ref.read(aiOverlayControllerProvider.notifier);
              if (current.isFullScreen) {
                controller.collapseToHalfScreen();
              } else if (current.isHalfScreen) {
                controller.close();
              }
            },
            child: sheetContent,
          ),
        );
      },
    );
  }

  Widget _buildSheetSurface(
    BuildContext context, {
    required AiOverlayState overlay,
    required AppLocalizations l10n,
    required ColorScheme colorScheme,
    required double morphT,
    required double visibleFraction,
  }) {
    final media = MediaQuery.of(context);

    return LayoutBuilder(
      builder: (context, constraints) {
        final maxWidth = constraints.maxWidth;
        final maxHeight = constraints.maxHeight;
        final halfHeight = math.min(
          maxHeight * 0.68,
          math.max(340.0, maxHeight * 0.56),
        );
        final sheetHeight = ui.lerpDouble(halfHeight, maxHeight, morphT)!;

        final halfTargetWidth = maxWidth > 600
            ? math.min(560.0, maxWidth - 32)
            : maxWidth - 16;
        final halfHorizontalInset = math.max(
          0.0,
          (maxWidth - halfTargetWidth) / 2,
        );
        final horizontalInset = ui.lerpDouble(
          halfHorizontalInset,
          0.0,
          morphT,
        )!;
        final halfBottomInset = math.max(12.0, media.padding.bottom);
        final outerBottomInset = ui.lerpDouble(
          math.max(halfBottomInset, media.viewInsets.bottom),
          0.0,
          morphT,
        )!;
        final availableHeight = math.max(
          200.0,
          maxHeight -
              outerBottomInset -
              (1.0 - morphT) * (media.padding.top + 8.0),
        );
        final effectiveSheetHeight = math.min(sheetHeight, availableHeight);
        final corner = ui.lerpDouble(AppCorner.xxl, 0.0, morphT)!;

        final shape = corner <= 0.5
            ? AppShape.none
            : RoundedSuperellipseBorder(
                borderRadius: BorderRadius.all(Radius.circular(corner)),
              );
        final clipRadius = corner <= 0.5
            ? BorderRadius.zero
            : BorderRadius.all(Radius.circular(corner));

        final slideOffsetY =
            (1.0 - visibleFraction) * (effectiveSheetHeight + outerBottomInset);

        return Stack(
          children: [
            Positioned.fill(
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: overlay.isHalfScreen
                    ? () =>
                          ref.read(aiOverlayControllerProvider.notifier).close()
                    : null,
                child: ColoredBox(
                  color: colorScheme.modalScrim.withValues(
                    alpha: 0.42 * visibleFraction,
                  ),
                ),
              ),
            ),
            Align(
              alignment: Alignment.bottomCenter,
              child: Transform.translate(
                offset: Offset(0, slideOffsetY),
                child: Padding(
                  padding: EdgeInsets.only(
                    left: horizontalInset,
                    right: horizontalInset,
                    bottom: outerBottomInset,
                  ),
                  child: SizedBox(
                    width: double.infinity,
                    height: effectiveSheetHeight,
                    child: DecoratedBox(
                      decoration: ShapeDecoration(
                        color: SurfaceLevel.page.colorOf(colorScheme),
                        shape: shape,
                        shadows: overlay.isFullScreen
                            ? null
                            : dockShadows(colorScheme),
                      ),
                      child: ClipRSuperellipse(
                        borderRadius: clipRadius,
                        child: _buildOverlayBody(
                          context,
                          overlay: overlay,
                          l10n: l10n,
                          headerInset: halfHorizontalInset - horizontalInset,
                          topSafePadding: ui.lerpDouble(
                            8.0,
                            media.padding.top + 6.0,
                            morphT,
                          )!,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _buildOverlayBody(
    BuildContext context, {
    required AiOverlayState overlay,
    required AppLocalizations l10n,
    required double topSafePadding,
    required double headerInset,
  }) {
    final isFullScreen = overlay.mode == AiOverlayMode.fullScreen;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: EdgeInsets.fromLTRB(
            12 + headerInset,
            topSafePadding,
            12 + headerInset,
            8,
          ),
          child: _buildHeader(context, overlay: overlay, l10n: l10n),
        ),
        if (isFullScreen)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Center(
              child: SegmentedControl<AiOverlayTab>(
                size: TonalButtonSize.compact,
                segments: [
                  (AiOverlayTab.dashboard, l10n.aiHubDashboardViewLabel),
                  (AiOverlayTab.chat, l10n.aiHubChatViewLabel),
                ],
                value: overlay.fullTab,
                onChanged: ref
                    .read(aiOverlayControllerProvider.notifier)
                    .switchFullTab,
              ),
            ),
          ),
        if (isFullScreen && overlay.fullTab == AiOverlayTab.dashboard)
          Expanded(
            child: AiMinusOneDashboard(
              onOpenAiSettings: () =>
                  _openSecondaryPage(context, const AiSettingsView()),
              onNavigateDeepLink: (card) => _handleDeepLink(context, card),
              onOpenScheduleImport: () =>
                  _openSecondaryPage(context, const ScheduleAiImportEntry()),
            ),
          )
        else
          Expanded(
            child: _FloatingChatLayout(
              isFullScreen: isFullScreen,
              timeline: (bottomInset) => !isFullScreen
                  ? _buildHalfTasks(context)
                  : ShaderMask(
                      blendMode: BlendMode.dstIn,
                      shaderCallback: (bounds) => const LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [Color(0x00000000), Color(0xFF000000)],
                      ).createShader(Rect.fromLTWH(0, 0, bounds.width, 44)),
                      child: AiChatTimeline(
                        compact: false,
                        bottomInset: bottomInset,
                        onHarnessAction: _handleHarnessAction,
                        onOpenHomeworkTask: (platformId, courseId, taskId) =>
                            unawaited(
                              _openHomeworkTask(
                                context,
                                platformId,
                                courseId,
                                taskId,
                              ),
                            ),
                        onNavigateDeepLink: (card) =>
                            _handleDeepLink(context, card),
                        onInvokePluginAction: (card) =>
                            _handlePluginAction(context, card),
                      ),
                    ),
              composer: AiComposerBar(
                compact: false,
                floating: true,
                onOpenAiSettings: () =>
                    _openSecondaryPage(context, const AiSettingsView()),
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildHeader(
    BuildContext context, {
    required AiOverlayState overlay,
    required AppLocalizations l10n,
  }) {
    final controller = ref.read(aiOverlayControllerProvider.notifier);
    final isFullScreen = overlay.isFullScreen;
    final buttonStyle = ButtonStyle.from(
      fixedSize: const Size.square(44),
      minimumSize: const Size.square(44),
      padding: EdgeInsets.zero,
    );
    return Row(
      children: [
        GlyphIcon(
          AppGlyphs.sparkle,
          size: 18,
          color: context.colorScheme.primary,
        ),
        const SizedBox(width: 4),
        Expanded(
          child: Text(
            l10n.aiHubTitle,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppTextStyle.subheadline.of(context, emphasized: true),
          ),
        ),
        IconButton(
          key: const ValueKey('ai_new_chat_button'),
          tooltip: l10n.aiHubNewChatTooltip,
          style: buttonStyle,
          icon: const GlyphIcon(AppGlyphs.compose, size: 18),
          onPressed: () {
            controller.expandToFullScreen(tab: AiOverlayTab.chat);
            unawaited(
              ref
                  .read(aiAssistantControllerProvider.notifier)
                  .startNewSession(),
            );
          },
        ),
        IconButton(
          key: const ValueKey('ai_sessions_button'),
          tooltip: l10n.aiHubSessionsTooltip,
          style: buttonStyle,
          icon: const GlyphIcon(HatuGlyphs.history, size: 18),
          onPressed: () {
            if (!isFullScreen) {
              controller.expandToFullScreen(tab: AiOverlayTab.chat);
            }
            unawaited(showAiSessionsSheet(context));
          },
        ),
        IconButton(
          key: ValueKey(
            isFullScreen
                ? 'ai_collapse_half_button'
                : 'ai_expand_fullscreen_button',
          ),
          tooltip: isFullScreen
              ? l10n.aiHubCollapseHalfTooltip
              : l10n.aiHubExpandFullscreenTooltip,
          style: buttonStyle,
          icon: GlyphIcon(
            isFullScreen ? HatuGlyphs.minimize2 : HatuGlyphs.maximize2,
            size: 18,
          ),
          onPressed: isFullScreen
              ? controller.collapseToHalfScreen
              : () =>
                    controller.expandToFullScreen(tab: AiOverlayTab.dashboard),
        ),
        IconButton(
          key: const ValueKey('ai_overlay_close_button'),
          tooltip: l10n.aiHubCloseTooltip,
          style: buttonStyle,
          icon: const GlyphIcon(AppGlyphs.close, size: 18),
          onPressed: controller.close,
        ),
      ],
    );
  }

  Widget _buildHalfTasks(BuildContext context) {
    final l10n = context.l10n;
    final sharedImport = ref.watch(aiSharedImportProvider);
    if (sharedImport != null && sharedImport.hasContent) {
      return _buildSharedImportPreview(context, sharedImport);
    }
    final loading = ref.watch(
      appStateProvider.select((state) => state.isLoading && !state.hasValue),
    );
    if (loading) {
      return const Center(child: ActivityIndicator());
    }
    final pulse = ref.watch(aiTodayPulseProvider);
    final todos = ref.watch(homeworkAggregatedTodosProvider);
    Widget heading(String text) => Padding(
      padding: const EdgeInsets.only(left: 12, top: 4),
      child: Text(
        text,
        style: AppTextStyle.caption1.of(context, emphasized: true),
      ),
    );
    Widget item(String title, String subtitle, VoidCallback open) => Card(
      onPressed: open,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      child: SizedBox(
        width: double.infinity,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              style: AppTextStyle.subheadline.of(context, emphasized: true),
            ),
            if (subtitle.isNotEmpty)
              Text(subtitle, style: AppTextStyle.footnote.of(context)),
          ],
        ),
      ),
    );

    final next = pulse.nextCourseDetails;
    final today = pulse.todayCourses
        .where((entry) => (entry.course, entry.date) != next)
        .take(2);
    return ListView(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
      children: [
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 5,
          children: [
            if (next case (final course, final date)) ...[
              heading(l10n.aiHubPulseNextCourseLabel),
              item(
                course.name,
                pulse.nextCourseSubtitle ?? '',
                () => unawaited(
                  showCourseDetailSheet(context, course: course, date: date),
                ),
              ),
            ],
            if (today.isNotEmpty) heading(l10n.aiHubSectionCourses),
            for (final entry in today)
              item(
                entry.title,
                entry.timeLabel,
                () => unawaited(
                  showCourseDetailSheet(
                    context,
                    course: entry.course,
                    date: entry.date,
                  ),
                ),
              ),
            if (todos.isNotEmpty) heading(l10n.aiHubSectionHomework),
            for (final todo in todos.take(3))
              item(
                todo.task.title,
                todo.task.deadlineText,
                () => unawaited(
                  _openHomeworkTask(
                    context,
                    todo.task.pluginId,
                    todo.task.courseId,
                    todo.task.taskId,
                  ),
                ),
              ),
            if (pulse.scheduleItems.isNotEmpty)
              heading(l10n.aiHubPulseTodayScheduleLabel),
            for (final entry in pulse.scheduleItems.take(2))
              item(entry.title, entry.timeLabel, () {
                ref
                    .read(currentDestinationProvider.notifier)
                    .select(AppDestination.schedule);
                ref.read(aiOverlayControllerProvider.notifier).close();
              }),
            if (next == null &&
                today.isEmpty &&
                todos.isEmpty &&
                pulse.scheduleItems.isEmpty)
              Text(
                l10n.aiHubBriefingNoEvents,
                style: AppTextStyle.subheadline.of(context),
              ),
          ],
        ),
      ],
    );
  }

  Widget _buildSharedImportPreview(
    BuildContext context,
    AiSharedImportState shared,
  ) {
    final l10n = context.l10n;
    final colorScheme = context.colorScheme;

    String sizeLabel(int bytes) => switch (bytes) {
      < 1024 => '$bytes B',
      < 1024 * 1024 => '${(bytes / 1024).toStringAsFixed(1)} KB',
      _ => '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB',
    };

    String failureText(AiSharedImportFailure failure) => switch (failure) {
      AiSharedImportFailure.tooMany => l10n.aiFileTooMany,
      AiSharedImportFailure.tooLarge => l10n.aiFileTooLarge,
      AiSharedImportFailure.legacyFormat => l10n.aiFileLegacy,
      AiSharedImportFailure.unsupported => l10n.aiFileUnsupported,
      AiSharedImportFailure.empty => l10n.aiFileEmpty,
      AiSharedImportFailure.scannedRequiresVision =>
        l10n.aiFileScanRequiresVision,
      AiSharedImportFailure.visionRequired => l10n.aiHubVisionNotSupported,
      AiSharedImportFailure.readFailed => l10n.aiFileReadFailed,
    };

    return ListView(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
      children: [
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 8,
          children: [
            Row(
              spacing: 6,
              children: [
                GlyphIcon(
                  AppGlyphs.sparkle,
                  size: 16,
                  color: colorScheme.primary,
                ),
                Expanded(
                  child: Text(
                    l10n.aiSharedImportTitle,
                    style: AppTextStyle.subheadline.of(
                      context,
                      emphasized: true,
                    ),
                  ),
                ),
                if (shared.isImporting)
                  Text(
                    l10n.aiSharedImportPreparing,
                    style: AppTextStyle.caption1
                        .of(context)
                        .copyWith(color: colorScheme.primary),
                  ),
              ],
            ),
            if (shared.text.trim().isNotEmpty) ...[
              Padding(
                padding: const EdgeInsets.only(left: 4),
                child: Text(
                  l10n.aiSharedImportTextTitle,
                  style: AppTextStyle.caption1.of(context, emphasized: true),
                ),
              ),
              Card(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 10,
                ),
                child: Text(
                  shared.text.trim(),
                  maxLines: 8,
                  overflow: TextOverflow.ellipsis,
                  style: AppTextStyle.footnote.of(context),
                ),
              ),
            ],
            if (shared.items.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(left: 4),
                child: Text(
                  l10n.aiSharedImportFilesTitle,
                  style: AppTextStyle.caption1.of(context, emphasized: true),
                ),
              ),
            for (final item in shared.items)
              Card(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 9,
                ),
                child: Row(
                  spacing: 8,
                  children: [
                    GlyphIcon(
                      item.status == AiSharedImportItemStatus.failed
                          ? AppGlyphs.warning
                          : item.isImage
                          ? AppGlyphs.photos
                          : HatuGlyphs.fileText,
                      size: 18,
                      color: item.status == AiSharedImportItemStatus.failed
                          ? colorScheme.warning
                          : colorScheme.onSurfaceVariant,
                    ),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        spacing: 2,
                        children: [
                          Text(
                            item.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppTextStyle.footnote.of(
                              context,
                              emphasized: true,
                            ),
                          ),
                          Text(
                            switch (item.status) {
                              AiSharedImportItemStatus.importing =>
                                l10n.aiSharedImportImporting,
                              AiSharedImportItemStatus.ready =>
                                '${sizeLabel(item.sizeBytes)} · ${l10n.aiSharedImportReady}',
                              AiSharedImportItemStatus.failed =>
                                item.failure == null
                                    ? l10n.aiSharedImportFailed
                                    : failureText(item.failure!),
                            },
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: AppTextStyle.caption1
                                .of(context)
                                .copyWith(
                                  color:
                                      item.status ==
                                          AiSharedImportItemStatus.failed
                                      ? colorScheme.warning
                                      : colorScheme.onSurfaceVariant,
                                ),
                          ),
                        ],
                      ),
                    ),
                    if (item.status == AiSharedImportItemStatus.ready)
                      GlyphIcon(
                        AppGlyphs.checkCircle,
                        size: 16,
                        color: colorScheme.success,
                      ),
                  ],
                ),
              ),
            if (shared.failedCount > 0)
              Text(
                l10n.aiSharedImportCopyFailed(shared.failedCount),
                style: AppTextStyle.caption1
                    .of(context)
                    .copyWith(color: colorScheme.warning),
              ),
            if (shared.tooLargeCount > 0)
              Text(
                l10n.aiSharedImportTooLarge(shared.tooLargeCount),
                style: AppTextStyle.caption1
                    .of(context)
                    .copyWith(color: colorScheme.warning),
              ),
            if (shared.excessCount > 0)
              Text(
                l10n.aiSharedImportExcess(
                  shared.excessCount,
                  aiDocumentMaxCount,
                ),
                style: AppTextStyle.caption1
                    .of(context)
                    .copyWith(color: colorScheme.warning),
              ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: Text(
                l10n.aiSharedImportSendHint,
                style: AppTextStyle.footnote.of(context).toLighter,
              ),
            ),
          ],
        ),
      ],
    );
  }

  void _openSecondaryPage(BuildContext context, Widget page) {
    final navContext = _activeNavigationContext(context);
    ref.read(aiOverlayControllerProvider.notifier).close();
    unawaited(BaseNavigator.push<void>(navContext, page));
  }

  BuildContext _activeNavigationContext(BuildContext fallback) {
    final current = ref.read(currentDestinationProvider);
    return GlobalObjectKey(current).currentContext ?? fallback;
  }

  VoidCallback _closeForPluginAction() {
    final previous = ref.read(aiOverlayControllerProvider);
    final controller = ref.read(aiOverlayControllerProvider.notifier);
    controller.close();
    final closed = ref.read(aiOverlayControllerProvider);
    return () {
      if (!mounted ||
          !identical(ref.read(aiOverlayControllerProvider), closed)) {
        return;
      }
      if (previous.isFullScreen) {
        controller.expandToFullScreen(
          tab: previous.fullTab,
          source: previous.sourceEntry,
        );
      } else if (previous.isHalfScreen) {
        controller.openHalfScreen(source: previous.sourceEntry);
      }
    };
  }

  void _handleDeepLink(BuildContext context, AiDeepLinkCard card) {
    final navContext = _activeNavigationContext(context);
    final destinationNotifier = ref.read(currentDestinationProvider.notifier);

    switch (card.target) {
      case AiDeepLinkTarget.timetable:
        destinationNotifier.select(AppDestination.timetable);
        final week = card.week;
        if (week != null && week > 0) {
          final suite = ref.read(activeTimetableSuiteProvider);
          final driver = suite?.contributes.timetable?.driver;
          if (driver != null && driver != 'qiangzhi_app') {
            ref.read(pluginSelectedWeekProvider.notifier).state = week;
          } else {
            ref.read(appControllerProvider).value?.selectWeek(week);
          }
        }
        ref.read(aiOverlayControllerProvider.notifier).close();

      case AiDeepLinkTarget.schedule:
        destinationNotifier.select(AppDestination.schedule);
        ref.read(aiOverlayControllerProvider.notifier).close();

      case AiDeepLinkTarget.features:
        ref.read(profileFeatureRequestProvider.notifier).open();
        ref.read(aiOverlayControllerProvider.notifier).close();

      case AiDeepLinkTarget.homework:
        destinationNotifier.select(AppDestination.homework);
        ref.read(aiOverlayControllerProvider.notifier).close();

      case AiDeepLinkTarget.profile:
        destinationNotifier.select(AppDestination.profile);
        ref.read(aiOverlayControllerProvider.notifier).close();

      case AiDeepLinkTarget.grades:
      case AiDeepLinkTarget.executionPlan:
      case AiDeepLinkTarget.classrooms:
        final driver = switch (card.target) {
          AiDeepLinkTarget.grades => 'qiangzhi_grades',
          AiDeepLinkTarget.executionPlan => 'qiangzhi_execution_plan',
          _ => 'qiangzhi_classroom_borrow',
        };
        final node = ref
            .read(activeFeatureSectionsProvider)
            .expand((section) => section.nodes)
            .where((resolved) => resolved.node.driver?.trim() == driver)
            .firstOrNull;
        if (node == null) {
          showAppToast(
            context,
            context.l10n.aiHubPluginUnavailableToast,
            level: BannerLevel.warning,
          );
          return;
        }
        final classroomPrefill =
            card.target == AiDeepLinkTarget.classrooms &&
                (card.date != null ||
                    card.startPeriod != null ||
                    card.endPeriod != null ||
                    card.buildingKeyword != null)
            ? AiClassroomPrefill(
                date: card.date,
                startPeriod: card.startPeriod,
                endPeriod: card.endPeriod,
                buildingKeyword: card.buildingKeyword,
              )
            : null;
        final restore = _closeForPluginAction();
        unawaited(
          activateFeatureNode(
            navContext,
            ref,
            node,
            classroomPrefill: classroomPrefill,
            onFailure: restore,
          ),
        );

      case AiDeepLinkTarget.notices:
        ref.read(aiOverlayControllerProvider.notifier).close();
        unawaited(BaseNavigator.push<void>(navContext, const NoticeView()));

      case AiDeepLinkTarget.aiSettings:
        ref.read(aiOverlayControllerProvider.notifier).close();
        unawaited(BaseNavigator.push<void>(navContext, const AiSettingsView()));

      case AiDeepLinkTarget.plugins:
        ref.read(aiOverlayControllerProvider.notifier).close();
        unawaited(BaseNavigator.push<void>(navContext, const PluginsView()));
      default:
        final page = aiHarnessDestination(card.target.name);
        if (page != null) _openSecondaryPage(context, page);
    }
  }

  /// 直接打开作业平台详情页，返回后恢复对话；会话缺失时退回作业页。
  Future<void> _openHomeworkTask(
    BuildContext context,
    String platformId,
    String? courseId,
    String taskId,
  ) async {
    final l10n = context.l10n;
    final navContext = _activeNavigationContext(context);
    final session = ref
        .read(homeworkEnabledSessionsProvider)
        .where(
          (session) => session.manifest.id == platformId && !session.needLogin,
        )
        .firstOrNull;
    final match = session?.courses
        .expand((course) => course.tasks.map((task) => (course, task)))
        .where(
          (entry) =>
              entry.$2.taskId == taskId &&
              (courseId == null || entry.$2.courseId == courseId),
        )
        .firstOrNull;
    if (session == null || match == null) {
      showAppToast(context, l10n.aiButlerHomeworkUnavailable);
      ref
          .read(currentDestinationProvider.notifier)
          .select(AppDestination.homework);
      ref.read(aiOverlayControllerProvider.notifier).close();
      return;
    }
    final (course, task) = match;
    final restore = _closeForPluginAction();
    final port = InAppHomeworkWebPort((
      uri,
      userAgent, {
      required allowAttachments,
    }) async {
      await BaseNavigator.push<String>(
        navContext,
        HomeworkWebView(
          title: l10n.homeworkTaskDetails,
          uri: uri,
          userAgent: userAgent,
          allowAttachments: allowAttachments,
          allowedHttpHostSuffixes: task.allowAttachments
              ? const {}
              : session.manifest.trustedHttpHosts,
        ),
      );
    });
    try {
      await session.openTaskDetail(port, course, task);
    } on FormatException {
      if (navContext.mounted) {
        showAppToast(
          navContext,
          l10n.homeworkTaskUrlUnavailable,
          level: BannerLevel.warning,
        );
      }
    }
    restore();
  }

  void _handlePluginAction(BuildContext context, AiPluginActionCard card) {
    final l10n = context.l10n;
    final navContext = _activeNavigationContext(context);

    switch (card.actionKind) {
      case AiPluginActionKind.openFeatureNode:
        final sections = ref.read(activeFeatureSectionsProvider);
        final allNodes = sections
            .expand((section) => section.nodes)
            .toList(growable: false);
        final targetId = card.targetId;
        final resolved = targetId == null
            ? null
            : _matchFeatureNode(allNodes, targetId, card.suiteId);
        if (resolved == null) {
          showAppToast(
            context,
            l10n.aiHubPluginUnavailableToast,
            level: BannerLevel.warning,
          );
          return;
        }
        final restore = _closeForPluginAction();
        unawaited(
          activateFeatureNode(navContext, ref, resolved, onFailure: restore),
        );

      case AiPluginActionKind.runExtension:
        final extensions = ref.read(activeExtensionPluginsProvider);
        final targetId = card.targetId;
        final matched = targetId == null
            ? null
            : _matchExtension(extensions, targetId, card.suiteId);
        if (matched == null) {
          showAppToast(
            context,
            l10n.aiHubPluginUnavailableToast,
            level: BannerLevel.warning,
          );
          return;
        }
        final restore = _closeForPluginAction();
        unawaited(
          PluginExtensionExecutor.execute(
            navContext,
            ref,
            matched,
            onFailure: restore,
          ),
        );

      case AiPluginActionKind.openPluginCenter:
        ref.read(aiOverlayControllerProvider.notifier).close();
        unawaited(BaseNavigator.push<void>(navContext, const PluginsView()));
    }
  }

  ResolvedFeatureNode? _matchFeatureNode(
    List<ResolvedFeatureNode> nodes,
    String targetId,
    String? suiteId,
  ) {
    if (suiteId != null && suiteId.isNotEmpty) {
      for (final node in nodes) {
        if (node.node.id == targetId && node.suiteId == suiteId) {
          return node;
        }
      }
      return null;
    }
    for (final node in nodes) {
      if (node.node.id == targetId) {
        return node;
      }
    }
    return null;
  }

  ActiveExtensionItem? _matchExtension(
    List<ActiveExtensionItem> items,
    String targetId,
    String? suiteId,
  ) {
    if (suiteId != null && suiteId.isNotEmpty) {
      for (final item in items) {
        if (item.spec.id == targetId && item.suite.id == suiteId) {
          return item;
        }
      }
      return null;
    }
    for (final item in items) {
      if (item.spec.id == targetId) {
        return item;
      }
    }
    return null;
  }
}

class _FloatingChatLayout extends StatefulWidget {
  const _FloatingChatLayout({
    required this.timeline,
    required this.composer,
    required this.isFullScreen,
  });

  final bool isFullScreen;

  final Widget Function(double bottomInset) timeline;
  final Widget composer;

  @override
  State<_FloatingChatLayout> createState() => _FloatingChatLayoutState();
}

class _FloatingChatLayoutState extends State<_FloatingChatLayout> {
  final _composerKey = GlobalKey();
  double _bottomInset = 0;
  bool _measureScheduled = false;

  @override
  void initState() {
    super.initState();
    _scheduleMeasure();
  }

  void _scheduleMeasure() {
    if (_measureScheduled) return;
    _measureScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _measureScheduled = false;
      if (!mounted) return;
      final height = _composerKey.currentContext?.size?.height;
      if (height != null && height != _bottomInset) {
        setState(() => _bottomInset = height);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        Positioned.fill(
          bottom: widget.isFullScreen ? 0 : _bottomInset,
          child: widget.timeline(_bottomInset),
        ),
        Positioned(
          left: 0,
          right: 0,
          bottom: 0,
          child: NotificationListener<SizeChangedLayoutNotification>(
            onNotification: (_) {
              _scheduleMeasure();
              return false;
            },
            child: SizeChangedLayoutNotifier(
              key: _composerKey,
              child: Padding(
                padding: EdgeInsets.only(
                  bottom: widget.isFullScreen
                      ? MediaQuery.viewInsetsOf(context).bottom
                      : 0,
                ),
                child: SafeArea(
                  top: false,
                  child: Center(
                    heightFactor: 1,
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(
                        maxWidth: aiChatColumnWidth + 32,
                      ),
                      child: widget.composer,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
