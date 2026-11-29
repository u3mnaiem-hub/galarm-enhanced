package com.galarmenhanced.app.alarm

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.widget.RemoteViews
import com.galarmenhanced.app.MainActivity
import com.galarmenhanced.app.R
import org.json.JSONObject
import java.text.SimpleDateFormat
import java.util.Date
import java.util.Locale

class U3mAlarmWidgetProvider : AppWidgetProvider() {

    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray
    ) {
        for (appWidgetId in appWidgetIds) {
            updateSingleWidget(context, appWidgetManager, appWidgetId)
        }
    }

    companion object {
        fun updateAllWidgets(context: Context) {
            try {
                val mgr = AppWidgetManager.getInstance(context)
                val comp = ComponentName(context, U3mAlarmWidgetProvider::class.java)
                val ids = mgr.getAppWidgetIds(comp)
                if (ids.isNotEmpty()) {
                    for (id in ids) {
                        updateSingleWidget(context, mgr, id)
                    }
                }
            } catch (_: Throwable) {
            }
        }

        private fun updateSingleWidget(
            context: Context,
            appWidgetManager: AppWidgetManager,
            appWidgetId: Int
        ) {
            val views = RemoteViews(context.packageName, R.layout.widget_u3m_alarm)

            val next = findNextUpcomingAlarm(context)
            if (next != null) {
                val triggerAt = next.optLong("triggerAtMillis", 0L)
                val title = next.optString("title", "منبه").ifBlank { "منبه" }
                val fmt = SimpleDateFormat("hh:mm a", Locale.getDefault())
                views.setTextViewText(R.id.widget_time, fmt.format(Date(triggerAt)))
                views.setTextViewText(R.id.widget_title, title)
                views.setTextViewText(R.id.widget_countdown, formatCountdown(triggerAt))
            } else {
                views.setTextViewText(R.id.widget_time, "--:--")
                views.setTextViewText(R.id.widget_title, "لا يوجد منبه قادم")
                views.setTextViewText(R.id.widget_countdown, "اضغط المايك لإضافة منبه صوتي")
            }

            // Tap info box -> open app
            val openAppIntent = Intent(context, MainActivity::class.java).apply {
                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP)
            }
            val openAppPi = PendingIntent.getActivity(
                context,
                5101,
                openAppIntent,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
            )
            views.setOnClickPendingIntent(R.id.widget_info_box, openAppPi)

            // Tap red mic button -> open app directly into Voice Assistant!
            val openVoiceIntent = Intent(context, MainActivity::class.java).apply {
                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP)
                putExtra("open_voice", true)
            }
            val openVoicePi = PendingIntent.getActivity(
                context,
                5102,
                openVoiceIntent,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
            )
            views.setOnClickPendingIntent(R.id.widget_mic_btn, openVoicePi)

            appWidgetManager.updateAppWidget(appWidgetId, views)
        }

        private fun findNextUpcomingAlarm(context: Context): JSONObject? {
            val prefs = context.getSharedPreferences("galarm_native_store", Context.MODE_PRIVATE)
            val now = System.currentTimeMillis()
            var best: JSONObject? = null
            var bestTime = Long.MAX_VALUE
            for ((k, v) in prefs.all) {
                if (!k.startsWith("alarm_") || v !is String) continue
                try {
                    val obj = JSONObject(v)
                    val t = obj.optLong("triggerAtMillis", 0L)
                    if (t > now && t < bestTime) {
                        bestTime = t
                        best = obj
                    }
                } catch (_: Throwable) {
                }
            }
            return best
        }

        private fun formatCountdown(triggerAtMillis: Long): String {
            val diffMin = ((triggerAtMillis - System.currentTimeMillis()) / 60_000L).coerceAtLeast(1L)
            val days = diffMin / (60 * 24)
            val hours = (diffMin % (60 * 24)) / 60
            val mins = diffMin % 60
            return when {
                days > 0 -> "يرن بعد $days يوم و $hours ساعة"
                hours > 0 && mins > 0 -> "يرن بعد $hours ساعة و $mins دقيقة"
                hours > 0 -> "يرن بعد $hours ساعة"
                else -> "يرن بعد $mins دقيقة"
            }
        }
    }
}
