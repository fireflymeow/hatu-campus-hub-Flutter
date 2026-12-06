import 'dart:async';
import 'dart:convert';
import 'dart:ui' as ui;

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hatucampushub/data/core/native_bridge.dart';
import 'package:hatucampushub/data/plugins/plugin_manager.dart';
import 'package:hatucampushub/data/plugins/plugin_package.dart';
import 'package:hatucampushub/data/plugins/plugin_repo_client.dart';
import 'package:hatucampushub/l10n/l10n.dart';
import 'package:hatucampushub/ui/feedback/app_message.dart';
import 'package:hatucampushub/ui/icons/icons.dart';
import 'package:hatucampushub/ui/page/collapsing_bar_switcher.dart';
import 'package:hatucampushub/ui/page/page_scaffold.dart';
import 'package:hatucampushub/views/login/ai_schedule_import_web_view.dart';
import 'package:hatucampushub/views/settings/plugin_permission_labels.dart';
import 'package:hatucampushub/views/settings/plugin_suite_sheets.dart';
import 'package:prism_ui/prism_ui.dart';

const double _maxCollapsedPluginsSwitcherWidth = 264.0;

enum PluginCenterTab { all, timetable, features, homework }

enum _ImportSource { file, url, paste, repo }

class PluginsView extends ConsumerStatefulWidget {
  const PluginsView({super.key, this.initialTab, this.initialCategory});

  final PluginCenterTab? initialTab;
  final HatuPluginType? initialCategory;

  @override
  ConsumerState<PluginsView> createState() => _PluginsViewState();
}

class _PluginsViewState extends ConsumerState<PluginsView> {
  late PluginCenterTab _tab =
      widget.initialTab ??
      switch (widget.initialCategory) {
        HatuPluginType.academic => PluginCenterTab.timetable,
        HatuPluginType.homework => PluginCenterTab.homework,
        HatuPluginType.feature => PluginCenterTab.features,
        null => PluginCenterTab.all,
      };
  final _scrollController = ScrollController();
  final _barCollapse = CollapsingBarController();

  @override
  void dispose() {
    _barCollapse.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  void _selectTab(PluginCenterTab next) {
    if (_tab == next) return;
    setState(() => _tab = next);
    if (_scrollController.hasClients) {
      _scrollController.jumpTo(0);
    }
    _barCollapse.reset();
  }

  EdgeInsets _listPadding(BuildContext context) => context.listInsets.page(
    top: context.contentTopPadding + collapsingBarExtraTopPadding,
    bottom: 24 + context.bottomInset,
  );

  Future<void> _openImportOptions() async {
    final source = await showFormSheet<_ImportSource>(
      context: context,
      props: const SheetProps(),
      builder: (_) => const _ImportOptionsSheet(),
    );
    if (!mounted || source == null) return;

    switch (source) {
      case _ImportSource.file:
        final raw = await NativeBridge.pickPluginFile();
        if (!mounted || raw == null) return;
        await _parseAndInstall(raw);
      case _ImportSource.url:
        final suite = await showFormSheet<HatuPluginSuite>(
          context: context,
          props: const SheetProps(),
          builder: (_) => const _UrlImportSheet(),
        );
        if (!mounted || suite == null) return;
        await _confirmAndInstall(suite);
      case _ImportSource.paste:
        final raw = await showFormSheet<String>(
          context: context,
          props: const SheetProps(detents: [0.6, 0.9]),
          builder: (_) => const _PastePluginSheet(),
        );
        if (!mounted || raw == null) return;
        await _parseAndInstall(raw);
      case _ImportSource.repo:
        final suite = await showPluginRepoSheet(context);
        if (!mounted || suite == null) return;
        await _confirmAndInstall(suite);
    }
  }

  Future<void> _parseAndInstall(String rawJson) async {
    final parsed = HatuPluginSuite.parseJson(rawJson);
    if (parsed.error != null || parsed.suite == null) {
      showAppToast(
        context,
        parsed.error ?? context.l10n.pluginsParseFailed,
        level: BannerLevel.error,
      );
      return;
    }
    await _confirmAndInstall(parsed.suite!);
  }

  Future<void> _confirmAndInstall(HatuPluginSuite suite) async {
    final l10n = context.l10n;
    final applied = await confirmPluginChange(
      context,
      ref,
      title: l10n.pluginsInstallConfirmTitle,
      action: l10n.pluginsInstallConfirmAction,
      makePlan: (s) => s.planInstall(suite),
      syncHomeworkSuiteId: suite.id,
      description: (state, plan) => _InstallConfirmBody(
        suite: suite,
        installedState: state,
        existing: state.findById(suite.id),
        previousPrimary: state
            .findById(state.activeTimetableSuiteId ?? '')
            ?.name,
        stopsOnUpdate: plan.disabledSuiteIds.contains(suite.id),
      ),
    );
    if (!applied || !mounted) return;
    _selectTab(_suggestedTabForSuite(suite));
    showAppToast(
      context,
      context.l10n.pluginsInstalledToast(suite.name),
      level: BannerLevel.success,
    );
  }

  PluginCenterTab _suggestedTabForSuite(HatuPluginSuite suite) {
    if (_tab == PluginCenterTab.all) return PluginCenterTab.all;
    return switch (suite.type) {
      HatuPluginType.academic => PluginCenterTab.timetable,
      HatuPluginType.feature => PluginCenterTab.features,
      HatuPluginType.homework => PluginCenterTab.homework,
    };
  }

  Future<bool> _confirmUninstall(HatuPluginSuite suite) async {
    final l10n = context.l10n;
    final applied = await confirmPluginChange(
      context,
      ref,
      title: l10n.pluginsUninstallConfirmTitle,
      action: l10n.pluginsUninstallConfirmAction,
      destructive: true,
      makePlan: (s) => s.planUninstall(suite.id),
      description: (s, _) => Text(
        s.activeTimetableSuiteId == suite.id
            ? l10n.pluginsUninstallConfirmActiveTimetable(suite.name)
            : l10n.pluginsUninstallConfirmNormal(suite.name),
      ),
    );
    if (!applied) return false;
    if (!mounted) return true;
    showAppToast(
      context,
      context.l10n.pluginsUninstalledToast(suite.name),
      level: BannerLevel.info,
    );
    return true;
  }

  Future<void> _toggleSuite(HatuPluginSuite suite, bool enabled) async {
    if (!await confirmPluginToggle(
          context,
          ref,
          suite.name,
          enabled,
          (s) => s.planSetSuiteEnabled(suite.id, enabled),
          syncHomeworkSuiteId: suite.id,
        ) ||
        !mounted) {
      return;
    }
    final l10n = context.l10n;
    showAppToast(
      context,
      enabled
          ? l10n.pluginsSuiteEnabledToast(suite.name)
          : l10n.pluginsSuiteDisabledToast(suite.name),
      level: BannerLevel.info,
    );
  }

  Future<void> _selectTimetableSuite(HatuPluginSuite suite) async {
    if (!await confirmPluginChange(
      context,
      ref,
      makePlan: (s) => s.planSelectTimetableSuite(suite.id),
      title: context.l10n.pluginsActionSetActiveTimetable,
      description: (_, _) => Text(suite.name),
    )) {
      return;
    }
    if (!mounted) return;
    showAppToast(
      context,
      context.l10n.pluginsTimetableSelectedToast(suite.name),
      level: BannerLevel.success,
    );
  }

  Future<void> _copyJson(HatuPluginSuite suite) async {
    final text = const JsonEncoder.withIndent('  ').convert(suite.toJson());
    await Clipboard.setData(ClipboardData(text: text));
    if (!mounted) return;
    showAppToast(
      context,
      context.l10n.pluginsExportCopiedToast,
      level: BannerLevel.success,
    );
  }

  Future<void> _exportJson(HatuPluginSuite suite) async {
    final text = const JsonEncoder.withIndent('  ').convert(suite.toJson());
    final fileName = '${suite.id}-v${suite.version}.hatuplugin';
    final saved = await NativeBridge.saveTextFile(
      fileName: fileName,
      content: text,
    );
    if (!mounted || !saved) return;
    showAppToast(
      context,
      context.l10n.pluginsExportSavedToast(fileName),
      level: BannerLevel.success,
    );
  }

  List<HatuPluginSuite> _filterSuites(List<HatuPluginSuite> all) =>
      switch (_tab) {
        PluginCenterTab.all => all,
        PluginCenterTab.timetable => [
          for (final s in all)
            if (s.type == HatuPluginType.academic) s,
        ],
        PluginCenterTab.features => [
          for (final s in all)
            if (s.type == HatuPluginType.feature) s,
        ],
        PluginCenterTab.homework => [
          for (final s in all)
            if (s.type == HatuPluginType.homework) s,
        ],
      };

  String _headerForTab(AppLocalizations l10n) => switch (_tab) {
    PluginCenterTab.all => l10n.pluginsHeaderAll,
    PluginCenterTab.timetable => l10n.pluginsHeaderTimetable,
    PluginCenterTab.features => l10n.pluginsHeaderFeatures,
    PluginCenterTab.homework => l10n.pluginsHeaderHomework,
  };

  Widget _buildSuiteList(BuildContext context) {
    final l10n = context.l10n;
    final installedState =
        ref.watch(installedPluginsProvider).value ??
        const InstalledPluginsState.empty();
    final allSuites = installedState.suites;
    final filtered = _filterSuites(allSuites);

    if (allSuites.isEmpty) {
      return Padding(
        padding: EdgeInsets.only(
          top: context.contentTopPadding + collapsingBarExtraTopPadding,
          bottom: context.bottomInset,
        ),
        child: Center(
          child: IntrinsicHeight(
            child: NullStatus(
              illustration: const PluginEmptyIllustration(AppGlyphs.puzzle),
              label: l10n.pluginsEmptyTitle,
              action: FilledButton(
                onPressed: () => unawaited(_openImportOptions()),
                child: Text(l10n.pluginsImportAction),
              ),
            ),
          ),
        ),
      );
    }

    if (filtered.isEmpty) {
      return Padding(
        padding: EdgeInsets.only(
          top: context.contentTopPadding + collapsingBarExtraTopPadding,
          bottom: context.bottomInset,
        ),
        child: Center(
          child: IntrinsicHeight(
            child: NullStatus(
              illustration: const PluginEmptyIllustration(AppGlyphs.puzzle),
              label: l10n.pluginsTabEmptyTitle,
              description: l10n.pluginsTabEmptyDesc,
              action: FilledButton(
                onPressed: () => unawaited(_openImportOptions()),
                child: Text(l10n.pluginsImportAction),
              ),
            ),
          ),
        ),
      );
    }

    return PrismListView(
      controller: _scrollController,
      padding: _listPadding(context),
      gap: 10,
      itemCount: filtered.length + 2,
      itemBuilder: (context, index) {
        if (index == 0) {
          return ListHeader(title: _headerForTab(l10n), atTop: true);
        }
        if (index > filtered.length) {
          return ListFooter(text: l10n.pluginsFooterHint, last: true);
        }
        final suite = filtered[index - 1];
        return _SuiteCard(
          suite: suite,
          toggle: installedState.toggleFor(suite.id),
          isActiveTimetable: installedState.activeTimetableSuiteId == suite.id,
          showSetActiveButton:
              (_tab == PluginCenterTab.timetable ||
                  _tab == PluginCenterTab.all) &&
              suite.hasTimetable &&
              installedState.activeTimetableSuiteId != suite.id,
          onOpenDetails: () => unawaited(
            showPluginSuiteDetailSheet(
              context,
              suiteId: suite.id,
              onConfirmUninstall: _confirmUninstall,
            ),
          ),
          onToggleEnabled: (next) => unawaited(_toggleSuite(suite, next)),
          onSelectTimetable: () => unawaited(_selectTimetableSuite(suite)),
          onAiScheduleExtract: () => unawaited(
            BaseNavigator.push<bool>(
              context,
              AiScheduleImportWebView(suite: suite),
            ),
          ),
          onSelfTest: () => unawaited(showPluginSelfTestSheet(context, suite)),
          onCopyJson: () => unawaited(_copyJson(suite)),
          onExportJson: () => unawaited(_exportJson(suite)),
          onUninstall: suite.builtIn
              ? null
              : () => unawaited(_confirmUninstall(suite)),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final hasLeadingBack =
        ModalRoute.of(context)?.impliesAppBarDismissal == true;
    final leadingReserve = hasLeadingBack
        ? TonalButtonSize.bar.button + barButtonGap
        : 0.0;

    return CollapsingBarOverlay(
      controller: _barCollapse,
      trailingReservedWidth: collapsingBarTrailingWidth(
        context,
        buttonCount: 1,
        groupCount: 1,
      ),
      maxCollapsedWidth: _maxCollapsedPluginsSwitcherWidth + leadingReserve,
      switcherBuilder: (context, metrics) {
        final switcher = LiquidGlassSegmentedControl<PluginCenterTab>(
          segments: [
            (PluginCenterTab.all, l10n.pluginsTabAll),
            (PluginCenterTab.timetable, l10n.pluginsTabTimetable),
            (PluginCenterTab.features, l10n.pluginsTabFeatures),
            (PluginCenterTab.homework, l10n.pluginsTabHomework),
          ],
          value: _tab,
          compact: (metrics.width - leadingReserve) < 220,
          onChanged: _selectTab,
        );
        if (leadingReserve <= 0) {
          return switcher;
        }
        return AnimatedBuilder(
          animation: _barCollapse,
          builder: (context, child) {
            final rise = Curves.easeInOutCubic.transform(
              ((_barCollapse.value - 0.10) / 0.90).clamp(0.0, 1.0),
            );
            return Padding(
              padding: EdgeInsetsDirectional.only(
                start: ui.lerpDouble(0, leadingReserve, rise)!,
              ),
              child: child,
            );
          },
          child: switcher,
        );
      },
      child: PageScaffold(
        titleWidget: CollapsingBarTitle(
          progress: _barCollapse,
          title: l10n.pluginsTitle,
        ),
        primaryAction: IconButtonData(
          glyph: AppGlyphs.add,
          tooltip: l10n.pluginsImportAction,
          onPressed: () => unawaited(_openImportOptions()),
        ),
        body: Builder(
          builder: (context) => CollapsingBarScrollObserver(
            controller: _barCollapse,
            child: _buildSuiteList(context),
          ),
        ),
      ),
    );
  }
}

class _SuiteCard extends StatelessWidget {
  const _SuiteCard({
    required this.suite,
    required this.toggle,
    required this.isActiveTimetable,
    required this.showSetActiveButton,
    required this.onOpenDetails,
    required this.onToggleEnabled,
    required this.onSelectTimetable,
    required this.onAiScheduleExtract,
    required this.onSelfTest,
    required this.onCopyJson,
    required this.onExportJson,
    required this.onUninstall,
  });

  final HatuPluginSuite suite;
  final SuiteToggleConfig toggle;
  final bool isActiveTimetable;
  final bool showSetActiveButton;
  final VoidCallback onOpenDetails;
  final ValueChanged<bool> onToggleEnabled;
  final VoidCallback onSelectTimetable;
  final VoidCallback onAiScheduleExtract;
  final VoidCallback onSelfTest;
  final VoidCallback onCopyJson;
  final VoidCallback onExportJson;
  final VoidCallback? onUninstall;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final colorScheme = context.colorScheme;
    final tt = suite.contributes.timetable;
    final isAiSchedule = tt != null && tt.driver == 'aischedule_js';
    final isEnabled = toggle.enabled;

    final String statusLabel;
    final PluginPillTone statusTone;
    if (isActiveTimetable && isEnabled && toggle.timetableEnabled) {
      statusLabel = l10n.pluginsStatusActiveTimetable;
      statusTone = PluginPillTone.accent;
    } else if (isEnabled) {
      statusLabel = l10n.pluginsStatusEnabled;
      statusTone = PluginPillTone.success;
    } else {
      statusLabel = l10n.pluginsStatusDisabled;
      statusTone = PluginPillTone.neutral;
    }

    return Card(
      radius: AppCorner.lg,
      padding: figureCardPadding,
      inert: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 10,
        children: [
          Row(
            spacing: 10,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: 2,
                  children: [
                    Row(
                      spacing: 8,
                      children: [
                        Flexible(
                          child: Text(
                            suite.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppTextStyle.headline
                                .of(context)
                                .copyWith(color: colorScheme.onSurface),
                          ),
                        ),
                        PluginStatusPill(label: statusLabel, tone: statusTone),
                      ],
                    ),
                    Text(
                      l10n.pluginsMetaTemplate(suite.author, suite.version),
                      style: AppTextStyle.caption1
                          .of(context)
                          .copyWith(color: colorScheme.onSurfaceVariant),
                    ),
                  ],
                ),
              ),
              Switch(
                value: isEnabled,
                semanticLabel: suite.name,
                onChanged: onToggleEnabled,
              ),
            ],
          ),
          if (suite.description.isNotEmpty)
            Text(
              suite.description,
              style: AppTextStyle.footnote
                  .of(context)
                  .copyWith(color: colorScheme.onSurfaceVariant),
            ),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              if (tt != null)
                PluginTagChip(
                  label: l10n.pluginsContribTimetableChip(tt.driver),
                ),
              if (suite.hasNoticeBell)
                PluginTagChip(label: l10n.pluginsContribNoticeBellChip),
              if (suite.featureNodeCount > 0)
                PluginTagChip(
                  label: l10n.pluginsContribFeaturesChip(
                    suite.featureNodeCount,
                  ),
                ),
              if (suite.hasHomework)
                PluginTagChip(
                  label: l10n.pluginsContribHomeworkChip(
                    suite.contributes.homeworkProviders.length,
                  ),
                ),
              if (suite.hasExtensions)
                PluginTagChip(
                  label: l10n.pluginsContribExtensionsChip(
                    suite.contributes.extensions.length,
                  ),
                ),
            ],
          ),
          Row(
            spacing: 8,
            children: [
              Expanded(
                child: Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  children: [
                    if (showSetActiveButton)
                      TonalButton(
                        key: ValueKey((
                          'cardActive',
                          isEnabled && toggle.timetableEnabled,
                        )),
                        size: TonalButtonSize.compact,
                        label: l10n.pluginsActionSetActiveTimetable,
                        onPressed: (isEnabled && toggle.timetableEnabled)
                            ? onSelectTimetable
                            : null,
                      ),
                    if (isAiSchedule)
                      TonalButton(
                        size: TonalButtonSize.compact,
                        label: l10n.pluginsActionAiScheduleExtract,
                        onPressed: onAiScheduleExtract,
                      ),
                    TextButton(
                      onPressed: onOpenDetails,
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        spacing: infoSectionContentGap,
                        children: [
                          Text(l10n.pluginsActionDetails),
                          const GlyphIcon(AppGlyphs.chevronForward),
                        ],
                      ),
                    ),
                    TextButton(
                      onPressed: onSelfTest,
                      child: Text(l10n.pluginsActionSelfTest),
                    ),
                  ],
                ),
              ),
              PopupAnchor(
                targetBuilder: (open) => IconButton(
                  tooltip: l10n.uiMore,
                  onPressed: open,
                  icon: const GlyphIcon(AppGlyphs.more),
                ),
                popupBuilder: (_) => PopupMenu(
                  items: [
                    PopupMenuItem(
                      label: l10n.pluginsActionDetails,
                      glyph: AppGlyphs.info,
                      onPressed: onOpenDetails,
                    ),
                    PopupMenuItem(
                      label: l10n.pluginsActionSelfTest,
                      glyph: AppGlyphs.verified,
                      onPressed: onSelfTest,
                    ),
                    PopupMenuItem(
                      label: l10n.pluginsActionCopyJson,
                      glyph: AppGlyphs.copy,
                      onPressed: onCopyJson,
                    ),
                    PopupMenuItem(
                      label: l10n.pluginsActionExportJson,
                      glyph: AppGlyphs.export,
                      onPressed: onExportJson,
                    ),
                    if (onUninstall != null)
                      PopupMenuItem(
                        label: l10n.pluginsActionUninstall,
                        glyph: AppGlyphs.delete,
                        danger: true,
                        section: const PopupMenuSection(),
                        onPressed: onUninstall,
                      ),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _ImportOptionsSheet extends StatelessWidget {
  const _ImportOptionsSheet();

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return PageScaffold(
      title: l10n.pluginsImportSheetTitle,
      body: Builder(
        builder: (context) => ListView(
          padding: context.listInsets.page(
            top: context.contentTopPadding,
            bottom: 24 + context.bottomInset,
          ),
          children: [
            generateGroup([
              DecorationListItem(
                leading: const GlyphIcon(AppGlyphs.importFile),
                title: Text(l10n.pluginsImportFromFileTitle),
                subtitle: _ImportSubtitle(l10n.pluginsImportFromFileSubtitle),
                trailing: const GlyphIcon(AppGlyphs.chevronForward),
                onPressed: () => Navigator.of(context).pop(_ImportSource.file),
              ),
              DecorationListItem(
                leading: const GlyphIcon(AppGlyphs.link),
                title: Text(l10n.pluginsImportFromUrlTitle),
                subtitle: _ImportSubtitle(l10n.pluginsImportFromUrlSubtitle),
                trailing: const GlyphIcon(AppGlyphs.chevronForward),
                onPressed: () => Navigator.of(context).pop(_ImportSource.url),
              ),
              DecorationListItem(
                leading: const GlyphIcon(AppGlyphs.paste),
                title: Text(l10n.pluginsImportPasteTitle),
                subtitle: _ImportSubtitle(l10n.pluginsImportPasteSubtitle),
                trailing: const GlyphIcon(AppGlyphs.chevronForward),
                onPressed: () => Navigator.of(context).pop(_ImportSource.paste),
              ),
              DecorationListItem(
                leading: const GlyphIcon(AppGlyphs.cloudDownload),
                title: Text(l10n.pluginsImportRepoTitle),
                subtitle: _ImportSubtitle(l10n.pluginsImportRepoSubtitle),
                trailing: const GlyphIcon(AppGlyphs.chevronForward),
                onPressed: () => Navigator.of(context).pop(_ImportSource.repo),
              ),
            ]),
          ],
        ),
      ),
    );
  }
}

class _ImportSubtitle extends StatelessWidget {
  const _ImportSubtitle(this.text);

  final String text;
  static final _technicalWord = RegExp(
    r'\.?[A-Za-z][A-Za-z0-9_.:-]*(?: [0-9]+)?',
  );

  @override
  Widget build(BuildContext context) {
    final spans = <InlineSpan>[];
    var offset = 0;
    for (final match in _technicalWord.allMatches(text)) {
      spans.add(TextSpan(text: text.substring(offset, match.start)));
      spans.add(
        WidgetSpan(
          alignment: PlaceholderAlignment.baseline,
          baseline: TextBaseline.alphabetic,
          // 整个技术词参与换行；极窄空间下缩小整词，避免溢出或拆字。
          child: FittedBox(
            fit: BoxFit.scaleDown,
            alignment: AlignmentDirectional.centerStart,
            child: Text(match.group(0)!, softWrap: false),
          ),
        ),
      );
      offset = match.end;
    }
    spans.add(TextSpan(text: text.substring(offset)));
    return Semantics(
      label: text,
      excludeSemantics: true,
      child: Text.rich(TextSpan(children: spans)),
    );
  }
}

class _UrlImportSheet extends StatefulWidget {
  const _UrlImportSheet();

  @override
  State<_UrlImportSheet> createState() => _UrlImportSheetState();
}

class _UrlImportSheetState extends State<_UrlImportSheet> {
  final _urlController = TextEditingController();
  final _shaController = TextEditingController();
  var _downloading = false;
  String? _errorText;

  @override
  void dispose() {
    _urlController.dispose();
    _shaController.dispose();
    super.dispose();
  }

  Future<void> _download() async {
    final l10n = context.l10n;
    final url = _urlController.text.trim();
    if (!isValidHttpsUrl(url)) {
      setState(() => _errorText = l10n.pluginsUrlInvalid);
      return;
    }
    setState(() {
      _downloading = true;
      _errorText = null;
    });
    try {
      final sha = _shaController.text.trim();
      final suite = await PluginRepoClient().fetchPackageFromUrl(
        url,
        expectedSha256: sha.isEmpty ? null : sha,
      );
      if (!mounted) return;
      Navigator.of(context).pop(suite);
    } on Object catch (error) {
      if (!mounted) return;
      setState(
        () => _errorText = l10n.pluginsUrlDownloadFailed(error.toString()),
      );
    } finally {
      if (mounted) {
        setState(() => _downloading = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final colorScheme = context.colorScheme;
    final canDownload = !_downloading && _urlController.text.trim().isNotEmpty;

    return PageScaffold(
      title: l10n.pluginsUrlImportTitle,
      body: Builder(
        builder: (context) => ListView(
          padding: context.listInsets.page(
            top: context.contentTopPadding,
            bottom: 24 + context.bottomInset,
          ),
          children: [
            Text(
              l10n.pluginsUrlImportHint,
              style: AppTextStyle.footnote
                  .of(context)
                  .copyWith(color: colorScheme.onSurfaceVariant),
            ),
            const SizedBox(height: 12),
            Text(
              l10n.pluginsUrlFieldLabel,
              style: AppTextStyle.caption1
                  .of(context, emphasized: true)
                  .copyWith(color: colorScheme.onSurfaceVariant),
            ),
            const SizedBox(height: 6),
            TextField(
              controller: _urlController,
              autocorrect: false,
              enableSuggestions: false,
              keyboardType: TextInputType.url,
              decoration: InputDecoration(hintText: l10n.pluginsUrlFieldHint),
              onChanged: (_) => setState(() {}),
            ),
            const SizedBox(height: 12),
            Text(
              l10n.pluginsSha256FieldLabel,
              style: AppTextStyle.caption1
                  .of(context, emphasized: true)
                  .copyWith(color: colorScheme.onSurfaceVariant),
            ),
            const SizedBox(height: 6),
            TextField(
              controller: _shaController,
              autocorrect: false,
              enableSuggestions: false,
              decoration: InputDecoration(
                hintText: l10n.pluginsSha256FieldHint,
              ),
            ),
            if (_errorText != null) ...[
              const SizedBox(height: 10),
              Text(
                _errorText!,
                style: AppTextStyle.footnote
                    .of(context)
                    .copyWith(color: colorScheme.error),
              ),
            ],
            const SizedBox(height: 16),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              spacing: 10,
              children: [
                TextButton(
                  key: ValueKey(('urlCancel', !_downloading)),
                  onPressed: _downloading
                      ? null
                      : () => Navigator.of(context).pop(),
                  child: Text(l10n.uiCancel),
                ),
                FilledButton(
                  key: ValueKey(canDownload),
                  onPressed: canDownload ? () => unawaited(_download()) : null,
                  child: Text(
                    _downloading
                        ? l10n.pluginsUrlDownloading
                        : l10n.pluginsUrlDownloadContinue,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _PastePluginSheet extends StatefulWidget {
  const _PastePluginSheet();

  @override
  State<_PastePluginSheet> createState() => _PastePluginSheetState();
}

class _PastePluginSheetState extends State<_PastePluginSheet> {
  final _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _pasteFromClipboard() async {
    final l10n = context.l10n;
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    if (!mounted) return;
    final text = data?.text ?? '';
    if (text.trim().isEmpty) {
      showAppToast(
        context,
        l10n.pluginsClipboardEmpty,
        level: BannerLevel.warning,
      );
      return;
    }
    _controller.text = text;
    _controller.selection = TextSelection.collapsed(offset: text.length);
    setState(() {});
    showAppToast(context, l10n.pluginsClipboardPasted, level: BannerLevel.info);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final colorScheme = context.colorScheme;
    final canSubmit = _controller.text.trim().isNotEmpty;

    return PageScaffold(
      title: l10n.pluginsPasteSheetTitle,
      body: Builder(
        builder: (context) => SingleChildScrollView(
          padding: context.listInsets.page(
            top: context.contentTopPadding,
            bottom: 24 + context.bottomInset,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                l10n.pluginsPasteSheetGuide,
                style: AppTextStyle.footnote
                    .of(context)
                    .copyWith(color: colorScheme.onSurfaceVariant),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  TonalButton(
                    size: TonalButtonSize.compact,
                    glyph: AppGlyphs.paste,
                    label: l10n.pluginsPasteFromClipboard,
                    onPressed: () => unawaited(_pasteFromClipboard()),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _controller,
                minLines: 5,
                maxLines: 9,
                keyboardType: TextInputType.multiline,
                autocorrect: false,
                enableSuggestions: false,
                decoration: InputDecoration(
                  hintText: l10n.pluginsPasteFieldHint,
                ),
                onChanged: (_) => setState(() {}),
              ),
              const SizedBox(height: 16),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                spacing: 10,
                children: [
                  TextButton(
                    onPressed: () => Navigator.of(context).pop(),
                    child: Text(l10n.uiCancel),
                  ),
                  FilledButton(
                    key: ValueKey(canSubmit),
                    onPressed: canSubmit
                        ? () => Navigator.of(context).pop(_controller.text)
                        : null,
                    child: Text(l10n.pluginsParseContinue),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _InstallConfirmBody extends StatelessWidget {
  const _InstallConfirmBody({
    required this.suite,
    required this.installedState,
    required this.existing,
    required this.stopsOnUpdate,
    required this.previousPrimary,
  });

  final HatuPluginSuite suite;
  final InstalledPluginsState installedState;
  final HatuPluginSuite? existing;
  final bool stopsOnUpdate;
  final String? previousPrimary;

  String _hookTargetValue(AppLocalizations l10n, String target) {
    if (target == 'host:schedule:add') {
      return '${l10n.coreTabSchedule} · ${l10n.scheduleAddAction}';
    }
    return _hookFeatureNodeTitle(target) ?? l10n.aiHubCardPluginFeatureTag;
  }

  String? _hookFeatureNodeTitle(String target) {
    const prefix = 'plugin:';
    const marker = ':node:';
    if (!target.startsWith(prefix)) return null;
    final payload = target.substring(prefix.length);
    final splitAt = payload.indexOf(marker);
    if (splitAt <= 0) return null;
    final suiteId = payload.substring(0, splitAt);
    final nodeId = payload.substring(splitAt + marker.length);
    if (nodeId.isEmpty) return null;
    final owner = suiteId == suite.id
        ? suite
        : installedState.findById(suiteId);
    if (owner == null) return null;
    for (final section in owner.contributes.featureSections) {
      for (final node in section.nodes) {
        if (node.id == nodeId) return node.title;
      }
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final colorScheme = context.colorScheme;
    final isUpgrade = existing != null;
    final contributionLines = buildSuiteContributionLines(l10n, suite);

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 10,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          spacing: 8,
          children: [
            Expanded(
              child: Text(
                suite.name,
                style: AppTextStyle.headline
                    .of(context)
                    .copyWith(color: colorScheme.onSurface),
              ),
            ),
            PluginStatusPill(
              label: suite.type.label,
              tone: PluginPillTone.accent,
            ),
          ],
        ),
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 4,
          children: [
            _ConfirmInfoRow(
              label: l10n.pluginsInstallConfirmId,
              value: suite.id,
            ),
            _ConfirmInfoRow(
              label: l10n.pluginsInstallConfirmAuthor,
              value: suite.author,
            ),
            _ConfirmInfoRow(
              label: l10n.pluginsInstallConfirmVersion,
              value: isUpgrade
                  ? l10n.pluginsInstallConfirmUpgradeTemplate(
                      existing!.version,
                      suite.version,
                    )
                  : 'v${suite.version}',
              highlight: isUpgrade,
            ),
          ],
        ),
        if (!isUpgrade && suite.type == HatuPluginType.academic)
          Text(
            previousPrimary == null
                ? l10n.pluginsInstallAsPrimary
                : l10n.pluginsReplacePrimary(previousPrimary!, suite.name),
          ),
        if (suite.description.isNotEmpty)
          Text(
            suite.description,
            style: AppTextStyle.footnote
                .of(context)
                .copyWith(color: colorScheme.onSurface),
          ),
        if (contributionLines.isNotEmpty) ...[
          Text(
            l10n.pluginsInstallConfirmContributes,
            style: AppTextStyle.caption1
                .of(context, emphasized: true)
                .copyWith(color: colorScheme.onSurfaceVariant),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 4,
            children: [
              for (final line in contributionLines)
                Text(
                  line,
                  style: AppTextStyle.footnote
                      .of(context)
                      .copyWith(color: colorScheme.onSurface),
                ),
            ],
          ),
        ],
        for (final hook in suite.contributes.hooks) ...[
          _ConfirmInfoRow(
            label: l10n.pluginsHookTarget,
            value: _hookTargetValue(l10n, hook.target),
          ),
          if (hook.appearance case final appearance?)
            _ConfirmInfoRow(
              label: l10n.pluginsHookAppearance,
              value: [
                appearance.label,
                ?appearance.iconName,
                if (appearance.replaceBlock) l10n.pluginsHookBlock,
              ].join(' · '),
            ),
          if (hook.click case final click?)
            _ConfirmInfoRow(
              label: l10n.pluginsHookClick,
              value: [
                click.action.label,
                ?click.target,
                ?click.webUrl,
              ].join(' · '),
            ),
        ],
        if (stopsOnUpdate) Text(l10n.pluginsUpdateStopped),
        if (!isUpgrade && suite.contributes.hooks.isNotEmpty)
          Text(l10n.pluginsHookInstallStopped),
        if (suite.effectiveAllowedHosts.isNotEmpty) ...[
          Text(
            l10n.pluginsInstallConfirmHosts,
            style: AppTextStyle.caption1
                .of(context, emphasized: true)
                .copyWith(color: colorScheme.onSurfaceVariant),
          ),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final host in suite.effectiveAllowedHosts)
                PluginTagChip(label: host),
            ],
          ),
        ],
        if (suite.permissions.isNotEmpty) ...[
          Text(
            l10n.pluginsInstallConfirmPermissions,
            style: AppTextStyle.caption1
                .of(context, emphasized: true)
                .copyWith(color: colorScheme.onSurfaceVariant),
          ),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final permission in suite.permissions)
                PluginTagChip(label: pluginPermissionLabel(l10n, permission)),
            ],
          ),
        ],
      ],
    );
  }
}

class _ConfirmInfoRow extends StatelessWidget {
  const _ConfirmInfoRow({
    required this.label,
    required this.value,
    this.highlight = false,
  });

  final String label;
  final String value;
  final bool highlight;

  @override
  Widget build(BuildContext context) {
    final colorScheme = context.colorScheme;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 8,
      children: [
        SizedBox(
          width: 64,
          child: Text(
            label,
            style: AppTextStyle.caption1
                .of(context)
                .copyWith(color: colorScheme.onSurfaceVariant),
          ),
        ),
        Expanded(
          child: Text(
            value,
            style: AppTextStyle.caption1
                .of(context, emphasized: highlight)
                .copyWith(
                  color: highlight
                      ? colorScheme.primary
                      : colorScheme.onSurface,
                ),
          ),
        ),
      ],
    );
  }
}
