package com.fireflyneko.hatucampushub

import android.app.AlarmManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.net.Uri
import android.os.Build
import android.os.Bundle

internal const val REMINDER_ACTION_PREFIX = "com.fireflyneko.hatucampushub."
internal const val REMINDER_INTENT_FLAGS =
    PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE

internal fun reminderUri(scope: String, vararg segments: String): Uri =
    Uri.Builder().scheme("hatucampushub").authority(scope).apply {
        segments.forEach { appendPath(it) }
    }.build()

internal fun courseIntent(context: Context, action: String, vararg path: String): Intent =
    Intent(context, CourseReminderReceiver::class.java)
        .setAction(REMINDER_ACTION_PREFIX + action)
        .setData(reminderUri("reminder", *path))

internal class ReminderAlarms(private val context: Context) {
    private val manager = context.getSystemService(AlarmManager::class.java)
    private val registrations = context.getSharedPreferences("flutter_reminder_alarms", Context.MODE_PRIVATE)

    fun canScheduleExactly(): Boolean =
        Build.VERSION.SDK_INT < 31 || manager.canScheduleExactAlarms()

    fun replaceCourse(kind: Int, alarm: Map<*, *>?) {
        val intent = when (kind) {
            421 -> courseIntent(context, "COURSE_REMINDER_ALARM", "alarm")
            422 -> courseIntent(context, "COURSE_REMINDER_RECONCILE", "day")
            423 -> courseIntent(context, "COURSE_REMINDER_PROGRESS", "progress")
            else -> throw IllegalArgumentException("Unknown course alarm")
        }
        if (alarm == null) {
            cancel(kind, intent)
            return
        }
        intent.putExtra("accountKey", alarm["accountKey"] as String)
        if (kind == 421) {
            val events = ArrayList((alarm["events"] as List<*>).map { item ->
                val event = item as Map<*, *>
                Bundle().apply {
                    putString("instanceKey", event["instanceKey"] as String)
                    putLong("atMillis", (event["atMillis"] as Number).toLong())
                    putString("type", event["type"] as String)
                    (event["minutesBefore"] as Number?)?.let { putInt("minutesBefore", it.toInt()) }
                }
            })
            intent.putParcelableArrayListExtra("events", events)
        }
        schedule(kind, intent, (alarm["atMillis"] as Number).toLong(), exact = kind == 421)
    }

    fun replaceSchedules(accountKey: String?, alarms: List<*>, keepTaskIds: List<*>) {
        val registered = registrations.getStringSet("scheduleIds", null).orEmpty()
        val desired = if (accountKey == null) emptyMap() else alarms.associate { item ->
            val alarm = item as Map<*, *>
            (alarm["taskId"] as String) to (alarm["atMillis"] as Number).toLong()
        }
        val previousAccount = registrations.getString("scheduleAccount", null)
        val sameAccount = accountKey != null && accountKey == previousAccount
        val kept = if (sameAccount) registered.intersect(keepTaskIds.filterIsInstance<String>().toSet())
            else emptySet()
        val next = kept + desired.keys
        val removed = if (sameAccount) registered - next else registered
        removed.forEach { cancel(431, scheduleIntent(it)) }

        // 先记下将注册的 ID，进程若在排程途中终止，下次仍可整批取消。
        if (registered != next || previousAccount != accountKey) {
            check(registrations.edit().putStringSet("scheduleIds", next)
                .putString("scheduleAccount", accountKey).commit())
        }
        (desired - kept).forEach { (taskId, atMillis) ->
            val intent = scheduleIntent(taskId)
                .putExtra("accountKey", accountKey)
                .putExtra("taskId", taskId)
                .putExtra("atMillis", atMillis)
            schedule(431, intent, atMillis, exact = true)
        }
    }

    private fun scheduleIntent(taskId: String) =
        Intent(context, ScheduleReminderReceiver::class.java)
            .setAction(REMINDER_ACTION_PREFIX + "SCHEDULE_REMINDER_ALARM")
            .setData(reminderUri("schedule", "reminder", taskId))

    private fun cancel(kind: Int, intent: Intent) {
        PendingIntent.getBroadcast(
            context, kind, intent, PendingIntent.FLAG_NO_CREATE or PendingIntent.FLAG_IMMUTABLE,
        )?.let {
            manager.cancel(it)
            it.cancel()
        }
    }

    private fun schedule(kind: Int, intent: Intent, atMillis: Long, exact: Boolean) {
        val pending = PendingIntent.getBroadcast(context, kind, intent, REMINDER_INTENT_FLAGS)
        if (kind == 423) {
            // 进度刷新不唤醒设备，也不占用 allow-while-idle 配额，避免推迟 421/431。
            manager.set(AlarmManager.RTC, atMillis, pending)
            return
        }
        if (exact && canScheduleExactly()) {
            try {
                manager.setExactAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, atMillis, pending)
                return
            } catch (_: SecurityException) {
                // 能力查询后权限仍可能被撤销。
            }
        }
        manager.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, atMillis, pending)
    }
}
