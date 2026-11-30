package com.galarmenhanced.app.alarm

import android.content.Context
import java.util.Calendar
import java.util.TimeZone
import kotlin.math.abs
import kotlin.math.acos
import kotlin.math.asin
import kotlin.math.atan2
import kotlin.math.cos
import kotlin.math.floor
import kotlin.math.roundToInt
import kotlin.math.sin
import kotlin.math.tan

/**
 * Offline astronomical prayer-times calculator (Egyptian General Authority of Survey:
 * Fajr 19.5 deg, Isha 17.5 deg, Shafi Asr factor 1).
 * Used natively by AlarmRepeatHelper so every scheduled prayer alarm automatically
 * recalculates tomorrow's exact astronomical time forever — 100% offline.
 */
object PrayerTimesHelper {
    private data class CityCoords(
        val lat: Double,
        val lng: Double,
        val fixedTzHours: Double? = null
    )

    private val cities = mapOf(
        "cairo" to CityCoords(30.0444, 31.2357),
        "alex" to CityCoords(31.2001, 29.9187),
        "delta" to CityCoords(31.0409, 31.3785),
        "canal" to CityCoords(30.5965, 32.2715),
        "assiut" to CityCoords(27.1809, 31.1837),
        "aswan" to CityCoords(25.6872, 32.6396),
        "redsea" to CityCoords(27.2579, 33.8116),
        "matrouh" to CityCoords(31.3543, 27.2373),
        "makkah" to CityCoords(21.4225, 39.8262, 3.0),
        "riyadh" to CityCoords(24.7136, 46.6753, 3.0),
        "dubai" to CityCoords(25.2048, 55.2708, 4.0),
    )

    fun computeNextPrayerTriggerMillis(context: Context, alarmId: String): Long? {
        if (!alarmId.startsWith("prayer_")) return null
        val prayerKey = alarmId.removePrefix("prayer_")
        if (prayerKey !in setOf("fajr", "dhuhr", "asr", "maghrib", "isha")) return null

        val flutterPrefs = context.getSharedPreferences("FlutterSharedPreferences", Context.MODE_PRIVATE)
        val cityId = flutterPrefs.getString("flutter.prayer_city_id", "cairo") ?: "cairo"
        val useOnline = try {
            flutterPrefs.getBoolean("flutter.prayer_auto_online", true)
        } catch (_: Throwable) {
            true
        }

        fun readIntPref(key: String, fallback: Int): Int {
            return try {
                flutterPrefs.getLong(key, fallback.toLong()).toInt()
            } catch (_: Throwable) {
                try {
                    flutterPrefs.getInt(key, fallback)
                } catch (_: Throwable) {
                    fallback
                }
            }
        }

        val legacyOffset = readIntPref("flutter.prayer_offset_min", 0)
        val offsetMin = readIntPref("flutter.prayer_offset_$prayerKey", legacyOffset)

        val coords = cities[cityId] ?: cities["cairo"]!!
        val nowMs = System.currentTimeMillis()
        // Require at least 90 seconds in the future so we always advance to tomorrow after today's prayer fires
        val thresholdMs = nowMs + 90_000L

        fun resolveForCal(c: Calendar): Long {
            val y = c.get(Calendar.YEAR)
            val mo = c.get(Calendar.MONTH) + 1
            val d = c.get(Calendar.DAY_OF_MONTH)
            if (useOnline) {
                val dk = String.format("%04d-%02d-%02d", y, mo, d)
                val cached = flutterPrefs.getString("flutter.prayer_online_${dk}_${cityId}_$prayerKey", null)
                if (cached != null && cached.contains(":")) {
                    val parts = cached.split(":")
                    val hh = parts.getOrNull(0)?.toIntOrNull()
                    val mm = parts.getOrNull(1)?.toIntOrNull()
                    if (hh != null && mm != null) {
                        val out = Calendar.getInstance().apply {
                            set(Calendar.YEAR, y)
                            set(Calendar.MONTH, mo - 1)
                            set(Calendar.DAY_OF_MONTH, d)
                            set(Calendar.HOUR_OF_DAY, hh)
                            set(Calendar.MINUTE, mm)
                            set(Calendar.SECOND, 0)
                            set(Calendar.MILLISECOND, 0)
                            add(Calendar.MINUTE, offsetMin)
                        }
                        return out.timeInMillis
                    }
                }
            }
            return computePrayerMillisForDate(
                year = y,
                month = mo,
                day = d,
                prayerKey = prayerKey,
                coords = coords,
                manualOffsetMinutes = offsetMin
            )
        }

        val cal = Calendar.getInstance()
        val todayMs = resolveForCal(cal)
        if (todayMs > thresholdMs) return todayMs

        cal.add(Calendar.DAY_OF_YEAR, 1)
        return resolveForCal(cal)
    }

    private fun computePrayerMillisForDate(
        year: Int,
        month: Int,
        day: Int,
        prayerKey: String,
        coords: CityCoords,
        manualOffsetMinutes: Int
    ): Long {
        val localCal = Calendar.getInstance().apply {
            set(Calendar.YEAR, year)
            set(Calendar.MONTH, month - 1)
            set(Calendar.DAY_OF_MONTH, day)
            set(Calendar.HOUR_OF_DAY, 12)
            set(Calendar.MINUTE, 0)
            set(Calendar.SECOND, 0)
            set(Calendar.MILLISECOND, 0)
        }
        val tz = TimeZone.getDefault()
        val deviceTzHours = tz.getOffset(localCal.timeInMillis) / 3_600_000.0
        val effectiveTz = coords.fixedTzHours ?: deviceTzHours

        val jd = julianDate(year, month, day) - coords.lng / (15.0 * 24.0)
        val d = jd - 2451545.0

        val g = fixAngle(357.529 + 0.98560028 * d)
        val q = fixAngle(280.459 + 0.98564736 * d)
        val l = fixAngle(q + 1.915 * dsin(g) + 0.020 * dsin(2.0 * g))
        val e = 23.439 - 0.00000036 * d

        val ra = darctan2(dcos(e) * dsin(l), dcos(l)) / 15.0
        val decl = darcsin(dsin(e) * dsin(l))
        val eqT = q / 15.0 - fixHour(ra)

        val dhuhrHours = fixHour(12.0 + effectiveTz - coords.lng / 15.0 - eqT)

        fun hourAngle(angleDeg: Double): Double {
            val num = -dsin(angleDeg) - dsin(coords.lat) * dsin(decl)
            val den = dcos(coords.lat) * dcos(decl)
            val ratio = (num / den).coerceIn(-1.0, 1.0)
            return darccos(ratio) / 15.0
        }

        val hours = when (prayerKey) {
            "fajr" -> dhuhrHours - hourAngle(19.5)
            "dhuhr" -> dhuhrHours
            "asr" -> {
                val asrAngle = -darccot(1.0 + dtan(abs(coords.lat - decl)))
                dhuhrHours + hourAngle(asrAngle)
            }
            "maghrib" -> dhuhrHours + hourAngle(0.833)
            "isha" -> dhuhrHours + hourAngle(17.5)
            else -> dhuhrHours
        }

        val fixed = fixHour(hours)
        val h = floor(fixed).toInt()
        val m = ((fixed - h) * 60.0).roundToInt().coerceIn(0, 59)

        val out = Calendar.getInstance().apply {
            set(Calendar.YEAR, year)
            set(Calendar.MONTH, month - 1)
            set(Calendar.DAY_OF_MONTH, day)
            set(Calendar.HOUR_OF_DAY, h)
            set(Calendar.MINUTE, m)
            set(Calendar.SECOND, 0)
            set(Calendar.MILLISECOND, 0)
            add(Calendar.MINUTE, manualOffsetMinutes)
        }
        return out.timeInMillis
    }

    private fun julianDate(yearIn: Int, monthIn: Int, day: Int): Double {
        var y = yearIn
        var m = monthIn
        if (m <= 2) {
            y -= 1
            m += 12
        }
        val a = floor(y / 100.0)
        val b = 2.0 - a + floor(a / 4.0)
        return floor(365.25 * (y + 4716)) + floor(30.6001 * (m + 1)) + day + b - 1524.5
    }

    private fun dtr(deg: Double) = deg * Math.PI / 180.0
    private fun rtd(rad: Double) = rad * 180.0 / Math.PI
    private fun dsin(deg: Double) = sin(dtr(deg))
    private fun dcos(deg: Double) = cos(dtr(deg))
    private fun dtan(deg: Double) = tan(dtr(deg))
    private fun darcsin(x: Double) = rtd(asin(x))
    private fun darccos(x: Double) = rtd(acos(x))
    private fun darctan2(y: Double, x: Double) = rtd(atan2(y, x))
    private fun darccot(x: Double) = rtd(atan2(1.0, x))
    private fun fixAngle(a: Double) = a - 360.0 * floor(a / 360.0)
    private fun fixHour(h: Double) = h - 24.0 * floor(h / 24.0)
}
