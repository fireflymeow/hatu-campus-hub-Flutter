package com.fireflyneko.hatucampushub

import android.app.AlarmManager
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.os.Bundle
import android.util.Log

private val accountPattern = Regex("[0-9a-f]{64}")
private const val LOG_TAG = "ReminderHost"

class CourseReminderReceiver : BroadcastReceiver() {
    @Suppress("DEPRECATION")
    override fun onReceive(context: Context, intent: Intent) {
        val account = intent.getStringExtra("accountKey")?.takeIf(accountPattern::matches) ?: return
        val action = intent.action ?: return
        when (action) {
            REMINDER_ACTION_PREFIX + "COURSE_REMINDER_ALARM" -> {
                val events = intent.getParcelableArrayListExtra<Bundle>("events").orEmpty().mapNotNull { event ->
                    val instance = event.getString("instanceKey")?.takeIf(String::isNotBlank)
                        ?: return@mapNotNull null
                    val at = event.getLong("atMillis").takeIf { it > 0 } ?: return@mapNotNull null
                    val type = event.getString("type")
                    val minutes = if (event.containsKey("minutesBefore")) event.getInt("minutesBefore") else null
                    val valid = when (type) {
                        "node" -> minutes != null && minutes in 1..120
                        "promote", "start" -> minutes == null
                        else -> false
                    }
                    if (!valid) return@mapNotNull null
                    mapOf("instanceKey" to instance, "atMillis" to at, "type" to type, "minutesBefore" to minutes)
                }
                if (events.isEmpty()) return
                forward(context, "onCourseAlarm", mapOf("accountKey" to account, "events" to events), goAsync())
            }
            REMINDER_ACTION_PREFIX + "COURSE_REMINDER_RECONCILE" ->
                forward(context, "onCourseDay", account, goAsync())
            REMINDER_ACTION_PREFIX + "COURSE_REMINDER_PROGRESS" ->
                forward(context, "onCourseProgress", account, goAsync())
            REMINDER_ACTION_PREFIX + "COURSE_REMINDER_STOP",
            REMINDER_ACTION_PREFIX + "COURSE_REMINDER_DELETE" -> {
                val instance = intent.getStringExtra("instanceKey")?.takeIf(String::isNotBlank) ?: return
                val args = mutableMapOf<String, Any>("accountKey" to account, "instanceKey" to instance)
                val method = if (action == REMINDER_ACTION_PREFIX + "COURSE_REMINDER_DELETE") {
                    args["postedStart"] = intent.getLongExtra("postedStart", 0L).takeIf { it > 0 } ?: return
                    "dismissCourse"
                } else {
                    "stopCourse"
                }
                forward(context, method, args, goAsync())
            }
        }
    }
}

class ScheduleReminderReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        if (intent.action != REMINDER_ACTION_PREFIX + "SCHEDULE_REMINDER_ALARM") return
        val account = intent.getStringExtra("accountKey")?.takeIf(accountPattern::matches) ?: return
        val taskId = intent.getStringExtra("taskId")?.takeIf(String::isNotBlank) ?: return
        val at = intent.getLongExtra("atMillis", 0L).takeIf { it > 0 } ?: return
        val args = mapOf("accountKey" to account, "taskId" to taskId, "atMillis" to at)
        forward(context, "onScheduleAlarm", args, goAsync())
    }
}

class ReminderRecoveryReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        when (intent.action) {
            Intent.ACTION_BOOT_COMPLETED, Intent.ACTION_USER_UNLOCKED, Intent.ACTION_TIME_CHANGED,
            Intent.ACTION_TIMEZONE_CHANGED, Intent.ACTION_MY_PACKAGE_REPLACED -> {
                WidgetRenderer.refreshAllFromStore(context)
                forward(context, "reconcile", mapOf("systemRecovery" to true), goAsync())
            }
            AlarmManager.ACTION_SCHEDULE_EXACT_ALARM_PERMISSION_STATE_CHANGED ->
                forward(context, "reconcile", null, goAsync())
        }
    }
}

private fun forward(
    context: Context,
    method: String,
    args: Any?,
    pending: BroadcastReceiver.PendingResult,
) {
    try {
        (context.applicationContext as HatuApplication).reminderHost.deliver(method, args, pending::finish)
    } catch (error: Exception) {
        Log.e(LOG_TAG, "Unable to start Dart reminder owner", error)
        pending.finish()
    }
}
