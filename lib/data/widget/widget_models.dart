import 'dart:convert';

import 'package:flutter/foundation.dart';

/// 桌面小组件类型（对应 Android 三套 AppWidgetProvider）。
enum WidgetKind {
  nextCourse('next_course'),
  todayHub('today_hub'),
  weekGrid('week_grid');

  const WidgetKind(this.wireValue);

  final String wireValue;

  static WidgetKind fromWire(String? raw) => switch (raw?.trim()) {
    'today_hub' => WidgetKind.todayHub,
    'week_grid' => WidgetKind.weekGrid,
    _ => WidgetKind.nextCourse,
  };
}

/// 桌面小组件卡片背景模式。
enum WidgetBackgroundMode {
  theme('theme'),
  color('color'),
  image('image');

  const WidgetBackgroundMode(this.wireValue);

  final String wireValue;

  static WidgetBackgroundMode fromWire(String? raw) => switch (raw?.trim()) {
    'color' => WidgetBackgroundMode.color,
    'image' => WidgetBackgroundMode.image,
    _ => WidgetBackgroundMode.theme,
  };
}

/// 桌面小组件情景贴图风格（3D 黏土 / 潮玩白边贴纸 / 隐藏）。
enum WidgetArtStyle {
  clay('clay'),
  sticker('sticker'),
  none('none');

  const WidgetArtStyle(this.wireValue);

  final String wireValue;

  static WidgetArtStyle fromWire(String? raw) => switch (raw?.trim()) {
    'sticker' => WidgetArtStyle.sticker,
    'none' => WidgetArtStyle.none,
    _ => WidgetArtStyle.clay,
  };
}

/// 4×2 融合看板快捷槽支持的校园快捷功能 ID。
enum WidgetShortcutId {
  classroom('classroom'),
  ai('ai'),
  quickSchedule('quick_schedule'),
  homework('homework'),
  grades('grades'),
  cultivatePlan('cultivate_plan'),
  announcement('announcement'),
  library('library'),
  timetable('timetable'),
  nightCheckin('night_checkin');

  const WidgetShortcutId(this.wireValue);

  final String wireValue;

  static WidgetShortcutId? tryFromWire(String? raw) {
    final normalized = raw?.trim();
    if (normalized == null || normalized.isEmpty) return null;
    for (final value in WidgetShortcutId.values) {
      if (value.wireValue == normalized) return value;
    }
    return null;
  }
}

/// 单个桌面小组件实例的可编辑配置（与原生 `WidgetInstancePrefs` 一一对应）。
@immutable
class WidgetInstanceConfig {
  const WidgetInstanceConfig({
    required this.appWidgetId,
    required this.widgetKind,
    this.weekOffset = 0,
    this.showWeekend,
    this.backgroundMode = WidgetBackgroundMode.theme,
    this.customBackgroundColor = defaultCustomBackgroundColor,
    this.backgroundAlpha = 0.96,
    this.backgroundImagePath,
    this.scrimAlpha = 0.0,
    this.cornerRadiusDp = 22.0,
    this.fontScale = 1.0,
    this.customTextColor,
    this.artStyle = WidgetArtStyle.clay,
    this.shortcutSlot1 = '',
    this.shortcutSlot2 = '',
  });

  static const int defaultCustomBackgroundColor = 0xFFFFFFFF;

  final int appWidgetId;
  final WidgetKind widgetKind;
  final int weekOffset;
  final bool? showWeekend;
  final WidgetBackgroundMode backgroundMode;
  final int customBackgroundColor;
  final double backgroundAlpha;
  final String? backgroundImagePath;
  final double scrimAlpha;
  final double cornerRadiusDp;
  final double fontScale;
  final int? customTextColor;
  final WidgetArtStyle artStyle;
  final String shortcutSlot1;
  final String shortcutSlot2;

  factory WidgetInstanceConfig.fromMap(Map<Object?, Object?> map) {
    final rawId = map['appWidgetId'];
    final appWidgetId = rawId is num ? rawId.toInt() : 0;
    final rawKind = map['widgetKind'] as String?;
    final rawWeekOffset = map['weekOffset'];
    final rawShowWeekend = map['showWeekend'];
    final rawCustomBg = map['customBackgroundColor'];
    final rawBgAlpha = map['backgroundAlpha'];
    final rawBgImage = map['backgroundImagePath'];
    final rawScrim = map['scrimAlpha'];
    final rawCorner = map['cornerRadiusDp'];
    final rawFontScale = map['fontScale'];
    final rawCustomText = map['customTextColor'];
    final rawSlot1 = map['shortcutSlot1'];
    final rawSlot2 = map['shortcutSlot2'];

    return WidgetInstanceConfig(
      appWidgetId: appWidgetId,
      widgetKind: WidgetKind.fromWire(rawKind),
      weekOffset: rawWeekOffset is num ? rawWeekOffset.toInt() : 0,
      showWeekend: rawShowWeekend is bool ? rawShowWeekend : null,
      backgroundMode: WidgetBackgroundMode.fromWire(
        map['backgroundMode'] as String?,
      ),
      customBackgroundColor: rawCustomBg is num
          ? rawCustomBg.toInt()
          : defaultCustomBackgroundColor,
      backgroundAlpha: rawBgAlpha is num
          ? rawBgAlpha.toDouble().clamp(0.0, 1.0)
          : 0.96,
      backgroundImagePath: rawBgImage is String && rawBgImage.trim().isNotEmpty
          ? rawBgImage.trim()
          : null,
      scrimAlpha: rawScrim is num ? rawScrim.toDouble().clamp(0.0, 0.75) : 0.0,
      cornerRadiusDp: rawCorner is num
          ? rawCorner.toDouble().clamp(8.0, 28.0)
          : 22.0,
      fontScale: rawFontScale is num
          ? rawFontScale.toDouble().clamp(0.85, 1.20)
          : 1.0,
      customTextColor: rawCustomText is num ? rawCustomText.toInt() : null,
      artStyle: WidgetArtStyle.fromWire(map['artStyle'] as String?),
      shortcutSlot1: rawSlot1 is String ? rawSlot1.trim() : '',
      shortcutSlot2: rawSlot2 is String ? rawSlot2.trim() : '',
    );
  }

  Map<String, Object?> toMap() => {
    'appWidgetId': appWidgetId,
    'widgetKind': widgetKind.wireValue,
    'weekOffset': weekOffset,
    'showWeekend': showWeekend,
    'backgroundMode': backgroundMode.wireValue,
    'customBackgroundColor': customBackgroundColor,
    'backgroundAlpha': backgroundAlpha.clamp(0.0, 1.0),
    'backgroundImagePath': backgroundImagePath,
    'scrimAlpha': scrimAlpha.clamp(0.0, 0.75),
    'cornerRadiusDp': cornerRadiusDp.clamp(8.0, 28.0),
    'fontScale': fontScale.clamp(0.85, 1.20),
    'customTextColor': customTextColor,
    'artStyle': artStyle.wireValue,
    'shortcutSlot1': shortcutSlot1.trim(),
    'shortcutSlot2': shortcutSlot2.trim(),
  };

  WidgetInstanceConfig copyWith({
    int? appWidgetId,
    WidgetKind? widgetKind,
    int? weekOffset,
    bool? showWeekend,
    bool clearShowWeekend = false,
    WidgetBackgroundMode? backgroundMode,
    int? customBackgroundColor,
    double? backgroundAlpha,
    String? backgroundImagePath,
    bool clearBackgroundImagePath = false,
    double? scrimAlpha,
    double? cornerRadiusDp,
    double? fontScale,
    int? customTextColor,
    bool clearCustomTextColor = false,
    WidgetArtStyle? artStyle,
    String? shortcutSlot1,
    String? shortcutSlot2,
  }) => WidgetInstanceConfig(
    appWidgetId: appWidgetId ?? this.appWidgetId,
    widgetKind: widgetKind ?? this.widgetKind,
    weekOffset: weekOffset ?? this.weekOffset,
    showWeekend: clearShowWeekend ? null : (showWeekend ?? this.showWeekend),
    backgroundMode: backgroundMode ?? this.backgroundMode,
    customBackgroundColor: customBackgroundColor ?? this.customBackgroundColor,
    backgroundAlpha: backgroundAlpha ?? this.backgroundAlpha,
    backgroundImagePath: clearBackgroundImagePath
        ? null
        : (backgroundImagePath ?? this.backgroundImagePath),
    scrimAlpha: scrimAlpha ?? this.scrimAlpha,
    cornerRadiusDp: cornerRadiusDp ?? this.cornerRadiusDp,
    fontScale: fontScale ?? this.fontScale,
    customTextColor: clearCustomTextColor
        ? null
        : (customTextColor ?? this.customTextColor),
    artStyle: artStyle ?? this.artStyle,
    shortcutSlot1: shortcutSlot1 ?? this.shortcutSlot1,
    shortcutSlot2: shortcutSlot2 ?? this.shortcutSlot2,
  );

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is WidgetInstanceConfig &&
          other.appWidgetId == appWidgetId &&
          other.widgetKind == widgetKind &&
          other.weekOffset == weekOffset &&
          other.showWeekend == showWeekend &&
          other.backgroundMode == backgroundMode &&
          other.customBackgroundColor == customBackgroundColor &&
          other.backgroundAlpha == backgroundAlpha &&
          other.backgroundImagePath == backgroundImagePath &&
          other.scrimAlpha == scrimAlpha &&
          other.cornerRadiusDp == cornerRadiusDp &&
          other.fontScale == fontScale &&
          other.customTextColor == customTextColor &&
          other.artStyle == artStyle &&
          other.shortcutSlot1 == shortcutSlot1 &&
          other.shortcutSlot2 == shortcutSlot2;

  @override
  int get hashCode => Object.hash(
    appWidgetId,
    widgetKind,
    weekOffset,
    showWeekend,
    backgroundMode,
    customBackgroundColor,
    backgroundAlpha,
    backgroundImagePath,
    scrimAlpha,
    cornerRadiusDp,
    fontScale,
    customTextColor,
    artStyle,
    shortcutSlot1,
    shortcutSlot2,
  );
}

/// 桌面点击空快捷槽或系统配置入口后直达编辑页的路由请求。
@immutable
class WidgetConfigureRequest {
  const WidgetConfigureRequest({
    required this.appWidgetId,
    this.widgetKind,
    this.slotIndex,
    required this.nonce,
  });

  final int appWidgetId;
  final WidgetKind? widgetKind;
  final int? slotIndex;
  final int nonce;
}

/// 桌面 4×2 快捷槽点击后的应用内功能跳转请求。
@immutable
class WidgetShortcutRequest {
  const WidgetShortcutRequest({required this.shortcutId, required this.nonce});

  final String shortcutId;
  final int nonce;
}

/// 桌面小组件单节（或连堂合并后）课程快照。
@immutable
class WidgetCourseItem {
  const WidgetCourseItem({
    required this.id,
    required this.name,
    required this.location,
    required this.teacher,
    required this.dayOfWeek,
    required this.startSection,
    required this.endSection,
    required this.startTime,
    required this.endTime,
    required this.colorIndex,
  });

  final String id;
  final String name;
  final String location;
  final String teacher;
  final int dayOfWeek;
  final int startSection;
  final int endSection;
  final String startTime;
  final String endTime;
  final int colorIndex;

  Map<String, Object?> toJson() => {
    'id': id,
    'name': name,
    'location': location,
    'teacher': teacher,
    'dayOfWeek': dayOfWeek,
    'startSection': startSection,
    'endSection': endSection,
    'startTime': startTime,
    'endTime': endTime,
    'colorIndex': colorIndex,
  };
}

/// 桌面小组件单周课表快照（支持原生离线翻周渲染）。
@immutable
class WidgetWeekData {
  const WidgetWeekData({
    required this.week,
    required this.dates,
    required this.maxSection,
    required this.courses,
  });

  final int week;
  final List<String> dates;
  final int maxSection;
  final List<WidgetCourseItem> courses;

  Map<String, Object?> toJson() => {
    'week': week,
    'dates': dates,
    'maxSection': maxSection,
    'courses': [for (final course in courses) course.toJson()],
  };
}

/// 桌面小组件个人日程快照条目。
@immutable
class WidgetScheduleItem {
  const WidgetScheduleItem({
    required this.id,
    required this.title,
    required this.timeLabel,
    required this.dateText,
    required this.done,
    required this.overdue,
    required this.urgent,
  });

  final String id;
  final String title;
  final String timeLabel;
  final String dateText;
  final bool done;
  final bool overdue;
  final bool urgent;

  Map<String, Object?> toJson() => {
    'id': id,
    'title': title,
    'timeLabel': timeLabel,
    'dateText': dateText,
    'done': done,
    'overdue': overdue,
    'urgent': urgent,
  };
}

/// 桌面小组件临近作业 DDL 快照条目。
@immutable
class WidgetHomeworkItem {
  const WidgetHomeworkItem({
    required this.id,
    required this.title,
    required this.courseName,
    required this.deadlineLabel,
    required this.urgent,
  });

  final String id;
  final String title;
  final String courseName;
  final String deadlineLabel;
  final bool urgent;

  Map<String, Object?> toJson() => {
    'id': id,
    'title': title,
    'courseName': courseName,
    'deadlineLabel': deadlineLabel,
    'urgent': urgent,
  };
}

/// 桌面小组件日/夜主题色板快照（ARGB 整型）。
@immutable
class WidgetThemePalette {
  const WidgetThemePalette({
    required this.lightSurface,
    required this.lightOnSurface,
    required this.lightSecondary,
    required this.lightPrimary,
    required this.darkSurface,
    required this.darkOnSurface,
    required this.darkSecondary,
    required this.darkPrimary,
    required this.themeMode,
    required this.pureBlack,
    required this.lightSubjectColors,
    required this.darkSubjectColors,
  });

  final int lightSurface;
  final int lightOnSurface;
  final int lightSecondary;
  final int lightPrimary;
  final int darkSurface;
  final int darkOnSurface;
  final int darkSecondary;
  final int darkPrimary;
  final String themeMode;
  final bool pureBlack;
  final List<int> lightSubjectColors;
  final List<int> darkSubjectColors;

  Map<String, Object?> toJson() => {
    'lightSurface': lightSurface,
    'lightOnSurface': lightOnSurface,
    'lightSecondary': lightSecondary,
    'lightPrimary': lightPrimary,
    'darkSurface': darkSurface,
    'darkOnSurface': darkOnSurface,
    'darkSecondary': darkSecondary,
    'darkPrimary': darkPrimary,
    'themeMode': themeMode,
    'pureBlack': pureBlack,
    'lightSubjectColors': lightSubjectColors,
    'darkSubjectColors': darkSubjectColors,
  };
}

/// 推送给 Android 原生桌面小组件的完整离线快照。
@immutable
class WidgetSnapshot {
  const WidgetSnapshot({
    this.schemaVersion = currentSchemaVersion,
    required this.generatedAtEpochMs,
    required this.accountKey,
    required this.semesterId,
    required this.currentWeek,
    required this.maxWeek,
    required this.hasTimetable,
    required this.isPluginTimetable,
    required this.weeks,
    required this.scheduleItems,
    required this.homeworkItems,
    this.homeworkIncluded = true,
    required this.pendingTodoCount,
    required this.theme,
  });

  static const int currentSchemaVersion = 1;

  final int schemaVersion;
  final int generatedAtEpochMs;
  final String accountKey;
  final String semesterId;
  final int currentWeek;
  final int maxWeek;
  final bool hasTimetable;
  final bool isPluginTimetable;
  final List<WidgetWeekData> weeks;
  final List<WidgetScheduleItem> scheduleItems;
  final List<WidgetHomeworkItem> homeworkItems;
  final bool homeworkIncluded;
  final int pendingTodoCount;
  final WidgetThemePalette theme;

  Map<String, Object?> _contentJson() => {
    'schemaVersion': schemaVersion,
    'accountKey': accountKey,
    'semesterId': semesterId,
    'currentWeek': currentWeek,
    'maxWeek': maxWeek,
    'hasTimetable': hasTimetable,
    'isPluginTimetable': isPluginTimetable,
    'weeks': [for (final week in weeks) week.toJson()],
    'scheduleItems': [for (final item in scheduleItems) item.toJson()],
    'homeworkItems': [for (final item in homeworkItems) item.toJson()],
    'homeworkIncluded': homeworkIncluded,
    'pendingTodoCount': pendingTodoCount,
    'theme': theme.toJson(),
  };

  Map<String, Object?> toJson() => {
    'generatedAtEpochMs': generatedAtEpochMs,
    ..._contentJson(),
  };

  String toJsonString() => jsonEncode(toJson());

  /// 忽略 `generatedAtEpochMs` 的稳定内容签名，用于前台推送防抖去重。
  String contentSignature() => jsonEncode(_contentJson());
}
