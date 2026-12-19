package com.fireflyneko.hatucampushub

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.content.res.Configuration
import android.graphics.Bitmap
import android.graphics.Canvas
import android.graphics.Color
import android.graphics.Paint
import android.graphics.RectF
import android.graphics.Typeface
import android.net.Uri
import android.os.Bundle
import android.text.TextPaint
import android.text.TextUtils
import android.util.TypedValue
import android.view.View
import android.widget.RemoteViews
import java.time.LocalDate
import java.time.LocalTime
import java.time.ZoneId
import java.time.ZonedDateTime
import java.time.temporal.ChronoUnit
import kotlin.math.max
import kotlin.math.min
import kotlin.math.roundToInt
import kotlin.math.sqrt

internal object WidgetRenderer {
    private val SHANGHAI_ZONE: ZoneId = ZoneId.of("Asia/Shanghai")

    // 网格 Bitmap 严格控制在 <= 156,000 像素（<= 624 KB ARGB_8888），与 backdrop（<= 168 KB）合计 < 850 KB。
    private const val MAX_GRID_PIXELS = 156_000
    private val WEEKDAY_LABELS = arrayOf("一", "二", "三", "四", "五", "六", "日")
    private val WHITESPACE_REGEX = Regex("\\s+")
    private val CAMPUS_PREFIX_REGEX = Regex(
        "^(?:东校区|西校区|南校区|北校区|主校区|新校区|老校区|东区|西区|南区|北区)[\\s·\\-]*",
    )
    private val TEACHING_BUILDING_PREFIX_REGEX = Regex("^教学楼[\\s·\\-]*")
    private val LAB_BUILDING_PREFIX_REGEX = Regex("^实验楼\\s*(?=\\S)")
    private val BUILDING_SUFFIX_BEFORE_ROOM_REGEX = Regex(
        "^([\\u4e00-\\u9fa5]{1,3})楼\\s*(?=[A-Za-z0-9#\\-])",
    )
    private val CJK_ALNUM_SPACE_REGEX = Regex("([\\u4e00-\\u9fa5])\\s+([A-Za-z0-9])")

    internal fun compactRoomLabel(location: String): String {
        val original = location.trim()
        if (original.isEmpty()) return ""
        var compact = original.replace(WHITESPACE_REGEX, " ")
        compact = compact.replace(CAMPUS_PREFIX_REGEX, "")
        compact = compact.replace(TEACHING_BUILDING_PREFIX_REGEX, "")
        compact = compact.replace(LAB_BUILDING_PREFIX_REGEX, "实验")
        compact = compact.replace(BUILDING_SUFFIX_BEFORE_ROOM_REGEX, "$1")
        compact = compact.replace(CJK_ALNUM_SPACE_REGEX, "$1$2")
        compact = compact.trim()
        return compact.ifEmpty { original }
    }

    fun resolveWidgetKind(context: Context, appWidgetId: Int): String {
        val manager = AppWidgetManager.getInstance(context)
        val className = runCatching {
            manager.getAppWidgetInfo(appWidgetId)?.provider?.className
        }.getOrNull()
        return when (className) {
            TodayHubWidgetProvider::class.java.name -> WidgetInstancePrefs.KIND_TODAY_HUB
            WeekGridWidgetProvider::class.java.name -> WidgetInstancePrefs.KIND_WEEK_GRID
            NextCourseWidgetProvider::class.java.name -> WidgetInstancePrefs.KIND_NEXT_COURSE
            else -> WidgetStore.readPrefs(context, appWidgetId).widgetKind
                .ifBlank { WidgetInstancePrefs.KIND_NEXT_COURSE }
        }
    }

    fun renderById(
        context: Context,
        appWidgetId: Int,
        fallbackKind: String? = null,
        snapshot: WidgetSnapshot? = WidgetStore.loadSnapshot(context),
    ) {
        if (appWidgetId == AppWidgetManager.INVALID_APPWIDGET_ID || appWidgetId <= 0) return
        val manager = AppWidgetManager.getInstance(context)
        val kind = fallbackKind?.takeIf(String::isNotBlank) ?: resolveWidgetKind(context, appWidgetId)
        when (kind) {
            WidgetInstancePrefs.KIND_TODAY_HUB -> renderTodayHub(context, manager, appWidgetId, snapshot)
            WidgetInstancePrefs.KIND_WEEK_GRID -> renderWeekGrid(context, manager, appWidgetId, snapshot)
            else -> renderNextCourse(context, manager, appWidgetId, snapshot)
        }
    }

    fun refreshAllFromStore(context: Context) {
        val snapshot = WidgetStore.loadSnapshot(context)
        val manager = AppWidgetManager.getInstance(context)

        val nextIds = manager.getAppWidgetIds(ComponentName(context, NextCourseWidgetProvider::class.java))
        for (id in nextIds) {
            renderNextCourse(context, manager, id, snapshot)
        }
        val hubIds = manager.getAppWidgetIds(ComponentName(context, TodayHubWidgetProvider::class.java))
        for (id in hubIds) {
            renderTodayHub(context, manager, id, snapshot)
        }
        val gridIds = manager.getAppWidgetIds(ComponentName(context, WeekGridWidgetProvider::class.java))
        for (id in gridIds) {
            renderWeekGrid(context, manager, id, snapshot)
        }
        WidgetAlarms.reschedule(context)
    }

    fun renderNextCourse(
        context: Context,
        manager: AppWidgetManager,
        appWidgetId: Int,
        snapshot: WidgetSnapshot? = WidgetStore.loadSnapshot(context),
    ) {
        val views = RemoteViews(context.packageName, R.layout.widget_next_course)
        val prefs = WidgetStore.readPrefs(context, appWidgetId)
        val colors = resolveColors(context, snapshot)
        val backdropDark = WidgetBackdropRenderer.isDarkBackdrop(prefs, colors.isDark)
        val textPalette = resolveEffectiveTextColors(colors, prefs, backdropDark)
        val density = context.resources.displayMetrics.density
        val size = widgetPixelSize(manager, appWidgetId, density, defaultWidthDp = 156, defaultHeightDp = 156)

        val backdrop = WidgetBackdropRenderer.render(
            context = context,
            widthPx = size.first,
            heightPx = size.second,
            cornerRadiusPx = prefs.cornerRadiusDp * density,
            surfaceColor = colors.surface,
            backgroundMode = prefs.backgroundMode,
            customBackgroundColor = prefs.customBackgroundColor,
            alpha = prefs.backgroundAlpha,
            scrimAlpha = prefs.scrimAlpha,
            isDark = backdropDark,
            backgroundImagePath = WidgetStore.sanitizeBackgroundPath(context, prefs.backgroundImagePath),
        )
        views.setImageViewBitmap(R.id.widget_backdrop, backdrop)

        views.setTextColor(R.id.widget_next_status, textPalette.accent)
        views.setTextColor(R.id.widget_next_title, textPalette.primary)
        views.setTextColor(R.id.widget_next_subtitle, textPalette.secondary)
        views.setTextColor(R.id.widget_next_meta, textPalette.secondary)

        val scale = prefs.fontScale
        views.setTextViewTextSize(R.id.widget_next_status, TypedValue.COMPLEX_UNIT_SP, 11f * scale)
        views.setTextViewTextSize(R.id.widget_next_title, TypedValue.COMPLEX_UNIT_SP, 15f * scale)
        views.setTextViewTextSize(R.id.widget_next_subtitle, TypedValue.COMPLEX_UNIT_SP, 12f * scale)
        views.setTextViewTextSize(R.id.widget_next_meta, TypedValue.COMPLEX_UNIT_SP, 11f * scale)

        val pendingCount = snapshot?.pendingTodoCount ?: 0
        if (pendingCount > 0) {
            views.setViewVisibility(R.id.widget_next_badge, View.VISIBLE)
            views.setTextViewText(
                R.id.widget_next_badge,
                if (pendingCount > 99) "99+" else pendingCount.toString(),
            )
        } else {
            views.setViewVisibility(R.id.widget_next_badge, View.GONE)
        }

        val now = ZonedDateTime.now(SHANGHAI_ZONE)
        val today = now.toLocalDate()
        val nowTime = now.toLocalTime()

        var openIntent = buildOpenTargetIntent(context, "timetable", appWidgetId * 100 + 1)

        if (snapshot == null || !snapshot.hasTimetable) {
            views.setTextViewText(R.id.widget_next_status, context.getString(R.string.widget_label_next_course))
            views.setTextViewText(R.id.widget_next_title, context.getString(R.string.widget_empty_timetable_title))
            views.setTextViewText(R.id.widget_next_subtitle, context.getString(R.string.widget_empty_timetable_subtitle))
            views.setTextViewText(R.id.widget_next_meta, "")
            applyArtView(views, R.id.widget_next_art, "free_day", prefs.artStyle)
        } else {
            val todayBundle = coursesForDate(snapshot, today)
            val tomorrowBundle = coursesForDate(snapshot, today.plusDays(1))
            val state = evaluateNextCourseState(today, nowTime, todayBundle.courses, tomorrowBundle.courses)
            views.setTextViewText(R.id.widget_next_status, state.statusLabel)
            views.setTextViewText(R.id.widget_next_title, state.title)
            views.setTextViewText(R.id.widget_next_subtitle, state.subtitle)
            views.setTextViewText(R.id.widget_next_meta, state.meta)
            applyArtView(views, R.id.widget_next_art, state.artKey, prefs.artStyle)
            val targetCourse = state.course
            if (targetCourse != null && !snapshot.isPluginTimetable && snapshot.semesterId.isNotBlank()) {
                val targetDate = if (state.isTomorrow) today.plusDays(1) else today
                val targetWeek = if (state.isTomorrow) tomorrowBundle.weekNumber else todayBundle.weekNumber
                openIntent = buildOpenCourseIntent(
                    context = context,
                    requestCode = appWidgetId * 100 + 2,
                    accountKey = snapshot.accountKey,
                    semesterId = snapshot.semesterId,
                    week = targetWeek,
                    dateIso = targetDate.toString(),
                    courseId = targetCourse.id,
                )
            }
        }

        views.setOnClickPendingIntent(R.id.widget_root, openIntent)
        manager.updateAppWidget(appWidgetId, views)
    }

    fun renderTodayHub(
        context: Context,
        manager: AppWidgetManager,
        appWidgetId: Int,
        snapshot: WidgetSnapshot? = WidgetStore.loadSnapshot(context),
    ) {
        val views = RemoteViews(context.packageName, R.layout.widget_today_hub)
        val prefs = WidgetStore.readPrefs(context, appWidgetId)
        val colors = resolveColors(context, snapshot)
        val backdropDark = WidgetBackdropRenderer.isDarkBackdrop(prefs, colors.isDark)
        val textPalette = resolveEffectiveTextColors(colors, prefs, backdropDark)
        val density = context.resources.displayMetrics.density
        val size = widgetPixelSize(manager, appWidgetId, density, defaultWidthDp = 320, defaultHeightDp = 156)

        val backdrop = WidgetBackdropRenderer.render(
            context = context,
            widthPx = size.first,
            heightPx = size.second,
            cornerRadiusPx = prefs.cornerRadiusDp * density,
            surfaceColor = colors.surface,
            backgroundMode = prefs.backgroundMode,
            customBackgroundColor = prefs.customBackgroundColor,
            alpha = prefs.backgroundAlpha,
            scrimAlpha = prefs.scrimAlpha,
            isDark = backdropDark,
            backgroundImagePath = WidgetStore.sanitizeBackgroundPath(context, prefs.backgroundImagePath),
        )
        views.setImageViewBitmap(R.id.widget_backdrop, backdrop)

        val scale = prefs.fontScale
        views.setTextColor(R.id.hub_courses_header, textPalette.accent)
        views.setTextColor(R.id.hub_courses_empty, textPalette.secondary)
        views.setTextColor(R.id.hub_todos_header, textPalette.accent)
        views.setTextColor(R.id.hub_todos_empty, textPalette.secondary)
        views.setTextViewTextSize(R.id.hub_courses_header, TypedValue.COMPLEX_UNIT_SP, 11f * scale)
        views.setTextViewTextSize(R.id.hub_courses_empty, TypedValue.COMPLEX_UNIT_SP, 12f * scale)
        views.setTextViewTextSize(R.id.hub_todos_header, TypedValue.COMPLEX_UNIT_SP, 11f * scale)
        views.setTextViewTextSize(R.id.hub_todos_empty, TypedValue.COMPLEX_UNIT_SP, 11.5f * scale)

        val now = ZonedDateTime.now(SHANGHAI_ZONE)
        val today = now.toLocalDate()
        val nowTime = now.toLocalTime()

        // 左区（55%）：最多 3 张带学科色竖条的课程子卡片 + 轻量情景贴图
        val courseSlots = arrayOf(
            CourseCardSlot(R.id.hub_course_1, R.id.hub_course_bar_1, R.id.hub_course_title_1, R.id.hub_course_meta_1),
            CourseCardSlot(R.id.hub_course_2, R.id.hub_course_bar_2, R.id.hub_course_title_2, R.id.hub_course_meta_2),
            CourseCardSlot(R.id.hub_course_3, R.id.hub_course_bar_3, R.id.hub_course_title_3, R.id.hub_course_meta_3),
        )

        val openTimetable = buildOpenTargetIntent(context, "timetable", appWidgetId * 100 + 1)
        views.setOnClickPendingIntent(R.id.hub_courses_header, openTimetable)
        views.setOnClickPendingIntent(R.id.hub_courses_empty, openTimetable)

        if (snapshot == null || !snapshot.hasTimetable) {
            views.setTextViewText(R.id.hub_courses_header, context.getString(R.string.widget_hub_today_courses))
            views.setViewVisibility(R.id.hub_courses_empty, View.VISIBLE)
            views.setTextViewText(R.id.hub_courses_empty, context.getString(R.string.widget_empty_timetable_title))
            applyArtView(views, R.id.hub_art, "free_day", prefs.artStyle)
            for (slot in courseSlots) {
                views.setViewVisibility(slot.cardId, View.GONE)
            }
        } else {
            val todayBundle = coursesForDate(snapshot, today)
            val tomorrowBundle = coursesForDate(snapshot, today.plusDays(1))
            val artState = evaluateNextCourseState(today, nowTime, todayBundle.courses, tomorrowBundle.courses)
            applyArtView(views, R.id.hub_art, artState.artKey, prefs.artStyle)

            val remainingToday = todayBundle.courses.filter { !isCourseEnded(it, nowTime) }
            val showTomorrow = remainingToday.isEmpty()
            val targetDate = if (showTomorrow) today.plusDays(1) else today
            val displayBundle = if (showTomorrow) tomorrowBundle else todayBundle
            val displayCourses = if (showTomorrow) displayBundle.courses else remainingToday

            views.setTextViewText(
                R.id.hub_courses_header,
                context.getString(
                    if (showTomorrow) R.string.widget_hub_tomorrow_preview else R.string.widget_hub_today_courses,
                ),
            )
            if (displayCourses.isEmpty()) {
                views.setViewVisibility(R.id.hub_courses_empty, View.VISIBLE)
                views.setTextViewText(
                    R.id.hub_courses_empty,
                    context.getString(
                        if (showTomorrow) R.string.widget_no_courses_tomorrow else R.string.widget_no_courses_today,
                    ),
                )
                for (slot in courseSlots) {
                    views.setViewVisibility(slot.cardId, View.GONE)
                }
            } else {
                views.setViewVisibility(R.id.hub_courses_empty, View.GONE)
                val visible = displayCourses.take(courseSlots.size)
                val subjectPalette = if (backdropDark) {
                    WidgetThemePalette.DEFAULT_DARK_SUBJECT_COLORS
                } else {
                    colors.subjectColors
                }
                for (index in courseSlots.indices) {
                    val slot = courseSlots[index]
                    if (index >= visible.size) {
                        views.setViewVisibility(slot.cardId, View.GONE)
                        continue
                    }
                    val course = visible[index]
                    views.setViewVisibility(slot.cardId, View.VISIBLE)
                    val accent = subjectPalette[course.colorIndex % subjectPalette.size]
                    views.setInt(slot.barId, "setBackgroundColor", accent)
                    views.setTextViewText(slot.titleId, course.name)
                    val isHighlight = !showTomorrow && index == 0
                    views.setTextColor(
                        slot.titleId,
                        if (isHighlight && prefs.customTextColor == null) textPalette.accent else textPalette.primary,
                    )
                    views.setTextColor(slot.metaId, textPalette.secondary)
                    views.setTextViewTextSize(slot.titleId, TypedValue.COMPLEX_UNIT_SP, 11.5f * scale)
                    views.setTextViewTextSize(slot.metaId, TypedValue.COMPLEX_UNIT_SP, 9.5f * scale)
                    val timePart = formatCourseTime(course)
                    val locPart = if (course.location.isNotBlank()) " · ${course.location}" else ""
                    views.setTextViewText(slot.metaId, "$timePart$locPart")
                    val clickIntent = if (!snapshot.isPluginTimetable && snapshot.semesterId.isNotBlank()) {
                        buildOpenCourseIntent(
                            context = context,
                            requestCode = appWidgetId * 100 + 10 + index,
                            accountKey = snapshot.accountKey,
                            semesterId = snapshot.semesterId,
                            week = displayBundle.weekNumber,
                            dateIso = targetDate.toString(),
                            courseId = course.id,
                        )
                    } else {
                        openTimetable
                    }
                    views.setOnClickPendingIntent(slot.cardId, clickIntent)
                }
            }
        }

        // 右上区：最多 3 条混合待办与作业（个人日程桌面直勾，作业只读跳转）
        val todoSlots = arrayOf(
            TodoSlot(R.id.hub_todo_1, R.id.hub_todo_icon_1, R.id.hub_todo_text_1, R.id.hub_todo_title_1, R.id.hub_todo_meta_1),
            TodoSlot(R.id.hub_todo_2, R.id.hub_todo_icon_2, R.id.hub_todo_text_2, R.id.hub_todo_title_2, R.id.hub_todo_meta_2),
            TodoSlot(R.id.hub_todo_3, R.id.hub_todo_icon_3, R.id.hub_todo_text_3, R.id.hub_todo_title_3, R.id.hub_todo_meta_3),
        )

        val openSchedule = buildOpenTargetIntent(context, "schedule", appWidgetId * 100 + 2)
        views.setOnClickPendingIntent(R.id.hub_todos_header, openSchedule)
        views.setOnClickPendingIntent(R.id.hub_todos_empty, openSchedule)

        val pendingCount = snapshot?.pendingTodoCount ?: 0
        views.setTextViewText(
            R.id.hub_todos_header,
            if (pendingCount > 0) {
                context.getString(R.string.widget_hub_todos_with_count, pendingCount)
            } else {
                context.getString(R.string.widget_hub_todos)
            },
        )

        val mixedTodos = buildMixedHubTodos(snapshot, maxItems = todoSlots.size)
        if (mixedTodos.isEmpty()) {
            views.setViewVisibility(R.id.hub_todos_empty, View.VISIBLE)
            for (slot in todoSlots) {
                views.setViewVisibility(slot.rowId, View.GONE)
            }
        } else {
            views.setViewVisibility(R.id.hub_todos_empty, View.GONE)
            for (index in todoSlots.indices) {
                val slot = todoSlots[index]
                if (index >= mixedTodos.size) {
                    views.setViewVisibility(slot.rowId, View.GONE)
                    continue
                }
                views.setViewVisibility(slot.rowId, View.VISIBLE)
                views.setTextViewTextSize(slot.titleId, TypedValue.COMPLEX_UNIT_SP, 11f * scale)
                views.setTextViewTextSize(slot.metaId, TypedValue.COMPLEX_UNIT_SP, 9f * scale)
                when (val entry = mixedTodos[index]) {
                    is HubTodoEntry.Schedule -> {
                        val item = entry.item
                        views.setImageViewResource(
                            slot.iconId,
                            if (item.done) R.drawable.widget_checkbox_checked else R.drawable.widget_checkbox_unchecked,
                        )
                        views.setTextViewText(slot.titleId, item.title)
                        views.setTextColor(
                            slot.titleId,
                            if (item.done) textPalette.secondary else textPalette.primary,
                        )
                        val meta = when {
                            item.overdue -> context.getString(R.string.widget_tag_overdue)
                            item.timeLabel.isNotBlank() -> item.timeLabel
                            else -> context.getString(R.string.widget_tag_today)
                        }
                        views.setTextViewText(slot.metaId, meta)
                        views.setTextColor(
                            slot.metaId,
                            if (item.overdue && !item.done) 0xFFD9534F.toInt() else textPalette.secondary,
                        )
                        val toggleIntent = buildToggleScheduleIntent(
                            context = context,
                            requestCode = appWidgetId * 100 + 40 + index,
                            accountKey = snapshot?.accountKey.orEmpty(),
                            taskId = item.id,
                            dateText = item.dateText,
                        )
                        views.setOnClickPendingIntent(slot.iconId, toggleIntent)
                        val focusIntent = buildOpenScheduleIntent(
                            context = context,
                            requestCode = appWidgetId * 100 + 60 + index,
                            accountKey = snapshot?.accountKey.orEmpty(),
                            taskId = item.id,
                            dateText = item.dateText,
                        )
                        views.setOnClickPendingIntent(slot.textAreaId, focusIntent)
                    }
                    is HubTodoEntry.Homework -> {
                        val item = entry.item
                        views.setImageViewResource(slot.iconId, R.drawable.widget_ic_homework)
                        views.setTextViewText(slot.titleId, item.title)
                        views.setTextColor(slot.titleId, textPalette.primary)
                        val meta = buildString {
                            if (item.courseName.isNotBlank()) append(item.courseName)
                            if (item.deadlineLabel.isNotBlank()) {
                                if (isNotEmpty()) append(" · ")
                                append(item.deadlineLabel)
                            }
                        }
                        views.setTextViewText(slot.metaId, meta)
                        views.setTextColor(
                            slot.metaId,
                            if (item.urgent) 0xFFD97724.toInt() else textPalette.secondary,
                        )
                        val openHw = buildOpenTargetIntent(context, "homework", appWidgetId * 100 + 80 + index)
                        views.setOnClickPendingIntent(slot.iconId, openHw)
                        views.setOnClickPendingIntent(slot.textAreaId, openHw)
                    }
                }
            }
        }

        // 右下区：2 个等宽快捷槽（空槽显示虚线 + 点击直达配置页，已配置显示功能简称直达功能）
        bindShortcutSlot(
            context = context,
            views = views,
            appWidgetId = appWidgetId,
            slotIndex = 1,
            shortcutId = prefs.shortcutSlot1,
            containerId = R.id.hub_shortcut_1,
            iconId = R.id.hub_shortcut_icon_1,
            labelId = R.id.hub_shortcut_label_1,
            textPalette = textPalette,
            fontScale = scale,
            requestCode = appWidgetId * 100 + 91,
        )
        bindShortcutSlot(
            context = context,
            views = views,
            appWidgetId = appWidgetId,
            slotIndex = 2,
            shortcutId = prefs.shortcutSlot2,
            containerId = R.id.hub_shortcut_2,
            iconId = R.id.hub_shortcut_icon_2,
            labelId = R.id.hub_shortcut_label_2,
            textPalette = textPalette,
            fontScale = scale,
            requestCode = appWidgetId * 100 + 92,
        )

        manager.updateAppWidget(appWidgetId, views)
    }

    fun renderWeekGrid(
        context: Context,
        manager: AppWidgetManager,
        appWidgetId: Int,
        snapshot: WidgetSnapshot? = WidgetStore.loadSnapshot(context),
    ) {
        val views = RemoteViews(context.packageName, R.layout.widget_week_grid)
        val prefs = WidgetStore.readPrefs(context, appWidgetId)
        val colors = resolveColors(context, snapshot)
        val backdropDark = WidgetBackdropRenderer.isDarkBackdrop(prefs, colors.isDark)
        val textPalette = resolveEffectiveTextColors(colors, prefs, backdropDark)
        val density = context.resources.displayMetrics.density
        val size = widgetPixelSize(manager, appWidgetId, density, defaultWidthDp = 320, defaultHeightDp = 340)

        val backdrop = WidgetBackdropRenderer.render(
            context = context,
            widthPx = size.first,
            heightPx = size.second,
            cornerRadiusPx = prefs.cornerRadiusDp * density,
            surfaceColor = colors.surface,
            backgroundMode = prefs.backgroundMode,
            customBackgroundColor = prefs.customBackgroundColor,
            alpha = prefs.backgroundAlpha,
            scrimAlpha = prefs.scrimAlpha,
            isDark = backdropDark,
            backgroundImagePath = WidgetStore.sanitizeBackgroundPath(context, prefs.backgroundImagePath),
        )
        views.setImageViewBitmap(R.id.widget_backdrop, backdrop)

        views.setTextColor(R.id.grid_title_week, textPalette.primary)
        views.setTextViewTextSize(R.id.grid_title_week, TypedValue.COMPLEX_UNIT_SP, 13f * prefs.fontScale)
        views.setTextColor(R.id.grid_empty, textPalette.secondary)
        views.setInt(R.id.grid_btn_prev, "setColorFilter", textPalette.secondary)
        views.setInt(R.id.grid_btn_next, "setColorFilter", textPalette.secondary)
        views.setInt(R.id.grid_btn_refresh, "setColorFilter", textPalette.secondary)

        views.setOnClickPendingIntent(
            R.id.grid_btn_prev,
            buildWeekOffsetIntent(context, appWidgetId, delta = -1, reset = false, requestCode = appWidgetId * 100 + 1),
        )
        views.setOnClickPendingIntent(
            R.id.grid_title_week,
            buildWeekOffsetIntent(context, appWidgetId, delta = 0, reset = true, requestCode = appWidgetId * 100 + 2),
        )
        views.setOnClickPendingIntent(
            R.id.grid_btn_next,
            buildWeekOffsetIntent(context, appWidgetId, delta = 1, reset = false, requestCode = appWidgetId * 100 + 3),
        )
        views.setOnClickPendingIntent(
            R.id.grid_btn_refresh,
            buildRefreshIntent(context, requestCode = appWidgetId * 100 + 4),
        )

        val openTimetable = buildOpenTargetIntent(context, "timetable", appWidgetId * 100 + 5)
        views.setOnClickPendingIntent(R.id.grid_canvas, openTimetable)
        views.setOnClickPendingIntent(R.id.grid_empty, openTimetable)

        if (snapshot == null || !snapshot.hasTimetable) {
            views.setTextViewText(R.id.grid_title_week, context.getString(R.string.widget_name_week_grid))
            views.setViewVisibility(R.id.grid_canvas, View.GONE)
            views.setViewVisibility(R.id.grid_empty, View.VISIBLE)
            manager.updateAppWidget(appWidgetId, views)
            return
        }

        val today = LocalDate.now(SHANGHAI_ZONE)
        val baseWeek = resolveCurrentWeekNumber(snapshot, today)
        val maxWeek = max(snapshot.maxWeek, snapshot.weeks.maxOfOrNull { it.week } ?: 20)
        val targetWeek = (baseWeek + prefs.weekOffset).coerceIn(1, maxWeek)
        val weekData = snapshot.weeks.firstOrNull { it.week == targetWeek }
            ?: WidgetWeekData(week = targetWeek, dates = emptyList(), maxSection = 12, courses = emptyList())

        val title = if (prefs.weekOffset == 0) {
            context.getString(R.string.widget_week_title_current, targetWeek)
        } else {
            context.getString(R.string.widget_week_title_preview, targetWeek)
        }
        views.setTextViewText(R.id.grid_title_week, title)
        views.setViewVisibility(R.id.grid_empty, View.GONE)
        views.setViewVisibility(R.id.grid_canvas, View.VISIBLE)

        val headerHeightPx = (44f * density).roundToInt()
        val rawGridW = max(240, size.first)
        val rawGridH = max(220, size.second - headerHeightPx)
        val rawPixels = rawGridW.toLong() * rawGridH.toLong()
        val gridScale = if (rawPixels > MAX_GRID_PIXELS) {
            sqrt(MAX_GRID_PIXELS.toDouble() / rawPixels.toDouble()).toFloat()
        } else {
            1f
        }
        val gridW = max(200, (rawGridW * gridScale).roundToInt())
        val gridH = max(180, (rawGridH * gridScale).roundToInt())
        val effectiveDensity = max(0.75f, density * gridScale)
        val showWeekend = prefs.showWeekend ?: weekData.courses.any { it.dayOfWeek >= 6 }
        val gridBitmap = drawWeekGridBitmap(
            widthPx = gridW,
            heightPx = gridH,
            density = effectiveDensity,
            weekData = weekData,
            todayIso = today.toString(),
            showWeekend = showWeekend,
            colors = colors,
            textPalette = textPalette,
            backdropDark = backdropDark,
            customTextColor = prefs.customTextColor,
            fontScale = prefs.fontScale,
        )
        views.setImageViewBitmap(R.id.grid_canvas, gridBitmap)
        manager.updateAppWidget(appWidgetId, views)
    }

    private fun applyArtView(
        views: RemoteViews,
        viewId: Int,
        artKey: String?,
        artStyle: String,
    ) {
        val artRes = artKey?.let { WidgetSnapshot.artDrawableRes(it, artStyle) }
        if (artRes != null) {
            views.setViewVisibility(viewId, View.VISIBLE)
            views.setImageViewResource(viewId, artRes)
        } else {
            views.setViewVisibility(viewId, View.GONE)
        }
    }

    private fun bindShortcutSlot(
        context: Context,
        views: RemoteViews,
        appWidgetId: Int,
        slotIndex: Int,
        shortcutId: String,
        containerId: Int,
        iconId: Int,
        labelId: Int,
        textPalette: EffectiveTextColors,
        fontScale: Float,
        requestCode: Int,
    ) {
        val normalized = shortcutId.trim()
        val label = shortcutLabel(context, normalized)
        if (label == null) {
            views.setInt(containerId, "setBackgroundResource", R.drawable.widget_shortcut_empty_bg)
            views.setImageViewResource(iconId, R.drawable.widget_ic_plus)
            views.setInt(iconId, "setColorFilter", textPalette.secondary)
            views.setViewVisibility(labelId, View.GONE)
            views.setOnClickPendingIntent(
                containerId,
                buildConfigureWidgetIntent(
                    context = context,
                    appWidgetId = appWidgetId,
                    widgetKind = WidgetInstancePrefs.KIND_TODAY_HUB,
                    slotIndex = slotIndex,
                    requestCode = requestCode,
                ),
            )
            return
        }
        views.setInt(containerId, "setBackgroundResource", R.drawable.widget_shortcut_pill_bg)
        views.setImageViewResource(iconId, R.drawable.widget_ic_shortcut)
        views.setInt(iconId, "setColorFilter", textPalette.accent)
        views.setViewVisibility(labelId, View.VISIBLE)
        views.setTextViewText(labelId, label)
        views.setTextColor(labelId, textPalette.primary)
        views.setTextViewTextSize(labelId, TypedValue.COMPLEX_UNIT_SP, (10f * fontScale).coerceIn(8.5f, 12.5f))
        views.setOnClickPendingIntent(
            containerId,
            buildShortcutIntent(context, normalized, requestCode),
        )
    }

    private fun shortcutLabel(context: Context, shortcutId: String): String? = when (shortcutId) {
        "classroom" -> context.getString(R.string.widget_shortcut_classroom)
        "ai" -> context.getString(R.string.widget_shortcut_ai)
        "quick_schedule" -> context.getString(R.string.widget_shortcut_quick_schedule)
        "homework" -> context.getString(R.string.widget_shortcut_homework)
        "grades" -> context.getString(R.string.widget_shortcut_grades)
        "cultivate_plan" -> context.getString(R.string.widget_shortcut_cultivate_plan)
        "announcement" -> context.getString(R.string.widget_shortcut_announcement)
        "library" -> context.getString(R.string.widget_shortcut_library)
        "timetable" -> "课表"
        "night_checkin" -> context.getString(R.string.widget_shortcut_night_checkin)
        else -> null
    }

    private fun drawWeekGridBitmap(
        widthPx: Int,
        heightPx: Int,
        density: Float,
        weekData: WidgetWeekData,
        todayIso: String,
        showWeekend: Boolean,
        colors: ResolvedWidgetColors,
        textPalette: EffectiveTextColors,
        backdropDark: Boolean,
        customTextColor: Int?,
        fontScale: Float,
    ): Bitmap {
        val bitmap = Bitmap.createBitmap(widthPx, heightPx, Bitmap.Config.ARGB_8888)
        val canvas = Canvas(bitmap)

        val dayCount = if (showWeekend) 7 else 5
        val isSevenDay = dayCount >= 7
        val sections = weekData.maxSection.coerceIn(8, 14)
        val leftAxisW = max(
            if (isSevenDay) 17.5f * density else 21f * density,
            widthPx * if (isSevenDay) 0.056f else 0.070f,
        )
        val headerH = max(
            if (isSevenDay) 22f * density else 25f * density,
            heightPx * if (isSevenDay) 0.078f else 0.088f,
        )
        val colW = (widthPx - leftAxisW) / dayCount.toFloat()
        val rowH = (heightPx - headerH) / sections.toFloat()

        // 柔和极淡网格线
        val linePaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            color = if (backdropDark) 0x16FFFFFF else 0x10000000
            strokeWidth = max(0.8f, 0.7f * density)
        }
        val todayColPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            color = Color.argb(
                if (backdropDark) 22 else 14,
                Color.red(colors.primary),
                Color.green(colors.primary),
                Color.blue(colors.primary),
            )
            style = Paint.Style.FILL
        }
        val todayPillPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            color = colors.primary
            style = Paint.Style.FILL
        }
        val axisTextPaint = Paint(Paint.ANTI_ALIAS_FLAG or Paint.SUBPIXEL_TEXT_FLAG).apply {
            color = textPalette.secondary
            textSize = ((if (isSevenDay) 8.6f else 9.2f) * density * fontScale).coerceIn(9.0f, 20f)
            textAlign = Paint.Align.CENTER
        }
        val dayTextPaint = Paint(Paint.ANTI_ALIAS_FLAG or Paint.SUBPIXEL_TEXT_FLAG).apply {
            textSize = ((if (isSevenDay) 9.8f else 10.2f) * density * fontScale).coerceIn(10.0f, 23f)
            textAlign = Paint.Align.CENTER
        }

        val todayIndex = weekData.dates.indexOf(todayIso)
        if (todayIndex in 0 until dayCount) {
            val left = leftAxisW + todayIndex * colW
            canvas.drawRect(left, headerH, left + colW, heightPx.toFloat(), todayColPaint)
        }

        // 顶部星期行：今天使用品牌色圆润胶囊
        val dayFontMetrics = dayTextPaint.fontMetrics
        val dayBaselineY = headerH / 2f - (dayFontMetrics.ascent + dayFontMetrics.descent) / 2f
        for (i in 0 until dayCount) {
            val cx = leftAxisW + i * colW + colW / 2f
            val isToday = i == todayIndex
            if (isToday) {
                val pillW = min(colW - 3.5f * density, max(19f * density, colW * 0.64f))
                val pillH = min(headerH - 3.5f * density, 17f * density)
                val pillRect = RectF(
                    cx - pillW / 2f,
                    (headerH - pillH) / 2f,
                    cx + pillW / 2f,
                    (headerH + pillH) / 2f,
                )
                canvas.drawRoundRect(pillRect, pillH / 2f, pillH / 2f, todayPillPaint)
                dayTextPaint.color = Color.WHITE
                dayTextPaint.typeface = Typeface.DEFAULT_BOLD
            } else {
                dayTextPaint.color = textPalette.primary
                dayTextPaint.typeface = Typeface.DEFAULT
            }
            canvas.drawText(WEEKDAY_LABELS[i], cx, dayBaselineY, dayTextPaint)
        }
        canvas.drawLine(0f, headerH, widthPx.toFloat(), headerH, linePaint)

        // 左侧节次与极淡分割线
        val axisMetrics = axisTextPaint.fontMetrics
        for (sec in 1..sections) {
            val top = headerH + (sec - 1) * rowH
            val cy = top + rowH / 2f - (axisMetrics.ascent + axisMetrics.descent) / 2f
            canvas.drawText(sec.toString(), leftAxisW / 2f, cy, axisTextPaint)
            if (sec > 1) {
                canvas.drawLine(leftAxisW, top, widthPx.toFloat(), top, linePaint)
            }
        }
        for (col in 0 until dayCount) {
            val x = leftAxisW + col * colW
            canvas.drawLine(x, headerH, x, heightPx.toFloat(), linePaint)
        }

        // 浅底深字学科色块 + 左侧细色条
        val cardPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply { style = Paint.Style.FILL }
        val barPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply { style = Paint.Style.FILL }
        val titlePaint = TextPaint(Paint.ANTI_ALIAS_FLAG or Paint.SUBPIXEL_TEXT_FLAG).apply {
            textSize = ((if (isSevenDay) 8.6f else 9.3f) * density * fontScale)
                .coerceIn(if (isSevenDay) 9.2f else 9.5f, 21f)
            typeface = Typeface.DEFAULT_BOLD
        }
        val locPaint = TextPaint(Paint.ANTI_ALIAS_FLAG or Paint.SUBPIXEL_TEXT_FLAG).apply {
            textSize = ((if (isSevenDay) 7.6f else 8.1f) * density * fontScale)
                .coerceIn(if (isSevenDay) 8.4f else 8.8f, 17.5f)
        }

        val pad = if (isSevenDay) max(1.0f * density, 1.2f) else max(1.5f * density, 1.8f)
        val corner = if (isSevenDay) 5.0f * density else 6.5f * density
        val barW = if (isSevenDay) max(1.8f * density, 2.2f) else max(2.2f * density, 2.8f)
        val textGapAfterBar = (if (isSevenDay) 2.2f else 3.0f) * density
        val textRightPad = (if (isSevenDay) 1.5f else 2.0f) * density
        val topPad = (if (isSevenDay) 2.2f else 2.8f) * density
        val bottomPad = (if (isSevenDay) 1.8f else 2.2f) * density
        val titleMetrics = titlePaint.fontMetrics
        val locMetrics = locPaint.fontMetrics
        val titleGlyphH = titleMetrics.descent - titleMetrics.ascent
        val titleLineH = max(titlePaint.textSize * 1.12f, titlePaint.fontSpacing * 0.94f)
        val locLineH = max(locPaint.textSize * 1.10f, locPaint.fontSpacing * 0.94f)
        val subjectPalette = if (backdropDark) {
            WidgetThemePalette.DEFAULT_DARK_SUBJECT_COLORS
        } else {
            colors.subjectColors
        }

        for (course in weekData.courses) {
            val col = course.dayOfWeek - 1
            if (col < 0 || col >= dayCount) continue
            val startSec = course.startSection.coerceIn(1, sections)
            val endSec = course.endSection.coerceIn(startSec, sections)

            val left = leftAxisW + col * colW + pad
            val top = headerH + (startSec - 1) * rowH + pad
            val right = leftAxisW + (col + 1) * colW - pad
            val bottom = headerH + endSec * rowH - pad
            if (right - left < 8f || bottom - top < 8f) continue

            val accent = subjectPalette[course.colorIndex % subjectPalette.size]
            cardPaint.color = Color.argb(
                if (backdropDark) 78 else 44,
                Color.red(accent),
                Color.green(accent),
                Color.blue(accent),
            )
            val rect = RectF(left, top, right, bottom)
            canvas.drawRoundRect(rect, corner, corner, cardPaint)

            barPaint.color = accent
            canvas.drawRoundRect(
                RectF(left, top + corner * 0.30f, left + barW, bottom - corner * 0.30f),
                barW / 2f,
                barW / 2f,
                barPaint,
            )

            val titleColor = customTextColor ?: subjectTextColor(accent, backdropDark)
            val locColor = if (customTextColor != null) {
                adjustAlpha(customTextColor, 0.84f)
            } else {
                adjustAlpha(titleColor, 0.86f)
            }
            titlePaint.color = titleColor
            locPaint.color = locColor

            val textLeft = left + barW + textGapAfterBar
            val availW = max(4f, right - textLeft - textRightPad)
            val innerH = (bottom - bottomPad) - (top + topPad)
            val compactLoc = compactRoomLabel(course.location)
            val hasLoc = compactLoc.isNotEmpty()
            val locGap = if (hasLoc) max(1.0f, 1.2f * density) else 0f
            val span = endSec - startSec + 1

            // 窄列优先保障 1 行精简教室名，再按块高自动分配 2~3 行自然换行课程名
            val reserveLoc = hasLoc && innerH >= titleLineH + locGap + locLineH * 0.92f
            val titleAvailH = if (reserveLoc) innerH - locGap - locLineH else innerH
            val maxLinesByHeight = max(1, (titleAvailH / titleLineH).toInt())
            val desiredMaxLines = when {
                span >= 3 -> 3
                span == 2 -> if (isSevenDay) 3 else 2
                else -> 1
            }
            val maxTitleLines = min(desiredMaxLines, maxLinesByHeight)

            val nameLines = wrapText(course.name, titlePaint, availW, maxLines = maxTitleLines)
            val firstBaselineY = top + topPad - titleMetrics.ascent
            val maxTextBottom = bottom - bottomPad + 1f
            var drawnLines = 0
            for (index in nameLines.indices) {
                val baselineY = firstBaselineY + index * titleLineH
                if (baselineY + titleMetrics.descent > maxTextBottom) break
                canvas.drawText(nameLines[index], textLeft, baselineY, titlePaint)
                drawnLines++
            }
            if (hasLoc && drawnLines > 0) {
                val lastTitleBottom = top + topPad + (drawnLines - 1) * titleLineH + titleGlyphH
                val locBaselineY = lastTitleBottom + locGap - locMetrics.ascent
                if (locBaselineY + locMetrics.descent <= maxTextBottom) {
                    val locText = TextUtils.ellipsize(compactLoc, locPaint, availW, TextUtils.TruncateAt.END).toString()
                    canvas.drawText(locText, textLeft, locBaselineY, locPaint)
                }
            }
        }

        return bitmap
    }

    private fun subjectTextColor(accent: Int, backdropDark: Boolean): Int {
        val r = Color.red(accent)
        val g = Color.green(accent)
        val b = Color.blue(accent)
        return if (backdropDark) {
            Color.rgb(
                (r + (255 - r) * 0.56f).roundToInt().coerceIn(0, 255),
                (g + (255 - g) * 0.56f).roundToInt().coerceIn(0, 255),
                (b + (255 - b) * 0.56f).roundToInt().coerceIn(0, 255),
            )
        } else {
            Color.rgb(
                (r * 0.48f).roundToInt().coerceIn(0, 255),
                (g * 0.48f).roundToInt().coerceIn(0, 255),
                (b * 0.48f).roundToInt().coerceIn(0, 255),
            )
        }
    }

    private fun wrapText(text: String, paint: TextPaint, maxWidth: Float, maxLines: Int): List<String> {
        if (text.isEmpty() || maxLines <= 0) return emptyList()
        if (maxLines == 1 || paint.measureText(text) <= maxWidth) {
            return listOf(TextUtils.ellipsize(text, paint, maxWidth, TextUtils.TruncateAt.END).toString())
        }
        val lines = mutableListOf<String>()
        var start = 0
        while (start < text.length && lines.size < maxLines) {
            val isLast = lines.size == maxLines - 1
            if (isLast) {
                val rest = text.substring(start).trimStart()
                lines.add(TextUtils.ellipsize(rest, paint, maxWidth, TextUtils.TruncateAt.END).toString())
                break
            }
            val count = paint.breakText(text, start, text.length, true, maxWidth, null).coerceAtLeast(1)
            lines.add(text.substring(start, start + count).trimEnd())
            start += count
            while (start < text.length && text[start] == ' ') {
                start++
            }
        }
        return lines
    }

    private data class EffectiveTextColors(
        val primary: Int,
        val secondary: Int,
        val accent: Int,
    )

    private fun resolveEffectiveTextColors(
        colors: ResolvedWidgetColors,
        prefs: WidgetInstancePrefs,
        backdropDark: Boolean,
    ): EffectiveTextColors {
        val custom = prefs.customTextColor
        if (custom != null) {
            return EffectiveTextColors(
                primary = custom,
                secondary = adjustAlpha(custom, 0.72f),
                accent = custom,
            )
        }
        if (prefs.backgroundMode == WidgetInstancePrefs.BG_MODE_THEME) {
            return EffectiveTextColors(
                primary = colors.onSurface,
                secondary = colors.secondary,
                accent = colors.primary,
            )
        }
        return if (backdropDark) {
            EffectiveTextColors(
                primary = 0xFFF5F5F7.toInt(),
                secondary = 0xCCECECF0.toInt(),
                accent = 0xFF64B5FF.toInt(),
            )
        } else {
            EffectiveTextColors(
                primary = 0xFF1C1C1E.toInt(),
                secondary = 0xFF6E6E73.toInt(),
                accent = colors.primary,
            )
        }
    }

    private fun adjustAlpha(color: Int, factor: Float): Int {
        val alpha = (Color.alpha(color) * factor).roundToInt().coerceIn(0, 255)
        return Color.argb(alpha, Color.red(color), Color.green(color), Color.blue(color))
    }

    private data class NextCourseState(
        val statusLabel: String,
        val title: String,
        val subtitle: String,
        val meta: String,
        val artKey: String?,
        val course: WidgetCourseItem?,
        val isTomorrow: Boolean,
    )

    private fun evaluateNextCourseState(
        today: LocalDate,
        nowTime: LocalTime,
        todayCourses: List<WidgetCourseItem>,
        tomorrowCourses: List<WidgetCourseItem>,
    ): NextCourseState {
        // 1. 正在上课
        val inClass = todayCourses.firstOrNull { isCourseOngoing(it, nowTime) }
        if (inClass != null) {
            val end = WidgetAlarms.parseHourMinute(inClass.endTime)
            val remain = if (end != null) ChronoUnit.MINUTES.between(nowTime, end).coerceAtLeast(1) else 0L
            val status = if (remain > 0) "上课中 · 剩 ${remain} 分钟" else "正在上课"
            return NextCourseState(
                statusLabel = status,
                title = inClass.name,
                subtitle = inClass.location.ifBlank { "地点待定" },
                meta = formatCourseTime(inClass),
                artKey = "in_class",
                course = inClass,
                isTomorrow = false,
            )
        }

        // 2. 今日即将上课
        val upcoming = todayCourses.firstOrNull { !isCourseEnded(it, nowTime) }
        if (upcoming != null) {
            val start = WidgetAlarms.parseHourMinute(upcoming.startTime)
            val diffMin = if (start != null) ChronoUnit.MINUTES.between(nowTime, start).coerceAtLeast(0) else -1L
            val status = when {
                diffMin < 0 -> "下一节"
                diffMin < 60 -> "距上课 ${diffMin} 分钟"
                else -> "距上课 ${diffMin / 60}小时${diffMin % 60}分"
            }
            val art = when {
                diffMin in 0..20 -> "departure"
                diffMin in 21..45 -> "waiting"
                nowTime.hour < 10 -> "morning"
                nowTime.hour in 12..14 -> "noon"
                else -> "long_gap"
            }
            return NextCourseState(
                statusLabel = status,
                title = upcoming.name,
                subtitle = upcoming.location.ifBlank { "地点待定" },
                meta = formatCourseTime(upcoming),
                artKey = art,
                course = upcoming,
                isTomorrow = false,
            )
        }

        // 3. 今日有课但已全部结束 -> 明日首节预告
        if (todayCourses.isNotEmpty()) {
            val tomorrowFirst = tomorrowCourses.firstOrNull()
            val art = if (nowTime.hour >= 21) "night" else "day_finished"
            return if (tomorrowFirst != null) {
                NextCourseState(
                    statusLabel = "今日已放学 · 明日预告",
                    title = tomorrowFirst.name,
                    subtitle = tomorrowFirst.location.ifBlank { "地点待定" },
                    meta = "明日 ${formatCourseTime(tomorrowFirst)}",
                    artKey = art,
                    course = tomorrowFirst,
                    isTomorrow = true,
                )
            } else {
                NextCourseState(
                    statusLabel = "今日课程已结束",
                    title = "明日无课",
                    subtitle = "好好放松休息一下",
                    meta = "",
                    artKey = art,
                    course = null,
                    isTomorrow = true,
                )
            }
        }

        // 4. 今日全天无课（区分周末与工作日）
        val isWeekend = today.dayOfWeek.value >= 6
        val tomorrowFirst = tomorrowCourses.firstOrNull()
        val art = when {
            nowTime.hour >= 21 -> "night"
            isWeekend -> "weekend"
            else -> "free_day"
        }
        return if (tomorrowFirst != null) {
            NextCourseState(
                statusLabel = if (isWeekend) "周末愉快 · 明日预告" else "今日无课 · 明日预告",
                title = tomorrowFirst.name,
                subtitle = tomorrowFirst.location.ifBlank { "地点待定" },
                meta = "明日 ${formatCourseTime(tomorrowFirst)}",
                artKey = art,
                course = tomorrowFirst,
                isTomorrow = true,
            )
        } else {
            NextCourseState(
                statusLabel = if (isWeekend) "周末愉快" else "今日无课",
                title = "自在安排时间",
                subtitle = "今明两日暂无排课",
                meta = "",
                artKey = art,
                course = null,
                isTomorrow = false,
            )
        }
    }

    private data class DayCourseBundle(
        val weekNumber: Int,
        val courses: List<WidgetCourseItem>,
    )

    private fun resolveCurrentWeekNumber(snapshot: WidgetSnapshot, today: LocalDate): Int {
        val todayIso = today.toString()
        val matched = snapshot.weeks.firstOrNull { it.dates.contains(todayIso) }
        return matched?.week ?: snapshot.currentWeek
    }

    private fun coursesForDate(snapshot: WidgetSnapshot, date: LocalDate): DayCourseBundle {
        val dateIso = date.toString()
        val matchedWeek = snapshot.weeks.firstOrNull { it.dates.contains(dateIso) }
            ?: if (snapshot.weeks.all { it.dates.isEmpty() }) {
                snapshot.weeks.firstOrNull { it.week == snapshot.currentWeek }
            } else {
                null
            }
        val dayOfWeek = date.dayOfWeek.value
        val list = matchedWeek?.courses
            ?.filter { it.dayOfWeek == dayOfWeek }
            ?.sortedBy { it.startSection }
            .orEmpty()
        return DayCourseBundle(weekNumber = matchedWeek?.week ?: snapshot.currentWeek, courses = list)
    }

    private fun isCourseOngoing(course: WidgetCourseItem, now: LocalTime): Boolean {
        val start = WidgetAlarms.parseHourMinute(course.startTime) ?: return false
        val end = WidgetAlarms.parseHourMinute(course.endTime) ?: return false
        return !now.isBefore(start) && now.isBefore(end)
    }

    private fun isCourseEnded(course: WidgetCourseItem, now: LocalTime): Boolean {
        val end = WidgetAlarms.parseHourMinute(course.endTime) ?: return false
        return !now.isBefore(end)
    }

    private fun formatCourseTime(course: WidgetCourseItem): String {
        if (course.startTime.isNotBlank() && course.endTime.isNotBlank()) {
            return "${course.startTime}–${course.endTime}"
        }
        return if (course.startSection == course.endSection) {
            "第${course.startSection}节"
        } else {
            "第${course.startSection}-${course.endSection}节"
        }
    }

    private data class CourseCardSlot(
        val cardId: Int,
        val barId: Int,
        val titleId: Int,
        val metaId: Int,
    )

    private sealed class HubTodoEntry {
        data class Schedule(val item: WidgetScheduleItem) : HubTodoEntry()
        data class Homework(val item: WidgetHomeworkItem) : HubTodoEntry()
    }

    private data class TodoSlot(
        val rowId: Int,
        val iconId: Int,
        val textAreaId: Int,
        val titleId: Int,
        val metaId: Int,
    )

    private fun buildMixedHubTodos(snapshot: WidgetSnapshot?, maxItems: Int = 3): List<HubTodoEntry> {
        if (snapshot == null || maxItems <= 0) return emptyList()
        val result = mutableListOf<HubTodoEntry>()
        val pendingSchedules = snapshot.scheduleItems.filter { !it.done }
        val doneSchedules = snapshot.scheduleItems.filter { it.done }

        val maxPendingSchedules = if (snapshot.homeworkItems.isEmpty()) {
            maxItems
        } else {
            (maxItems - 1).coerceAtLeast(1)
        }
        for (s in pendingSchedules.take(maxPendingSchedules)) {
            result.add(HubTodoEntry.Schedule(s))
        }
        for (h in snapshot.homeworkItems) {
            if (result.size >= maxItems) break
            result.add(HubTodoEntry.Homework(h))
        }
        if (result.size < maxItems) {
            for (s in pendingSchedules.drop(maxPendingSchedules)) {
                if (result.size >= maxItems) break
                result.add(HubTodoEntry.Schedule(s))
            }
        }
        if (result.size < maxItems) {
            for (s in doneSchedules) {
                if (result.size >= maxItems) break
                result.add(HubTodoEntry.Schedule(s))
            }
        }
        return result
    }

    private fun resolveColors(context: Context, snapshot: WidgetSnapshot?): ResolvedWidgetColors {
        val uiMode = context.resources.configuration.uiMode and Configuration.UI_MODE_NIGHT_MASK
        val systemDark = uiMode == Configuration.UI_MODE_NIGHT_YES
        val palette = snapshot?.theme ?: WidgetThemePalette.defaultPalette()
        return palette.resolve(systemDark)
    }

    private fun widgetPixelSize(
        manager: AppWidgetManager,
        appWidgetId: Int,
        density: Float,
        defaultWidthDp: Int,
        defaultHeightDp: Int,
    ): Pair<Int, Int> {
        val options: Bundle = manager.getAppWidgetOptions(appWidgetId)
        val widthDp = options.getInt(AppWidgetManager.OPTION_APPWIDGET_MIN_WIDTH, 0)
            .takeIf { it > 0 } ?: defaultWidthDp
        val heightDp = options.getInt(AppWidgetManager.OPTION_APPWIDGET_MAX_HEIGHT, 0)
            .takeIf { it > 0 } ?: defaultHeightDp
        return Pair(
            max(120, (widthDp * density).roundToInt()),
            max(120, (heightDp * density).roundToInt()),
        )
    }

    private fun buildOpenTargetIntent(context: Context, targetType: String, requestCode: Int): PendingIntent {
        val intent = Intent(context, MainActivity::class.java).apply {
            action = OPEN_WIDGET_TARGET
            data = Uri.parse("hatucampushub://widget/$targetType/$requestCode")
            putExtra(EXTRA_WIDGET_TARGET_TYPE, targetType)
            addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP or Intent.FLAG_ACTIVITY_SINGLE_TOP)
        }
        return PendingIntent.getActivity(
            context,
            requestCode,
            intent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )
    }

    private fun buildConfigureWidgetIntent(
        context: Context,
        appWidgetId: Int,
        widgetKind: String,
        slotIndex: Int,
        requestCode: Int,
    ): PendingIntent {
        val intent = Intent(context, MainActivity::class.java).apply {
            action = OPEN_WIDGET_TARGET
            data = Uri.parse("hatucampushub://widget/configure/$appWidgetId/$slotIndex")
            putExtra(EXTRA_WIDGET_TARGET_TYPE, "configure_widget")
            putExtra(EXTRA_WIDGET_APP_WIDGET_ID, appWidgetId)
            putExtra(EXTRA_WIDGET_KIND, widgetKind)
            putExtra(EXTRA_WIDGET_SLOT_INDEX, slotIndex)
            addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP or Intent.FLAG_ACTIVITY_SINGLE_TOP)
        }
        return PendingIntent.getActivity(
            context,
            requestCode,
            intent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )
    }

    private fun buildShortcutIntent(
        context: Context,
        shortcutId: String,
        requestCode: Int,
    ): PendingIntent {
        val intent = Intent(context, MainActivity::class.java).apply {
            action = OPEN_WIDGET_TARGET
            data = Uri.parse("hatucampushub://widget/shortcut/$shortcutId/$requestCode")
            putExtra(EXTRA_WIDGET_TARGET_TYPE, "shortcut")
            putExtra(EXTRA_WIDGET_SHORTCUT_ID, shortcutId)
            addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP or Intent.FLAG_ACTIVITY_SINGLE_TOP)
        }
        return PendingIntent.getActivity(
            context,
            requestCode,
            intent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )
    }

    private fun buildOpenCourseIntent(
        context: Context,
        requestCode: Int,
        accountKey: String,
        semesterId: String,
        week: Int,
        dateIso: String,
        courseId: String,
    ): PendingIntent {
        val intent = Intent(context, MainActivity::class.java).apply {
            action = OPEN_WIDGET_TARGET
            data = Uri.parse("hatucampushub://widget/course/$week/$courseId/$requestCode")
            putExtra(EXTRA_WIDGET_TARGET_TYPE, "course")
            putExtra("reminder_account_key", accountKey)
            putExtra("reminder_semester", semesterId)
            putExtra("reminder_week", week)
            putExtra("reminder_date", dateIso)
            putStringArrayListExtra("reminder_course_ids", arrayListOf(courseId))
            addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP or Intent.FLAG_ACTIVITY_SINGLE_TOP)
        }
        return PendingIntent.getActivity(
            context,
            requestCode,
            intent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )
    }

    private fun buildOpenScheduleIntent(
        context: Context,
        requestCode: Int,
        accountKey: String,
        taskId: String,
        dateText: String,
    ): PendingIntent {
        val intent = Intent(context, MainActivity::class.java).apply {
            action = OPEN_WIDGET_TARGET
            data = Uri.parse("hatucampushub://widget/schedule/$taskId/$requestCode")
            putExtra(EXTRA_WIDGET_TARGET_TYPE, "schedule")
            putExtra(EXTRA_WIDGET_ACCOUNT_KEY, accountKey)
            putExtra(EXTRA_WIDGET_TASK_ID, taskId)
            putExtra(EXTRA_WIDGET_DATE_TEXT, dateText)
            addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP or Intent.FLAG_ACTIVITY_SINGLE_TOP)
        }
        return PendingIntent.getActivity(
            context,
            requestCode,
            intent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )
    }

    private fun buildToggleScheduleIntent(
        context: Context,
        requestCode: Int,
        accountKey: String,
        taskId: String,
        dateText: String,
    ): PendingIntent {
        val intent = Intent(context, WidgetActionReceiver::class.java).apply {
            action = ACTION_TOGGLE_SCHEDULE
            data = Uri.parse("hatucampushub://widget/toggle/$taskId")
            putExtra(EXTRA_WIDGET_ACCOUNT_KEY, accountKey)
            putExtra(EXTRA_WIDGET_TASK_ID, taskId)
            putExtra(EXTRA_WIDGET_DATE_TEXT, dateText)
        }
        return PendingIntent.getBroadcast(
            context,
            requestCode,
            intent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )
    }

    private fun buildWeekOffsetIntent(
        context: Context,
        appWidgetId: Int,
        delta: Int,
        reset: Boolean,
        requestCode: Int,
    ): PendingIntent {
        val intent = Intent(context, WidgetActionReceiver::class.java).apply {
            action = ACTION_WEEK_OFFSET
            data = Uri.parse("hatucampushub://widget/week/$appWidgetId/$delta/$reset")
            putExtra(AppWidgetManager.EXTRA_APPWIDGET_ID, appWidgetId)
            putExtra(EXTRA_WEEK_DELTA, delta)
            putExtra(EXTRA_WEEK_RESET, reset)
        }
        return PendingIntent.getBroadcast(
            context,
            requestCode,
            intent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )
    }

    private fun buildRefreshIntent(context: Context, requestCode: Int): PendingIntent {
        val intent = Intent(context, WidgetActionReceiver::class.java).apply {
            action = ACTION_REFRESH_WIDGETS
        }
        return PendingIntent.getBroadcast(
            context,
            requestCode,
            intent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )
    }
}
