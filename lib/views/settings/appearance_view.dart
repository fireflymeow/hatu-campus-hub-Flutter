// Derived from chen08209/FlClash (GPL-3.0): lib/views/theme.dart、lib/views/font_family.dart、lib/ui/list_item.dart（已修改）

import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hatucampushub/app/appearance_preferences.dart';
import 'package:hatucampushub/app/brand.dart';
import 'package:hatucampushub/data/core/native_bridge.dart';
import 'package:hatucampushub/l10n/l10n.dart';
import 'package:hatucampushub/ui/feedback/app_message.dart';
import 'package:hatucampushub/ui/icons/icons.dart';
import 'package:hatucampushub/ui/page/page_scaffold.dart';
import 'package:hatucampushub/views/settings/color_palette.dart';
import 'package:hatucampushub/views/settings/settings_list.dart';
import 'package:hatucampushub/views/settings/timetable_animation_preview.dart';
import 'package:prism_ui/prism_ui.dart';

class AppearanceView extends ConsumerStatefulWidget {
  const AppearanceView({super.key});

  @override
  ConsumerState<AppearanceView> createState() => _AppearanceViewState();
}

class _AppearanceViewState extends ConsumerState<AppearanceView> {
  var _saveFailed = false;

  Future<void> _save(
    AppearanceSettings Function(AppearanceSettings) change,
  ) async {
    if (_saveFailed) setState(() => _saveFailed = false);
    try {
      await ref
          .read(appearancePreferenceProvider.notifier)
          .updateSettings(change);
    } on Object {
      if (mounted) setState(() => _saveFailed = true);
    }
  }

  bool _isDefaultThemeColor(AppearanceSettings settings) =>
      settings.primaryColorValue == null &&
      listEquals(settings.primaryColors, defaultPrimaryColorValues) &&
      settings.style == brandColorStyle;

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
            if (mounted) {
              onConfirmed(color);
            }
          },
        ),
      ),
    );
  }

  void _handleAddColor(AppearanceSettings settings) {
    _openCustomColorSheet(
      initialColor: settings.effectiveSeedColor,
      onConfirmed: (color) => unawaited(
        _save(
          (current) => current.copyWith(
            primaryColors: current.primaryColors.contains(color)
                ? current.primaryColors
                : List<int>.unmodifiable([...current.primaryColors, color]),
            primaryColorValue: color,
          ),
        ),
      ),
    );
  }

  void _handleEditColor(int color) {
    _openCustomColorSheet(
      initialColor: Color(color),
      onConfirmed: (edited) => unawaited(
        _save((current) {
          final index = current.primaryColors.indexOf(color);
          if (edited == color || index == -1) return current;
          final nextColors = List<int>.from(current.primaryColors);
          if (nextColors.contains(edited)) {
            nextColors.removeAt(index);
          } else {
            nextColors[index] = edited;
          }
          return current.copyWith(
            primaryColors: List<int>.unmodifiable(nextColors),
            primaryColorValue: current.primaryColorValue == color
                ? edited
                : current.primaryColorValue,
          );
        }),
      ),
    );
  }

  Future<void> _handleDeleteColor(int color) async {
    final confirmed = await showFloatingDialog<bool>(
      context: context,
      child: Builder(
        builder: (dialogContext) => AlertDialog(
          title: dialogContext.l10n.appearanceDeleteColorTitle,
          destructive: true,
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: Text(dialogContext.l10n.uiCancel),
            ),
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(true),
              style: ButtonStyle.from(
                foregroundColor: dialogContext.colorScheme.error,
              ),
              child: Text(dialogContext.l10n.appearanceDeleteColorAction),
            ),
          ],
          child: Text(
            dialogContext.l10n.appearanceDeleteColorBodyTemplate(
              Color(color).hex,
            ),
          ),
        ),
      ),
    );
    if (confirmed != true || !mounted) return;
    await _save((current) {
      final nextColors = List<int>.from(current.primaryColors)..remove(color);
      final removingSelected = current.primaryColorValue == color;
      return current.copyWith(
        primaryColors: List<int>.unmodifiable(nextColors),
        clearPrimaryColor: removingSelected,
      );
    });
  }

  Future<void> _handleResetColors() async {
    final confirmed = await showFloatingDialog<bool>(
      context: context,
      child: Builder(
        builder: (dialogContext) => AlertDialog(
          title: dialogContext.l10n.appearanceResetColorsTitle,
          destructive: true,
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: Text(dialogContext.l10n.uiCancel),
            ),
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(true),
              style: ButtonStyle.from(
                foregroundColor: dialogContext.colorScheme.error,
              ),
              child: Text(dialogContext.l10n.uiReset),
            ),
          ],
          child: Text(dialogContext.l10n.appearanceResetColorsBody),
        ),
      ),
    );
    if (confirmed != true || !mounted) return;
    await _save(
      (current) => current.copyWith(
        clearPrimaryColor: true,
        primaryColors: defaultPrimaryColorValues,
        style: brandColorStyle,
      ),
    );
  }

  Future<void> _openFontPicker() async {
    await showFormSheet<void>(
      context: context,
      props: const SheetProps(detents: [0.78, 0.92]),
      builder: (_) => _InstalledFontPickerSheet(onSave: _save),
    );
  }

  Future<void> _pickTimetableAnimation<T extends Enum>({
    required String title,
    required T current,
    required List<({T value, String name, String description})> options,
    required ValueChanged<T> onSelected,
  }) async {
    final picked = await showFloatingDialog<T>(
      context: context,
      child: Builder(
        builder: (context) => AlertDialog(
          title: title,
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text(context.l10n.uiClose),
            ),
          ],
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 4,
            children: [
              for (final item in options)
                PressSurface(
                  fill: item.value == current
                      ? context.colorScheme.primary.withValues(alpha: 0.12)
                      : const Color(0x00000000),
                  shape: AppShape.all(AppCorner.sm),
                  onPressed: () => Navigator.pop(context, item.value),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 8,
                    ),
                    child: Row(
                      spacing: 10,
                      children: [
                        ExcludeSemantics(
                          child: TimetableAnimationPreview(
                            animationKey: item.value.name,
                            size: 54,
                          ),
                        ),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            spacing: 2,
                            children: [
                              Text(
                                item.name,
                                style: AppTextStyle.subheadline.of(
                                  context,
                                  emphasized: item.value == current,
                                ),
                              ),
                              Text(
                                item.description,
                                style: AppTextStyle.caption1
                                    .of(context)
                                    .copyWith(
                                      color:
                                          context.colorScheme.onSurfaceVariant,
                                    ),
                              ),
                            ],
                          ),
                        ),
                        if (item.value == current) const SelectionCheck(),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
    if (picked != null && picked != current && mounted) {
      onSelected(picked);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final preferences = ref.watch(appearancePreferenceProvider);
    final settings = preferences.value;
    return PageScaffold(
      title: l10n.settingsAppearanceTitle,
      body: settings == null
          ? preferences.isLoading
                ? const Center(child: ActivityIndicator())
                : SettingsList(
                    children: [
                      Text(l10n.settingsAppearanceLoadFailed),
                      TextButton(
                        onPressed: () =>
                            ref.invalidate(appearancePreferenceProvider),
                        child: Text(l10n.settingsAppearanceRetry),
                      ),
                    ],
                  )
          : SettingsList(
              children: [
                _SectionHeader(
                  glyph: AppGlyphs.sun,
                  title: l10n.settingsAppearanceMode,
                  atTop: true,
                ),
                generateGroup([
                  _OptionThumbRow(
                    thumb: const _ThemeModeThumb(mode: ThemeMode.system),
                    title: l10n.settingsAppearanceSystem,
                    selected: settings.mode == ThemeMode.system,
                    onPressed: () => _save(
                      (current) => current.copyWith(mode: ThemeMode.system),
                    ),
                  ),
                  _OptionThumbRow(
                    thumb: const _ThemeModeThumb(mode: ThemeMode.light),
                    title: l10n.settingsAppearanceLight,
                    selected: settings.mode == ThemeMode.light,
                    onPressed: () => _save(
                      (current) => current.copyWith(mode: ThemeMode.light),
                    ),
                  ),
                  _OptionThumbRow(
                    thumb: const _ThemeModeThumb(mode: ThemeMode.dark),
                    title: l10n.settingsAppearanceDark,
                    selected: settings.mode == ThemeMode.dark,
                    onPressed: () => _save(
                      (current) => current.copyWith(mode: ThemeMode.dark),
                    ),
                  ),
                ]),
                _SectionHeader(
                  glyph: AppGlyphs.pureBlack,
                  title: l10n.settingsAppearancePureBlack,
                ),
                generateGroup([
                  _OptionThumbRow(
                    thumb: const _PureBlackThumb(pureBlack: false),
                    title: l10n.settingsAppearancePureBlackStandard,
                    selected: !settings.pureBlack,
                    onPressed: () =>
                        _save((current) => current.copyWith(pureBlack: false)),
                  ),
                  _OptionThumbRow(
                    thumb: const _PureBlackThumb(pureBlack: true),
                    title: l10n.settingsAppearancePureBlackOn,
                    selected: settings.pureBlack,
                    onPressed: () =>
                        _save((current) => current.copyWith(pureBlack: true)),
                  ),
                ]),
                _SectionHeader(
                  glyph: AppGlyphs.palette,
                  title: l10n.settingsAppearanceSeed,
                  trailing: _isDefaultThemeColor(settings)
                      ? null
                      : _ResetButton(
                          onPressed: () => unawaited(_handleResetColors()),
                        ),
                ),
                ThemeColorSwatches(
                  colors: [null, ...settings.primaryColors],
                  selected: settings.primaryColorValue,
                  defaultColor: brandSeedColor,
                  onSelect: (color) => unawaited(
                    _save(
                      (current) => color == null
                          ? current.copyWith(clearPrimaryColor: true)
                          : current.copyWith(primaryColorValue: color),
                    ),
                  ),
                  onEdit: _handleEditColor,
                  onDelete: (color) => unawaited(_handleDeleteColor(color)),
                  onAdd: () => _handleAddColor(settings),
                ),
                const SizedBox(height: 8),
                generateGroup([
                  _ChoiceRow<ColorStyle>(
                    title: l10n.settingsAppearanceStyle,
                    value: settings.style,
                    options: {
                      ColorStyle.vivid: l10n.settingsAppearanceVivid,
                      ColorStyle.tinted: l10n.settingsAppearanceTinted,
                      ColorStyle.soft: l10n.settingsAppearanceSoft,
                      ColorStyle.monochrome: l10n.settingsAppearanceMonochrome,
                    },
                    onSelect: (style) =>
                        _save((current) => current.copyWith(style: style)),
                  ),
                ]),
                _SectionHeader(
                  glyph: AppGlyphs.dashboard,
                  title: l10n.settingsAppearanceNavBarSection,
                ),
                generateGroup([
                  _OptionThumbRow(
                    thumb: const _NavBarStyleThumb(
                      style: NavigationBarStyle.floating,
                    ),
                    title: l10n.settingsAppearanceNavBarFloating,
                    selected:
                        settings.navigationBarStyle ==
                        NavigationBarStyle.floating,
                    onPressed: () => _save(
                      (current) => current.copyWith(
                        navigationBarStyle: NavigationBarStyle.floating,
                      ),
                    ),
                  ),
                  _OptionThumbRow(
                    thumb: const _NavBarStyleThumb(
                      style: NavigationBarStyle.docked,
                    ),
                    title: l10n.settingsAppearanceNavBarDocked,
                    selected:
                        settings.navigationBarStyle ==
                        NavigationBarStyle.docked,
                    onPressed: () => _save(
                      (current) => current.copyWith(
                        navigationBarStyle: NavigationBarStyle.docked,
                      ),
                    ),
                  ),
                ]),
                _SectionHeader(
                  glyph: AppGlyphs.motion,
                  title: l10n.settingsAppearanceTabAnimation,
                ),
                generateGroup([
                  _OptionThumbRow(
                    thumb: const _TabAnimationThumb(
                      animation: TabAnimation.slide,
                    ),
                    title: l10n.settingsAppearanceTabSlide,
                    selected: settings.tabAnimation == TabAnimation.slide,
                    onPressed: () => _save(
                      (current) =>
                          current.copyWith(tabAnimation: TabAnimation.slide),
                    ),
                  ),
                  _OptionThumbRow(
                    thumb: const _TabAnimationThumb(
                      animation: TabAnimation.fade,
                    ),
                    title: l10n.settingsAppearanceTabFade,
                    selected: settings.tabAnimation == TabAnimation.fade,
                    onPressed: () => _save(
                      (current) =>
                          current.copyWith(tabAnimation: TabAnimation.fade),
                    ),
                  ),
                ]),
                _SectionHeader(
                  glyph: AppGlyphs.liquidGlass,
                  title: l10n.settingsAppearanceLiquidGlass,
                ),
                generateGroup([
                  _OptionThumbRow(
                    thumb: const _LiquidGlassThumb(glass: ThemeGlass.none),
                    title: l10n.settingsAppearanceGlassNone,
                    selected: settings.glass == ThemeGlass.none,
                    onPressed: () => _save(
                      (current) => current.copyWith(glass: ThemeGlass.none),
                    ),
                  ),
                  _OptionThumbRow(
                    thumb: const _LiquidGlassThumb(glass: ThemeGlass.standard),
                    title: l10n.settingsAppearanceGlassStandard,
                    selected: settings.glass == ThemeGlass.standard,
                    onPressed: () => _save(
                      (current) => current.copyWith(glass: ThemeGlass.standard),
                    ),
                  ),
                  _OptionThumbRow(
                    thumb: const _LiquidGlassThumb(glass: ThemeGlass.ultra),
                    title: l10n.settingsAppearanceGlassUltra,
                    selected: settings.glass == ThemeGlass.ultra,
                    onPressed: () => _save(
                      (current) => current.copyWith(glass: ThemeGlass.ultra),
                    ),
                  ),
                ]),
                _SectionHeader(
                  glyph: AppGlyphs.blur,
                  title: l10n.settingsAppearanceSidebarSection,
                ),
                generateGroup([
                  DecorationListItem(
                    title: Text(l10n.settingsAppearanceSidebarBlur),
                    onPressed: () => _save(
                      (current) =>
                          current.copyWith(sidebarBlur: !current.sidebarBlur),
                    ),
                    trailing: Switch(
                      value: settings.sidebarBlur,
                      semanticLabel:
                          l10n.settingsAppearanceSidebarBlurSemantics,
                      onChanged: (sidebarBlur) => _save(
                        (current) => current.copyWith(sidebarBlur: sidebarBlur),
                      ),
                    ),
                  ),
                ]),
                ListFooter(text: l10n.settingsAppearanceSidebarBlurFooter),
                _SectionHeader(
                  glyph: HatuGlyphs.calendarDays,
                  title: l10n.settingsAppearanceTimetableAnimationSection,
                ),
                generateGroup([
                  DecorationListItem(
                    title: Text(l10n.settingsAppearanceTimetableGrid),
                    subtitle: Text(
                      _gridAnimationInfo(
                        l10n,
                        settings.timetableGridAnimation,
                      ).description,
                    ),
                    trailing: _PickerTrailingText(
                      label: _gridAnimationInfo(
                        l10n,
                        settings.timetableGridAnimation,
                      ).name,
                    ),
                    onPressed: () => unawaited(
                      _pickTimetableAnimation<TimetableGridAnimation>(
                        title: l10n.settingsAppearanceTimetableGridPickerTitle,
                        current: settings.timetableGridAnimation,
                        options: _gridAnimationOptions(l10n),
                        onSelected: (value) => _save(
                          (current) =>
                              current.copyWith(timetableGridAnimation: value),
                        ),
                      ),
                    ),
                  ),
                  DecorationListItem(
                    title: Text(l10n.settingsAppearanceTimetableTimeline),
                    subtitle: Text(
                      _timelineAnimationInfo(
                        l10n,
                        settings.timetableTimelineAnimation,
                      ).description,
                    ),
                    trailing: _PickerTrailingText(
                      label: _timelineAnimationInfo(
                        l10n,
                        settings.timetableTimelineAnimation,
                      ).name,
                    ),
                    onPressed: () => unawaited(
                      _pickTimetableAnimation<TimetableTimelineAnimation>(
                        title:
                            l10n.settingsAppearanceTimetableTimelinePickerTitle,
                        current: settings.timetableTimelineAnimation,
                        options: _timelineAnimationOptions(l10n),
                        onSelected: (value) => _save(
                          (current) => current.copyWith(
                            timetableTimelineAnimation: value,
                          ),
                        ),
                      ),
                    ),
                  ),
                  DecorationListItem(
                    title: Text(l10n.settingsAppearanceTimetableDay),
                    subtitle: Text(
                      _dayAnimationInfo(
                        l10n,
                        settings.timetableDayAnimation,
                      ).description,
                    ),
                    trailing: _PickerTrailingText(
                      label: _dayAnimationInfo(
                        l10n,
                        settings.timetableDayAnimation,
                      ).name,
                    ),
                    onPressed: () => unawaited(
                      _pickTimetableAnimation<TimetableDayAnimation>(
                        title: l10n.settingsAppearanceTimetableDayPickerTitle,
                        current: settings.timetableDayAnimation,
                        options: _dayAnimationOptions(l10n),
                        onSelected: (value) => _save(
                          (current) =>
                              current.copyWith(timetableDayAnimation: value),
                        ),
                      ),
                    ),
                  ),
                ]),
                _SectionHeader(
                  glyph: AppGlyphs.font,
                  title: l10n.settingsAppearanceFontSection,
                ),
                generateGroup([
                  DecorationListItem(
                    title: Text(l10n.settingsAppearanceFontRow),
                    subtitle: Text(
                      settings.customFontFamily ??
                          l10n.settingsAppearanceFontSystemDefault,
                    ),
                    trailing: const GlyphIcon(AppGlyphs.chevronForward),
                    onPressed: () => unawaited(_openFontPicker()),
                  ),
                ]),
                _SectionHeader(
                  glyph: AppGlyphs.textSize,
                  title: l10n.settingsAppearanceTextScale,
                ),
                _TextScaleCard(
                  settings: settings,
                  onFollowSystem: () => _save(
                    (current) => current.copyWith(
                      textScale: ThemeTextScale.system,
                      clearCustomTextScale: true,
                    ),
                  ),
                  onCustomScale: (scale) {
                    final snapped = ((scale * 20).round() / 20).clamp(
                      0.80,
                      1.40,
                    );
                    unawaited(
                      _save(
                        (current) => current.copyWith(
                          textScale: ThemeTextScale.standard,
                          customTextScale: snapped,
                        ),
                      ),
                    );
                  },
                ),
                if (_saveFailed)
                  Padding(
                    padding: const EdgeInsets.all(16),
                    child: Semantics(
                      liveRegion: true,
                      child: Text(
                        l10n.settingsAppearanceSaveFailed,
                        style: AppTextStyle.body
                            .of(context)
                            .copyWith(color: context.colorScheme.error),
                      ),
                    ),
                  ),
              ],
            ),
    );
  }
}

class _InstalledFontPickerSheet extends ConsumerStatefulWidget {
  const _InstalledFontPickerSheet({required this.onSave});

  final Future<void> Function(
    AppearanceSettings Function(AppearanceSettings) change,
  )
  onSave;

  @override
  ConsumerState<_InstalledFontPickerSheet> createState() =>
      _InstalledFontPickerSheetState();
}

class _InstalledFontPickerSheetState
    extends ConsumerState<_InstalledFontPickerSheet> {
  List<SystemFontInfo>? _fonts;
  var _query = '';
  String? _applyingPath;

  @override
  void initState() {
    super.initState();
    unawaited(_loadFonts());
  }

  Future<void> _loadFonts() async {
    final fonts = await NativeBridge.listSystemFonts();
    if (!mounted) return;
    setState(() => _fonts = fonts);
  }

  Future<void> _selectDefault() async {
    if (_applyingPath != null) return;
    await widget.onSave((current) => current.copyWith(clearCustomFont: true));
    if (!mounted) return;
    showAppToast(
      context,
      context.l10n.settingsAppearanceFontSystemDefaultDone,
      level: BannerLevel.info,
    );
    Navigator.of(context).pop();
  }

  Future<void> _selectFont(SystemFontInfo font) async {
    if (_applyingPath != null) return;
    setState(() => _applyingPath = font.path);
    try {
      final runtimeFamily = await CustomFontRegistry.ensureLoaded(
        family: font.family,
        path: font.path,
      );
      if (!mounted) return;
      if (runtimeFamily == null) {
        showAppToast(
          context,
          context.l10n.settingsAppearanceFontLoadFailedTemplate(font.family),
          level: BannerLevel.error,
        );
        return;
      }
      await widget.onSave(
        (current) => current.copyWith(
          customFontFamily: font.family,
          customFontPath: font.path,
        ),
      );
      if (!mounted) return;
      showAppToast(
        context,
        context.l10n.settingsAppearanceFontChangedTemplate(font.family),
        level: BannerLevel.success,
      );
      Navigator.of(context).pop();
    } finally {
      if (mounted) {
        setState(() => _applyingPath = null);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = context.colorScheme;
    final l10n = context.l10n;
    final current = ref.watch(
      appearancePreferenceProvider.select((state) {
        final value = state.value;
        return (family: value?.customFontFamily, path: value?.customFontPath);
      }),
    );
    final fonts = _fonts;
    final queryLower = _query.trim().toLowerCase();
    final filtered = fonts == null
        ? const <SystemFontInfo>[]
        : queryLower.isEmpty
        ? fonts
        : fonts
              .where((font) => font.family.toLowerCase().contains(queryLower))
              .toList(growable: false);

    return PageScaffold(
      title: l10n.settingsAppearanceFontPickerTitle,
      body: fonts == null
          ? const Center(child: ActivityIndicator())
          : Builder(
              builder: (context) => ListView(
                padding: context.listInsets.page(
                  top: context.contentTopPadding,
                  bottom: 24 + context.bottomInset,
                ),
                children: [
                  if (fonts.isNotEmpty) ...[
                    SearchField(
                      fill: context.raisedSurfaceLevel.colorOf(colorScheme),
                      hintText: l10n.settingsAppearanceFontSearchHint,
                      onChanged: (value) => setState(() => _query = value),
                    ),
                    const SizedBox(height: 12),
                  ],
                  generateGroup([
                    DecorationListItem(
                      title: Text(l10n.settingsAppearanceFontSystemDefault),
                      subtitle: Text(
                        l10n.settingsAppearanceFontSystemDefaultSubtitle,
                      ),
                      isSelected: current.family == null,
                      trailing: current.family == null
                          ? const SelectionCheck()
                          : null,
                      onPressed: () => unawaited(_selectDefault()),
                    ),
                  ]),
                  if (fonts.isEmpty) ...[
                    const SizedBox(height: 28),
                    Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 280),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          spacing: 8,
                          children: [
                            GlyphIcon(
                              AppGlyphs.font,
                              size: 28,
                              color: colorScheme.onSurfaceVariant,
                            ),
                            Text(
                              l10n.settingsAppearanceFontEmptyTitle,
                              textAlign: TextAlign.center,
                              style: AppTextStyle.subheadline
                                  .of(context, emphasized: true)
                                  .copyWith(color: colorScheme.onSurface),
                            ),
                            Text(
                              l10n.settingsAppearanceFontEmptyBody,
                              textAlign: TextAlign.center,
                              style: AppTextStyle.footnote
                                  .of(context)
                                  .copyWith(
                                    color: colorScheme.onSurfaceVariant,
                                  ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ] else if (filtered.isEmpty) ...[
                    const SizedBox(height: 28),
                    Center(
                      child: Text(
                        l10n.settingsAppearanceFontSearchEmptyTemplate(
                          _query.trim(),
                        ),
                        style: AppTextStyle.footnote
                            .of(context)
                            .copyWith(color: colorScheme.onSurfaceVariant),
                      ),
                    ),
                  ] else ...[
                    ListHeader(
                      title: l10n.settingsAppearanceFontInstalledHeader,
                      caption: l10n.settingsAppearanceFontCountTemplate(
                        filtered.length,
                      ),
                    ),
                    generateGroup([
                      for (final font in filtered)
                        DecorationListItem(
                          title: Text(font.family),
                          isSelected:
                              current.family == font.family &&
                              current.path == font.path,
                          trailing: _applyingPath == font.path
                              ? const ActivityIndicator(size: 16)
                              : (current.family == font.family &&
                                    current.path == font.path)
                              ? const SelectionCheck()
                              : null,
                          onPressed: () => unawaited(_selectFont(font)),
                        ),
                    ]),
                  ],
                ],
              ),
            ),
    );
  }
}

class _ResetButton extends StatelessWidget {
  const _ResetButton({required this.onPressed});

  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return TonalButtonTheme(
      size: TonalButtonSize.section,
      child: ElasticPress(
        child: IconButton(
          tooltip: context.l10n.appearanceResetColorsTooltip,
          onPressed: onPressed,
          icon: const GlyphIcon(AppGlyphs.reset),
        ),
      ),
    );
  }
}

List<({TimetableGridAnimation value, String name, String description})>
_gridAnimationOptions(AppLocalizations l10n) => [
  (
    value: TimetableGridAnimation.sharedAxis,
    name: l10n.appearanceGridAnimSharedAxisName,
    description: l10n.appearanceGridAnimSharedAxisDesc,
  ),
  (
    value: TimetableGridAnimation.columnDomino,
    name: l10n.appearanceGridAnimColumnDominoName,
    description: l10n.appearanceGridAnimColumnDominoDesc,
  ),
  (
    value: TimetableGridAnimation.springDepth,
    name: l10n.appearanceGridAnimSpringDepthName,
    description: l10n.appearanceGridAnimSpringDepthDesc,
  ),
  (
    value: TimetableGridAnimation.magneticFlip,
    name: l10n.appearanceGridAnimMagneticFlipName,
    description: l10n.appearanceGridAnimMagneticFlipDesc,
  ),
  (
    value: TimetableGridAnimation.elasticParallax,
    name: l10n.appearanceGridAnimElasticParallaxName,
    description: l10n.appearanceGridAnimElasticParallaxDesc,
  ),
];

List<({TimetableTimelineAnimation value, String name, String description})>
_timelineAnimationOptions(AppLocalizations l10n) => [
  (
    value: TimetableTimelineAnimation.axisGrowth,
    name: l10n.appearanceTimelineAnimAxisGrowthName,
    description: l10n.appearanceTimelineAnimAxisGrowthDesc,
  ),
  (
    value: TimetableTimelineAnimation.staggerSlide,
    name: l10n.appearanceTimelineAnimStaggerSlideName,
    description: l10n.appearanceTimelineAnimStaggerSlideDesc,
  ),
  (
    value: TimetableTimelineAnimation.blindFold,
    name: l10n.appearanceTimelineAnimBlindFoldName,
    description: l10n.appearanceTimelineAnimBlindFoldDesc,
  ),
  (
    value: TimetableTimelineAnimation.liquidReveal,
    name: l10n.appearanceTimelineAnimLiquidRevealName,
    description: l10n.appearanceTimelineAnimLiquidRevealDesc,
  ),
];

List<({TimetableDayAnimation value, String name, String description})>
_dayAnimationOptions(AppLocalizations l10n) => [
  (
    value: TimetableDayAnimation.directionalPage,
    name: l10n.appearanceDayAnimDirectionalPageName,
    description: l10n.appearanceDayAnimDirectionalPageDesc,
  ),
  (
    value: TimetableDayAnimation.liquidPill,
    name: l10n.appearanceDayAnimLiquidPillName,
    description: l10n.appearanceDayAnimLiquidPillDesc,
  ),
  (
    value: TimetableDayAnimation.timelineRelay,
    name: l10n.appearanceDayAnimTimelineRelayName,
    description: l10n.appearanceDayAnimTimelineRelayDesc,
  ),
  (
    value: TimetableDayAnimation.tearCalendar,
    name: l10n.appearanceDayAnimTearCalendarName,
    description: l10n.appearanceDayAnimTearCalendarDesc,
  ),
  (
    value: TimetableDayAnimation.containerTransform,
    name: l10n.appearanceDayAnimContainerTransformName,
    description: l10n.appearanceDayAnimContainerTransformDesc,
  ),
];

({TimetableGridAnimation value, String name, String description})
_gridAnimationInfo(AppLocalizations l10n, TimetableGridAnimation value) =>
    _gridAnimationOptions(l10n).firstWhere((e) => e.value == value);

({TimetableTimelineAnimation value, String name, String description})
_timelineAnimationInfo(
  AppLocalizations l10n,
  TimetableTimelineAnimation value,
) => _timelineAnimationOptions(l10n).firstWhere((e) => e.value == value);

({TimetableDayAnimation value, String name, String description})
_dayAnimationInfo(AppLocalizations l10n, TimetableDayAnimation value) =>
    _dayAnimationOptions(l10n).firstWhere((e) => e.value == value);

class _SectionHeader extends StatelessWidget {
  const _SectionHeader({
    required this.glyph,
    required this.title,
    this.trailing,
    this.atTop = false,
  });

  final Glyph glyph;
  final String title;
  final Widget? trailing;
  final bool atTop;

  @override
  Widget build(BuildContext context) {
    final color = context.colorScheme.onSurfaceVariant;
    final headerPadding = listHeaderPaddingOf(context);
    final hasTrailing = trailing != null;
    final overhang = hasTrailing ? 8.0 : 0.0;
    return Padding(
      padding: EdgeInsets.fromLTRB(
        headerPadding.left,
        atTop ? 0 : math.max(0, headerPadding.top - overhang),
        headerPadding.right,
        hasTrailing
            ? math.max(listHeaderGap, headerPadding.bottom - overhang)
            : headerPadding.bottom,
      ),
      child: Row(
        spacing: 6,
        children: [
          GlyphIcon(glyph, size: 15, color: color),
          Expanded(
            child: Text(
              title,
              style: AppTextStyle.footnote
                  .of(context, emphasized: true)
                  .copyWith(color: color),
            ),
          ),
          ?trailing,
        ],
      ),
    );
  }
}

class _OptionThumbRow extends StatelessWidget {
  const _OptionThumbRow({
    required this.thumb,
    required this.title,
    required this.selected,
    required this.onPressed,
  });

  final Widget thumb;
  final String title;
  final bool selected;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return DecorationListItem(
      leading: thumb,
      title: Text(title),
      trailing: selected ? const SelectionCheck() : null,
      onPressed: onPressed,
    );
  }
}

class _ThemeModeThumb extends StatelessWidget {
  const _ThemeModeThumb({required this.mode});

  final ThemeMode mode;

  @override
  Widget build(BuildContext context) {
    const lightBg = Color(0xFFF5F6FA);
    const darkBg = Color(0xFF1C1D22);
    final border = context.colorScheme.outlineVariant.withValues(alpha: 0.6);
    return Container(
      width: 36,
      height: 26,
      decoration: ShapeDecoration(
        shape: RoundedSuperellipseBorder(
          borderRadius: AppRadius.all(7),
          side: BorderSide(color: border),
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: switch (mode) {
        ThemeMode.light => const ColoredBox(color: lightBg),
        ThemeMode.dark => const ColoredBox(color: darkBg),
        ThemeMode.system => const Row(
          children: [
            Expanded(child: ColoredBox(color: lightBg)),
            Expanded(child: ColoredBox(color: darkBg)),
          ],
        ),
      },
    );
  }
}

class _PureBlackThumb extends StatelessWidget {
  const _PureBlackThumb({required this.pureBlack});

  final bool pureBlack;

  @override
  Widget build(BuildContext context) {
    final bg = pureBlack ? const Color(0xFF000000) : const Color(0xFF1E2028);
    final card = pureBlack ? const Color(0xFF141416) : const Color(0xFF2B2E38);
    return Container(
      width: 36,
      height: 26,
      padding: const EdgeInsets.all(4),
      decoration: ShapeDecoration(
        color: bg,
        shape: RoundedSuperellipseBorder(
          borderRadius: AppRadius.all(7),
          side: BorderSide(
            color: context.colorScheme.outlineVariant.withValues(alpha: 0.6),
          ),
        ),
      ),
      child: DecoratedBox(
        decoration: ShapeDecoration(color: card, shape: AppShape.all(4)),
      ),
    );
  }
}

class _NavBarStyleThumb extends StatelessWidget {
  const _NavBarStyleThumb({required this.style});

  final NavigationBarStyle style;

  @override
  Widget build(BuildContext context) {
    final scheme = context.colorScheme;
    final isDocked = style == NavigationBarStyle.docked;
    return Container(
      width: 36,
      height: 26,
      decoration: ShapeDecoration(
        color: scheme.surfaceContainerHighest.withValues(alpha: 0.55),
        shape: RoundedSuperellipseBorder(
          borderRadius: AppRadius.all(7),
          side: BorderSide(color: scheme.outlineVariant.withValues(alpha: 0.6)),
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: Align(
        alignment: Alignment.bottomCenter,
        child: isDocked
            ? Container(
                height: 8,
                color: scheme.primary.withValues(alpha: 0.75),
              )
            : Padding(
                padding: const EdgeInsets.fromLTRB(5, 0, 5, 3),
                child: Container(
                  height: 6,
                  decoration: ShapeDecoration(
                    color: scheme.primary.withValues(alpha: 0.8),
                    shape: AppShape.full,
                  ),
                ),
              ),
      ),
    );
  }
}

class _TabAnimationThumb extends StatelessWidget {
  const _TabAnimationThumb({required this.animation});

  final TabAnimation animation;

  @override
  Widget build(BuildContext context) {
    final scheme = context.colorScheme;
    return Container(
      width: 36,
      height: 26,
      padding: const EdgeInsets.all(4),
      decoration: ShapeDecoration(
        color: scheme.surfaceContainerHighest.withValues(alpha: 0.55),
        shape: RoundedSuperellipseBorder(
          borderRadius: AppRadius.all(7),
          side: BorderSide(color: scheme.outlineVariant.withValues(alpha: 0.6)),
        ),
      ),
      child: animation == TabAnimation.slide
          ? Row(
              spacing: 3,
              children: [
                Expanded(
                  child: DecoratedBox(
                    decoration: ShapeDecoration(
                      color: scheme.primary.withValues(alpha: 0.3),
                      shape: AppShape.all(3),
                    ),
                  ),
                ),
                Expanded(
                  child: DecoratedBox(
                    decoration: ShapeDecoration(
                      color: scheme.primary,
                      shape: AppShape.all(3),
                    ),
                  ),
                ),
              ],
            )
          : Stack(
              children: [
                Positioned.fill(
                  child: DecoratedBox(
                    decoration: ShapeDecoration(
                      color: scheme.primary.withValues(alpha: 0.28),
                      shape: AppShape.all(4),
                    ),
                  ),
                ),
                Positioned.fill(
                  child: Padding(
                    padding: const EdgeInsets.all(3),
                    child: DecoratedBox(
                      decoration: ShapeDecoration(
                        color: scheme.primary.withValues(alpha: 0.72),
                        shape: AppShape.all(3),
                      ),
                    ),
                  ),
                ),
              ],
            ),
    );
  }
}

class _LiquidGlassThumb extends StatelessWidget {
  const _LiquidGlassThumb({required this.glass});

  final ThemeGlass glass;

  @override
  Widget build(BuildContext context) {
    final scheme = context.colorScheme;
    final alpha = switch (glass) {
      ThemeGlass.none => 0.14,
      ThemeGlass.standard => 0.42,
      ThemeGlass.ultra => 0.78,
    };
    return Container(
      width: 36,
      height: 26,
      decoration: ShapeDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            scheme.primary.withValues(alpha: alpha),
            scheme.surfaceContainerHighest.withValues(alpha: 0.7),
          ],
        ),
        shape: RoundedSuperellipseBorder(
          borderRadius: AppRadius.all(7),
          side: BorderSide(
            color: glass == ThemeGlass.ultra
                ? scheme.primary
                : scheme.outlineVariant.withValues(alpha: 0.6),
          ),
        ),
      ),
    );
  }
}

class _TextScaleCard extends StatelessWidget {
  const _TextScaleCard({
    required this.settings,
    required this.onFollowSystem,
    required this.onCustomScale,
  });

  final AppearanceSettings settings;
  final VoidCallback onFollowSystem;
  final ValueChanged<double> onCustomScale;

  @override
  Widget build(BuildContext context) {
    final colorScheme = context.colorScheme;
    final l10n = context.l10n;
    final isCustom = settings.effectiveTextScale != null;
    final sliderValue = (settings.effectiveTextScale ?? 1.0).clamp(0.80, 1.40);
    final percent = (sliderValue * 100).round();

    return Surface(
      color: SurfaceLevel.card.colorOf(colorScheme),
      shape: AppShape.all(AppCorner.lg),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 14,
          children: [
            SegmentedControl<bool>(
              segments: [
                (false, l10n.settingsAppearanceSystem),
                (true, l10n.settingsAppearanceTextScaleCustom),
              ],
              value: isCustom,
              onChanged: (custom) {
                if (custom) {
                  onCustomScale(sliderValue);
                } else {
                  onFollowSystem();
                }
              },
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              decoration: ShapeDecoration(
                color: colorScheme.surfaceContainerHighest.withValues(
                  alpha: 0.45,
                ),
                shape: AppShape.all(AppCorner.md),
              ),
              child: Row(
                spacing: 12,
                children: [
                  Text(
                    'Aa',
                    style: AppTextStyle.custom(
                      context,
                      size: 22 * sliderValue,
                      leading: 28 * sliderValue,
                      weight: FontWeight.w700,
                    ).copyWith(color: colorScheme.primary),
                  ),
                  Expanded(
                    child: Text(
                      l10n.settingsAppearanceTextScaleSample,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTextStyle.custom(
                        context,
                        size: 14 * sliderValue,
                        leading: 18 * sliderValue,
                      ).copyWith(color: colorScheme.onSurface),
                    ),
                  ),
                  Text(
                    isCustom ? '$percent%' : l10n.settingsAppearanceSystem,
                    style: AppTextStyle.caption1
                        .of(context, emphasized: true)
                        .copyWith(color: colorScheme.onSurfaceVariant),
                  ),
                ],
              ),
            ),
            Slider(
              min: 0.80,
              max: 1.40,
              divisions: 12,
              value: sliderValue,
              label: '$percent%',
              onChanged: isCustom ? onCustomScale : null,
            ),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                for (final tick in const ['80%', '100%', '120%', '140%'])
                  Text(
                    tick,
                    style: AppTextStyle.caption2
                        .of(context)
                        .copyWith(color: colorScheme.onSurfaceVariant),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _PickerTrailingText extends StatelessWidget {
  const _PickerTrailingText({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      spacing: 4,
      children: [
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 140),
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppTextStyle.subheadline
                .of(context)
                .copyWith(color: context.colorScheme.onSurfaceVariant),
          ),
        ),
        const GlyphIcon(AppGlyphs.chevronForward),
      ],
    );
  }
}

class _ChoiceRow<T> extends StatelessWidget {
  const _ChoiceRow({
    required this.title,
    required this.value,
    required this.options,
    required this.onSelect,
  });

  final String title;
  final T value;
  final Map<T, String> options;
  final ValueChanged<T> onSelect;

  @override
  Widget build(BuildContext context) {
    PopupOpen? openMenu;
    return DecorationListItem(
      title: Text(title),
      onPressed: () => openMenu?.call(),
      trailing: PopupAnchor(
        targetBuilder: (open) {
          openMenu = open;
          return TextButton(
            onPressed: open,
            style: ButtonStyle.from(
              foregroundColor: context.colorScheme.onSurfaceVariant,
              textStyle: context.listTitleStyle,
              padding: const EdgeInsets.symmetric(horizontal: 8),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              spacing: 4,
              children: [
                Flexible(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 160),
                    child: PopupValueText(
                      options[value]!,
                      alignment: AlignmentDirectional.centerEnd,
                    ),
                  ),
                ),
                const GlyphIcon(Glyphs.picker),
              ],
            ),
          );
        },
        popupBuilder: (_) => PopupMenu(
          items: [
            for (final MapEntry(key: option, value: label) in options.entries)
              PopupMenuItem(
                label: label,
                checked: option == value,
                onPressed: () => onSelect(option),
              ),
          ],
        ),
      ),
    );
  }
}
