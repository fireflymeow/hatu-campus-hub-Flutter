package com.fireflyneko.hatucampushub

import org.json.JSONArray
import org.json.JSONObject

internal data class WidgetCourseItem(
    val id: String,
    val name: String,
    val location: String,
    val teacher: String,
    val dayOfWeek: Int,
    val startSection: Int,
    val endSection: Int,
    val startTime: String,
    val endTime: String,
    val colorIndex: Int,
) {
    fun toJson(): JSONObject = JSONObject().apply {
        put("id", id)
        put("name", name)
        put("location", location)
        put("teacher", teacher)
        put("dayOfWeek", dayOfWeek)
        put("startSection", startSection)
        put("endSection", endSection)
        put("startTime", startTime)
        put("endTime", endTime)
        put("colorIndex", colorIndex)
    }

    companion object {
        fun fromJson(obj: JSONObject): WidgetCourseItem = WidgetCourseItem(
            id = obj.optString("id"),
            name = obj.optString("name"),
            location = obj.optString("location"),
            teacher = obj.optString("teacher"),
            dayOfWeek = obj.optInt("dayOfWeek", 1).coerceIn(1, 7),
            startSection = obj.optInt("startSection", 1).coerceAtLeast(1),
            endSection = obj.optInt("endSection", 1).coerceAtLeast(1),
            startTime = obj.optString("startTime"),
            endTime = obj.optString("endTime"),
            colorIndex = obj.optInt("colorIndex", 0).coerceIn(0, 6),
        )
    }
}

internal data class WidgetWeekData(
    val week: Int,
    val dates: List<String>,
    val maxSection: Int,
    val courses: List<WidgetCourseItem>,
) {
    fun toJson(): JSONObject = JSONObject().apply {
        put("week", week)
        put("dates", JSONArray(dates))
        put("maxSection", maxSection)
        put("courses", JSONArray().apply { courses.forEach { put(it.toJson()) } })
    }

    companion object {
        fun fromJson(obj: JSONObject): WidgetWeekData {
            val datesJson = obj.optJSONArray("dates")
            val dates = buildList {
                if (datesJson != null) {
                    for (i in 0 until datesJson.length()) {
                        add(datesJson.optString(i))
                    }
                }
            }
            val coursesJson = obj.optJSONArray("courses")
            val courses = buildList {
                if (coursesJson != null) {
                    for (i in 0 until coursesJson.length()) {
                        coursesJson.optJSONObject(i)?.let { add(WidgetCourseItem.fromJson(it)) }
                    }
                }
            }
            return WidgetWeekData(
                week = obj.optInt("week", 1).coerceAtLeast(1),
                dates = dates,
                maxSection = obj.optInt("maxSection", 12).coerceIn(8, 16),
                courses = courses,
            )
        }
    }
}

internal data class WidgetScheduleItem(
    val id: String,
    val title: String,
    val timeLabel: String,
    val dateText: String,
    val done: Boolean,
    val overdue: Boolean,
    val urgent: Boolean,
) {
    fun toJson(): JSONObject = JSONObject().apply {
        put("id", id)
        put("title", title)
        put("timeLabel", timeLabel)
        put("dateText", dateText)
        put("done", done)
        put("overdue", overdue)
        put("urgent", urgent)
    }

    companion object {
        fun fromJson(obj: JSONObject): WidgetScheduleItem = WidgetScheduleItem(
            id = obj.optString("id"),
            title = obj.optString("title"),
            timeLabel = obj.optString("timeLabel"),
            dateText = obj.optString("dateText"),
            done = obj.optBoolean("done", false),
            overdue = obj.optBoolean("overdue", false),
            urgent = obj.optBoolean("urgent", false),
        )
    }
}

internal data class WidgetHomeworkItem(
    val id: String,
    val title: String,
    val courseName: String,
    val deadlineLabel: String,
    val urgent: Boolean,
) {
    fun toJson(): JSONObject = JSONObject().apply {
        put("id", id)
        put("title", title)
        put("courseName", courseName)
        put("deadlineLabel", deadlineLabel)
        put("urgent", urgent)
    }

    companion object {
        fun fromJson(obj: JSONObject): WidgetHomeworkItem = WidgetHomeworkItem(
            id = obj.optString("id"),
            title = obj.optString("title"),
            courseName = obj.optString("courseName"),
            deadlineLabel = obj.optString("deadlineLabel"),
            urgent = obj.optBoolean("urgent", false),
        )
    }
}

internal data class ResolvedWidgetColors(
    val surface: Int,
    val onSurface: Int,
    val secondary: Int,
    val primary: Int,
    val subjectColors: List<Int>,
    val isDark: Boolean,
)

internal data class WidgetThemePalette(
    val lightSurface: Int,
    val lightOnSurface: Int,
    val lightSecondary: Int,
    val lightPrimary: Int,
    val darkSurface: Int,
    val darkOnSurface: Int,
    val darkSecondary: Int,
    val darkPrimary: Int,
    val themeMode: String,
    val pureBlack: Boolean,
    val lightSubjectColors: List<Int>,
    val darkSubjectColors: List<Int>,
) {
    fun resolve(systemDark: Boolean): ResolvedWidgetColors {
        val dark = when (themeMode) {
            "dark" -> true
            "light" -> false
            else -> systemDark
        }
        return if (dark) {
            ResolvedWidgetColors(
                surface = if (pureBlack) 0xFF000000.toInt() else darkSurface,
                onSurface = darkOnSurface,
                secondary = darkSecondary,
                primary = darkPrimary,
                subjectColors = darkSubjectColors.ifEmpty { DEFAULT_DARK_SUBJECT_COLORS },
                isDark = true,
            )
        } else {
            ResolvedWidgetColors(
                surface = lightSurface,
                onSurface = lightOnSurface,
                secondary = lightSecondary,
                primary = lightPrimary,
                subjectColors = lightSubjectColors.ifEmpty { DEFAULT_LIGHT_SUBJECT_COLORS },
                isDark = false,
            )
        }
    }

    fun toJson(): JSONObject = JSONObject().apply {
        put("lightSurface", lightSurface)
        put("lightOnSurface", lightOnSurface)
        put("lightSecondary", lightSecondary)
        put("lightPrimary", lightPrimary)
        put("darkSurface", darkSurface)
        put("darkOnSurface", darkOnSurface)
        put("darkSecondary", darkSecondary)
        put("darkPrimary", darkPrimary)
        put("themeMode", themeMode)
        put("pureBlack", pureBlack)
        put("lightSubjectColors", JSONArray(lightSubjectColors))
        put("darkSubjectColors", JSONArray(darkSubjectColors))
    }

    companion object {
        val DEFAULT_LIGHT_SUBJECT_COLORS = listOf(
            0xFFD9534F.toInt(),
            0xFFD97724.toInt(),
            0xFFC49218.toInt(),
            0xFF2E945B.toInt(),
            0xFF1F8F99.toInt(),
            0xFF3373D9.toInt(),
            0xFF8C52CC.toInt(),
        )

        val DEFAULT_DARK_SUBJECT_COLORS = listOf(
            0xFFFF7B77.toInt(),
            0xFFFFA552.toInt(),
            0xFFF2C85B.toInt(),
            0xFF5CD18E.toInt(),
            0xFF58CDD6.toInt(),
            0xFF6FA4FF.toInt(),
            0xFFC292FA.toInt(),
        )

        fun defaultPalette(): WidgetThemePalette = WidgetThemePalette(
            lightSurface = 0xFFFFFFFF.toInt(),
            lightOnSurface = 0xFF1C1C1E.toInt(),
            lightSecondary = 0xFF6E6E73.toInt(),
            lightPrimary = 0xFF007AFF.toInt(),
            darkSurface = 0xFF1C1C1E.toInt(),
            darkOnSurface = 0xFFF5F5F7.toInt(),
            darkSecondary = 0xFFAEAEB2.toInt(),
            darkPrimary = 0xFF0A84FF.toInt(),
            themeMode = "system",
            pureBlack = false,
            lightSubjectColors = DEFAULT_LIGHT_SUBJECT_COLORS,
            darkSubjectColors = DEFAULT_DARK_SUBJECT_COLORS,
        )

        fun fromJson(obj: JSONObject?): WidgetThemePalette {
            if (obj == null) return defaultPalette()
            val defaults = defaultPalette()
            return WidgetThemePalette(
                lightSurface = obj.optInt("lightSurface", defaults.lightSurface),
                lightOnSurface = obj.optInt("lightOnSurface", defaults.lightOnSurface),
                lightSecondary = obj.optInt("lightSecondary", defaults.lightSecondary),
                lightPrimary = obj.optInt("lightPrimary", defaults.lightPrimary),
                darkSurface = obj.optInt("darkSurface", defaults.darkSurface),
                darkOnSurface = obj.optInt("darkOnSurface", defaults.darkOnSurface),
                darkSecondary = obj.optInt("darkSecondary", defaults.darkSecondary),
                darkPrimary = obj.optInt("darkPrimary", defaults.darkPrimary),
                themeMode = obj.optString("themeMode", defaults.themeMode),
                pureBlack = obj.optBoolean("pureBlack", false),
                lightSubjectColors = readIntArray(obj.optJSONArray("lightSubjectColors"), defaults.lightSubjectColors),
                darkSubjectColors = readIntArray(obj.optJSONArray("darkSubjectColors"), defaults.darkSubjectColors),
            )
        }

        private fun readIntArray(arr: JSONArray?, fallback: List<Int>): List<Int> {
            if (arr == null || arr.length() == 0) return fallback
            return buildList {
                for (i in 0 until arr.length()) {
                    add(arr.optInt(i))
                }
            }
        }
    }
}

internal data class WidgetSnapshot(
    val schemaVersion: Int,
    val generatedAtEpochMs: Long,
    val accountKey: String,
    val semesterId: String,
    val currentWeek: Int,
    val maxWeek: Int,
    val hasTimetable: Boolean,
    val isPluginTimetable: Boolean,
    val weeks: List<WidgetWeekData>,
    val scheduleItems: List<WidgetScheduleItem>,
    val homeworkItems: List<WidgetHomeworkItem>,
    val homeworkIncluded: Boolean,
    val pendingTodoCount: Int,
    val theme: WidgetThemePalette,
) {
    fun toJsonString(): String = JSONObject().apply {
        put("schemaVersion", schemaVersion)
        put("generatedAtEpochMs", generatedAtEpochMs)
        put("accountKey", accountKey)
        put("semesterId", semesterId)
        put("currentWeek", currentWeek)
        put("maxWeek", maxWeek)
        put("hasTimetable", hasTimetable)
        put("isPluginTimetable", isPluginTimetable)
        put("weeks", JSONArray().apply { weeks.forEach { put(it.toJson()) } })
        put("scheduleItems", JSONArray().apply { scheduleItems.forEach { put(it.toJson()) } })
        put("homeworkItems", JSONArray().apply { homeworkItems.forEach { put(it.toJson()) } })
        put("homeworkIncluded", homeworkIncluded)
        put("pendingTodoCount", pendingTodoCount)
        put("theme", theme.toJson())
    }.toString()

    companion object {
        fun fromJsonString(raw: String?): WidgetSnapshot? {
            if (raw.isNullOrBlank()) return null
            return runCatching {
                val obj = JSONObject(raw)
                val schemaVersion = obj.optInt("schemaVersion", 0)
                if (schemaVersion != 1) return null
                val weeksJson = obj.optJSONArray("weeks")
                val weeks = buildList {
                    if (weeksJson != null) {
                        for (i in 0 until weeksJson.length()) {
                            weeksJson.optJSONObject(i)?.let { add(WidgetWeekData.fromJson(it)) }
                        }
                    }
                }
                val scheduleJson = obj.optJSONArray("scheduleItems")
                val scheduleItems = buildList {
                    if (scheduleJson != null) {
                        for (i in 0 until scheduleJson.length()) {
                            scheduleJson.optJSONObject(i)?.let { add(WidgetScheduleItem.fromJson(it)) }
                        }
                    }
                }
                val homeworkJson = obj.optJSONArray("homeworkItems")
                val homeworkItems = buildList {
                    if (homeworkJson != null) {
                        for (i in 0 until homeworkJson.length()) {
                            homeworkJson.optJSONObject(i)?.let { add(WidgetHomeworkItem.fromJson(it)) }
                        }
                    }
                }
                WidgetSnapshot(
                    schemaVersion = schemaVersion,
                    generatedAtEpochMs = obj.optLong("generatedAtEpochMs", 0L),
                    accountKey = obj.optString("accountKey"),
                    semesterId = obj.optString("semesterId"),
                    currentWeek = obj.optInt("currentWeek", 1).coerceAtLeast(1),
                    maxWeek = obj.optInt("maxWeek", 20).coerceAtLeast(1),
                    hasTimetable = obj.optBoolean("hasTimetable", weeks.isNotEmpty()),
                    isPluginTimetable = obj.optBoolean("isPluginTimetable", false),
                    weeks = weeks,
                    scheduleItems = scheduleItems,
                    homeworkItems = homeworkItems,
                    homeworkIncluded = obj.optBoolean("homeworkIncluded", true),
                    pendingTodoCount = obj.optInt("pendingTodoCount", 0).coerceAtLeast(0),
                    theme = WidgetThemePalette.fromJson(obj.optJSONObject("theme")),
                )
            }.getOrNull()
        }

        /**
         * 静态映射到双套 10 张情景插画/贴纸资源，防止 R8 资源缩减误删，严禁使用 resources.getIdentifier。
         */
        fun artDrawableRes(artKey: String, artStyle: String = WidgetInstancePrefs.ART_STYLE_CLAY): Int? {
            if (artStyle == WidgetInstancePrefs.ART_STYLE_NONE) return null
            if (artStyle == WidgetInstancePrefs.ART_STYLE_STICKER) {
                return when (artKey) {
                    "day_finished" -> R.drawable.widget_sticker_day_finished
                    "departure" -> R.drawable.widget_sticker_departure
                    "free_day" -> R.drawable.widget_sticker_free_day
                    "in_class" -> R.drawable.widget_sticker_in_class
                    "long_gap" -> R.drawable.widget_sticker_long_gap
                    "morning" -> R.drawable.widget_sticker_morning
                    "night" -> R.drawable.widget_sticker_night
                    "noon" -> R.drawable.widget_sticker_noon
                    "waiting" -> R.drawable.widget_sticker_waiting
                    "weekend" -> R.drawable.widget_sticker_weekend
                    else -> R.drawable.widget_sticker_free_day
                }
            }
            return when (artKey) {
                "day_finished" -> R.drawable.widget_art_day_finished
                "departure" -> R.drawable.widget_art_departure
                "free_day" -> R.drawable.widget_art_free_day
                "in_class" -> R.drawable.widget_art_in_class
                "long_gap" -> R.drawable.widget_art_long_gap
                "morning" -> R.drawable.widget_art_morning
                "night" -> R.drawable.widget_art_night
                "noon" -> R.drawable.widget_art_noon
                "waiting" -> R.drawable.widget_art_waiting
                "weekend" -> R.drawable.widget_art_weekend
                else -> R.drawable.widget_art_free_day
            }
        }
    }
}

/**
 * 单个桌面小组件实例的独立配置。
 */
internal data class WidgetInstancePrefs(
    val widgetKind: String = "",
    val weekOffset: Int = 0,
    val showWeekend: Boolean? = null,
    val backgroundMode: String = BG_MODE_THEME,
    val customBackgroundColor: Int = DEFAULT_CUSTOM_BG_COLOR,
    val backgroundAlpha: Float = 0.96f,
    val backgroundImagePath: String? = null,
    val scrimAlpha: Float = 0.0f,
    val cornerRadiusDp: Float = 22f,
    val fontScale: Float = 1.0f,
    val customTextColor: Int? = null,
    val artStyle: String = ART_STYLE_CLAY,
    val shortcutSlot1: String = "",
    val shortcutSlot2: String = "",
) {
    fun toMap(appWidgetId: Int, resolvedKind: String): Map<String, Any?> = mapOf(
        "appWidgetId" to appWidgetId,
        "widgetKind" to resolvedKind.ifBlank { widgetKind },
        "weekOffset" to weekOffset,
        "showWeekend" to showWeekend,
        "backgroundMode" to backgroundMode,
        "customBackgroundColor" to customBackgroundColor,
        "backgroundAlpha" to backgroundAlpha.toDouble(),
        "backgroundImagePath" to backgroundImagePath,
        "scrimAlpha" to scrimAlpha.toDouble(),
        "cornerRadiusDp" to cornerRadiusDp.toDouble(),
        "fontScale" to fontScale.toDouble(),
        "customTextColor" to customTextColor,
        "artStyle" to artStyle,
        "shortcutSlot1" to shortcutSlot1,
        "shortcutSlot2" to shortcutSlot2,
    )

    companion object {
        const val KIND_NEXT_COURSE = "next_course"
        const val KIND_TODAY_HUB = "today_hub"
        const val KIND_WEEK_GRID = "week_grid"

        const val BG_MODE_THEME = "theme"
        const val BG_MODE_COLOR = "color"
        const val BG_MODE_IMAGE = "image"

        const val ART_STYLE_CLAY = "clay"
        const val ART_STYLE_STICKER = "sticker"
        const val ART_STYLE_NONE = "none"

        const val DEFAULT_CUSTOM_BG_COLOR: Int = 0xFFFFFFFF.toInt()

        fun normalizeBackgroundMode(raw: String?): String = when (raw) {
            BG_MODE_COLOR, BG_MODE_IMAGE -> raw
            else -> BG_MODE_THEME
        }

        fun normalizeArtStyle(raw: String?): String = when (raw) {
            ART_STYLE_STICKER, ART_STYLE_NONE -> raw
            else -> ART_STYLE_CLAY
        }

        fun fromMap(map: Map<*, *>, current: WidgetInstancePrefs): WidgetInstancePrefs {
            val kind = (map["widgetKind"] as? String)?.takeIf(String::isNotBlank) ?: current.widgetKind
            val bgMode = if (map.containsKey("backgroundMode")) {
                normalizeBackgroundMode(map["backgroundMode"] as? String)
            } else {
                current.backgroundMode
            }
            val customBg = (map["customBackgroundColor"] as? Number)?.toInt() ?: current.customBackgroundColor
            val bgAlpha = (map["backgroundAlpha"] as? Number)?.toFloat()?.coerceIn(0.0f, 1.0f)
                ?: current.backgroundAlpha
            val hasImageKey = map.containsKey("backgroundImagePath")
            val bgImagePath = if (hasImageKey) {
                (map["backgroundImagePath"] as? String)?.takeIf(String::isNotBlank)
            } else {
                current.backgroundImagePath
            }
            val scrim = (map["scrimAlpha"] as? Number)?.toFloat()?.coerceIn(0.0f, 0.75f)
                ?: current.scrimAlpha
            val radius = (map["cornerRadiusDp"] as? Number)?.toFloat()?.coerceIn(8f, 28f)
                ?: current.cornerRadiusDp
            val scale = (map["fontScale"] as? Number)?.toFloat()?.coerceIn(0.85f, 1.20f)
                ?: current.fontScale
            val hasTextColorKey = map.containsKey("customTextColor")
            val textColor = if (hasTextColorKey) {
                (map["customTextColor"] as? Number)?.toInt()
            } else {
                current.customTextColor
            }
            val art = if (map.containsKey("artStyle")) {
                normalizeArtStyle(map["artStyle"] as? String)
            } else {
                current.artStyle
            }
            val slot1 = (map["shortcutSlot1"] as? String)?.trim() ?: current.shortcutSlot1
            val slot2 = (map["shortcutSlot2"] as? String)?.trim() ?: current.shortcutSlot2
            val hasShowWeekendKey = map.containsKey("showWeekend")
            val showWeekend = if (hasShowWeekendKey) {
                map["showWeekend"] as? Boolean
            } else {
                current.showWeekend
            }
            return current.copy(
                widgetKind = kind,
                showWeekend = showWeekend,
                backgroundMode = bgMode,
                customBackgroundColor = customBg,
                backgroundAlpha = bgAlpha,
                backgroundImagePath = bgImagePath,
                scrimAlpha = scrim,
                cornerRadiusDp = radius,
                fontScale = scale,
                customTextColor = textColor,
                artStyle = art,
                shortcutSlot1 = slot1,
                shortcutSlot2 = slot2,
            )
        }
    }
}
