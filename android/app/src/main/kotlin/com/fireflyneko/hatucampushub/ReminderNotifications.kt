package com.fireflyneko.hatucampushub

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.os.Build
import androidx.core.app.NotificationCompat
import java.time.Instant
import java.time.ZoneId
import java.time.format.DateTimeFormatter

internal const val OPEN_COURSE_REMINDER = REMINDER_ACTION_PREFIX + "OPEN_COURSE_REMINDER"
internal const val OPEN_SCHEDULE_REMINDER = REMINDER_ACTION_PREFIX + "OPEN_SCHEDULE_REMINDER"

internal class ReminderNotifications(private val context: Context) {
    private val manager = context.getSystemService(NotificationManager::class.java)
    private val shanghai = ZoneId.of("Asia/Shanghai")
    private val clock = DateTimeFormatter.ofPattern("HH:mm")
    private val date = DateTimeFormatter.ofPattern("M月d日")
    private val promotionMethod = if (Build.VERSION.SDK_INT >= 36) {
        // 方法本身在 API 36.1 才公开，先探测存在性，避免 36.0 直接调用抛 NoSuchMethodError。
        runCatching { NotificationManager::class.java.getMethod("canPostPromotedNotifications") }.getOrNull()
    } else {
        null
    }

    init {
        manager.createNotificationChannels(listOf(
            channel(COURSES, R.string.reminder_course_channel, R.string.reminder_course_channel_description),
            channel(SCHEDULES, R.string.reminder_schedule_channel, R.string.reminder_schedule_channel_description),
        ))
    }

    fun notificationsAllowed(): Boolean = manager.areNotificationsEnabled()

    fun promotionSupported(): Boolean = promotionMethod != null

    fun diagnostics(): Map<String, Any?> {
        val active = manager.activeNotifications.filter { it.tag?.startsWith(COURSE_TAG) == true }
        val requested = active.filter {
            promotionMethod != null && NotificationCompat.isRequestPromotedOngoing(it.notification)
        }
        return mapOf(
            "notificationsAllowed" to notificationsAllowed(),
            "channelEnabled" to channelEnabled(COURSES),
            "scheduleChannelEnabled" to channelEnabled(SCHEDULES),
            "promotionSupported" to promotionSupported(),
            "promotionAllowed" to (runCatching { promotionMethod?.invoke(manager) }.getOrNull() == true),
            "promotable" to requested.takeIf { it.isNotEmpty() }?.any {
                NotificationCompat.hasPromotableCharacteristics(it.notification)
            },
            "actuallyPromoted" to (promotionMethod != null && active.any {
                it.notification.flags and Notification.FLAG_PROMOTED_ONGOING != 0
            }),
        )
    }

    fun postCourse(notice: Map<*, *>): Boolean {
        if (!canPost(COURSES)) return false
        val now = System.currentTimeMillis()
        val start = (notice["startMillis"] as Number).toLong()
        val account = notice["accountKey"] as String
        val instance = notice["instanceKey"] as String
        val courses = (notice["courses"] as List<*>).map { it as Map<*, *> }
        val firstName = courses.first()["name"] as String
        val title = if (courses.size == 1) firstName
            else context.getString(R.string.reminder_course_conflict, courses.size)
        val lines = courses.map { course ->
            val from = Instant.ofEpochMilli((course["startMillis"] as Number).toLong()).atZone(shanghai)
            val to = Instant.ofEpochMilli((course["endMillis"] as Number).toLong()).atZone(shanghai)
            val day = if (from.toLocalDate() == Instant.ofEpochMilli(now).atZone(shanghai).toLocalDate()) {
                context.getString(R.string.reminder_today)
            } else {
                from.format(date)
            }
            val room = (course["location"] as String).ifBlank { context.getString(R.string.reminder_unknown_room) }
            val name = if (courses.size > 1) "${course["name"]} · " else ""
            "$name$room · $day ${from.format(clock)}–${to.format(clock)}"
        }
        val payload = notice["openPayload"] as Map<*, *>
        val open = openIntent(OPEN_COURSE_REMINDER, "reminder", "open", account, instance)
            .putExtra("reminder_account_key", payload["reminder_account_key"] as String)
            .putExtra("reminder_semester", payload["reminder_semester"] as String)
            .putExtra("reminder_week", (payload["reminder_week"] as Number).toInt())
            .putExtra("reminder_date", payload["reminder_date"] as String)
            .putStringArrayListExtra("reminder_course_ids", ArrayList((payload["reminder_course_ids"] as List<*>)
                .filterIsInstance<String>().take(128)))
        val stop = courseIntent(context, "COURSE_REMINDER_STOP", "stop", account, instance)
            .putExtra("accountKey", account).putExtra("instanceKey", instance)
        val delete = courseIntent(context, "COURSE_REMINDER_DELETE", "delete", account, instance, start.toString())
            .putExtra("accountKey", account).putExtra("instanceKey", instance).putExtra("postedStart", start)
        val hide = notice["hideLockScreenDetails"] == true
        val live = notice["promote"] == true && promotionMethod != null
        val builder = builder(COURSES)
            .setContentTitle(title)
            .setContentText(lines.joinToString("；"))
            .setContentIntent(activityPending(open))
            .setDeleteIntent(broadcastPending(delete))
            .addAction(0, context.getString(R.string.reminder_stop), broadcastPending(stop))
            .setWhen(start).setShowWhen(true).setUsesChronometer(true).setChronometerCountDown(true)
            .setOngoing(live).setAutoCancel(false)
            .setVisibility(if (hide) NotificationCompat.VISIBILITY_PRIVATE else NotificationCompat.VISIBILITY_PUBLIC)
            .setTimeoutAfter((start - now).coerceAtLeast(1))
        if (notice["alert"] == false) builder.setSilent(true)
        if (hide) {
            builder.setPublicVersion(builder(COURSES)
                .setContentTitle(context.getString(R.string.reminder_hidden_title))
                .setContentText(context.getString(R.string.reminder_hidden_body))
                .setVisibility(NotificationCompat.VISIBILITY_PUBLIC).build())
        }
        if (live) {
            val shortText = when {
                hide -> context.getString(R.string.reminder_hidden_title)
                courses.size > 1 -> context.getString(R.string.reminder_course_conflict_short, courses.size)
                else -> firstName.substring(0, firstName.offsetByCodePoints(0, minOf(5, firstName.codePointCount(0, firstName.length))))
            }
            builder.setRequestPromotedOngoing(true).setShortCriticalText(shortText)
                .setStyle(NotificationCompat.ProgressStyle()
                    .setProgressSegments(listOf(NotificationCompat.ProgressStyle.Segment(1000)))
                    .setProgress((notice["progress"] as Number).toInt().coerceIn(0, 1000)))
        } else {
            builder.setStyle(NotificationCompat.BigTextStyle().bigText(lines.joinToString("\n")))
        }
        manager.notify(COURSE_TAG + instance, ID, builder.build())
        return true
    }

    fun postSchedule(notice: Map<*, *>): Boolean {
        if (!canPost(SCHEDULES)) return false
        val accountKey = notice["accountKey"] as String
        val taskId = notice["taskId"] as String
        val title = notice["title"] as String
        val subtitle = (notice["subtitle"] as? String).orEmpty()
        val date = notice["date"] as? String
        val dueMillis = (notice["dueMillis"] as? Number)?.toLong()
        val hide = notice["hideLockScreenDetails"] == true

        val open = openIntent(OPEN_SCHEDULE_REMINDER, "schedule", "open", accountKey, taskId)
            .putExtra("schedule_account_key", accountKey)
            .putExtra("schedule_task_id", taskId)
        if (!date.isNullOrBlank()) {
            open.putExtra("schedule_date", date)
        }

        val noticeBuilder = builder(SCHEDULES)
            .setContentTitle(title)
            .setContentText(subtitle.ifBlank { context.getString(R.string.reminder_schedule_channel) })
            .setContentIntent(activityPending(open))
            .setAutoCancel(true)
            .setVisibility(if (hide) NotificationCompat.VISIBILITY_PRIVATE else NotificationCompat.VISIBILITY_PUBLIC)
        if (hide) {
            noticeBuilder.setPublicVersion(hiddenScheduleVersion())
        }
        if (dueMillis != null && dueMillis > System.currentTimeMillis()) {
            noticeBuilder
                .setWhen(dueMillis)
                .setShowWhen(true)
                .setUsesChronometer(true)
                .setChronometerCountDown(true)
        }
        manager.notify(SCHEDULE_TAG + taskId, ID, noticeBuilder.build())
        return true
    }

    fun protectSchedules() {
        val canUpdate = canPost(SCHEDULES)
        for (active in manager.activeNotifications) {
            if (active.tag?.startsWith(SCHEDULE_TAG) != true ||
                active.notification.visibility != Notification.VISIBILITY_PUBLIC) continue
            if (canUpdate) {
                try {
                    val redacted = Notification.Builder.recoverBuilder(context, active.notification)
                        .setVisibility(Notification.VISIBILITY_PRIVATE)
                        .setPublicVersion(hiddenScheduleVersion())
                        .setOnlyAlertOnce(true)
                        .build()
                    manager.notify(active.tag, active.id, redacted)
                    continue
                } catch (_: Exception) {
                    // 重建失败时撤回仍可能在锁屏展示详情的通知。
                }
            }
            manager.cancel(active.tag, active.id)
        }
    }

    private fun hiddenScheduleVersion() = builder(SCHEDULES)
        .setContentTitle(context.getString(R.string.reminder_schedule_hidden_title))
        .setContentText(context.getString(R.string.reminder_schedule_hidden_body))
        .setVisibility(NotificationCompat.VISIBILITY_PUBLIC)
        .build()

    fun cancelCourse(instance: String) = manager.cancel(COURSE_TAG + instance, ID)
    fun cancelCourses() = cancelTagged(COURSE_TAG)
    fun cancelSchedule(taskId: String) = manager.cancel(SCHEDULE_TAG + taskId, ID)
    fun cancelSchedules() = cancelTagged(SCHEDULE_TAG)

    private fun cancelTagged(prefix: String) {
        manager.activeNotifications.filter { it.tag?.startsWith(prefix) == true }.forEach {
            manager.cancel(it.tag, it.id)
        }
    }

    private fun canPost(id: String): Boolean = notificationsAllowed() && channelEnabled(id)

    private fun channelEnabled(id: String): Boolean =
        manager.getNotificationChannel(id)?.importance?.let { it != NotificationManager.IMPORTANCE_NONE } == true

    private fun channel(id: String, name: Int, detail: Int) =
        NotificationChannel(id, context.getString(name), NotificationManager.IMPORTANCE_HIGH).apply {
            description = context.getString(detail)
            enableVibration(true)
        }

    private fun builder(channel: String) = NotificationCompat.Builder(context, channel)
        .setSmallIcon(R.drawable.ic_course_reminder)
        .setCategory(NotificationCompat.CATEGORY_REMINDER)
        .setPriority(NotificationCompat.PRIORITY_HIGH)

    private fun openIntent(action: String, scope: String, vararg path: String) =
        Intent(context, MainActivity::class.java).setAction(action)
            .setData(reminderUri(scope, *path))
            .addFlags(Intent.FLAG_ACTIVITY_CLEAR_TOP or Intent.FLAG_ACTIVITY_SINGLE_TOP)

    private fun activityPending(intent: Intent): PendingIntent =
        PendingIntent.getActivity(context, 0, intent, REMINDER_INTENT_FLAGS)

    private fun broadcastPending(intent: Intent): PendingIntent =
        PendingIntent.getBroadcast(context, 0, intent, REMINDER_INTENT_FLAGS)

    private companion object {
        const val COURSES = "course_reminders"
        const val COURSE_TAG = "course_reminder:"
        const val SCHEDULES = "schedule_reminders"
        const val SCHEDULE_TAG = "schedule_reminder:"
        const val ID = 1
    }
}
