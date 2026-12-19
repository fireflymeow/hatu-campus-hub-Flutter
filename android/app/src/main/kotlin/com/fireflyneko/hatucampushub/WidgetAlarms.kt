package com.fireflyneko.hatucampushub

import android.app.AlarmManager
import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import java.time.LocalDate
import java.time.LocalTime
import java.time.ZoneId
import java.time.ZonedDateTime

internal object WidgetAlarms {
    private const val REQUEST_CODE = 441
    internal const val ACTION_WIDGET_TICK = "com.fireflyneko.hatucampushub.WIDGET_TICK"
    private val SHANGHAI_ZONE: ZoneId = ZoneId.of("Asia/Shanghai")

    fun hasActiveWidgets(context: Context): Boolean {
        val manager = AppWidgetManager.getInstance(context)
        val providers = arrayOf(
            ComponentName(context, NextCourseWidgetProvider::class.java),
            ComponentName(context, TodayHubWidgetProvider::class.java),
            ComponentName(context, WeekGridWidgetProvider::class.java),
        )
        return providers.any { manager.getAppWidgetIds(it).isNotEmpty() }
    }

    fun reschedule(context: Context) {
        val alarmManager = context.getSystemService(AlarmManager::class.java) ?: return
        if (!hasActiveWidgets(context)) {
            cancel(context, alarmManager)
            return
        }
        val now = ZonedDateTime.now(SHANGHAI_ZONE)
        val snapshot = WidgetStore.loadSnapshot(context)
        val nextAtMillis = computeNextTriggerMillis(now, snapshot)
        val pending = tickPendingIntent(context, create = true) ?: return
        // 使用非唤醒 AlarmManager.RTC，绝不占用 setExactAndAllowWhileIdle 精确闹钟配额。
        alarmManager.set(AlarmManager.RTC, nextAtMillis, pending)
    }

    fun cancel(context: Context, alarmManager: AlarmManager? = null) {
        val manager = alarmManager ?: context.getSystemService(AlarmManager::class.java) ?: return
        val existing = tickPendingIntent(context, create = false) ?: return
        manager.cancel(existing)
        existing.cancel()
    }

    private fun tickPendingIntent(context: Context, create: Boolean): PendingIntent? {
        val intent = Intent(context, WidgetActionReceiver::class.java).setAction(ACTION_WIDGET_TICK)
        val flags = if (create) {
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        } else {
            PendingIntent.FLAG_NO_CREATE or PendingIntent.FLAG_IMMUTABLE
        }
        return PendingIntent.getBroadcast(context, REQUEST_CODE, intent, flags)
    }

    private fun computeNextTriggerMillis(now: ZonedDateTime, snapshot: WidgetSnapshot?): Long {
        val minTriggerMillis = now.toInstant().toEpochMilli() + 15_000L
        val today = now.toLocalDate()
        val midnightTomorrow = today.plusDays(1)
            .atTime(LocalTime.of(0, 0, 5))
            .atZone(SHANGHAI_ZONE)
            .toInstant()
            .toEpochMilli()

        val candidates = mutableListOf(midnightTomorrow)
        // 常规时段边界：早 6:00、午 12:00、晚 21:00 触发情景插画平滑切换
        for (hour in intArrayOf(6, 12, 21)) {
            val slot = today.atTime(LocalTime.of(hour, 0, 5))
                .atZone(SHANGHAI_ZONE)
                .toInstant()
                .toEpochMilli()
            if (slot > minTriggerMillis) candidates.add(slot)
        }

        if (snapshot != null && snapshot.hasTimetable) {
            val todayIso = today.toString()
            val todayWeek = snapshot.weeks.firstOrNull { it.dates.contains(todayIso) }
                ?: if (snapshot.weeks.all { it.dates.isEmpty() }) {
                    snapshot.weeks.firstOrNull { it.week == snapshot.currentWeek }
                } else {
                    null
                }
            val dayOfWeek = today.dayOfWeek.value
            val todayCourses = todayWeek?.courses?.filter { it.dayOfWeek == dayOfWeek }.orEmpty()
            for (course in todayCourses) {
                parseHourMinute(course.startTime)?.let { start ->
                    val startMillis = today.atTime(start)
                        .atZone(SHANGHAI_ZONE)
                        .toInstant()
                        .toEpochMilli() + 2_000L
                    if (startMillis > minTriggerMillis) candidates.add(startMillis)
                    val preMillis = startMillis - 30 * 60_000L
                    if (preMillis > minTriggerMillis) candidates.add(preMillis)
                }
                parseHourMinute(course.endTime)?.let { end ->
                    val endMillis = today.atTime(end)
                        .atZone(SHANGHAI_ZONE)
                        .toInstant()
                        .toEpochMilli() + 2_000L
                    if (endMillis > minTriggerMillis) candidates.add(endMillis)
                }
            }
        }
        return candidates.filter { it > minTriggerMillis }.minOrNull() ?: midnightTomorrow
    }

    internal fun parseHourMinute(raw: String): LocalTime? {
        val trimmed = raw.trim()
        if (trimmed.length < 4) return null
        val parts = trimmed.split(":")
        if (parts.size < 2) return null
        val h = parts[0].toIntOrNull() ?: return null
        val m = parts[1].toIntOrNull() ?: return null
        if (h !in 0..23 || m !in 0..59) return null
        return LocalTime.of(h, m)
    }

    internal fun todayShanghai(): LocalDate = LocalDate.now(SHANGHAI_ZONE)
}
