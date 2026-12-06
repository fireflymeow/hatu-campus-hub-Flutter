// Derived from chen08209/FlClash (GPL-3.0): lib/enum/enum.dart

import 'dart:convert';
import 'dart:ui';

import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hatucampushub/app/brand.dart';
import 'package:hatucampushub/data/app/app_providers.dart';
import 'package:prism_ui/prism_ui.dart';

/// 参考 FlClash 的 8 个经典预设主色（支持在此基础上新增/编辑/删除自定义色彩）。
const List<int> defaultPrimaryColorValues = [
  0xFF007AFF,
  0xFFCB30E0,
  0xFFFF2D55,
  0xFFFF383C,
  0xFFFF8D28,
  0xFFFFCC00,
  0xFF34C759,
  0xFF8E8E93,
];

enum TabAnimation { slide, fade }

/// 底部导航栏样式：悬浮胶囊或贴底固定。
enum NavigationBarStyle { floating, docked }

/// 课表周网格切周动画（全部 5 套）。
enum TimetableGridAnimation {
  sharedAxis,
  columnDomino,
  springDepth,
  magneticFlip,
  elasticParallax,
}

/// 课表周时间线切周动画（4 套，不含立方体旋转）。
enum TimetableTimelineAnimation {
  axisGrowth,
  staggerSlide,
  blindFold,
  liquidReveal,
}

/// 课表日视图切日/切周动画（全部 5 套）。
enum TimetableDayAnimation {
  directionalPage,
  liquidPill,
  timelineRelay,
  tearCalendar,
  containerTransform,
}

/// 功能页的条目排布：单列列表或每行四项的卡片网格。
enum FeatureLayoutMode { list, card }

enum ThemeTextScale {
  system(null),
  small(0.85),
  standard(1),
  large(1.15),
  extraLarge(1.3);

  const ThemeTextScale(this.factor);

  final double? factor;
}

class AppearanceSettings {
  const AppearanceSettings({
    this.mode = ThemeMode.system,
    this.seed = ThemeSeed.blue,
    this.primaryColorValue,
    this.primaryColors = defaultPrimaryColorValues,
    this.style = brandColorStyle,
    this.pureBlack = false,
    this.glass = defaultLiquidGlass,
    this.textScale = ThemeTextScale.system,
    this.customTextScale,
    this.tabAnimation = TabAnimation.slide,
    this.navigationBarStyle = NavigationBarStyle.floating,
    this.sidebarBlur = true,
    this.featureLayoutMode = FeatureLayoutMode.list,
    this.customFontFamily,
    this.customFontPath,
    this.timetableGridAnimation = TimetableGridAnimation.sharedAxis,
    this.timetableTimelineAnimation = TimetableTimelineAnimation.axisGrowth,
    this.timetableDayAnimation = TimetableDayAnimation.directionalPage,
  });

  final ThemeMode mode;
  final ThemeSeed seed;

  /// 用户选择的自定义主色 ARGB 值；为 null 时沿用 [seed] 默认主色。
  final int? primaryColorValue;

  /// 调色盘中展示的主色候选列表（包含预设与用户新增的自定义颜色）。
  final List<int> primaryColors;
  final ColorStyle style;
  final bool pureBlack;
  final ThemeGlass glass;
  final ThemeTextScale textScale;
  final double? customTextScale;
  final TabAnimation tabAnimation;
  final NavigationBarStyle navigationBarStyle;
  final bool sidebarBlur;
  final FeatureLayoutMode featureLayoutMode;
  final String? customFontFamily;
  final String? customFontPath;
  final TimetableGridAnimation timetableGridAnimation;
  final TimetableTimelineAnimation timetableTimelineAnimation;
  final TimetableDayAnimation timetableDayAnimation;

  Color get effectiveSeedColor =>
      primaryColorValue != null ? Color(primaryColorValue!) : seed.color;

  int get effectiveSeedColorValue => primaryColorValue ?? seed.color.toARGB32();

  double? get effectiveTextScale => customTextScale ?? textScale.factor;

  AppearanceSettings copyWith({
    ThemeMode? mode,
    ThemeSeed? seed,
    int? primaryColorValue,
    bool clearPrimaryColor = false,
    List<int>? primaryColors,
    ColorStyle? style,
    bool? pureBlack,
    ThemeGlass? glass,
    ThemeTextScale? textScale,
    double? customTextScale,
    bool clearCustomTextScale = false,
    TabAnimation? tabAnimation,
    NavigationBarStyle? navigationBarStyle,
    bool? sidebarBlur,
    FeatureLayoutMode? featureLayoutMode,
    String? customFontFamily,
    String? customFontPath,
    bool clearCustomFont = false,
    TimetableGridAnimation? timetableGridAnimation,
    TimetableTimelineAnimation? timetableTimelineAnimation,
    TimetableDayAnimation? timetableDayAnimation,
  }) => AppearanceSettings(
    mode: mode ?? this.mode,
    seed: seed ?? this.seed,
    primaryColorValue: clearPrimaryColor
        ? null
        : (primaryColorValue ?? this.primaryColorValue),
    primaryColors: primaryColors ?? this.primaryColors,
    style: style ?? this.style,
    pureBlack: pureBlack ?? this.pureBlack,
    glass: glass ?? this.glass,
    textScale: textScale ?? this.textScale,
    customTextScale: clearCustomTextScale
        ? null
        : (customTextScale ?? this.customTextScale),
    tabAnimation: tabAnimation ?? this.tabAnimation,
    navigationBarStyle: navigationBarStyle ?? this.navigationBarStyle,
    sidebarBlur: sidebarBlur ?? this.sidebarBlur,
    featureLayoutMode: featureLayoutMode ?? this.featureLayoutMode,
    customFontFamily: clearCustomFont
        ? null
        : (customFontFamily ?? this.customFontFamily),
    customFontPath: clearCustomFont
        ? null
        : (customFontPath ?? this.customFontPath),
    timetableGridAnimation:
        timetableGridAnimation ?? this.timetableGridAnimation,
    timetableTimelineAnimation:
        timetableTimelineAnimation ?? this.timetableTimelineAnimation,
    timetableDayAnimation: timetableDayAnimation ?? this.timetableDayAnimation,
  );

  static AppearanceSettings fromStored(String? stored) {
    const defaults = AppearanceSettings();
    if (stored == null) return defaults;
    try {
      final data = jsonDecode(stored);
      if (data is! Map<String, dynamic>) return defaults;
      final rawScale = data['customTextScale'];
      final customScale = rawScale is num
          ? rawScale.toDouble().clamp(0.75, 1.5)
          : null;
      final rawFontFamily = data['customFontFamily'];
      final rawFontPath = data['customFontPath'];
      final hasFont =
          rawFontFamily is String &&
          rawFontFamily.trim().isNotEmpty &&
          rawFontPath is String &&
          rawFontPath.trim().isNotEmpty;
      final rawPrimary = data['primaryColorValue'];
      final primaryColorValue = rawPrimary is int ? rawPrimary : null;
      final rawColors = data['primaryColors'];
      final primaryColors = rawColors is List
          ? [
              for (final item in rawColors)
                if (item is int) item,
            ]
          : defaults.primaryColors;
      return AppearanceSettings(
        mode: _enumValue(ThemeMode.values, data['mode'], defaults.mode),
        seed: _enumValue(ThemeSeed.values, data['seed'], defaults.seed),
        primaryColorValue: primaryColorValue,
        primaryColors: primaryColors.isEmpty
            ? defaults.primaryColors
            : List<int>.unmodifiable(primaryColors),
        style: _enumValue(ColorStyle.values, data['style'], defaults.style),
        pureBlack: data['pureBlack'] == true,
        glass: _enumValue(ThemeGlass.values, data['glass'], defaults.glass),
        textScale: _enumValue(
          ThemeTextScale.values,
          data['textScale'],
          defaults.textScale,
        ),
        customTextScale: customScale,
        tabAnimation: _enumValue(
          TabAnimation.values,
          data['tabAnimation'],
          defaults.tabAnimation,
        ),
        navigationBarStyle: _enumValue(
          NavigationBarStyle.values,
          data['navigationBarStyle'],
          defaults.navigationBarStyle,
        ),
        sidebarBlur: data['sidebarBlur'] is bool
            ? data['sidebarBlur'] as bool
            : defaults.sidebarBlur,
        featureLayoutMode: _enumValue(
          FeatureLayoutMode.values,
          data['featureLayoutMode'],
          defaults.featureLayoutMode,
        ),
        customFontFamily: hasFont ? rawFontFamily.trim() : null,
        customFontPath: hasFont ? rawFontPath.trim() : null,
        timetableGridAnimation: _enumValue(
          TimetableGridAnimation.values,
          data['timetableGridAnimation'],
          defaults.timetableGridAnimation,
        ),
        timetableTimelineAnimation: _enumValue(
          TimetableTimelineAnimation.values,
          data['timetableTimelineAnimation'],
          defaults.timetableTimelineAnimation,
        ),
        timetableDayAnimation: _enumValue(
          TimetableDayAnimation.values,
          data['timetableDayAnimation'],
          defaults.timetableDayAnimation,
        ),
      );
    } on FormatException {
      return defaults;
    }
  }

  static T _enumValue<T extends Enum>(
    List<T> values,
    Object? name,
    T fallback,
  ) => values.where((value) => value.name == name).firstOrNull ?? fallback;

  String toStored() => jsonEncode({
    'mode': mode.name,
    'seed': seed.name,
    if (primaryColorValue != null) 'primaryColorValue': primaryColorValue,
    'primaryColors': primaryColors,
    'style': style.name,
    'pureBlack': pureBlack,
    'glass': glass.name,
    'textScale': textScale.name,
    if (customTextScale != null) 'customTextScale': customTextScale,
    'tabAnimation': tabAnimation.name,
    'navigationBarStyle': navigationBarStyle.name,
    'sidebarBlur': sidebarBlur,
    'featureLayoutMode': featureLayoutMode.name,
    if (customFontFamily != null) 'customFontFamily': customFontFamily,
    if (customFontPath != null) 'customFontPath': customFontPath,
    'timetableGridAnimation': timetableGridAnimation.name,
    'timetableTimelineAnimation': timetableTimelineAnimation.name,
    'timetableDayAnimation': timetableDayAnimation.name,
  });

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is AppearanceSettings &&
          mode == other.mode &&
          seed == other.seed &&
          primaryColorValue == other.primaryColorValue &&
          listEquals(primaryColors, other.primaryColors) &&
          style == other.style &&
          pureBlack == other.pureBlack &&
          glass == other.glass &&
          textScale == other.textScale &&
          customTextScale == other.customTextScale &&
          tabAnimation == other.tabAnimation &&
          navigationBarStyle == other.navigationBarStyle &&
          sidebarBlur == other.sidebarBlur &&
          featureLayoutMode == other.featureLayoutMode &&
          customFontFamily == other.customFontFamily &&
          customFontPath == other.customFontPath &&
          timetableGridAnimation == other.timetableGridAnimation &&
          timetableTimelineAnimation == other.timetableTimelineAnimation &&
          timetableDayAnimation == other.timetableDayAnimation;

  @override
  int get hashCode => Object.hash(
    mode,
    seed,
    primaryColorValue,
    Object.hashAll(primaryColors),
    style,
    pureBlack,
    glass,
    textScale,
    customTextScale,
    tabAnimation,
    navigationBarStyle,
    sidebarBlur,
    featureLayoutMode,
    customFontFamily,
    customFontPath,
    timetableGridAnimation,
    timetableTimelineAnimation,
    timetableDayAnimation,
  );
}

final appearancePreferenceProvider =
    AsyncNotifierProvider<AppearancePreference, AppearanceSettings>(
      AppearancePreference.new,
      retry: (_, _) => null,
    );

class AppearancePreference extends AsyncNotifier<AppearanceSettings> {
  static const _key = 'appearance';

  Future<void> _pendingWrite = Future.value();

  @override
  Future<AppearanceSettings> build() async {
    final store = await ref.watch(appStoreProvider.future);
    return AppearanceSettings.fromStored(
      await store.readDevicePreference(_key),
    );
  }

  Future<void> updateSettings(
    AppearanceSettings Function(AppearanceSettings) update,
  ) {
    final write = _pendingWrite.then((_) async {
      if (!ref.mounted) return;
      final current = await future;
      if (!ref.mounted) return;
      final next = update(current);
      if (next == current) return;
      final store = await ref.read(appStoreProvider.future);
      await store.writeDevicePreference(_key, next.toStored());
      if (ref.mounted) state = AsyncData(next);
    });
    _pendingWrite = write.then<void>(
      (_) {},
      onError: (Object _, StackTrace _) {},
    );
    return write;
  }
}
