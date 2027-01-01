package com.galarmenhanced.app.alarm

import android.Manifest
import android.app.AlarmManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.location.Location
import android.location.LocationManager
import android.os.Build
import androidx.core.content.ContextCompat
import com.galarmenhanced.app.MainActivity
import org.json.JSONObject
import java.util.Calendar

object LocationAlarmHelper {
    const val PREFS_NAME = "galarm_location_store"
    const val ACTION_PROXIMITY = "com.galarmenhanced.app.ACTION_LOCATION_PROXIMITY"
    const val ACTION_CHECK_TIME_LOCATION = "com.galarmenhanced.app.ACTION_CHECK_TIME_LOCATION"
    const val ACTION_FIRE_DELAYED = "com.galarmenhanced.app.ACTION_LOCATION_FIRE_DELAYED"

    private const val CHECK_INTERVAL_MS = 3 * 60_000L // 3 min re-check during 1h window

    fun hasLocationPermission(context: Context): Boolean {
        val fine = ContextCompat.checkSelfPermission(
            context,
            Manifest.permission.ACCESS_FINE_LOCATION
        ) == PackageManager.PERMISSION_GRANTED
        val coarse = ContextCompat.checkSelfPermission(
            context,
            Manifest.permission.ACCESS_COARSE_LOCATION
        ) == PackageManager.PERMISSION_GRANTED
        return fine || coarse
    }

    fun hasBackgroundLocationPermission(context: Context): Boolean {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.Q) {
            return hasLocationPermission(context)
        }
        return ContextCompat.checkSelfPermission(
            context,
            Manifest.permission.ACCESS_BACKGROUND_LOCATION
        ) == PackageManager.PERMISSION_GRANTED
    }

    fun getBestLastKnownLocation(context: Context): Location? {
        if (!hasLocationPermission(context)) return null
        val lm = context.getSystemService(Context.LOCATION_SERVICE) as LocationManager
        val providers = listOf(
            LocationManager.GPS_PROVIDER,
            LocationManager.NETWORK_PROVIDER,
            LocationManager.PASSIVE_PROVIDER
        )
        var best: Location? = null
        for (p in providers) {
            try {
                val loc = lm.getLastKnownLocation(p) ?: continue
                if (best == null || loc.time > best.time) {
                    best = loc
                }
            } catch (_: SecurityException) {
            } catch (_: IllegalArgumentException) {
            }
        }
        return best
    }

    fun isInsideRadius(
        loc: Location,
        targetLat: Double,
        targetLng: Double,
        radiusMeters: Int
    ): Boolean {
        val results = FloatArray(1)
        Location.distanceBetween(loc.latitude, loc.longitude, targetLat, targetLng, results)
        return results[0] <= radiusMeters.toFloat()
    }

    fun isSameLocalDay(millisA: Long, millisB: Long): Boolean {
        val ca = Calendar.getInstance().apply { timeInMillis = millisA }
        val cb = Calendar.getInstance().apply { timeInMillis = millisB }
        return ca.get(Calendar.YEAR) == cb.get(Calendar.YEAR) &&
            ca.get(Calendar.DAY_OF_YEAR) == cb.get(Calendar.DAY_OF_YEAR)
    }

    fun isWithinTimeWindow(
        nowMillis: Long,
        mode: String,
        startMinutes: Int,
        endMinutes: Int
    ): Boolean {
        if (mode == "any" || mode.isBlank()) return true
        val cal = Calendar.getInstance().apply { timeInMillis = nowMillis }
        val nowMin = cal.get(Calendar.HOUR_OF_DAY) * 60 + cal.get(Calendar.MINUTE)
        return when (mode) {
            "after" -> nowMin > startMinutes
            "before" -> nowMin < endMinutes
            "between" -> {
                if (startMinutes <= endMinutes) {
                    nowMin in startMinutes..endMinutes
                } else {
                    // Overnight range (e.g., 22:00 to 06:00)
                    nowMin >= startMinutes || nowMin <= endMinutes
                }
            }
            else -> true
        }
    }

    fun scheduleLocationAlarm(context: Context, payload: JSONObject): Boolean {
        val alarmId = payload.optString("alarmId", "")
        if (alarmId.isBlank()) return false

        val useTime = payload.optBoolean("useTime", true)
        val useDate = payload.optBoolean("useDate", true)
        val triggerAtMillis = payload.optLong("triggerAtMillis", System.currentTimeMillis())

        val prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
        prefs.edit().putString("loc_$alarmId", payload.toString()).apply()

        // Cancel any previous pending location intents for this alarm
        cancelPendingIntents(context, alarmId)

        return if (useTime) {
            // Time + Location (with or without specific date):
            // Wait until triggerAtMillis, then check location (1-hour timeout if outside).
            val checkStart = if (triggerAtMillis > System.currentTimeMillis()) {
                triggerAtMillis
            } else {
                System.currentTimeMillis() + 2_000L
            }
            scheduleExactBroadcast(
                context = context,
                requestCode = alarmId.hashCode() xor 0x1111,
                action = ACTION_CHECK_TIME_LOCATION,
                alarmId = alarmId,
                windowStartMillis = triggerAtMillis,
                fireAtMillis = checkStart
            )
            true
        } else {
            // Location-only or Date+Location: register proximity alert.
            val registered = registerProximityAlert(context, payload)
            if (useDate) {
                // Keep watching across that day
                registered
            } else {
                registered
            }
        }
    }

    fun registerProximityAlert(context: Context, payload: JSONObject): Boolean {
        if (!hasLocationPermission(context)) return false
        val alarmId = payload.optString("alarmId", "")
        val lat = payload.optDouble("locationLat", Double.NaN)
        val lng = payload.optDouble("locationLng", Double.NaN)
        val radius = payload.optInt("locationRadiusMeters", 150).coerceAtLeast(50)
        if (alarmId.isBlank() || lat.isNaN() || lng.isNaN()) return false

        val lm = context.getSystemService(Context.LOCATION_SERVICE) as LocationManager
        val intent = Intent(context, LocationAlarmReceiver::class.java).apply {
            action = ACTION_PROXIMITY
            putExtra("alarmId", alarmId)
        }
        val pi = PendingIntent.getBroadcast(
            context,
            alarmId.hashCode() xor 0x2222,
            intent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_MUTABLE
        )
        return try {
            lm.addProximityAlert(lat, lng, radius.toFloat(), -1L, pi)
            true
        } catch (_: SecurityException) {
            false
        } catch (_: IllegalArgumentException) {
            false
        }
    }

    fun scheduleDelayedRing(
        context: Context,
        payload: JSONObject,
        delayMinutes: Int
    ) {
        val alarmId = payload.optString("alarmId", "")
        if (alarmId.isBlank()) return
        val safeDelay = delayMinutes.coerceAtLeast(0)
        val fireAt = System.currentTimeMillis() + safeDelay * 60_000L

        if (safeDelay == 0) {
            MainActivity.scheduleWithAlarmManager(
                context,
                JSONObject(payload.toString()).apply {
                    put("triggerAtMillis", System.currentTimeMillis() + 1_500L)
                }
            )
            return
        }

        scheduleExactBroadcast(
            context = context,
            requestCode = alarmId.hashCode() xor 0x3333,
            action = ACTION_FIRE_DELAYED,
            alarmId = alarmId,
            windowStartMillis = System.currentTimeMillis(),
            fireAtMillis = fireAt
        )
    }

    fun scheduleRecheck(
        context: Context,
        alarmId: String,
        windowStartMillis: Long
    ) {
        scheduleExactBroadcast(
            context = context,
            requestCode = alarmId.hashCode() xor 0x1111,
            action = ACTION_CHECK_TIME_LOCATION,
            alarmId = alarmId,
            windowStartMillis = windowStartMillis,
            fireAtMillis = System.currentTimeMillis() + CHECK_INTERVAL_MS
        )
    }

    private fun scheduleExactBroadcast(
        context: Context,
        requestCode: Int,
        action: String,
        alarmId: String,
        windowStartMillis: Long,
        fireAtMillis: Long
    ) {
        val am = context.getSystemService(Context.ALARM_SERVICE) as AlarmManager
        val intent = Intent(context, LocationAlarmReceiver::class.java).apply {
            this.action = action
            putExtra("alarmId", alarmId)
            putExtra("windowStartMillis", windowStartMillis)
        }
        val pi = PendingIntent.getBroadcast(
            context,
            requestCode,
            intent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )
        try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                am.setExactAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, fireAtMillis, pi)
            } else {
                am.setExact(AlarmManager.RTC_WAKEUP, fireAtMillis, pi)
            }
        } catch (_: SecurityException) {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                am.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, fireAtMillis, pi)
            } else {
                am.set(AlarmManager.RTC_WAKEUP, fireAtMillis, pi)
            }
        }
    }

    fun cancelLocationAlarm(context: Context, alarmId: String) {
        cancelPendingIntents(context, alarmId)
        context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
            .edit()
            .remove("loc_$alarmId")
            .remove("arrived_$alarmId")
            .apply()
    }

    private fun cancelPendingIntents(context: Context, alarmId: String) {
        val am = context.getSystemService(Context.ALARM_SERVICE) as AlarmManager
        val checkPi = PendingIntent.getBroadcast(
            context,
            alarmId.hashCode() xor 0x1111,
            Intent(context, LocationAlarmReceiver::class.java).apply {
                action = ACTION_CHECK_TIME_LOCATION
            },
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )
        am.cancel(checkPi)

        val delayedPi = PendingIntent.getBroadcast(
            context,
            alarmId.hashCode() xor 0x3333,
            Intent(context, LocationAlarmReceiver::class.java).apply {
                action = ACTION_FIRE_DELAYED
            },
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )
        am.cancel(delayedPi)

        try {
            val lm = context.getSystemService(Context.LOCATION_SERVICE) as LocationManager
            val proxPi = PendingIntent.getBroadcast(
                context,
                alarmId.hashCode() xor 0x2222,
                Intent(context, LocationAlarmReceiver::class.java).apply {
                    action = ACTION_PROXIMITY
                },
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_MUTABLE
            )
            lm.removeProximityAlert(proxPi)
        } catch (_: SecurityException) {
        }
    }

    fun rescheduleAll(context: Context) {
        val prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
        for ((key, value) in prefs.all) {
            if (!key.startsWith("loc_") || value !is String) continue
            try {
                val payload = JSONObject(value)
                scheduleLocationAlarm(context, payload)
            } catch (_: Exception) {
            }
        }
    }
}
