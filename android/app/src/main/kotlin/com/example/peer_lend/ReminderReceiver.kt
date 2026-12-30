// Generated with OpenAI Codex; student review and individual explanation pending.
package com.example.peer_lend

import android.Manifest
import android.app.AlarmManager
import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Build

/** No account, loan, amount or counterparty identifiers are stored here. */
internal object ReminderAlarms {
    private const val CHANNEL = "repayment_reminders"
    private const val TIMES = "trigger_times"
    private const val NOTICE_ID = 7301

    private fun preferences(context: Context) =
        context.getSharedPreferences("peer_lend_reminder_alarms", Context.MODE_PRIVATE)

    private fun notifications(context: Context) =
        context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager

    private fun alarms(context: Context) =
        context.getSystemService(Context.ALARM_SERVICE) as AlarmManager

    private fun channel(context: Context) {
        if (Build.VERSION.SDK_INT >= 26) {
            notifications(context).createNotificationChannel(
                NotificationChannel(CHANNEL, "PeerLend reminders", NotificationManager.IMPORTANCE_DEFAULT)
            )
        }
    }

    fun permission(context: Context): String {
        if (Build.VERSION.SDK_INT >= 33 &&
            context.checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) != PackageManager.PERMISSION_GRANTED
        ) return "denied"
        if (Build.VERSION.SDK_INT >= 24 && !notifications(context).areNotificationsEnabled()) {
            return "denied"
        }
        channel(context)
        if (Build.VERSION.SDK_INT >= 26 &&
            notifications(context).getNotificationChannel(CHANNEL)?.importance == NotificationManager.IMPORTANCE_NONE
        ) return "denied"
        return "granted"
    }

    private fun pending(context: Context, time: Long): PendingIntent =
        PendingIntent.getBroadcast(
            context, 0,
            Intent(context, ReminderReceiver::class.java).apply {
                action = "com.example.peer_lend.REPAYMENT_REMINDER"
                data = Uri.parse("peer-lend-reminder://due/$time")
                putExtra("trigger_time", time)
            },
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )

    fun replace(context: Context, triggerTimes: List<Long>) {
        val prefs = preferences(context)
        val previous = prefs.getStringSet(TIMES, emptySet()).orEmpty().toSet()
        val future = if (triggerTimes.isNotEmpty() && permission(context) == "granted") {
            triggerTimes.filter { it > System.currentTimeMillis() }.map { it.toString() }.toSet()
        } else {
            emptySet()
        }
        // Publish desired times before touching outstanding alarms. A late
        // broadcast checks the stored set and will not revive a cancelled one.
        check(prefs.edit().putStringSet(TIMES, future).commit())
        for (time in previous - future) {
            time.toLongOrNull()?.let { alarms(context).cancel(pending(context, it)) }
        }
        for (time in future) {
            val millis = time.toLong()
            val intent = pending(context, millis)
            // An identical PendingIntent replaces rather than duplicates its
            // existing alarm. Inexact scheduling requires no exact-alarm grant.
            if (Build.VERSION.SDK_INT >= 23) {
                alarms(context).setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, millis, intent)
            } else {
                alarms(context).set(AlarmManager.RTC_WAKEUP, millis, intent)
            }
        }
        if (future.isEmpty()) notifications(context).cancel(NOTICE_ID)
    }

    fun deliver(context: Context, time: Long) {
        val prefs = preferences(context)
        val times = prefs.getStringSet(TIMES, emptySet()).orEmpty().toSet()
        if (time.toString() !in times) return
        if (!prefs.edit().putStringSet(TIMES, times - time.toString()).commit()) return
        if (permission(context) != "granted") return

        val builder = if (Build.VERSION.SDK_INT >= 26) {
            Notification.Builder(context, CHANNEL)
        } else {
            @Suppress("DEPRECATION")
            Notification.Builder(context)
        }
        val launch = context.packageManager.getLaunchIntentForPackage(context.packageName)
        if (launch != null) {
            builder.setContentIntent(
                PendingIntent.getActivity(
                    context, 0, launch,
                    PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
                )
            )
        }
        builder
            .setSmallIcon(android.R.drawable.ic_popup_reminder)
            .setContentTitle("PeerLend reminder")
            .setContentText("Open PeerLend to check your due dates.")
            .setVisibility(Notification.VISIBILITY_PRIVATE)
            .setAutoCancel(true)
        notifications(context).notify(NOTICE_ID, builder.build())
    }
}

class ReminderReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        if (intent.action != "com.example.peer_lend.REPAYMENT_REMINDER") return
        val time = intent.getLongExtra("trigger_time", -1L)
        try {
            ReminderAlarms.deliver(context, time)
        } catch (_: Exception) {
            // The OS can revoke permission while a previously scheduled
            // broadcast is in flight. Do not crash, and retain in-app dates.
        }
    }
}
