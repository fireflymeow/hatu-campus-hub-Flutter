import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hatucampushub/data/widget/android_widget_platform.dart';
import 'package:hatucampushub/data/widget/widget_models.dart';
import 'package:hatucampushub/data/widget/widget_sync_connector.dart';
import 'package:hatucampushub/l10n/l10n.dart';
import 'package:hatucampushub/ui/feedback/app_message.dart';
import 'package:hatucampushub/ui/icons/icons.dart';
import 'package:hatucampushub/ui/page/page_scaffold.dart';
import 'package:hatucampushub/views/settings/settings_list.dart';
import 'package:hatucampushub/views/settings/widget_editor_view.dart';
import 'package:prism_ui/prism_ui.dart';

/// 桌面小组件管理与样式中心：管理已添加到桌面的实例，并预览或固定三套小组件模板。
class WidgetSettingsView extends ConsumerStatefulWidget {
  const WidgetSettingsView({super.key});

  @override
  ConsumerState<WidgetSettingsView> createState() => _WidgetSettingsViewState();
}

class _WidgetSettingsViewState extends ConsumerState<WidgetSettingsView>
    with WidgetsBindingObserver {
  List<WidgetInstanceConfig> _instances = const [];
  Uint8List? _defaultClayBytes;
  bool _loading = true;
  bool _loadFailed = false;
  bool _syncing = false;
  WidgetKind? _pinningKind;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    unawaited(_loadInstances());
    unawaited(_loadPreviewArt());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      unawaited(_loadInstances());
    }
  }

  Future<void> _loadInstances() async {
    setState(() {
      _loading = true;
      _loadFailed = false;
    });
    try {
      final list = await ref.read(widgetPlatformProvider).listWidgetInstances();
      if (!mounted) return;
      setState(() {
        _instances = list;
        _loading = false;
      });
    } on Object {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _loadFailed = true;
      });
    }
  }

  Future<void> _loadPreviewArt() async {
    try {
      final bytes = await ref
          .read(widgetPlatformProvider)
          .loadArtPreviewBytes(
            artStyle: WidgetArtStyle.clay,
            artKey: 'in_class',
          );
      if (!mounted) return;
      setState(() => _defaultClayBytes = bytes);
    } on Object {
      // 忽略非 Android 端无预览图字节的情况。
    }
  }

  Future<void> _syncNow() async {
    if (_syncing) return;
    setState(() => _syncing = true);
    try {
      await handleWidgetRefreshRequested(
        ProviderScope.containerOf(context, listen: false),
      );
      if (!mounted) return;
      setState(() => _syncing = false);
      showAppToast(
        context,
        context.l10n.widgetSettingsSyncedToast,
        level: BannerLevel.success,
      );
    } on Object {
      if (!mounted) return;
      setState(() => _syncing = false);
      showAppToast(
        context,
        context.l10n.widgetSettingsSyncFailedToast,
        level: BannerLevel.error,
      );
    }
  }

  Future<void> _pinWidget(WidgetKind kind) async {
    if (_pinningKind != null) return;
    setState(() => _pinningKind = kind);
    try {
      final supported = await ref
          .read(widgetPlatformProvider)
          .requestPinWidget(kind);
      if (!mounted) return;
      setState(() => _pinningKind = null);
      showAppToast(
        context,
        supported
            ? context.l10n.widgetPinRequestedToast
            : context.l10n.widgetPinUnsupportedToast,
        level: supported ? BannerLevel.success : BannerLevel.warning,
      );
    } on Object {
      if (!mounted) return;
      setState(() => _pinningKind = null);
      showAppToast(
        context,
        context.l10n.widgetPinFailedToast,
        level: BannerLevel.error,
      );
    }
  }

  Future<void> _openInstanceEditor(WidgetInstanceConfig instance) async {
    await BaseNavigator.push<void>(
      context,
      WidgetEditorView(
        appWidgetId: instance.appWidgetId,
        initialKind: instance.widgetKind,
        initialConfig: instance,
      ),
    );
    if (mounted) {
      unawaited(_loadInstances());
    }
  }

  Future<void> _openTemplatePreview(WidgetKind kind) async {
    final existing = _instances
        .where((item) => item.widgetKind == kind)
        .firstOrNull;
    if (existing != null) {
      await _openInstanceEditor(existing);
      return;
    }
    await BaseNavigator.push<void>(
      context,
      WidgetEditorView(initialKind: kind),
    );
    if (mounted) {
      unawaited(_loadInstances());
    }
  }

  Glyph _glyphForKind(WidgetKind kind) => switch (kind) {
    WidgetKind.nextCourse => AppGlyphs.clock,
    WidgetKind.todayHub => AppGlyphs.dashboard,
    WidgetKind.weekGrid => HatuGlyphs.calendarDays,
  };

  String _instanceSubtitle(AppLocalizations l10n, WidgetInstanceConfig item) {
    final bg = widgetBackgroundModeLabelOf(l10n, item.backgroundMode);
    if (item.widgetKind == WidgetKind.weekGrid) {
      final days = switch (item.showWeekend) {
        true => l10n.widgetEditorDaysSeven,
        false => l10n.widgetEditorDaysFive,
        null => l10n.widgetEditorDaysAuto,
      };
      return l10n.widgetInstanceGridMetaTemplate(days, bg);
    }
    final art = widgetArtStyleLabelOf(l10n, item.artStyle);
    return l10n.widgetInstanceMetaTemplate(art, bg);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final colorScheme = context.colorScheme;

    return PageScaffold(
      title: l10n.widgetSettingsTitle,
      isLoading: _loading || _syncing,
      iconActions: [
        IconButtonData(
          glyph: AppGlyphs.sync,
          tooltip: l10n.widgetSettingsSyncNowAction,
          onPressed: _syncing ? null : () => unawaited(_syncNow()),
        ),
        IconButtonData(
          glyph: AppGlyphs.refresh,
          tooltip: l10n.widgetSettingsRefreshAction,
          onPressed: _loading ? null : () => unawaited(_loadInstances()),
        ),
      ],
      body: Builder(
        builder: (context) => SettingsList(
          children: [
            ListHeader(title: l10n.widgetSettingsActiveSection, atTop: true),
            if (_loadFailed)
              Semantics(
                liveRegion: true,
                child: Card(
                  radius: AppCorner.lg,
                  inert: true,
                  padding: figureCardPadding,
                  child: Row(
                    spacing: 12,
                    children: [
                      GlyphIcon(
                        AppGlyphs.warning,
                        size: 20,
                        color: colorScheme.error,
                      ),
                      Expanded(
                        child: Text(
                          l10n.widgetSettingsLoadFailed,
                          style: AppTextStyle.subheadline.of(context),
                        ),
                      ),
                      TonalButton(
                        size: TonalButtonSize.compact,
                        label: l10n.widgetSettingsRetryAction,
                        onPressed: () => unawaited(_loadInstances()),
                      ),
                    ],
                  ),
                ),
              )
            else if (_instances.isEmpty && !_loading)
              Card(
                radius: AppCorner.lg,
                inert: true,
                padding: figureCardPadding,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: 4,
                  children: [
                    Text(
                      l10n.widgetSettingsActiveEmptyTitle,
                      style: AppTextStyle.subheadline.of(
                        context,
                        emphasized: true,
                      ),
                    ),
                    Text(
                      l10n.widgetSettingsActiveEmptyDesc,
                      style: AppTextStyle.footnote
                          .of(context)
                          .copyWith(color: colorScheme.onSurfaceVariant),
                    ),
                  ],
                ),
              )
            else if (_instances.isNotEmpty)
              generateGroup([
                for (final item in _instances)
                  DecorationListItem(
                    leading: GlyphIcon(_glyphForKind(item.widgetKind)),
                    title: Text(
                      l10n.widgetInstanceTitleTemplate(
                        widgetKindTitleOf(l10n, item.widgetKind),
                        item.appWidgetId,
                      ),
                    ),
                    subtitle: Text(_instanceSubtitle(l10n, item)),
                    trailing: const GlyphIcon(AppGlyphs.chevronForward),
                    onPressed: () => unawaited(_openInstanceEditor(item)),
                  ),
              ]),
            ListHeader(title: l10n.widgetSettingsTemplatesSection),
            for (var i = 0; i < WidgetKind.values.length; i++) ...[
              if (i > 0) const SizedBox(height: infoSectionContentGap),
              _WidgetTemplateCard(
                kind: WidgetKind.values[i],
                glyph: _glyphForKind(WidgetKind.values[i]),
                artBytes: _defaultClayBytes,
                pinning: _pinningKind == WidgetKind.values[i],
                onPreview: () =>
                    unawaited(_openTemplatePreview(WidgetKind.values[i])),
                onPin: () => unawaited(_pinWidget(WidgetKind.values[i])),
              ),
            ],
            ListFooter(text: l10n.widgetSettingsFooterHint, last: true),
          ],
        ),
      ),
    );
  }
}

class _WidgetTemplateCard extends StatelessWidget {
  const _WidgetTemplateCard({
    required this.kind,
    required this.glyph,
    required this.artBytes,
    required this.pinning,
    required this.onPreview,
    required this.onPin,
  });

  final WidgetKind kind;
  final Glyph glyph;
  final Uint8List? artBytes;
  final bool pinning;
  final VoidCallback onPreview;
  final VoidCallback onPin;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final colorScheme = context.colorScheme;
    final sampleConfig = WidgetInstanceConfig(
      appWidgetId: 0,
      widgetKind: kind,
      shortcutSlot1: kind == WidgetKind.todayHub ? 'classroom' : '',
    );

    return Card(
      radius: AppCorner.lg,
      inert: true,
      padding: figureCardPadding,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 12,
        children: [
          Row(
            spacing: 10,
            children: [
              GlyphIcon(glyph, size: 20, color: colorScheme.primary),
              Expanded(
                child: Text(
                  widgetKindTitleOf(l10n, kind),
                  style: AppTextStyle.subheadline.of(context, emphasized: true),
                ),
              ),
              DecoratedBox(
                decoration: ShapeDecoration(
                  color: SurfaceLevel.inset.colorOf(colorScheme),
                  shape: AppShape.full,
                ),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 3,
                  ),
                  child: Text(
                    widgetKindSizeOf(l10n, kind),
                    style: AppTextStyle.caption1
                        .of(context, emphasized: true)
                        .toTabular
                        .copyWith(color: colorScheme.onSurfaceVariant),
                  ),
                ),
              ),
            ],
          ),
          Text(
            widgetKindDescOf(l10n, kind),
            style: AppTextStyle.footnote
                .of(context)
                .copyWith(color: colorScheme.onSurfaceVariant),
          ),
          DecoratedBox(
            decoration: ShapeDecoration(
              color: SurfaceLevel.block.colorOf(colorScheme),
              shape: AppShape.md,
            ),
            child: Padding(
              padding: const EdgeInsets.all(10),
              child: WidgetLivePreviewCard(
                config: sampleConfig,
                artBytes: artBytes,
                compact: true,
              ),
            ),
          ),
          Row(
            spacing: 8,
            children: [
              Expanded(
                child: TonalButton(
                  size: TonalButtonSize.section,
                  label: l10n.widgetTemplatePreviewAction,
                  onPressed: onPreview,
                ),
              ),
              Expanded(
                child: FilledButton(
                  key: ValueKey('pin-${kind.wireValue}-${!pinning}'),
                  onPressed: pinning ? null : onPin,
                  child: Text(l10n.widgetPinToDesktopAction),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
