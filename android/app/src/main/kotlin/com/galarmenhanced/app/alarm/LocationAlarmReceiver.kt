package com.galarmenhanced.app.alarm

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.location.LocationManager
import android.os.Build
import org.json.JSONObject

class LocationAlarmReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        val action = intent.action ?: return
        val alarmId = intent.getStringExtra("alarmId") ?: return
        if (alarmId.isBlank()) return

        val prefs = context.getSharedPreferences(LocationAlarmHelper.PREFS_NAME, Context.MODE_PRIVATE)
        val raw = prefs.getString("loc_$alarmId", null) ?: return
        val payload = try {
            JSONObject(raw)
        } catch (_: Exception) {
            return
        }

        val targetLat = payload.optDouble("locationLat", Double.NaN)
        val targetLng = payload.optDouble("locationLng", Double.NaN)
        val radius = payload.optInt("locationRadiusMeters", 150).coerceAtLeast(50)
        val delayMinutes = payload.optInt("locationDelayMinutes", 25).coerceAtLeast(0)
        val timeoutMinutes = payload.optInt("locationTimeoutMinutes", 60).coerceAtLeast(5)
        val useDate = payload.optBoolean("useDate", true)
        val useTime = payload.optBoolean("useTime", true)
        val locationTimeMode = payload.optString("locationTimeMode", "any")
        val locationStartMinutes = payload.optInt("locationStartMinutes", 480)
        val locationEndMinutes = payload.optInt("locationEndMinutes", 1080)
        val scheduledMillis = payload.optLong("triggerAtMillis", System.currentTimeMillis())

        when (action) {
            LocationAlarmHelper.ACTION_PROXIMITY -> {
                val entering = intent.getBooleanExtra(LocationManager.KEY_PROXIMITY_ENTERING, true)
                if (!entering) return

                val now = System.currentTimeMillis()
                if (useDate && !useTime && !LocationAlarmHelper.isSameLocalDay(now, scheduledMillis)) {
                    // Date + Location mode: ignore arrivals on a different day
                    return
                }
                if (!LocationAlarmHelper.isWithinTimeWindow(
                        now,
                        locationTimeMode,
                        locationStartMinutes,
                        locationEndMinutes
                    )
                ) {
                    // Arrival is outside the configured allowed time window
                    return
                }

                // Prevent duplicate triggers for the same arrival
                if (prefs.getBoolean("arrived_$alarmId", false)) return
                prefs.edit().putBoolean("arrived_$alarmId", true).apply()

                AlarmRepeatHelper.recordHistoryEvent(context, payload, "location_arrived", now)
                LocationAlarmHelper.scheduleDelayedRing(context, payload, delayMinutes)
            }

            LocationAlarmHelper.ACTION_CHECK_TIME_LOCATION -> {
                val now = System.currentTimeMillis()
                val windowStart = intent.getLongExtra("windowStartMillis", scheduledMillis)
                val loc = LocationAlarmHelper.getBestLastKnownLocation(context)
                val inside = loc != null &&
                    !targetLat.isNaN() &&
                    !targetLng.isNaN() &&
                    LocationAlarmHelper.isInsideRadius(loc, targetLat, targetLng, radius)

                if (inside) {
                    prefs.edit().putBoolean("arrived_$alarmId", true).apply()
                    AlarmRepeatHelper.recordHistoryEvent(context, payload, "location_arrived", now)
                    LocationAlarmHelper.scheduleDelayedRing(context, payload, delayMinutes)
                    return
                }

                val elapsedMs = now - windowStart
                if (elapsedMs >= timeoutMinutes * 60_000L) {
                    // 1 hour passed without entering the place: ignore WITHOUT ringing!
                    AlarmRepeatHelper.recordHistoryEvent(context, payload, "location_timeout", now)
                    LocationAlarmHelper.cancelLocationAlarm(context, alarmId)
                    return
                }

                // Still inside timeout window — re-check later without ringing
                LocationAlarmHelper.scheduleRecheck(context, alarmId, windowStart)
            }

            LocationAlarmHelper.ACTION_FIRE_DELAYED -> {
                prefs.edit().remove("arrived_$alarmId").apply()
                val serviceIntent = Intent(context, AlarmRingingService::class.java).apply {
                    putExtra("payload", payload.toString())
                }
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                    context.startForegroundService(serviceIntent)
                } else {
                    context.startService(serviceIntent)
                }
            }
        }
    }
}
