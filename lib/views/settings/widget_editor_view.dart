import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hatucampushub/app/brand.dart';
import 'package:hatucampushub/data/widget/android_widget_platform.dart';
import 'package:hatucampushub/data/widget/widget_models.dart';
import 'package:hatucampushub/l10n/l10n.dart';
import 'package:hatucampushub/ui/feedback/app_message.dart';
import 'package:hatucampushub/ui/icons/icons.dart';
import 'package:hatucampushub/ui/page/page_scaffold.dart';
import 'package:hatucampushub/views/settings/color_palette.dart';
import 'package:hatucampushub/views/settings/settings_list.dart';
import 'package:prism_ui/prism_ui.dart';

const List<int> _presetBackgroundColors = <int>[
  0xFFFFFFFF,
  0xFFF3F6FB,
  0xFFFFF5EB,
  0xFFEDF7F2,
  0xFFF5EEFF,
  0xFF1C1C1E,
  0xFF102A43,
  0xFF2B1B3F,
];

const List<({String key, int color})> _presetTextColors =
    <({String key, int color})>[
      (key: 'white', color: 0xFFFFFFFF),
      (key: 'dark', color: 0xFF1C1C1E),
      (key: 'warm', color: 0xFFFFF8EE),
    ];

const List<String> _previewSceneKeys = <String>[
  'in_class',
  'morning',
  'free_day',
  'night',
];

String widgetKindTitleOf(AppLocalizations l10n, WidgetKind kind) =>
    switch (kind) {
      WidgetKind.nextCourse => l10n.widgetKindNextCourseTitle,
      WidgetKind.todayHub => l10n.widgetKindTodayHubTitle,
      WidgetKind.weekGrid => l10n.widgetKindWeekGridTitle,
    };

String widgetKindSizeOf(AppLocalizations l10n, WidgetKind kind) =>
    switch (kind) {
      WidgetKind.nextCourse => l10n.widgetKindNextCourseSize,
      WidgetKind.todayHub => l10n.widgetKindTodayHubSize,
      WidgetKind.weekGrid => l10n.widgetKindWeekGridSize,
    };

String widgetKindDescOf(AppLocalizations l10n, WidgetKind kind) =>
    switch (kind) {
      WidgetKind.nextCourse => l10n.widgetKindNextCourseDesc,
      WidgetKind.todayHub => l10n.widgetKindTodayHubDesc,
      WidgetKind.weekGrid => l10n.widgetKindWeekGridDesc,
    };

String widgetArtStyleLabelOf(AppLocalizations l10n, WidgetArtStyle style) =>
    switch (style) {
      WidgetArtStyle.clay => l10n.widgetEditorArtClay,
      WidgetArtStyle.sticker => l10n.widgetEditorArtSticker,
      WidgetArtStyle.none => l10n.widgetEditorArtNone,
    };

String widgetBackgroundModeLabelOf(
  AppLocalizations l10n,
  WidgetBackgroundMode mode,
) => switch (mode) {
  WidgetBackgroundMode.theme => l10n.widgetEditorBgTheme,
  WidgetBackgroundMode.color => l10n.widgetEditorBgColor,
  WidgetBackgroundMode.image => l10n.widgetEditorBgImage,
};

String widgetShortcutLabelOf(AppLocalizations l10n, String shortcutId) {
  final parsed = WidgetShortcutId.tryFromWire(shortcutId);
  if (parsed == null) return l10n.widgetEditorShortcutEmpty;
  return switch (parsed) {
    WidgetShortcutId.classroom => l10n.widgetShortcutClassroom,
    WidgetShortcutId.ai => l10n.widgetShortcutAi,
    WidgetShortcutId.quickSchedule => l10n.widgetShortcutQuickSchedule,
    WidgetShortcutId.homework => l10n.widgetShortcutHomework,
    WidgetShortcutId.grades => l10n.widgetShortcutGrades,
    WidgetShortcutId.cultivatePlan => l10n.widgetShortcutCultivatePlan,
    WidgetShortcutId.announcement => l10n.widgetShortcutAnnouncement,
    WidgetShortcutId.library => l10n.widgetShortcutLibrary,
    WidgetShortcutId.timetable => l10n.widgetShortcutTimetable,
    WidgetShortcutId.nightCheckin => l10n.widgetShortcutNightCheckin,
  };
}

Glyph widgetShortcutGlyphOf(WidgetShortcutId id) => switch (id) {
  WidgetShortcutId.classroom => HatuGlyphs.doorOpen,
  WidgetShortcutId.ai => AppGlyphs.sparkle,
  WidgetShortcutId.quickSchedule => HatuGlyphs.calendarCheck,
  WidgetShortcutId.homework => HatuGlyphs.clipboardCheck,
  WidgetShortcutId.grades => HatuGlyphs.chartColumn,
  WidgetShortcutId.cultivatePlan => HatuGlyphs.graduationCap,
  WidgetShortcutId.announcement => HatuGlyphs.bell,
  WidgetShortcutId.library => HatuGlyphs.libraryBig,
  WidgetShortcutId.timetable => HatuGlyphs.calendarDays,
  WidgetShortcutId.nightCheckin => HatuGlyphs.mapPin,
};

/// 单个桌面小组件实例的实时所见即所得编辑页；当 `appWidgetId == null` 时以模板预览模式运行。
class WidgetEditorView extends ConsumerStatefulWidget {
  const WidgetEditorView({
    super.key,
    this.appWidgetId,
    this.initialKind,
    this.initialConfig,
    this.initialHighlightSlot,
  });

  final int? appWidgetId;
  final WidgetKind? initialKind;
  final WidgetInstanceConfig? initialConfig;
  final int? initialHighlightSlot;

  @override
  ConsumerState<WidgetEditorView> createState() => _WidgetEditorViewState();
}

class _WidgetEditorViewState extends ConsumerState<WidgetEditorView> {
  late WidgetInstanceConfig _config;
  final Map<String, Uint8List?> _artBytesCache = <String, Uint8List?>{};
  String _sceneKey = _previewSceneKeys.first;
  bool _loading = false;
  bool _saving = false;
  bool _pickingImage = false;
  bool _pinning = false;
  bool _openedInitialSlot = false;

  bool get _isInstanceMode =>
      widget.appWidgetId != null && widget.appWidgetId! > 0;

  @override
  void initState() {
    super.initState();
    _config =
        widget.initialConfig ??
        WidgetInstanceConfig(
          appWidgetId: widget.appWidgetId ?? 0,
          widgetKind: widget.initialKind ?? WidgetKind.nextCourse,
        );
    unawaited(_preloadArtStyles());
    if (_isInstanceMode && widget.initialConfig == null) {
      unawaited(_loadInstanceConfig());
    } else if (widget.initialHighlightSlot != null) {
      _scheduleInitialSlotPicker();
    }
  }

  void _scheduleInitialSlotPicker() {
    final slot = widget.initialHighlightSlot;
    if (_openedInitialSlot || slot == null || (slot != 1 && slot != 2)) return;
    _openedInitialSlot = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || _config.widgetKind != WidgetKind.todayHub) return;
      unawaited(_pickShortcutSlot(slot));
    });
  }

  Future<void> _loadInstanceConfig() async {
    final id = widget.appWidgetId;
    if (id == null || id <= 0) return;
    setState(() => _loading = true);
    try {
      final loaded = await ref.read(widgetPlatformProvider).getWidgetConfig(id);
      if (!mounted) return;
      if (loaded != null) {
        setState(() {
          _config = loaded;
          _loading = false;
        });
      } else {
        setState(() => _loading = false);
      }
      if (widget.initialHighlightSlot != null) {
        _scheduleInitialSlotPicker();
      }
    } on Object {
      if (!mounted) return;
      setState(() => _loading = false);
    }
  }

  Future<void> _preloadArtStyles() async {
    await Future.wait([
      _ensureArtBytes(WidgetArtStyle.clay, _sceneKey),
      _ensureArtBytes(WidgetArtStyle.sticker, _sceneKey),
    ]);
  }

  String _cacheKey(WidgetArtStyle style, String artKey) =>
      '${style.wireValue}:$artKey';

  Future<void> _ensureArtBytes(WidgetArtStyle style, String artKey) async {
    if (style == WidgetArtStyle.none) return;
    final key = _cacheKey(style, artKey);
    if (_artBytesCache.containsKey(key)) return;
    try {
      final bytes = await ref
          .read(widgetPlatformProvider)
          .loadArtPreviewBytes(artStyle: style, artKey: artKey);
      if (!mounted) return;
      setState(() => _artBytesCache[key] = bytes);
    } on Object {
      if (!mounted) return;
      setState(() => _artBytesCache[key] = null);
    }
  }

  Uint8List? _artBytesFor(WidgetArtStyle style, String artKey) {
    if (style == WidgetArtStyle.none) return null;
    return _artBytesCache[_cacheKey(style, artKey)];
  }

  Future<void> _save() async {
    if (!_isInstanceMode || _saving) return;
    setState(() => _saving = true);
    try {
      final saved = await ref
          .read(widgetPlatformProvider)
          .saveWidgetConfig(_config);
      if (!mounted) return;
      setState(() {
        if (saved != null) _config = saved;
        _saving = false;
      });
      showAppToast(
        context,
        context.l10n.widgetEditorSavedToast,
        level: BannerLevel.success,
      );
    } on Object {
      if (!mounted) return;
      setState(() => _saving = false);
      showAppToast(
        context,
        context.l10n.widgetEditorSaveFailedToast,
        level: BannerLevel.error,
      );
    }
  }

  Future<void> _pickBackgroundImage() async {
    final id = widget.appWidgetId;
    if (id == null || id <= 0 || _pickingImage) return;
    setState(() => _pickingImage = true);
    try {
      final updated = await ref
          .read(widgetPlatformProvider)
          .pickWidgetBackgroundImage(id);
      if (!mounted) return;
      setState(() {
        _pickingImage = false;
        if (updated != null) {
          _config = _config.copyWith(
            backgroundMode: WidgetBackgroundMode.image,
            backgroundImagePath: updated.backgroundImagePath,
            scrimAlpha: updated.scrimAlpha,
          );
        }
      });
      if (updated != null) {
        showAppToast(
          context,
          context.l10n.widgetEditorImagePickedToast,
          level: BannerLevel.success,
        );
      }
    } on Object {
      if (!mounted) return;
      setState(() => _pickingImage = false);
      showAppToast(
        context,
        context.l10n.widgetEditorImageFailedToast,
        level: BannerLevel.error,
      );
    }
  }

  Future<void> _clearBackgroundImage() async {
    final id = widget.appWidgetId;
    if (id == null || id <= 0 || _pickingImage) return;
    setState(() => _pickingImage = true);
    try {
      final updated = await ref
          .read(widgetPlatformProvider)
          .clearWidgetBackgroundImage(id);
      if (!mounted) return;
      setState(() {
        _pickingImage = false;
        _config = _config.copyWith(
          backgroundMode: updated?.backgroundMode ?? WidgetBackgroundMode.theme,
          clearBackgroundImagePath: true,
          scrimAlpha: 0.0,
        );
      });
      showAppToast(
        context,
        context.l10n.widgetEditorImageClearedToast,
        level: BannerLevel.info,
      );
    } on Object {
      if (!mounted) return;
      setState(() => _pickingImage = false);
      showAppToast(
        context,
        context.l10n.widgetEditorImageFailedToast,
        level: BannerLevel.error,
      );
    }
  }

  Future<void> _pinTemplate() async {
    if (_pinning) return;
    setState(() => _pinning = true);
    try {
      final supported = await ref
          .read(widgetPlatformProvider)
          .requestPinWidget(_config.widgetKind);
      if (!mounted) return;
      setState(() => _pinning = false);
      showAppToast(
        context,
        supported
            ? context.l10n.widgetPinRequestedToast
            : context.l10n.widgetPinUnsupportedToast,
        level: supported ? BannerLevel.success : BannerLevel.warning,
      );
    } on Object {
      if (!mounted) return;
      setState(() => _pinning = false);
      showAppToast(
        context,
        context.l10n.widgetPinFailedToast,
        level: BannerLevel.error,
      );
    }
  }

  void _resetDefaults() {
    setState(() {
      _config = WidgetInstanceConfig(
        appWidgetId: _config.appWidgetId,
        widgetKind: _config.widgetKind,
        weekOffset: _config.weekOffset,
      );
    });
    showAppToast(
      context,
      context.l10n.widgetEditorResetToast,
      level: BannerLevel.info,
    );
  }

  void _openCustomColorSheet({
    required Color initialColor,
    required ValueChanged<int> onConfirmed,
  }) {
    unawaited(
      showFormSheet<void>(
        context: context,
        props: const SheetProps(detents: [0.9]),
        builder: (_) => CustomColorSheet(
          initialColor: initialColor,
          onConfirmed: (color) {
            if (mounted) onConfirmed(color);
          },
        ),
      ),
    );
  }

  Future<void> _pickShortcutSlot(int slotIndex) async {
    final current = slotIndex == 1
        ? _config.shortcutSlot1
        : _config.shortcutSlot2;
    final picked = await showFloatingDialog<String>(
      context: context,
      child: Builder(
        builder: (dialogContext) {
          final l10n = dialogContext.l10n;
          final colorScheme = dialogContext.colorScheme;
          return AlertDialog(
            title: l10n.widgetEditorShortcutPickerTitleTemplate(slotIndex),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(dialogContext).pop(),
                child: Text(l10n.uiClose),
              ),
            ],
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 4,
              children: [
                _ShortcutOptionRow(
                  glyph: AppGlyphs.add,
                  label: l10n.widgetEditorShortcutEmpty,
                  selected: current.isEmpty,
                  onPressed: () => Navigator.of(dialogContext).pop(''),
                ),
                for (final id in WidgetShortcutId.values)
                  _ShortcutOptionRow(
                    glyph: widgetShortcutGlyphOf(id),
                    label: widgetShortcutLabelOf(l10n, id.wireValue),
                    selected: current == id.wireValue,
                    accentColor: colorScheme.primary,
                    onPressed: () =>
                        Navigator.of(dialogContext).pop(id.wireValue),
                  ),
              ],
            ),
          );
        },
      ),
    );
    if (picked == null || !mounted) return;
    setState(() {
      _config = slotIndex == 1
          ? _config.copyWith(shortcutSlot1: picked)
          : _config.copyWith(shortcutSlot2: picked);
    });
  }

  String _sceneLabelOf(AppLocalizations l10n, String key) => switch (key) {
    'morning' => l10n.widgetEditorSceneMorning,
    'free_day' => l10n.widgetEditorSceneFreeDay,
    'night' => l10n.widgetEditorSceneNight,
    _ => l10n.widgetEditorSceneInClass,
  };

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final colorScheme = context.colorScheme;
    final supportsArt = _config.widgetKind != WidgetKind.weekGrid;
    final isTodayHub = _config.widgetKind == WidgetKind.todayHub;
    final isWeekGrid = _config.widgetKind == WidgetKind.weekGrid;

    return PageScaffold(
      title: widgetKindTitleOf(l10n, _config.widgetKind),
      subtitle: _isInstanceMode
          ? '#${_config.appWidgetId}'
          : widgetKindSizeOf(l10n, _config.widgetKind),
      isLoading: _loading || _saving || _pickingImage,
      menuItems: [
        PopupMenuItem(
          label: l10n.widgetEditorResetAction,
          glyph: AppGlyphs.reset,
          onPressed: _resetDefaults,
        ),
      ],
      body: Builder(
        builder: (context) => SettingsList(
          children: [
            // 顶部：所见即所得实时预览画布
            _PreviewWallpaperStage(
              child: WidgetLivePreviewCard(
                config: _config,
                artBytes: _artBytesFor(_config.artStyle, _sceneKey),
                onShortcutSlotPressed: isTodayHub ? _pickShortcutSlot : null,
              ),
            ),
            if (!_isInstanceMode) ...[
              const SizedBox(height: infoSectionContentGap),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                child: Text(
                  l10n.widgetEditorPreviewOnlyHint,
                  style: AppTextStyle.footnote
                      .of(context)
                      .copyWith(color: colorScheme.onSurfaceVariant),
                ),
              ),
            ],
            const SizedBox(height: infoSectionSpacing),
            if (_isInstanceMode)
              FilledButton(
                key: ValueKey(!_saving),
                onPressed: _saving ? null : () => unawaited(_save()),
                child: Text(
                  _saving
                      ? l10n.widgetEditorSavingAction
                      : l10n.widgetEditorSaveAction,
                ),
              )
            else
              FilledButton(
                key: ValueKey(!_pinning),
                onPressed: _pinning ? null : () => unawaited(_pinTemplate()),
                child: Text(l10n.widgetPinToDesktopAction),
              ),

            // 情景贴图风格（2×2 与 4×2）
            if (supportsArt) ...[
              ListHeader(title: l10n.widgetEditorArtSection),
              Row(
                spacing: infoSectionContentGap,
                children: [
                  Expanded(
                    child: _ArtStyleOptionCard(
                      label: l10n.widgetEditorArtClay,
                      selected: _config.artStyle == WidgetArtStyle.clay,
                      bytes: _artBytesFor(WidgetArtStyle.clay, _sceneKey),
                      fallbackGlyph: AppGlyphs.sparkle,
                      onPressed: () {
                        setState(
                          () => _config = _config.copyWith(
                            artStyle: WidgetArtStyle.clay,
                          ),
                        );
                        unawaited(
                          _ensureArtBytes(WidgetArtStyle.clay, _sceneKey),
                        );
                      },
                    ),
                  ),
                  Expanded(
                    child: _ArtStyleOptionCard(
                      label: l10n.widgetEditorArtSticker,
                      selected: _config.artStyle == WidgetArtStyle.sticker,
                      bytes: _artBytesFor(WidgetArtStyle.sticker, _sceneKey),
                      fallbackGlyph: AppGlyphs.palette,
                      onPressed: () {
                        setState(
                          () => _config = _config.copyWith(
                            artStyle: WidgetArtStyle.sticker,
                          ),
                        );
                        unawaited(
                          _ensureArtBytes(WidgetArtStyle.sticker, _sceneKey),
                        );
                      },
                    ),
                  ),
                  Expanded(
                    child: _ArtStyleOptionCard(
                      label: l10n.widgetEditorArtNone,
                      selected: _config.artStyle == WidgetArtStyle.none,
                      bytes: null,
                      fallbackGlyph: AppGlyphs.block,
                      onPressed: () => setState(
                        () => _config = _config.copyWith(
                          artStyle: WidgetArtStyle.none,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              if (_config.artStyle != WidgetArtStyle.none) ...[
                const SizedBox(height: infoSectionContentGap),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final key in _previewSceneKeys)
                      Chip(
                        label: _sceneLabelOf(l10n, key),
                        selected: _sceneKey == key,
                        onPressed: () {
                          setState(() => _sceneKey = key);
                          unawaited(_preloadArtStyles());
                        },
                      ),
                  ],
                ),
              ],
            ],

            // 卡片背景设置
            ListHeader(title: l10n.widgetEditorBackgroundSection),
            SegmentedControl<WidgetBackgroundMode>(
              segments: [
                (WidgetBackgroundMode.theme, l10n.widgetEditorBgTheme),
                (WidgetBackgroundMode.color, l10n.widgetEditorBgColor),
                (WidgetBackgroundMode.image, l10n.widgetEditorBgImage),
              ],
              value: _config.backgroundMode,
              onChanged: (mode) => setState(
                () => _config = _config.copyWith(backgroundMode: mode),
              ),
            ),
            if (_config.backgroundMode == WidgetBackgroundMode.color) ...[
              const SizedBox(height: infoSectionContentGap),
              Card(
                radius: AppCorner.lg,
                inert: true,
                padding: figureCardPadding,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  spacing: 12,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            l10n.widgetEditorPickColorLabel,
                            style: AppTextStyle.subheadline.of(
                              context,
                              emphasized: true,
                            ),
                          ),
                        ),
                        TonalButton(
                          size: TonalButtonSize.compact,
                          label: l10n.widgetEditorCustomColorAction,
                          onPressed: () => _openCustomColorSheet(
                            initialColor: Color(_config.customBackgroundColor),
                            onConfirmed: (color) => setState(
                              () => _config = _config.copyWith(
                                backgroundMode: WidgetBackgroundMode.color,
                                customBackgroundColor: color,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                    Wrap(
                      spacing: 10,
                      runSpacing: 10,
                      children: [
                        for (final colorValue in _presetBackgroundColors)
                          _ColorDotButton(
                            color: Color(colorValue),
                            selected:
                                _config.customBackgroundColor == colorValue,
                            onPressed: () => setState(
                              () => _config = _config.copyWith(
                                backgroundMode: WidgetBackgroundMode.color,
                                customBackgroundColor: colorValue,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
            if (_config.backgroundMode == WidgetBackgroundMode.image) ...[
              const SizedBox(height: infoSectionContentGap),
              Card(
                radius: AppCorner.lg,
                inert: true,
                padding: figureCardPadding,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  spacing: 10,
                  children: [
                    Text(
                      !_isInstanceMode
                          ? l10n.widgetEditorImagePreviewOnlyHint
                          : _config.backgroundImagePath != null
                          ? l10n.widgetEditorImageSelectedHint
                          : l10n.widgetEditorImageEmptyHint,
                      style: AppTextStyle.footnote
                          .of(context)
                          .copyWith(color: colorScheme.onSurfaceVariant),
                    ),
                    if (_isInstanceMode)
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          TonalButton(
                            key: ValueKey(!_pickingImage),
                            size: TonalButtonSize.section,
                            label: _config.backgroundImagePath != null
                                ? l10n.widgetEditorReplaceImageAction
                                : l10n.widgetEditorPickImageAction,
                            onPressed: _pickingImage
                                ? null
                                : () => unawaited(_pickBackgroundImage()),
                          ),
                          if (_config.backgroundImagePath != null)
                            TextButton(
                              key: ValueKey('clear-${!_pickingImage}'),
                              onPressed: _pickingImage
                                  ? null
                                  : () => unawaited(_clearBackgroundImage()),
                              style: ButtonStyle.from(
                                foregroundColor: colorScheme.error,
                              ),
                              child: Text(l10n.widgetEditorClearImageAction),
                            ),
                        ],
                      ),
                  ],
                ),
              ),
            ],

            // 透明、遮罩、圆角、字号与文字色
            ListHeader(title: l10n.widgetEditorAppearanceSection),
            Card(
              radius: AppCorner.lg,
              inert: true,
              padding: figureCardPadding,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: 12,
                children: [
                  _LabeledSliderRow(
                    label: l10n.widgetEditorAlphaLabel,
                    valueText: l10n.widgetEditorPercentTemplate(
                      (_config.backgroundAlpha * 100).round(),
                    ),
                    value: _config.backgroundAlpha,
                    min: 0.0,
                    max: 1.0,
                    divisions: 20,
                    onChanged: (value) => setState(
                      () => _config = _config.copyWith(backgroundAlpha: value),
                    ),
                  ),
                  _LabeledSliderRow(
                    label: l10n.widgetEditorScrimLabel,
                    valueText: l10n.widgetEditorPercentTemplate(
                      (_config.scrimAlpha * 100).round(),
                    ),
                    value: _config.scrimAlpha,
                    min: 0.0,
                    max: 0.75,
                    divisions: 15,
                    onChanged: (value) => setState(
                      () => _config = _config.copyWith(scrimAlpha: value),
                    ),
                  ),
                  _LabeledSliderRow(
                    label: l10n.widgetEditorCornerLabel,
                    valueText: l10n.widgetEditorDpTemplate(
                      _config.cornerRadiusDp.round(),
                    ),
                    value: _config.cornerRadiusDp,
                    min: 8.0,
                    max: 28.0,
                    divisions: 20,
                    onChanged: (value) => setState(
                      () => _config = _config.copyWith(cornerRadiusDp: value),
                    ),
                  ),
                  _LabeledSliderRow(
                    label: l10n.widgetEditorFontScaleLabel,
                    valueText: l10n.widgetEditorPercentTemplate(
                      (_config.fontScale * 100).round(),
                    ),
                    value: _config.fontScale,
                    min: 0.85,
                    max: 1.20,
                    divisions: 7,
                    onChanged: (value) => setState(
                      () => _config = _config.copyWith(fontScale: value),
                    ),
                  ),
                  const Divider(),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          l10n.widgetEditorTextColorLabel,
                          style: AppTextStyle.subheadline.of(
                            context,
                            emphasized: true,
                          ),
                        ),
                      ),
                      TonalButton(
                        size: TonalButtonSize.compact,
                        label: l10n.widgetEditorCustomColorAction,
                        onPressed: () => _openCustomColorSheet(
                          initialColor: _config.customTextColor != null
                              ? Color(_config.customTextColor!)
                              : colorScheme.onSurface,
                          onConfirmed: (color) => setState(
                            () => _config = _config.copyWith(
                              customTextColor: color,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Chip(
                        label: l10n.widgetEditorTextColorAuto,
                        selected: _config.customTextColor == null,
                        onPressed: () => setState(
                          () => _config = _config.copyWith(
                            clearCustomTextColor: true,
                          ),
                        ),
                      ),
                      for (final preset in _presetTextColors)
                        _ColorDotButton(
                          color: Color(preset.color),
                          selected: _config.customTextColor == preset.color,
                          onPressed: () => setState(
                            () => _config = _config.copyWith(
                              customTextColor: preset.color,
                            ),
                          ),
                        ),
                      _ColorDotButton(
                        color: colorScheme.primary,
                        selected:
                            _config.customTextColor ==
                            colorScheme.primary.toARGB32(),
                        onPressed: () => setState(
                          () => _config = _config.copyWith(
                            customTextColor: colorScheme.primary.toARGB32(),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),

            // 4×2 专属：右下双快捷入口槽配置
            if (isTodayHub) ...[
              ListHeader(title: l10n.widgetEditorShortcutsSection),
              generateGroup([
                DecorationListItem(
                  leading: const GlyphIcon(AppGlyphs.addCircle),
                  title: Text(l10n.widgetEditorShortcutSlot1),
                  subtitle: Text(
                    widgetShortcutLabelOf(l10n, _config.shortcutSlot1),
                  ),
                  trailing: const GlyphIcon(AppGlyphs.chevronForward),
                  onPressed: () => unawaited(_pickShortcutSlot(1)),
                ),
                DecorationListItem(
                  leading: const GlyphIcon(AppGlyphs.addCircle),
                  title: Text(l10n.widgetEditorShortcutSlot2),
                  subtitle: Text(
                    widgetShortcutLabelOf(l10n, _config.shortcutSlot2),
                  ),
                  trailing: const GlyphIcon(AppGlyphs.chevronForward),
                  onPressed: () => unawaited(_pickShortcutSlot(2)),
                ),
              ]),
            ],

            // 4×4 专属：5 天 / 7 天周视图开关
            if (isWeekGrid) ...[
              ListHeader(title: l10n.widgetEditorGridSection),
              generateGroup([
                DecorationListItem(
                  title: Text(l10n.widgetEditorShowWeekendTitle),
                  subtitle: Text(l10n.widgetEditorShowWeekendSubtitle),
                  onPressed: () => setState(() {
                    final next = !(_config.showWeekend ?? true);
                    _config = _config.copyWith(showWeekend: next);
                  }),
                  trailing: Switch(
                    value: _config.showWeekend ?? true,
                    semanticLabel: l10n.widgetEditorShowWeekendTitle,
                    onChanged: (value) => setState(
                      () => _config = _config.copyWith(showWeekend: value),
                    ),
                  ),
                ),
              ]),
            ],
          ],
        ),
      ),
    );
  }
}

/// 所见即所得桌面小组件实时预览卡片（供编辑页与模板列表共用）。
class WidgetLivePreviewCard extends StatelessWidget {
  const WidgetLivePreviewCard({
    super.key,
    required this.config,
    this.artBytes,
    this.compact = false,
    this.onShortcutSlotPressed,
  });

  final WidgetInstanceConfig config;
  final Uint8List? artBytes;
  final bool compact;
  final ValueChanged<int>? onShortcutSlotPressed;

  bool _isDarkColor(Color c) {
    final luminance = 0.2126 * c.r + 0.7152 * c.g + 0.0722 * c.b;
    return luminance < 0.52;
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = context.colorScheme;
    final systemDark = colorScheme.brightness == Brightness.dark;
    final hasImage =
        config.backgroundMode == WidgetBackgroundMode.image &&
        config.backgroundImagePath != null &&
        config.backgroundImagePath!.isNotEmpty;
    final baseColor = switch (config.backgroundMode) {
      WidgetBackgroundMode.color => Color(config.customBackgroundColor),
      WidgetBackgroundMode.theme ||
      WidgetBackgroundMode.image => SurfaceLevel.card.colorOf(colorScheme),
    };
    final backdropDark = switch (config.backgroundMode) {
      WidgetBackgroundMode.color =>
        config.backgroundAlpha < 0.25 ? systemDark : _isDarkColor(baseColor),
      WidgetBackgroundMode.image => hasImage ? true : systemDark,
      WidgetBackgroundMode.theme => systemDark,
    };

    final primaryText = config.customTextColor != null
        ? Color(config.customTextColor!)
        : config.backgroundMode == WidgetBackgroundMode.theme
        ? colorScheme.onSurface
        : backdropDark
        ? const Color(0xFFF5F5F7)
        : const Color(0xFF1C1C1E);
    final secondaryText = config.customTextColor != null
        ? primaryText.withValues(alpha: 0.72)
        : config.backgroundMode == WidgetBackgroundMode.theme
        ? colorScheme.onSurfaceVariant
        : backdropDark
        ? const Color(0xCCECECF0)
        : const Color(0xFF6E6E73);
    final accentText = config.customTextColor != null
        ? primaryText
        : config.backgroundMode == WidgetBackgroundMode.theme
        ? colorScheme.primary
        : backdropDark
        ? const Color(0xFF64B5FF)
        : colorScheme.primary;

    final shape = AppShape.all(config.cornerRadiusDp);
    final scrimColor = (backdropDark || hasImage)
        ? const Color(0xFF000000).withValues(alpha: config.scrimAlpha)
        : const Color(0xFFFFFFFF).withValues(alpha: config.scrimAlpha);

    final imageFile = hasImage ? File(config.backgroundImagePath!) : null;
    final showFileImage = imageFile != null && imageFile.existsSync();

    final cardHeight = switch (config.widgetKind) {
      WidgetKind.nextCourse => compact ? 136.0 : 164.0,
      WidgetKind.todayHub => compact ? 188.0 : 218.0,
      WidgetKind.weekGrid => compact ? 186.0 : 244.0,
    };
    final maxWidth = config.widgetKind == WidgetKind.nextCourse
        ? (compact ? 148.0 : 176.0)
        : double.infinity;

    final content = MediaQuery(
      data: MediaQuery.of(context).copyWith(
        textScaler: TextScaler.linear(config.fontScale.clamp(0.85, 1.20)),
      ),
      child: switch (config.widgetKind) {
        WidgetKind.nextCourse => _NextCoursePreviewBody(
          primaryText: primaryText,
          secondaryText: secondaryText,
          accentText: accentText,
          artStyle: config.artStyle,
          artBytes: artBytes,
        ),
        WidgetKind.todayHub => _TodayHubPreviewBody(
          primaryText: primaryText,
          secondaryText: secondaryText,
          accentText: accentText,
          backdropDark: backdropDark,
          artStyle: config.artStyle,
          artBytes: artBytes,
          compact: compact,
          slot1: config.shortcutSlot1,
          slot2: config.shortcutSlot2,
          onSlotPressed: onShortcutSlotPressed,
        ),
        WidgetKind.weekGrid => _WeekGridPreviewBody(
          primaryText: primaryText,
          secondaryText: secondaryText,
          accentColor: colorScheme.primary,
          backdropDark: backdropDark,
          showWeekend: config.showWeekend ?? true,
        ),
      },
    );

    return Center(
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: maxWidth,
          minHeight: cardHeight,
          maxHeight: cardHeight,
        ),
        child: ClipPath.shape(
          shape: shape,
          child: DecoratedBox(
            decoration: ShapeDecoration(
              color: showFileImage
                  ? const Color(0x00000000)
                  : baseColor.withValues(alpha: config.backgroundAlpha),
              shape: shape,
            ),
            child: Stack(
              fit: StackFit.expand,
              children: [
                if (showFileImage)
                  Opacity(
                    opacity: config.backgroundAlpha.clamp(0.0, 1.0),
                    child: Image.file(
                      imageFile,
                      fit: BoxFit.cover,
                      cacheWidth: 640,
                    ),
                  ),
                if (config.scrimAlpha > 0.001) ColoredBox(color: scrimColor),
                content,
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _PreviewWallpaperStage extends StatelessWidget {
  const _PreviewWallpaperStage({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final isDark = context.colorScheme.brightness == Brightness.dark;
    return DecoratedBox(
      decoration: ShapeDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: isDark
              ? const [Color(0xFF1A2538), Color(0xFF28203E), Color(0xFF1A3138)]
              : const [Color(0xFFDCEBFF), Color(0xFFEBE4FF), Color(0xFFDDF5EE)],
        ),
        shape: AppShape.xl,
      ),
      child: Padding(padding: const EdgeInsets.all(16), child: child),
    );
  }
}

class _NextCoursePreviewBody extends StatelessWidget {
  const _NextCoursePreviewBody({
    required this.primaryText,
    required this.secondaryText,
    required this.accentText,
    required this.artStyle,
    required this.artBytes,
  });

  final Color primaryText;
  final Color secondaryText;
  final Color accentText;
  final WidgetArtStyle artStyle;
  final Uint8List? artBytes;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final colorScheme = context.colorScheme;
    return Stack(
      children: [
        if (artStyle != WidgetArtStyle.none)
          PositionedDirectional(
            end: 6,
            bottom: 4,
            child: _PreviewArtThumbnail(
              artStyle: artStyle,
              bytes: artBytes,
              size: 62,
            ),
          ),
        Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      l10n.widgetPreviewStatusUpcoming,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTextStyle.caption2
                          .of(context, emphasized: true)
                          .copyWith(color: accentText),
                    ),
                  ),
                  DecoratedBox(
                    decoration: ShapeDecoration(
                      color: colorScheme.error,
                      shape: AppShape.full,
                    ),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 1,
                      ),
                      child: Text(
                        '2',
                        style: AppTextStyle.caption2
                            .of(context, emphasized: true)
                            .copyWith(color: const Color(0xFFFFFFFF)),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                l10n.widgetPreviewSampleCourse1,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: AppTextStyle.subheadline
                    .of(context, emphasized: true)
                    .copyWith(color: primaryText),
              ),
              const SizedBox(height: 4),
              Text(
                l10n.widgetPreviewSampleCourse1Meta,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTextStyle.caption1
                    .of(context)
                    .copyWith(color: secondaryText),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _TodayHubPreviewBody extends StatelessWidget {
  const _TodayHubPreviewBody({
    required this.primaryText,
    required this.secondaryText,
    required this.accentText,
    required this.backdropDark,
    required this.artStyle,
    required this.artBytes,
    required this.compact,
    required this.slot1,
    required this.slot2,
    this.onSlotPressed,
  });

  final Color primaryText;
  final Color secondaryText;
  final Color accentText;
  final bool backdropDark;
  final WidgetArtStyle artStyle;
  final Uint8List? artBytes;
  final bool compact;
  final String slot1;
  final String slot2;
  final ValueChanged<int>? onSlotPressed;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final subjectPalette = backdropDark
        ? darkSubjectAccents
        : lightSubjectAccents;
    final subCardFill = const Color(0xFF808080)
        .withValues(alpha: backdropDark ? 0.16 : 0.09);

    return Padding(
      padding: const EdgeInsets.all(10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // 左区（55%）：课程子卡片 + 独立底部贴图行（与第 3 节课程严格分离）
          Expanded(
            flex: 55,
            child: Padding(
              padding: const EdgeInsetsDirectional.only(end: 6),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    l10n.widgetPreviewHubCoursesTitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTextStyle.caption2
                        .of(context, emphasized: true)
                        .copyWith(color: accentText),
                  ),
                  SizedBox(height: compact ? 4 : 5),
                  _HubCourseMiniCard(
                    barColor: subjectPalette[5],
                    fill: subCardFill,
                    title: l10n.widgetPreviewSampleCourse1,
                    meta: l10n.widgetPreviewSampleCourse1Meta,
                    titleColor: accentText,
                    metaColor: secondaryText,
                  ),
                  SizedBox(height: compact ? 4 : 5),
                  _HubCourseMiniCard(
                    barColor: subjectPalette[3],
                    fill: subCardFill,
                    title: l10n.widgetPreviewSampleCourse2,
                    meta: l10n.widgetPreviewSampleCourse2Meta,
                    titleColor: primaryText,
                    metaColor: secondaryText,
                  ),
                  SizedBox(height: compact ? 4 : 5),
                  _HubCourseMiniCard(
                    barColor: subjectPalette[1],
                    fill: subCardFill,
                    title: l10n.widgetPreviewSampleCourse3,
                    meta: l10n.widgetPreviewSampleCourse3Meta,
                    titleColor: primaryText,
                    metaColor: secondaryText,
                  ),
                  if (artStyle != WidgetArtStyle.none)
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.only(top: 4),
                        child: LayoutBuilder(
                          builder: (context, constraints) {
                            final maxSize = compact ? 34.0 : 46.0;
                            final size = constraints.maxHeight.clamp(
                              0.0,
                              maxSize,
                            );
                            if (size < 12) return const SizedBox.shrink();
                            return Align(
                              alignment: AlignmentDirectional.bottomEnd,
                              child: Opacity(
                                opacity: 0.92,
                                child: _PreviewArtThumbnail(
                                  artStyle: artStyle,
                                  bytes: artBytes,
                                  size: size,
                                ),
                              ),
                            );
                          },
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
          // 右区（45%）：待办/作业 + 2 个快捷槽
          Expanded(
            flex: 45,
            child: Padding(
              padding: const EdgeInsetsDirectional.only(start: 4),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    l10n.widgetPreviewHubTodosTitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTextStyle.caption2
                        .of(context, emphasized: true)
                        .copyWith(color: accentText),
                  ),
                  const SizedBox(height: 6),
                  _HubTodoMiniRow(
                    glyph: HatuGlyphs.squareCheck,
                    glyphColor: accentText,
                    title: l10n.widgetPreviewSampleTodo1,
                    meta: l10n.widgetPreviewSampleTodo1Meta,
                    titleColor: primaryText,
                    metaColor: secondaryText,
                  ),
                  const SizedBox(height: 6),
                  _HubTodoMiniRow(
                    glyph: HatuGlyphs.clipboardCheck,
                    glyphColor: const Color(0xFFD97724),
                    title: l10n.widgetPreviewSampleTodo2,
                    meta: l10n.widgetPreviewSampleTodo2Meta,
                    titleColor: primaryText,
                    metaColor: const Color(0xFFD97724),
                  ),
                  const Spacer(),
                  SizedBox(
                    height: 30,
                    child: Row(
                      spacing: 5,
                      children: [
                        Expanded(
                          child: _HubShortcutMiniPill(
                            shortcutId: slot1,
                            primaryText: primaryText,
                            secondaryText: secondaryText,
                            accentText: accentText,
                            onPressed: onSlotPressed == null
                                ? null
                                : () => onSlotPressed!(1),
                          ),
                        ),
                        Expanded(
                          child: _HubShortcutMiniPill(
                            shortcutId: slot2,
                            primaryText: primaryText,
                            secondaryText: secondaryText,
                            accentText: accentText,
                            onPressed: onSlotPressed == null
                                ? null
                                : () => onSlotPressed!(2),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _HubCourseMiniCard extends StatelessWidget {
  const _HubCourseMiniCard({
    required this.barColor,
    required this.fill,
    required this.title,
    required this.meta,
    required this.titleColor,
    required this.metaColor,
  });

  final Color barColor;
  final Color fill;
  final String title;
  final String meta;
  final Color titleColor;
  final Color metaColor;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: ShapeDecoration(color: fill, shape: AppShape.sm),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
        child: Row(
          spacing: 5,
          children: [
            SizedBox(
              width: 3,
              height: 22,
              child: DecoratedBox(
                decoration: ShapeDecoration(
                  color: barColor,
                  shape: AppShape.xs,
                ),
              ),
            ),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTextStyle.caption2
                        .of(context, emphasized: true)
                        .copyWith(color: titleColor),
                  ),
                  Text(
                    meta,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTextStyle.caption2
                        .of(context)
                        .copyWith(color: metaColor),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _HubTodoMiniRow extends StatelessWidget {
  const _HubTodoMiniRow({
    required this.glyph,
    required this.glyphColor,
    required this.title,
    required this.meta,
    required this.titleColor,
    required this.metaColor,
  });

  final Glyph glyph;
  final Color glyphColor;
  final String title;
  final String meta;
  final Color titleColor;
  final Color metaColor;

  @override
  Widget build(BuildContext context) {
    return Row(
      spacing: 5,
      children: [
        GlyphIcon(glyph, size: 13, color: glyphColor),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTextStyle.caption2
                    .of(context)
                    .copyWith(color: titleColor),
              ),
              Text(
                meta,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTextStyle.caption2
                    .of(context)
                    .copyWith(color: metaColor),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _HubShortcutMiniPill extends StatelessWidget {
  const _HubShortcutMiniPill({
    required this.shortcutId,
    required this.primaryText,
    required this.secondaryText,
    required this.accentText,
    this.onPressed,
  });

  final String shortcutId;
  final Color primaryText;
  final Color secondaryText;
  final Color accentText;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final parsed = WidgetShortcutId.tryFromWire(shortcutId);
    final isEmpty = parsed == null;
    final fill = const Color(0xFF808080)
        .withValues(alpha: isEmpty ? 0.08 : 0.14);

    final inner = Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4),
        child: isEmpty
            ? GlyphIcon(AppGlyphs.add, size: 13, color: secondaryText)
            : Row(
                mainAxisSize: MainAxisSize.min,
                spacing: 3,
                children: [
                  GlyphIcon(
                    widgetShortcutGlyphOf(parsed),
                    size: 11,
                    color: accentText,
                  ),
                  Flexible(
                    child: Text(
                      widgetShortcutLabelOf(l10n, shortcutId),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTextStyle.caption2
                          .of(context, emphasized: true)
                          .copyWith(color: primaryText),
                    ),
                  ),
                ],
              ),
      ),
    );

    if (onPressed == null) {
      return DecoratedBox(
        decoration: ShapeDecoration(color: fill, shape: AppShape.full),
        child: inner,
      );
    }
    return PressSurface(
      fill: fill,
      shape: AppShape.full,
      onPressed: onPressed,
      child: inner,
    );
  }
}

class _WeekGridPreviewBody extends StatelessWidget {
  const _WeekGridPreviewBody({
    required this.primaryText,
    required this.secondaryText,
    required this.accentColor,
    required this.backdropDark,
    required this.showWeekend,
  });

  final Color primaryText;
  final Color secondaryText;
  final Color accentColor;
  final bool backdropDark;
  final bool showWeekend;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final dayLabels = [
      l10n.widgetPreviewWeekdayMon,
      l10n.widgetPreviewWeekdayTue,
      l10n.widgetPreviewWeekdayWed,
      l10n.widgetPreviewWeekdayThu,
      l10n.widgetPreviewWeekdayFri,
      if (showWeekend) l10n.widgetPreviewWeekdaySat,
      if (showWeekend) l10n.widgetPreviewWeekdaySun,
    ];
    final subjectPalette = backdropDark
        ? darkSubjectAccents
        : lightSubjectAccents;
    final lineColor = backdropDark
        ? const Color(0x14FFFFFF)
        : const Color(0x0E000000);

    return Padding(
      padding: const EdgeInsets.all(10),
      child: Column(
        children: [
          Row(
            children: [
              GlyphIcon(AppGlyphs.chevronBack, size: 15, color: secondaryText),
              Expanded(
                child: Center(
                  child: Text(
                    l10n.widgetPreviewWeekHeaderTemplate(6),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTextStyle.footnote
                        .of(context, emphasized: true)
                        .copyWith(color: primaryText),
                  ),
                ),
              ),
              GlyphIcon(
                AppGlyphs.chevronForward,
                size: 15,
                color: secondaryText,
              ),
              const SizedBox(width: 6),
              GlyphIcon(AppGlyphs.refresh, size: 13, color: secondaryText),
            ],
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              const SizedBox(width: 16),
              for (var i = 0; i < dayLabels.length; i++)
                Expanded(
                  child: Center(
                    child: i == 1
                        ? DecoratedBox(
                            decoration: ShapeDecoration(
                              color: accentColor,
                              shape: AppShape.full,
                            ),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 6,
                                vertical: 1,
                              ),
                              child: Text(
                                dayLabels[i],
                                style: AppTextStyle.caption2
                                    .of(context, emphasized: true)
                                    .copyWith(color: const Color(0xFFFFFFFF)),
                              ),
                            ),
                          )
                        : Text(
                            dayLabels[i],
                            style: AppTextStyle.caption2
                                .of(context)
                                .copyWith(color: primaryText),
                          ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 4),
          Expanded(
            child: Column(
              spacing: 4,
              children: [
                Expanded(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    spacing: 3,
                    children: [
                      SizedBox(
                        width: 14,
                        child: Center(
                          child: Text(
                            '1',
                            style: AppTextStyle.caption2
                                .of(context)
                                .toTabular
                                .copyWith(color: secondaryText),
                          ),
                        ),
                      ),
                      Expanded(
                        child: _GridSampleBlock(
                          title: l10n.widgetPreviewSampleCourse1,
                          accent: subjectPalette[5],
                          backdropDark: backdropDark,
                        ),
                      ),
                      Expanded(child: ColoredBox(color: lineColor)),
                      Expanded(
                        child: _GridSampleBlock(
                          title: l10n.widgetPreviewSampleCourse2,
                          accent: subjectPalette[3],
                          backdropDark: backdropDark,
                        ),
                      ),
                      Expanded(child: ColoredBox(color: lineColor)),
                      Expanded(
                        child: _GridSampleBlock(
                          title: l10n.widgetPreviewSampleCourse3,
                          accent: subjectPalette[1],
                          backdropDark: backdropDark,
                        ),
                      ),
                      if (showWeekend) ...[
                        Expanded(child: ColoredBox(color: lineColor)),
                        Expanded(child: ColoredBox(color: lineColor)),
                      ],
                    ],
                  ),
                ),
                Expanded(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    spacing: 3,
                    children: [
                      SizedBox(
                        width: 14,
                        child: Center(
                          child: Text(
                            '3',
                            style: AppTextStyle.caption2
                                .of(context)
                                .toTabular
                                .copyWith(color: secondaryText),
                          ),
                        ),
                      ),
                      Expanded(child: ColoredBox(color: lineColor)),
                      Expanded(
                        child: _GridSampleBlock(
                          title: l10n.widgetPreviewSampleCourse3,
                          accent: subjectPalette[6],
                          backdropDark: backdropDark,
                        ),
                      ),
                      Expanded(child: ColoredBox(color: lineColor)),
                      Expanded(
                        child: _GridSampleBlock(
                          title: l10n.widgetPreviewSampleCourse1,
                          accent: subjectPalette[0],
                          backdropDark: backdropDark,
                        ),
                      ),
                      Expanded(child: ColoredBox(color: lineColor)),
                      if (showWeekend) ...[
                        Expanded(
                          child: _GridSampleBlock(
                            title: l10n.widgetPreviewSampleCourse2,
                            accent: subjectPalette[4],
                            backdropDark: backdropDark,
                          ),
                        ),
                        Expanded(child: ColoredBox(color: lineColor)),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _GridSampleBlock extends StatelessWidget {
  const _GridSampleBlock({
    required this.title,
    required this.accent,
    required this.backdropDark,
  });

  final String title;
  final Color accent;
  final bool backdropDark;

  @override
  Widget build(BuildContext context) {
    final fill = accent.withValues(alpha: backdropDark ? 0.28 : 0.16);
    final textColor = backdropDark
        ? Color.lerp(accent, const Color(0xFFFFFFFF), 0.45)!
        : Color.lerp(accent, const Color(0xFF000000), 0.42)!;
    return DecoratedBox(
      decoration: ShapeDecoration(color: fill, shape: AppShape.xs),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 3, vertical: 2),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 2,
          children: [
            SizedBox(
              width: 2.5,
              child: DecoratedBox(
                decoration: ShapeDecoration(color: accent, shape: AppShape.xs),
              ),
            ),
            Expanded(
              child: Text(
                title,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: AppTextStyle.caption2
                    .of(context, emphasized: true)
                    .copyWith(color: textColor),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PreviewArtThumbnail extends StatelessWidget {
  const _PreviewArtThumbnail({
    required this.artStyle,
    required this.bytes,
    required this.size,
  });

  final WidgetArtStyle artStyle;
  final Uint8List? bytes;
  final double size;

  @override
  Widget build(BuildContext context) {
    if (bytes != null && bytes!.isNotEmpty) {
      return SizedBox(
        width: size,
        height: size,
        child: Image.memory(bytes!, fit: BoxFit.contain),
      );
    }
    final colorScheme = context.colorScheme;
    return SizedBox(
      width: size,
      height: size,
      child: DecoratedBox(
        decoration: ShapeDecoration(
          color: colorScheme.primary.withValues(alpha: 0.12),
          shape: AppShape.md,
        ),
        child: Center(
          child: GlyphIcon(
            artStyle == WidgetArtStyle.sticker
                ? AppGlyphs.palette
                : AppGlyphs.sparkle,
            size: size * 0.46,
            color: colorScheme.primary,
          ),
        ),
      ),
    );
  }
}

class _ArtStyleOptionCard extends StatelessWidget {
  const _ArtStyleOptionCard({
    required this.label,
    required this.selected,
    required this.bytes,
    required this.fallbackGlyph,
    required this.onPressed,
  });

  final String label;
  final bool selected;
  final Uint8List? bytes;
  final Glyph fallbackGlyph;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final colorScheme = context.colorScheme;
    final fill = selected
        ? colorScheme.primary.withValues(alpha: 0.14)
        : SurfaceLevel.card.colorOf(colorScheme);
    return PressSurface(
      fill: fill,
      shape: AppShape.lg,
      selected: selected,
      onPressed: onPressed,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          spacing: 6,
          children: [
            SizedBox(
              width: 44,
              height: 44,
              child: bytes != null && bytes!.isNotEmpty
                  ? Image.memory(bytes!, fit: BoxFit.contain)
                  : Center(
                      child: GlyphIcon(
                        fallbackGlyph,
                        size: 22,
                        color: selected
                            ? colorScheme.primary
                            : colorScheme.onSurfaceVariant,
                      ),
                    ),
            ),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppTextStyle.footnote
                  .of(context, emphasized: selected)
                  .copyWith(
                    color: selected
                        ? colorScheme.primary
                        : colorScheme.onSurface,
                  ),
            ),
          ],
        ),
      ),
    );
  }
}

class _LabeledSliderRow extends StatelessWidget {
  const _LabeledSliderRow({
    required this.label,
    required this.valueText,
    required this.value,
    required this.min,
    required this.max,
    required this.divisions,
    required this.onChanged,
  });

  final String label;
  final String valueText;
  final double value;
  final double min;
  final double max;
  final int divisions;
  final ValueChanged<double> onChanged;

  @override
  Widget build(BuildContext context) {
    final colorScheme = context.colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 4,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(label, style: AppTextStyle.subheadline.of(context)),
            ),
            Text(
              valueText,
              style: AppTextStyle.footnote
                  .of(context, emphasized: true)
                  .toTabular
                  .copyWith(color: colorScheme.onSurfaceVariant),
            ),
          ],
        ),
        Slider(
          value: value.clamp(min, max),
          min: min,
          max: max,
          divisions: divisions,
          label: valueText,
          onChanged: onChanged,
        ),
      ],
    );
  }
}

class _ColorDotButton extends StatelessWidget {
  const _ColorDotButton({
    required this.color,
    required this.selected,
    required this.onPressed,
  });

  final Color color;
  final bool selected;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final luminance = 0.2126 * color.r + 0.7152 * color.g + 0.0722 * color.b;
    final checkColor = luminance < 0.55
        ? const Color(0xFFFFFFFF)
        : const Color(0xFF1C1C1E);
    return PressSurface(
      fill: color,
      shape: AppShape.circle,
      selected: selected,
      onPressed: onPressed,
      child: SizedBox(
        width: 34,
        height: 34,
        child: selected
            ? Center(
                child: GlyphIcon(AppGlyphs.check, size: 16, color: checkColor),
              )
            : null,
      ),
    );
  }
}

class _ShortcutOptionRow extends StatelessWidget {
  const _ShortcutOptionRow({
    required this.glyph,
    required this.label,
    required this.selected,
    this.accentColor,
    required this.onPressed,
  });

  final Glyph glyph;
  final String label;
  final bool selected;
  final Color? accentColor;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final colorScheme = context.colorScheme;
    return PressSurface(
      fill: selected
          ? colorScheme.primary.withValues(alpha: 0.12)
          : const Color(0x00000000),
      shape: AppShape.sm,
      onPressed: onPressed,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        child: Row(
          spacing: 10,
          children: [
            GlyphIcon(
              glyph,
              size: 18,
              color: selected
                  ? colorScheme.primary
                  : (accentColor ?? colorScheme.onSurfaceVariant),
            ),
            Expanded(
              child: Text(
                label,
                style: AppTextStyle.subheadline.of(
                  context,
                  emphasized: selected,
                ),
              ),
            ),
            if (selected)
              GlyphIcon(AppGlyphs.check, size: 16, color: colorScheme.primary),
          ],
        ),
      ),
    );
  }
}
