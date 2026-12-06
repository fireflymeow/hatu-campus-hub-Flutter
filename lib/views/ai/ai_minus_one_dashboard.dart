import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hatucampushub/data/ai/ai_assistant_controller.dart';
import 'package:hatucampushub/data/ai/ai_assistant_models.dart';
import 'package:hatucampushub/data/ai/ai_providers.dart';
import 'package:hatucampushub/data/ai/ai_today_pulse_provider.dart';
import 'package:hatucampushub/l10n/l10n.dart';
import 'package:hatucampushub/ui/icons/icons.dart';
import 'package:hatucampushub/views/ai/ai_composer_bar.dart';
import 'package:hatucampushub/views/ai/ai_persona_memory_sheet.dart';
import 'package:prism_ui/prism_ui.dart';

/// 全屏负一屏的校园动态和 AI 专项能力。
class AiMinusOneDashboard extends ConsumerWidget {
  const AiMinusOneDashboard({
    super.key,
    required this.onOpenAiSettings,
    required this.onNavigateDeepLink,
    required this.onOpenScheduleImport,
  });

  final VoidCallback onOpenAiSettings;
  final VoidCallback onOpenScheduleImport;
  final ValueChanged<AiDeepLinkCard> onNavigateDeepLink;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final pulse = ref.watch(aiTodayPulseProvider);
    final configured = ref.watch(
      aiSettingsProvider.select((value) => value.value?.isConfigured),
    );
    final persona = ref.watch(
      aiAssistantControllerProvider.select(
        (snapshot) => snapshot.value?.selectedPersona,
      ),
    );

    final isGenerating = ref.watch(
      aiAssistantControllerProvider.select(
        (snapshot) => snapshot.value?.isGenerating ?? false,
      ),
    );

    final displayName = pulse.displayUserName.trim().isEmpty
        ? l10n.aiHubGreetingDefaultUser
        : pulse.displayUserName.trim();
    final greeting = switch (pulse.greetingKind) {
      AiGreetingKind.morning => l10n.aiHubGreetingMorning(displayName),
      AiGreetingKind.afternoon => l10n.aiHubGreetingAfternoon(displayName),
      AiGreetingKind.evening => l10n.aiHubGreetingEvening(displayName),
    };

    return Column(
      children: [
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 16,
              children: [
                _buildGreetingHeader(
                  context,
                  greeting: greeting,
                  persona: persona,
                ),
                if (configured == false) _buildUnconfiguredCard(context),
                _buildTodayPulseCard(
                  context,
                  ref,
                  pulse: pulse,
                  isGenerating: isGenerating,
                ),
                _buildCapabilitiesSection(context, ref),
              ],
            ),
          ),
        ),
        DecoratedBox(
          decoration: BoxDecoration(
            border: Border(top: Divider.createBorderSide(context)),
          ),
          child: Padding(
            padding: EdgeInsets.only(
              bottom: MediaQuery.viewInsetsOf(context).bottom,
            ),
            child: SafeArea(
              top: false,
              child: AiComposerBar(
                compact: false,
                onOpenAiSettings: onOpenAiSettings,
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildGreetingHeader(
    BuildContext context, {
    required String greeting,
    required AiPersona? persona,
  }) {
    final colorScheme = context.colorScheme;
    return Padding(
      padding: const EdgeInsets.only(top: 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 4,
        children: [
          Text(
            greeting,
            style: AppTextStyle.title3.of(context, emphasized: true),
          ),
          if (persona != null)
            Text(
              '${persona.name} · ${persona.tagline}',
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: AppTextStyle.footnote
                  .of(context)
                  .copyWith(color: colorScheme.onSurfaceVariant),
            ),
        ],
      ),
    );
  }

  Widget _buildUnconfiguredCard(BuildContext context) {
    final l10n = context.l10n;
    final colorScheme = context.colorScheme;
    return Card(
      radius: AppCorner.lg,
      onPressed: onOpenAiSettings,
      padding: const EdgeInsets.all(14),
      child: Row(
        spacing: 12,
        children: [
          GlyphIcon(AppGlyphs.warning, size: 20, color: colorScheme.error),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 4,
              children: [
                Text(
                  l10n.aiHubNoModelTitle,
                  style: AppTextStyle.subheadline.of(context, emphasized: true),
                ),
                Text(
                  l10n.aiHubNoModelDescription,
                  style: AppTextStyle.footnote
                      .of(context)
                      .copyWith(color: colorScheme.onSurfaceVariant),
                ),
                Text(
                  l10n.aiHubNoModelActionHint,
                  style: AppTextStyle.caption1
                      .of(context, emphasized: true)
                      .copyWith(color: colorScheme.primary),
                ),
              ],
            ),
          ),
          GlyphIcon(
            AppGlyphs.chevronForward,
            size: 18,
            color: colorScheme.onSurfaceVariant,
          ),
        ],
      ),
    );
  }

  Widget _buildTodayPulseCard(
    BuildContext context,
    WidgetRef ref, {
    required AiTodayPulse pulse,
    required bool isGenerating,
  }) {
    final l10n = context.l10n;
    final colorScheme = context.colorScheme;

    final courseTitle = !pulse.hasTimetable
        ? l10n.aiHubPulseNoTimetable
        : (pulse.nextCourseTitle ?? l10n.aiHubPulseNoMoreCourseToday);
    final homeworkValue = pulse.urgentHomeworkCount > 0
        ? l10n.aiHubPulseHomeworkCount(pulse.urgentHomeworkCount)
        : l10n.aiHubPulseNoUrgentHomework;
    final scheduleValue = pulse.overdueScheduleCount > 0
        ? l10n.aiHubPulseScheduleOverdue(
            pulse.todayPendingScheduleCount,
            pulse.overdueScheduleCount,
          )
        : pulse.todayPendingScheduleCount > 0
        ? l10n.aiHubPulseScheduleSummary(pulse.todayPendingScheduleCount)
        : l10n.aiHubPulseScheduleEmpty;
    final noticeValue = pulse.unreadNoticeCount > 0
        ? l10n.aiHubPulseNoticeCount(pulse.unreadNoticeCount)
        : l10n.aiHubPulseNoticeClear;

    final canTrigger = !isGenerating;

    return Card(
      radius: AppCorner.lg,
      inert: true,
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 12,
        children: [
          Row(
            spacing: 8,
            children: [
              GlyphIcon(AppGlyphs.radar, size: 18, color: colorScheme.primary),
              Expanded(
                child: Text(
                  l10n.aiHubPulseTitle,
                  style: AppTextStyle.headline.of(context, emphasized: true),
                ),
              ),
              MetaChip(label: l10n.aiHubPulseZeroTokenBadge),
            ],
          ),
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 10,
              children: [
                Expanded(
                  child: _PulseMetricTile(
                    glyph: HatuGlyphs.calendarDays,
                    label: pulse.nextCourseIsTomorrow
                        ? l10n.aiHubPulseNextCourseLabel
                        : l10n.aiHubPulseCurrentCourseLabel,
                    value: courseTitle,
                    subtitle: pulse.nextCourseSubtitle,
                    onPressed: () => onNavigateDeepLink(
                      const AiDeepLinkCard(
                        cardId: 'pulse_timetable',
                        target: AiDeepLinkTarget.timetable,
                        title: '',
                        subtitle: '',
                      ),
                    ),
                  ),
                ),
                Expanded(
                  child: _PulseMetricTile(
                    glyph: HatuGlyphs.clipboardCheck,
                    label: l10n.aiHubPulseUrgentHomeworkLabel,
                    value: homeworkValue,
                    subtitle: pulse.nearestHomeworkTitle,
                    emphasized: pulse.urgentHomeworkCount > 0,
                    onPressed: () => onNavigateDeepLink(
                      const AiDeepLinkCard(
                        cardId: 'pulse_homework',
                        target: AiDeepLinkTarget.homework,
                        title: '',
                        subtitle: '',
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 10,
              children: [
                Expanded(
                  child: _PulseMetricTile(
                    glyph: HatuGlyphs.calendarCheck,
                    label: l10n.aiHubPulseTodayScheduleLabel,
                    value: scheduleValue,
                    emphasized: pulse.overdueScheduleCount > 0,
                    onPressed: () => onNavigateDeepLink(
                      const AiDeepLinkCard(
                        cardId: 'pulse_schedule',
                        target: AiDeepLinkTarget.schedule,
                        title: '',
                        subtitle: '',
                      ),
                    ),
                  ),
                ),
                Expanded(
                  child: _PulseMetricTile(
                    glyph: HatuGlyphs.bell,
                    label: l10n.aiHubPulseNoticeLabel,
                    value: noticeValue,
                    emphasized: pulse.unreadNoticeCount > 0,
                    onPressed: () => onNavigateDeepLink(
                      const AiDeepLinkCard(
                        cardId: 'pulse_notices',
                        target: AiDeepLinkTarget.notices,
                        title: '',
                        subtitle: '',
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          FilledButton.icon(
            key: ValueKey(canTrigger),
            onPressed: canTrigger
                ? () {
                    unawaited(
                      ref
                          .read(aiAssistantControllerProvider.notifier)
                          .triggerBriefing(),
                    );
                  }
                : null,
            icon: const GlyphIcon(AppGlyphs.sparkle, size: 18),
            label: Text(l10n.aiHubGenerateBriefingButton),
          ),
          Text(
            l10n.aiHubBriefingPromptHint,
            textAlign: TextAlign.center,
            style: AppTextStyle.caption1
                .of(context)
                .copyWith(color: colorScheme.onSurfaceVariant),
          ),
        ],
      ),
    );
  }

  Widget _buildCapabilitiesSection(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    void triggerPrompt(String prompt, {required String title}) {
      unawaited(
        ref
            .read(aiAssistantControllerProvider.notifier)
            .sendMessage(
              prompt,
              openChatIfInDashboard: true,
              sessionTitleHint: title,
            ),
      );
    }

    final items = <_CapabilityItem>[
      _CapabilityItem(
        glyph: HatuGlyphs.listChecks,
        title: l10n.aiHubCapScheduleImportTitle,
        description: l10n.aiHubCapScheduleImportDesc,
        onPressed: onOpenScheduleImport,
      ),
      _CapabilityItem(
        glyph: HatuGlyphs.clipboardCheck,
        title: l10n.aiHubCapHomeworkPlanTitle,
        description: l10n.aiHubCapHomeworkPlanDesc,
        onPressed: () => triggerPrompt(
          l10n.aiHubCapHomeworkPlanPrompt,
          title: l10n.aiHubCapHomeworkPlanTitle,
        ),
      ),
      _CapabilityItem(
        glyph: HatuGlyphs.chartColumn,
        title: l10n.aiHubCapAcademicAuditTitle,
        description: l10n.aiHubCapAcademicAuditDesc,
        onPressed: () => triggerPrompt(
          l10n.aiHubCapAcademicAuditPrompt,
          title: l10n.aiHubCapAcademicAuditTitle,
        ),
      ),
      _CapabilityItem(
        glyph: HatuGlyphs.doorOpen,
        title: l10n.aiHubCapClassroomFindTitle,
        description: l10n.aiHubCapClassroomFindDesc,
        onPressed: () => triggerPrompt(
          l10n.aiHubCapClassroomFindPrompt,
          title: l10n.aiHubCapClassroomFindTitle,
        ),
      ),
      _CapabilityItem(
        glyph: HatuGlyphs.bell,
        title: l10n.aiHubCapNoticeDigestTitle,
        description: l10n.aiHubCapNoticeDigestDesc,
        onPressed: () => triggerPrompt(
          l10n.aiHubCapNoticeDigestPrompt,
          title: l10n.aiHubCapNoticeDigestTitle,
        ),
      ),
      _CapabilityItem(
        glyph: AppGlyphs.sliders,
        title: l10n.aiHubCapPersonaMemoryTitle,
        description: l10n.aiHubCapPersonaMemoryDesc,
        onPressed: () => unawaited(showAiPersonaMemorySheet(context)),
      ),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 10,
      children: [
        Text(
          l10n.aiHubSectionCapabilities,
          style: AppTextStyle.headline.of(context, emphasized: true),
        ),
        for (var i = 0; i < items.length; i += 2)
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 10,
              children: [
                Expanded(child: _CapabilityCard(item: items[i])),
                Expanded(
                  child: i + 1 < items.length
                      ? _CapabilityCard(item: items[i + 1])
                      : const SizedBox.shrink(),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

class _PulseMetricTile extends StatelessWidget {
  const _PulseMetricTile({
    required this.glyph,
    required this.label,
    required this.value,
    this.subtitle,
    this.emphasized = false,
    required this.onPressed,
  });

  final Glyph glyph;
  final String label;
  final String value;
  final String? subtitle;
  final bool emphasized;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final colorScheme = context.colorScheme;
    final sub = subtitle?.trim();
    return Card(
      radius: AppCorner.md,
      onPressed: onPressed,
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 6,
        children: [
          Row(
            spacing: 6,
            children: [
              GlyphIcon(
                glyph,
                size: 15,
                color: emphasized
                    ? colorScheme.primary
                    : colorScheme.onSurfaceVariant,
              ),
              Expanded(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTextStyle.caption1
                      .of(context)
                      .copyWith(color: colorScheme.onSurfaceVariant),
                ),
              ),
            ],
          ),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppTextStyle.subheadline
                .of(context, emphasized: true)
                .toTabular
                .copyWith(
                  color: emphasized
                      ? colorScheme.primary
                      : colorScheme.onSurface,
                ),
          ),
          if (sub != null && sub.isNotEmpty)
            Text(
              sub,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppTextStyle.caption2
                  .of(context)
                  .copyWith(color: colorScheme.onSurfaceVariant),
            ),
        ],
      ),
    );
  }
}

class _CapabilityItem {
  const _CapabilityItem({
    required this.glyph,
    required this.title,
    required this.description,
    required this.onPressed,
  });

  final Glyph glyph;
  final String title;
  final String description;
  final VoidCallback onPressed;
}

class _CapabilityCard extends StatelessWidget {
  const _CapabilityCard({required this.item});

  final _CapabilityItem item;

  @override
  Widget build(BuildContext context) {
    final colorScheme = context.colorScheme;
    return Card(
      radius: AppCorner.md,
      onPressed: item.onPressed,
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 6,
        children: [
          GlyphIcon(item.glyph, size: 20, color: colorScheme.primary),
          Text(
            item.title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppTextStyle.subheadline.of(context, emphasized: true),
          ),
          Text(
            item.description,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: AppTextStyle.caption1
                .of(context)
                .copyWith(color: colorScheme.onSurfaceVariant),
          ),
        ],
      ),
    );
  }
}
