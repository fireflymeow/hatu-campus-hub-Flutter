package com.fireflyneko.hatucampushub

import android.content.Context
import java.io.File

internal object WidgetStore {
    private const val SNAPSHOT_PREFS = "hatu_widget_snapshot"
    private const val KEY_SNAPSHOT_JSON = "snapshot_json"

    private const val INSTANCE_PREFS = "hatu_widget_prefs"
    private const val BG_DIR_NAME = "widget_backgrounds"

    @Synchronized
    fun loadSnapshot(context: Context): WidgetSnapshot? {
        val prefs = context.getSharedPreferences(SNAPSHOT_PREFS, Context.MODE_PRIVATE)
        return WidgetSnapshot.fromJsonString(prefs.getString(KEY_SNAPSHOT_JSON, null))
    }

    @Synchronized
    fun saveSnapshotJson(context: Context, rawJson: String): WidgetSnapshot? {
        val parsed = WidgetSnapshot.fromJsonString(rawJson) ?: return null
        val merged = if (!parsed.homeworkIncluded) {
            val previous = loadSnapshot(context)
            val keptHomeworks = if (previous != null && previous.accountKey == parsed.accountKey) {
                previous.homeworkItems
            } else {
                emptyList()
            }
            val pendingSchedules = parsed.scheduleItems.count { !it.done }
            parsed.copy(
                homeworkItems = keptHomeworks,
                homeworkIncluded = true,
                pendingTodoCount = pendingSchedules + keptHomeworks.size,
            )
        } else {
            parsed
        }
        val prefs = context.getSharedPreferences(SNAPSHOT_PREFS, Context.MODE_PRIVATE)
        prefs.edit().putString(KEY_SNAPSHOT_JSON, merged.toJsonString()).apply()
        return merged
    }

    /**
     * 桌面点击日程复选框后的本地乐观更新：立即翻转勾选态并落盘，随后再异步通知 Dart。
     */
    @Synchronized
    fun optimisticToggleSchedule(
        context: Context,
        accountKey: String,
        taskId: String,
    ): WidgetSnapshot? {
        val current = loadSnapshot(context) ?: return null
        if (current.accountKey != accountKey) return null
        var changed = false
        val updatedItems = current.scheduleItems.map { item ->
            if (item.id == taskId) {
                changed = true
                item.copy(done = !item.done)
            } else {
                item
            }
        }
        if (!changed) return null
        val nextPending = updatedItems.count { !it.done } + current.homeworkItems.size
        val next = current.copy(
            scheduleItems = updatedItems,
            pendingTodoCount = nextPending,
        )
        val prefs = context.getSharedPreferences(SNAPSHOT_PREFS, Context.MODE_PRIVATE)
        prefs.edit().putString(KEY_SNAPSHOT_JSON, next.toJsonString()).apply()
        return next
    }

    fun backgroundImageFile(context: Context, appWidgetId: Int): File {
        val dir = File(context.filesDir, BG_DIR_NAME)
        if (!dir.exists()) dir.mkdirs()
        return File(dir, "widget_${appWidgetId}.jpg")
    }

    /**
     * 严格校验背景图路径位于应用私有背景目录内且对应常规文件已存在，
     * 返回规范化路径以防路径遍历或兄弟目录前缀绕过。
     */
    fun sanitizeBackgroundPath(context: Context, rawPath: String?): String? {
        val trimmed = rawPath?.trim()?.takeIf(String::isNotEmpty) ?: return null
        return runCatching {
            val bgDir = File(context.filesDir, BG_DIR_NAME)
            val allowedPrefix = canonicalDirPrefix(bgDir)
            val file = File(trimmed)
            val canonical = file.canonicalPath
            if (file.exists() && file.isFile && canonical.startsWith(allowedPrefix)) {
                canonical
            } else {
                null
            }
        }.getOrNull()
    }

    @Synchronized
    fun readPrefs(context: Context, appWidgetId: Int): WidgetInstancePrefs {
        val prefs = context.getSharedPreferences(INSTANCE_PREFS, Context.MODE_PRIVATE)
        val p = "w_${appWidgetId}_"
        val showWeekend = if (prefs.contains("${p}showWeekend")) {
            prefs.getBoolean("${p}showWeekend", true)
        } else {
            null
        }
        val customTextColor = if (prefs.contains("${p}customTextColor")) {
            prefs.getInt("${p}customTextColor", 0)
        } else {
            null
        }
        val rawImagePath = prefs.getString("${p}backgroundImagePath", null)
        val validImagePath = sanitizeBackgroundPath(context, rawImagePath)
        return WidgetInstancePrefs(
            widgetKind = prefs.getString("${p}widgetKind", "").orEmpty(),
            weekOffset = prefs.getInt("${p}weekOffset", 0),
            showWeekend = showWeekend,
            backgroundMode = WidgetInstancePrefs.normalizeBackgroundMode(
                prefs.getString("${p}backgroundMode", WidgetInstancePrefs.BG_MODE_THEME),
            ),
            customBackgroundColor = prefs.getInt(
                "${p}customBackgroundColor",
                WidgetInstancePrefs.DEFAULT_CUSTOM_BG_COLOR,
            ),
            backgroundAlpha = prefs.getFloat("${p}backgroundAlpha", 0.96f).coerceIn(0.0f, 1.0f),
            backgroundImagePath = validImagePath,
            scrimAlpha = prefs.getFloat("${p}scrimAlpha", 0.0f).coerceIn(0.0f, 0.75f),
            cornerRadiusDp = prefs.getFloat("${p}cornerRadiusDp", 22f).coerceIn(8f, 28f),
            fontScale = prefs.getFloat("${p}fontScale", 1.0f).coerceIn(0.85f, 1.20f),
            customTextColor = customTextColor,
            artStyle = WidgetInstancePrefs.normalizeArtStyle(
                prefs.getString("${p}artStyle", WidgetInstancePrefs.ART_STYLE_CLAY),
            ),
            shortcutSlot1 = prefs.getString("${p}shortcutSlot1", "").orEmpty(),
            shortcutSlot2 = prefs.getString("${p}shortcutSlot2", "").orEmpty(),
        )
    }

    @Synchronized
    fun savePrefs(context: Context, appWidgetId: Int, next: WidgetInstancePrefs) {
        val prefs = context.getSharedPreferences(INSTANCE_PREFS, Context.MODE_PRIVATE)
        val p = "w_${appWidgetId}_"
        val existingPath = prefs.getString("${p}backgroundImagePath", null)
        val safeImagePath = sanitizeBackgroundPath(context, next.backgroundImagePath)
        val editor = prefs.edit()
            .putString("${p}widgetKind", next.widgetKind)
            .putInt("${p}weekOffset", next.weekOffset)
            .putString("${p}backgroundMode", WidgetInstancePrefs.normalizeBackgroundMode(next.backgroundMode))
            .putInt("${p}customBackgroundColor", next.customBackgroundColor)
            .putFloat("${p}backgroundAlpha", next.backgroundAlpha.coerceIn(0.0f, 1.0f))
            .putFloat("${p}scrimAlpha", next.scrimAlpha.coerceIn(0.0f, 0.75f))
            .putFloat("${p}cornerRadiusDp", next.cornerRadiusDp.coerceIn(8f, 28f))
            .putFloat("${p}fontScale", next.fontScale.coerceIn(0.85f, 1.20f))
            .putString("${p}artStyle", WidgetInstancePrefs.normalizeArtStyle(next.artStyle))
            .putString("${p}shortcutSlot1", next.shortcutSlot1.trim())
            .putString("${p}shortcutSlot2", next.shortcutSlot2.trim())

        if (next.showWeekend != null) {
            editor.putBoolean("${p}showWeekend", next.showWeekend)
        } else {
            editor.remove("${p}showWeekend")
        }
        if (next.customTextColor != null) {
            editor.putInt("${p}customTextColor", next.customTextColor)
        } else {
            editor.remove("${p}customTextColor")
        }
        if (safeImagePath != null) {
            editor.putString("${p}backgroundImagePath", safeImagePath)
        } else {
            editor.remove("${p}backgroundImagePath")
        }
        editor.apply()
        if (safeImagePath == null) {
            deleteBackgroundFile(context, appWidgetId, existingPath)
        }
    }

    @Synchronized
    fun updateBackgroundImage(context: Context, appWidgetId: Int, imagePath: String): WidgetInstancePrefs {
        val safeImagePath = sanitizeBackgroundPath(context, imagePath)
        val current = readPrefs(context, appWidgetId)
        val next = if (safeImagePath != null) {
            current.copy(
                backgroundMode = WidgetInstancePrefs.BG_MODE_IMAGE,
                backgroundImagePath = safeImagePath,
                scrimAlpha = if (current.scrimAlpha < 0.08f) 0.28f else current.scrimAlpha,
            )
        } else {
            current.copy(
                backgroundMode = if (current.backgroundMode == WidgetInstancePrefs.BG_MODE_IMAGE) {
                    WidgetInstancePrefs.BG_MODE_THEME
                } else {
                    current.backgroundMode
                },
                backgroundImagePath = null,
            )
        }
        savePrefs(context, appWidgetId, next)
        return next
    }

    @Synchronized
    fun clearBackgroundImage(context: Context, appWidgetId: Int): WidgetInstancePrefs {
        val current = readPrefs(context, appWidgetId)
        deleteBackgroundFile(context, appWidgetId, current.backgroundImagePath)
        val next = current.copy(
            backgroundMode = if (current.backgroundMode == WidgetInstancePrefs.BG_MODE_IMAGE) {
                WidgetInstancePrefs.BG_MODE_THEME
            } else {
                current.backgroundMode
            },
            backgroundImagePath = null,
            scrimAlpha = 0.0f,
        )
        savePrefs(context, appWidgetId, next)
        return next
    }

    @Synchronized
    fun updateWeekOffset(
        context: Context,
        appWidgetId: Int,
        delta: Int = 0,
        reset: Boolean = false,
    ): Int {
        val prefs = context.getSharedPreferences(INSTANCE_PREFS, Context.MODE_PRIVATE)
        val key = "w_${appWidgetId}_weekOffset"
        val next = if (reset) 0 else (prefs.getInt(key, 0) + delta).coerceIn(-25, 25)
        prefs.edit().putInt(key, next).apply()
        return next
    }

    @Synchronized
    fun clearPrefs(context: Context, appWidgetId: Int) {
        val prefs = context.getSharedPreferences(INSTANCE_PREFS, Context.MODE_PRIVATE)
        val p = "w_${appWidgetId}_"
        val existingPath = prefs.getString("${p}backgroundImagePath", null)
        deleteBackgroundFile(context, appWidgetId, existingPath)
        prefs.edit()
            .remove("${p}widgetKind")
            .remove("${p}weekOffset")
            .remove("${p}showWeekend")
            .remove("${p}backgroundMode")
            .remove("${p}customBackgroundColor")
            .remove("${p}backgroundAlpha")
            .remove("${p}backgroundImagePath")
            .remove("${p}scrimAlpha")
            .remove("${p}cornerRadiusDp")
            .remove("${p}fontScale")
            .remove("${p}customTextColor")
            .remove("${p}artStyle")
            .remove("${p}shortcutSlot1")
            .remove("${p}shortcutSlot2")
            .apply()
    }

    private fun deleteBackgroundFile(
        context: Context,
        appWidgetId: Int,
        savedPath: String? = null,
    ) {
        val bgDir = File(context.filesDir, BG_DIR_NAME)
        val defaultFile = File(bgDir, "widget_${appWidgetId}.jpg")
        runCatching {
            val allowedPrefix = canonicalDirPrefix(bgDir)
            if (defaultFile.exists() &&
                defaultFile.isFile &&
                defaultFile.canonicalPath.startsWith(allowedPrefix)
            ) {
                defaultFile.delete()
            }
        }
        val safeSavedPath = sanitizeBackgroundPath(context, savedPath)
        if (safeSavedPath != null) {
            runCatching {
                val savedFile = File(safeSavedPath)
                if (savedFile.exists()) {
                    savedFile.delete()
                }
            }
        }
    }

    private fun canonicalDirPrefix(dir: File): String {
        val canonical = dir.canonicalPath
        return if (canonical.endsWith(File.separator)) canonical else canonical + File.separator
    }
}
