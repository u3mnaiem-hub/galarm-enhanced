package com.galarmenhanced.app.alarm

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.net.Uri
import android.widget.RemoteViews
import android.widget.Toast
import com.galarmenhanced.app.MainActivity
import com.galarmenhanced.app.R
import com.galarmenhanced.app.stickynote.StickyNoteCaptureActivity
import org.json.JSONObject
import java.text.SimpleDateFormat
import java.util.Date
import java.util.Locale

class U3mAlarmWidgetProvider : AppWidgetProvider() {

    override fun onReceive(context: Context, intent: Intent) {
        super.onReceive(context, intent)
        if (intent.action == ACTION_OPEN_MASROFY) {
            try {
                // First try deep link masrofy://assistant to open Masrofy's new Smart Floating Voice Assistant directly
                val assistantLink = Intent(Intent.ACTION_VIEW, Uri.parse("masrofy://assistant")).apply {
                    setPackage("com.masrofy.app")
                    addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP)
                }
                if (assistantLink.resolveActivity(context.packageManager) != null) {
                    context.startActivity(assistantLink)
                    return
                }
                // Fallback to masrofy://voice if an older version is installed
                val voiceLink = Intent(Intent.ACTION_VIEW, Uri.parse("masrofy://voice")).apply {
                    setPackage("com.masrofy.app")
                    addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP)
                }
                if (voiceLink.resolveActivity(context.packageManager) != null) {
                    context.startActivity(voiceLink)
                    return
                }
                val launch = context.packageManager.getLaunchIntentForPackage("com.masrofy.app")
                if (launch != null) {
                    launch.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP)
                    context.startActivity(launch)
                } else {
                    Toast.makeText(
                        context,
                        "تطبيق مصروفي غير مثبّت على هذا الهاتف",
                        Toast.LENGTH_SHORT
                    ).show()
                }
            } catch (_: Throwable) {
            }
        }
    }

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
        const val ACTION_OPEN_MASROFY = "com.galarmenhanced.app.ACTION_OPEN_MASROFY"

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
                U3mAlarmGlassWidgetProvider.updateAllWidgets(context)
            } catch (_: Throwable) {
            }
        }

        private fun updateSingleWidget(
            context: Context,
            appWidgetManager: AppWidgetManager,
            appWidgetId: Int
        ) {
            val views = RemoteViews(context.packageName, R.layout.widget_u3m_alarm)

            // Apply user-configured background opacity (0.0 .. 1.0)
            val prefs = context.getSharedPreferences("galarm_native_store", Context.MODE_PRIVATE)
            val opacity = prefs.getFloat("widget_opacity", 0.75f).coerceIn(0.0f, 1.0f)
            val alphaInt = (opacity * 255f).toInt().coerceIn(0, 255)
            views.setInt(R.id.widget_bg_image, "setImageAlpha", alphaInt)

            // Center yellow Sticky Note button -> open Quick Capture
            val stickyIntent = Intent(context, StickyNoteCaptureActivity::class.java).apply {
                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP)
            }
            val stickyPi = PendingIntent.getActivity(
                context,
                5104,
                stickyIntent,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
            )
            views.setOnClickPendingIntent(R.id.widget_sticky_note_btn, stickyPi)

            // Tap widget body -> open app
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

            // Tap emerald rounded-square Masrofy button -> launch Masrofy (com.masrofy.app)
            val masrofyIntent = Intent(context, U3mAlarmWidgetProvider::class.java).apply {
                action = ACTION_OPEN_MASROFY
            }
            val masrofyPi = PendingIntent.getBroadcast(
                context,
                5103,
                masrofyIntent,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
            )
            views.setOnClickPendingIntent(R.id.widget_masrofy_btn, masrofyPi)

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
    }
}
