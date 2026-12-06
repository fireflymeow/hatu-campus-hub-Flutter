import 'dart:async';

import 'package:flutter/foundation.dart' show defaultTargetPlatform;
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hatucampushub/app/app_login_flow.dart';
import 'package:hatucampushub/app/app_reminder_guide.dart';
import 'package:hatucampushub/app/appearance_preferences.dart';
import 'package:hatucampushub/app/brand.dart';
import 'package:hatucampushub/app/ui_localizations.dart';
import 'package:hatucampushub/data/core/native_bridge.dart';
import 'package:hatucampushub/data/plugins/extension_executor.dart';
import 'package:hatucampushub/l10n/l10n.dart';
import 'package:hatucampushub/ui/shell/home_page.dart';
import 'package:hatucampushub/views/features/templates/plugin_feature_templates.dart';
import 'package:hatucampushub/views/schedule/schedule_view.dart';
import 'package:prism_ui/prism_ui.dart';

class HatuApp extends ConsumerStatefulWidget {
  const HatuApp({super.key});

  @override
  ConsumerState<HatuApp> createState() => _HatuAppState();
}

typedef _AppThemeSettings = ({
  ThemeMode mode,
  int seedColorValue,
  ColorStyle style,
  bool pureBlack,
  ThemeGlass glass,
  double? textScale,
  String? customFontFamily,
  String? customFontPath,
});

class _HatuAppState extends ConsumerState<HatuApp> {
  static const _defaults = AppearanceSettings();
  _AppThemeSettings _settings = (
    mode: _defaults.mode,
    seedColorValue: _defaults.effectiveSeedColorValue,
    style: _defaults.style,
    pureBlack: _defaults.pureBlack,
    glass: _defaults.glass,
    textScale: _defaults.effectiveTextScale,
    customFontFamily: null,
    customFontPath: null,
  );
  String? _loadedFontKey;
  String? _activeRuntimeFontFamily;
  final _themes = <(Brightness, int, ColorStyle, bool, String?), ThemeData>{};

  @override
  void initState() {
    super.initState();
    PluginExtensionExecutor.defaultWebPageOpener = openPluginControlledWebPage;
    PluginExtensionExecutor.defaultFeatureOpener = openHookFeatureNode;
    PluginExtensionExecutor.defaultScheduleAddOpener = openHookScheduleAdd;
  }

  void _syncCustomFont(String? family, String? path) {
    final key = (family == null || path == null) ? null : '$family|$path';
    if (key == _loadedFontKey) return;
    _loadedFontKey = key;
    if (key == null) {
      _activeRuntimeFontFamily = null;
      return;
    }
    unawaited(
      CustomFontRegistry.ensureLoaded(family: family, path: path).then((
        runtimeFamily,
      ) {
        if (!mounted || _loadedFontKey != key) return;
        if (_activeRuntimeFontFamily != runtimeFamily) {
          setState(() => _activeRuntimeFontFamily = runtimeFamily);
        }
      }),
    );
  }

  ThemeData _themeOf(
    Brightness brightness,
    _AppThemeSettings settings,
    String? fontFamily,
  ) => _themes.putIfAbsent(
    (
      brightness,
      settings.seedColorValue,
      settings.style,
      settings.pureBlack,
      fontFamily,
    ),
    () {
      final colorScheme = seededColorScheme(
        seedColor: Color(settings.seedColorValue),
        brightness: brightness,
        style: settings.style,
      ).toPureBlack(settings.pureBlack);
      return ThemeData(
        colorScheme: colorScheme,
        elevatedColorScheme: brightness == Brightness.dark
            ? colorScheme.elevated
            : null,
        fontFamily: fontFamily,
        fontFamilyFallback: appFontFamilyFallback(
          platform: defaultTargetPlatform,
          locales: AppLocalizations.supportedLocales,
          fontFamily: fontFamily,
        ),
      );
    },
  );

  @override
  Widget build(BuildContext context) {
    final selected = ref.watch(
      appearancePreferenceProvider.select((state) {
        final value = state.value;
        if (value == null) return null;
        return (
          mode: value.mode,
          seedColorValue: value.effectiveSeedColorValue,
          style: value.style,
          pureBlack: value.pureBlack,
          glass: value.glass,
          textScale: value.effectiveTextScale,
          customFontFamily: value.customFontFamily,
          customFontPath: value.customFontPath,
        );
      }),
    );
    final settings = _settings = selected ?? _settings;
    _syncCustomFont(settings.customFontFamily, settings.customFontPath);
    final activeFont =
        (settings.customFontFamily != null && settings.customFontPath != null)
        ? _activeRuntimeFontFamily
        : null;
    return PrismApp(
      debugShowCheckedModeBanner: false,
      // PrismApp 没有 onGenerateTitle；只有一种语言，直接取模板语言的名字。
      title: lookupAppLocalizations(const Locale('zh')).appName,
      localizationsDelegates: const [
        AppLocalizations.delegate,
        AppUiLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
      ],
      supportedLocales: AppLocalizations.supportedLocales,
      theme: _themeOf(Brightness.light, settings, activeFont),
      darkTheme: _themeOf(Brightness.dark, settings, activeFont),
      themeMode: settings.mode,
      liquidGlass: settings.glass.quality,
      textScale: settings.textScale,
      builder: (context, child) {
        final size = MediaQuery.sizeOf(context);
        return ViewScope(
          size: size,
          isMobile: size.width < mobileBreakpoint,
          child: child!,
        );
      },
      onGenerateRoute: (settings) => HomeRoute(
        settings: settings,
        builder: (_) =>
            const AppReminderGuide(child: AppLoginFlow(child: HomePage())),
      ),
    );
  }
}
