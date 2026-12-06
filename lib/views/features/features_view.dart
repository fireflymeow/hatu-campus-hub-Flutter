// Derived from chen08209/FlClash (GPL-3.0): lib/views/tools.dart（已修改）

import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hatucampushub/app/appearance_preferences.dart';
import 'package:hatucampushub/data/ai/ai_assistant_controller.dart';
import 'package:hatucampushub/data/app/app_providers.dart';
import 'package:hatucampushub/data/dingtalk/dingtalk_provider.dart';
import 'package:hatucampushub/data/plugins/extension_executor.dart';
import 'package:hatucampushub/data/plugins/plugin_manager.dart';
import 'package:hatucampushub/data/plugins/plugin_package.dart';
import 'package:hatucampushub/l10n/l10n.dart';
import 'package:hatucampushub/ui/icons/icons.dart';
import 'package:hatucampushub/ui/lists/glyph_list_header.dart';
import 'package:hatucampushub/views/features/classroom_query_view.dart';
import 'package:hatucampushub/views/features/feature_common.dart';
import 'package:hatucampushub/views/features/templates/plugin_feature_templates.dart';
import 'package:hatucampushub/views/settings/plugins_view.dart';
import 'package:prism_ui/prism_ui.dart';

Future<void> activateFeatureNode(
  BuildContext context,
  WidgetRef ref,
  ResolvedFeatureNode node, {
  AiClassroomPrefill? classroomPrefill,
  VoidCallback? onFailure,
}) {
  Future<void> original() =>
      openHookFeatureNode(context, ref, node, classroomPrefill);
  if (!node.node.openHook) return original();
  return PluginExtensionExecutor.openTarget(
    context,
    ref,
    featureNodeHookTarget(node.suiteId, node.node.id),
    classroom: classroomPrefill,
    openOriginal: original,
    onFailure: onFailure,
  );
}

class FeaturesView extends ConsumerStatefulWidget {
  const FeaturesView({super.key, this.anchorKey});

  final Key? anchorKey;

  @override
  ConsumerState<FeaturesView> createState() => _FeaturesViewState();
}

class _FeaturesViewState extends ConsumerState<FeaturesView>
    with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      ref.read(dingTalkLauncherProvider).onResume();
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final colorScheme = context.colorScheme;
    final sections = ref.watch(activeFeatureSectionsProvider);
    final borrowPending = ref.watch(
      appStateProvider.select(
        (state) => state.value?.borrowSubmissionPending ?? false,
      ),
    );
    final card =
        ref.watch(
          appearancePreferenceProvider.select(
            (state) => state.value?.featureLayoutMode ?? FeatureLayoutMode.list,
          ),
        ) ==
        FeatureLayoutMode.card;

    final hasBorrowNode = sections.any(
      (section) => section.nodes.any(
        (resolved) =>
            resolved.node.badgeKind == 'borrowPending' &&
            resolved.suitePreferences['showBorrowBadge'] != false,
      ),
    );
    final showBorrowBanner = borrowPending && hasBorrowNode;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(key: widget.anchorKey, height: 1),
        if (sections.isEmpty)
          Center(
            child: NullStatus(
              label: l10n.featuresEmptyNoPluginLabel,
              description: l10n.featuresEmptyNoPluginDesc,
              illustration: const FeatureIllustration(AppGlyphs.tools),
              action: FilledButton(
                onPressed: () => unawaited(
                  BaseNavigator.push<void>(context, const PluginsView()),
                ),
                child: Text(l10n.pluginsGoManageAction),
              ),
            ),
          ),
        if (showBorrowBanner) ...[
          Semantics(
            liveRegion: true,
            child: Card(
              radius: AppCorner.lg,
              inert: true,
              padding: figureCardPadding,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: 10,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    spacing: 10,
                    children: [
                      Padding(
                        padding: const EdgeInsets.only(top: 1),
                        child: GlyphIcon(
                          AppGlyphs.warning,
                          size: 18,
                          color: colorScheme.warning,
                        ),
                      ),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          spacing: 2,
                          children: [
                            Text(
                              l10n.featureBorrowPendingTitle,
                              style: AppTextStyle.subheadline
                                  .of(context, emphasized: true)
                                  .copyWith(color: colorScheme.warning),
                            ),
                            Text(
                              l10n.borrowPending,
                              style: AppTextStyle.footnote
                                  .of(context)
                                  .copyWith(
                                    color: colorScheme.onSurfaceVariant,
                                  ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: FilledButton(
                      onPressed: () => unawaited(
                        BaseNavigator.push<void>(
                          context,
                          const ClassroomQueryView(
                            initialTab: ClassroomBorrowTab.records,
                          ),
                        ),
                      ),
                      child: Text(l10n.borrowViewMyRecords),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
        ],
        for (var i = 0; i < sections.length; i++)
          _section(
            context,
            l10n,
            section: sections[i],
            borrowPending: borrowPending,
            atTop: !showBorrowBanner && i == 0,
            card: card,
          ),
      ],
    );
  }

  Widget _sectionHeader(
    BuildContext context,
    ResolvedFeatureSection section, {
    required bool atTop,
  }) {
    return GlyphListHeader(
      key: ValueKey(
        'feature-section-header-${section.suiteId}-${section.section.id}',
      ),
      glyph: PluginExtensionExecutor.glyphFor(section.section.id),
      title: section.section.title,
      atTop: atTop,
    );
  }

  Widget _section(
    BuildContext context,
    AppLocalizations l10n, {
    required ResolvedFeatureSection section,
    required bool borrowPending,
    bool atTop = false,
    required bool card,
  }) {
    if (section.nodes.isEmpty) return const SizedBox.shrink();
    final header = _sectionHeader(context, section, atTop: atTop);
    if (!card) {
      return Column(
        children: [
          header,
          generateGroup([
            for (final resolved in section.nodes)
              _listEntry(context, l10n, resolved, borrowPending),
          ]),
        ],
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        header,
        _cardGrid(context, l10n, section.nodes, borrowPending),
      ],
    );
  }

  String? _badgeFor(
    AppLocalizations l10n,
    ResolvedFeatureNode resolved,
    bool borrowPending,
  ) {
    final show =
        resolved.node.badgeKind == 'borrowPending' &&
        borrowPending &&
        resolved.suitePreferences['showBorrowBadge'] != false;
    return show ? l10n.featureBorrowPendingBadge : null;
  }

  Widget _replacement(String title, Glyph glyph, VoidCallback onTap) =>
      FilledButton.icon(
        onPressed: onTap,
        icon: GlyphIcon(glyph),
        label: Text(title, maxLines: 2, overflow: TextOverflow.ellipsis),
      );

  HookAppearance? _appearance(ResolvedFeatureNode resolved) =>
      resolved.node.openHook
      ? PluginExtensionExecutor.watchAppearance(
          ref,
          featureNodeHookTarget(resolved.suiteId, resolved.node.id),
        )
      : null;

  Widget _listEntry(
    BuildContext context,
    AppLocalizations l10n,
    ResolvedFeatureNode resolved,
    bool borrowPending,
  ) {
    final colorScheme = context.colorScheme;
    final node = resolved.node;
    final visual = _appearance(resolved);
    final title = visual?.label ?? node.title;
    final glyph = PluginExtensionExecutor.glyphFor(
      visual?.iconName ?? node.glyph,
    );
    final badge = _badgeFor(l10n, resolved, borrowPending);
    final isExternal = node.template == FeatureTemplateKind.externalLink;
    final trailingGlyph = isExternal
        ? AppGlyphs.openExternal
        : AppGlyphs.chevronForward;

    void handleTap() => unawaited(activateFeatureNode(context, ref, resolved));

    if (visual?.replaceBlock == true) {
      return _replacement(title, glyph, handleTap);
    }
    final item = DecorationListItem(
      leading: GlyphIcon(glyph),
      title: Text(title),
      trailing: badge == null
          ? GlyphIcon(trailingGlyph)
          : Row(
              mainAxisSize: MainAxisSize.min,
              spacing: 6,
              children: [
                Text(
                  badge,
                  style: AppTextStyle.footnote
                      .of(context, emphasized: true)
                      .copyWith(color: colorScheme.warning),
                ),
                GlyphIcon(trailingGlyph),
              ],
            ),
      onPressed: handleTap,
    );

    if (visual == null && node.driver?.startsWith('dingtalk_') == true) {
      return Semantics(
        button: true,
        excludeSemantics: true,
        label: l10n.featureOpenInDingtalkTemplate(node.title),
        onTap: handleTap,
        child: item,
      );
    }
    return item;
  }

  /// 每行固定四列，最后一行不足四列时用占位保持左对齐、不拉伸。
  Widget _cardGrid(
    BuildContext context,
    AppLocalizations l10n,
    List<ResolvedFeatureNode> nodes,
    bool borrowPending,
  ) {
    return LayoutBuilder(
      builder: (context, constraints) {
        const columns = 4;
        final columnWidth =
            (constraints.maxWidth - (columns - 1) * infoSectionContentGap) /
            columns;
        final minimumHeight = columnWidth.clamp(80.0, 104.0);
        final rows = <Widget>[];
        for (var start = 0; start < nodes.length; start += columns) {
          final end = start + columns < nodes.length
              ? start + columns
              : nodes.length;
          rows.add(
            IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (var index = start; index < end; index++) ...[
                    if (index > start)
                      const SizedBox(width: infoSectionContentGap),
                    Expanded(
                      child: _cardEntry(
                        context,
                        l10n,
                        nodes[index],
                        borrowPending,
                        minimumHeight,
                      ),
                    ),
                  ],
                  for (var index = end; index < start + columns; index++) ...[
                    if (index > start)
                      const SizedBox(width: infoSectionContentGap),
                    const Expanded(child: SizedBox.shrink()),
                  ],
                ],
              ),
            ),
          );
          if (end < nodes.length) rows.add(const SizedBox(height: 8));
        }
        return Column(children: rows);
      },
    );
  }

  Widget _cardEntry(
    BuildContext context,
    AppLocalizations l10n,
    ResolvedFeatureNode resolved,
    bool borrowPending,
    double minimumHeight,
  ) {
    final colorScheme = context.colorScheme;
    final node = resolved.node;
    final visual = _appearance(resolved);
    final title = visual?.label ?? node.title;
    final glyph = PluginExtensionExecutor.glyphFor(
      visual?.iconName ?? node.glyph,
    );
    final badge = _badgeFor(l10n, resolved, borrowPending);

    void handleTap() => unawaited(activateFeatureNode(context, ref, resolved));

    if (visual?.replaceBlock == true) {
      return _replacement(title, glyph, handleTap);
    }
    // 仅限制最小高度，窄列长标题和大字号仍按内容撑高。
    final content = ConstrainedBox(
      constraints: BoxConstraints(minHeight: minimumHeight),
      child: Card(
        radius: AppCorner.lg,
        padding: const EdgeInsets.symmetric(
          horizontal: 4,
          vertical: infoSectionSpacing,
        ),
        onPressed: handleTap,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          mainAxisSize: MainAxisSize.min,
          spacing: infoSectionContentGap,
          children: [
            GlyphIcon(glyph),
            Text(
              title,
              maxLines: 3,
              textAlign: TextAlign.center,
              overflow: TextOverflow.ellipsis,
              style: AppTextStyle.footnote.of(context),
            ),
          ],
        ),
      ),
    );
    final marked = badge == null
        ? content
        : Stack(
            fit: StackFit.passthrough,
            children: [
              content,
              PositionedDirectional(
                top: 6,
                end: 6,
                child: Semantics(
                  container: true,
                  label: badge,
                  child: GlyphIcon(
                    AppGlyphs.warning,
                    size: footnoteGlyphSize,
                    color: colorScheme.warning,
                  ),
                ),
              ),
            ],
          );
    if (visual == null && node.driver?.startsWith('dingtalk_') == true) {
      return Semantics(
        button: true,
        excludeSemantics: true,
        label: l10n.featureOpenInDingtalkTemplate(node.title),
        onTap: handleTap,
        child: marked,
      );
    }
    return marked;
  }
}
