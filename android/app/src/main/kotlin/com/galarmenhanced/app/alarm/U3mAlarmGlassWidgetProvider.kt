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

class U3mAlarmGlassWidgetProvider : AppWidgetProvider() {

    override fun onReceive(context: Context, intent: Intent) {
        super.onReceive(context, intent)
        if (intent.action == ACTION_OPEN_MASROFY_GLASS) {
            try {
                val assistantLink = Intent(Intent.ACTION_VIEW, Uri.parse("masrofy://assistant")).apply {
                    setPackage("com.masrofy.app")
                    addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP)
                }
                if (assistantLink.resolveActivity(context.packageManager) != null) {
                    context.startActivity(assistantLink)
                    return
                }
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
        const val ACTION_OPEN_MASROFY_GLASS = "com.galarmenhanced.app.ACTION_OPEN_MASROFY_GLASS"

        fun updateAllWidgets(context: Context) {
            try {
                val mgr = AppWidgetManager.getInstance(context)
                val comp = ComponentName(context, U3mAlarmGlassWidgetProvider::class.java)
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
            val views = RemoteViews(context.packageName, R.layout.widget_u3m_alarm_glass)

            // Control the semi-transparent smoked-glass interior opacity from Settings (0%..100%),
            // while keeping the 3D crystal glass rim crisp and bright.
            val prefs = context.getSharedPreferences("galarm_native_store", Context.MODE_PRIVATE)
            val opacity = prefs.getFloat("widget_opacity", 0.75f).coerceIn(0.0f, 1.0f)
            val tintAlpha = (opacity * 255f).toInt().coerceIn(0, 255)
            views.setInt(R.id.widget_glass_tint_image, "setImageAlpha", tintAlpha)
            views.setInt(R.id.widget_glass_bg_image, "setImageAlpha", 255)

            // Center yellow Sticky Note button -> open Quick Capture
            val stickyIntent = Intent(context, StickyNoteCaptureActivity::class.java).apply {
                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP)
            }
            val stickyPi = PendingIntent.getActivity(
                context,
                5204,
                stickyIntent,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
            )
            views.setOnClickPendingIntent(R.id.widget_glass_sticky_note_btn, stickyPi)

            // Tap widget body -> open U3m Alarm
            val openAppIntent = Intent(context, MainActivity::class.java).apply {
                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP)
            }
            val openAppPi = PendingIntent.getActivity(
                context,
                5201,
                openAppIntent,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
            )
            views.setOnClickPendingIntent(R.id.widget_glass_info_box, openAppPi)

            // Tap red glass mic orb -> open U3m Voice Assistant
            val openVoiceIntent = Intent(context, MainActivity::class.java).apply {
                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP)
                putExtra("open_voice", true)
            }
            val openVoicePi = PendingIntent.getActivity(
                context,
                5202,
                openVoiceIntent,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
            )
            views.setOnClickPendingIntent(R.id.widget_glass_mic_btn, openVoicePi)

            // Tap green glass mic orb -> launch Masrofy Smart Voice Assistant
            val masrofyIntent = Intent(context, U3mAlarmGlassWidgetProvider::class.java).apply {
                action = ACTION_OPEN_MASROFY_GLASS
            }
            val masrofyPi = PendingIntent.getBroadcast(
                context,
                5203,
                masrofyIntent,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
            )
            views.setOnClickPendingIntent(R.id.widget_glass_masrofy_btn, masrofyPi)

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
