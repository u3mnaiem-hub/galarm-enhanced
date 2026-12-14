package com.galarmenhanced.app.alarm

import android.app.ActivityOptions
import android.app.KeyguardManager
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.content.pm.ServiceInfo
import android.media.AudioAttributes
import android.media.AudioManager
import android.media.MediaPlayer
import android.media.RingtoneManager
import android.net.Uri
import android.os.Build
import android.os.Handler
import android.os.IBinder
import android.os.Looper
import android.os.PowerManager
import android.os.VibrationEffect
import android.os.Vibrator
import android.os.VibratorManager
import android.speech.tts.TextToSpeech
import androidx.core.app.NotificationCompat
import com.galarmenhanced.app.MainActivity
import org.json.JSONObject
import java.util.Locale

class AlarmRingingService : Service() {
    private var mediaPlayer: MediaPlayer? = null
    private var vibrator: Vibrator? = null
    private var alarmTts: TextToSpeech? = null
    private var speakTitleRunnable: Runnable? = null
    private val handler = Handler(Looper.getMainLooper())
    private var volumeStep = 0.1f
    private var currentPayloadRaw: String? = null
    private var ringingStartedAtMs: Long = 0L
    private var hardwareSilenceRegistered = false

    private val hardwareSilenceReceiver = object : BroadcastReceiver() {
        override fun onReceive(context: Context?, intent: Intent?) {
            val act = intent?.action ?: return
            // Ignore spurious broadcasts in the first 1.5s while the alarm is waking the screen
            if (System.currentTimeMillis() - ringingStartedAtMs < 1500L) return

            if (act == Intent.ACTION_SCREEN_OFF) {
                // Power button pressed to turn off screen -> silence alarm
                silenceFromHardwareKey()
            } else if (act == "android.media.VOLUME_CHANGED_ACTION") {
                val prev = intent.getIntExtra("android.media.EXTRA_PREV_VOLUME_STREAM_VALUE", -1)
                val curr = intent.getIntExtra("android.media.EXTRA_VOLUME_STREAM_VALUE", -1)
                if (prev >= 0 && curr >= 0 && curr < prev) {
                    // Volume Down pressed -> silence alarm
                    silenceFromHardwareKey()
                }
            }
        }
    }

    private fun silenceFromHardwareKey() {
        val raw = currentPayloadRaw
        if (raw != null) {
            try {
                val p = JSONObject(raw)
                // Do not allow hardware keys to bypass an active Math/Shake wake-up challenge
                val challenge = p.optString("wakeChallenge", "none")
                if (challenge != "none" && challenge.isNotBlank()) return
                AlarmRepeatHelper.recordHistoryEvent(this, p, "done", System.currentTimeMillis())
                AlarmRepeatHelper.scheduleNextRepeatIfNeeded(this, p)
                SharedAlarmSyncReceiver.publishStatusToFirestore(
                    this,
                    p.optString("alarmId", ""),
                    p.optString("title", "Alarm"),
                    "done"
                )
            } catch (_: Throwable) {}
        }
        sendBroadcast(Intent(ACTION_CLOSE_ACTIVITY).setPackage(packageName))
        stopSelf()
    }

    private fun registerHardwareSilenceReceiver() {
        if (hardwareSilenceRegistered) return
        try {
            val filter = IntentFilter().apply {
                addAction(Intent.ACTION_SCREEN_OFF)
                addAction("android.media.VOLUME_CHANGED_ACTION")
            }
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                registerReceiver(hardwareSilenceReceiver, filter, Context.RECEIVER_EXPORTED)
            } else {
                registerReceiver(hardwareSilenceReceiver, filter)
            }
            hardwareSilenceRegistered = true
        } catch (_: Throwable) {}
    }

    private fun unregisterHardwareSilenceReceiver() {
        if (!hardwareSilenceRegistered) return
        try {
            unregisterReceiver(hardwareSilenceReceiver)
        } catch (_: Throwable) {}
        hardwareSilenceRegistered = false
    }

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        val action = intent?.action
        if (action == ACTION_DISMISS || action == ACTION_DONE) {
            val raw = intent.getStringExtra("payload") ?: currentPayloadRaw
            if (raw != null) {
                try {
                    val p = JSONObject(raw)
                    AlarmRepeatHelper.recordHistoryEvent(
                        this,
                        p,
                        "done",
                        System.currentTimeMillis()
                    )
                    AlarmRepeatHelper.scheduleNextRepeatIfNeeded(this, p)
                    SharedAlarmSyncReceiver.publishStatusToFirestore(
                        this,
                        p.optString("alarmId", ""),
                        p.optString("title", "Alarm"),
                        "done"
                    )
                } catch (_: Exception) {}
            }
            sendBroadcast(Intent(ACTION_CLOSE_ACTIVITY).setPackage(packageName))
            stopSelf()
            return START_NOT_STICKY
        }
        if (action == ACTION_SNOOZE) {
            val raw = intent.getStringExtra("payload") ?: currentPayloadRaw
            if (raw != null) {
                try {
                    val p = JSONObject(raw)
                    val nextSnoozeCount = p.optInt("currentSnoozeCount", 0) + 1
                    val maxSnoozeCount = p.optInt("maxSnoozeCount", 3)
                    if (nextSnoozeCount > maxSnoozeCount) {
                        AlarmRepeatHelper.recordHistoryEvent(this, p, "missed", null)
                        AlarmRepeatHelper.scheduleNextRepeatIfNeeded(this, p)
                        SharedAlarmSyncReceiver.publishStatusToFirestore(
                            this,
                            p.optString("alarmId", ""),
                            p.optString("title", "Alarm"),
                            "missed"
                        )
                    } else {
                        val snoozeMin = p.optInt("snoozeDurationMinutes", 5)
                        val nextTrigger = System.currentTimeMillis() + (snoozeMin * 60_000L)
                        p.put("triggerAtMillis", nextTrigger)
                        p.put("currentSnoozeCount", nextSnoozeCount)
                        val alarmId = p.optString("alarmId", "")
                        if (alarmId.isNotBlank()) {
                            getSharedPreferences("galarm_native_store", Context.MODE_PRIVATE)
                                .edit()
                                .putString("alarm_$alarmId", p.toString())
                                .apply()
                        }
                        MainActivity.scheduleWithAlarmManager(this, p)
                        SharedAlarmSyncReceiver.publishStatusToFirestore(
                            this,
                            alarmId,
                            p.optString("title", "Alarm"),
                            "snoozed"
                        )
                    }
                } catch (_: Exception) {}
            }
            sendBroadcast(Intent(ACTION_CLOSE_ACTIVITY).setPackage(packageName))
            stopSelf()
            return START_NOT_STICKY
        }

        val payloadRaw = intent?.getStringExtra("payload") ?: run {
            stopSelf()
            return START_NOT_STICKY
        }
        currentPayloadRaw = payloadRaw
        ringingStartedAtMs = System.currentTimeMillis()
        registerHardwareSilenceReceiver()
        val payload = JSONObject(payloadRaw)
        val title = payload.optString("title", "Alarm").ifBlank { "Alarm" }
        val notes = payload.optString("notes", "")
        val ringtoneUri = payload.optString("ringtoneUri", "default")
        val targetVolume = payload.optDouble("volume", 0.85).toFloat().coerceIn(0.05f, 1.0f)
        val gradualVolume = payload.optBoolean("gradualVolume", true)
        val vibrate = payload.optBoolean("vibrate", true)
        val ringOnVibrateSilent = payload.optBoolean("ringOnVibrateSilent", true)
        val ringDurationSeconds = payload.optInt("ringDurationSeconds", 0)
        val snoozeDurationMinutes = payload.optInt("snoozeDurationMinutes", 5)
        val speakTitleOnRing = payload.optBoolean("speakTitleOnRing", false)

        startForegroundWithNotification(title, notes, snoozeDurationMinutes, payloadRaw)
        if (isAdhanSoundUri(ringtoneUri)) {
            playAdhanSound(ringtoneUri, targetVolume, ringOnVibrateSilent, vibrate, payload)
        } else {
            startAlarmAudio(ringtoneUri, targetVolume, gradualVolume, ringOnVibrateSilent)
            if (vibrate) startVibration()
            if (speakTitleOnRing) startSpeakingTitle(title)
        }

        // Launch full-screen lock-screen AlarmActivity
        try {
            val fullScreenIntent = Intent(this, AlarmActivity::class.java).apply {
                addFlags(
                    Intent.FLAG_ACTIVITY_NEW_TASK or
                        Intent.FLAG_ACTIVITY_CLEAR_TOP or
                        Intent.FLAG_ACTIVITY_SINGLE_TOP
                )
                putExtra("payload", payloadRaw)
            }
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.UPSIDE_DOWN_CAKE) {
                val opts = ActivityOptions.makeBasic()
                    .setPendingIntentBackgroundActivityStartMode(
                        ActivityOptions.MODE_BACKGROUND_ACTIVITY_START_ALLOWED
                    )
                    .toBundle()
                val reqCode = payload.optString("alarmId", "alarm").hashCode()
                val pi = PendingIntent.getActivity(
                    this,
                    reqCode,
                    fullScreenIntent,
                    PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
                )
                pi.send(this, 0, null, null, null, null, opts)
            } else {
                startActivity(fullScreenIntent)
            }
        } catch (_: Throwable) {
            try {
                val fallbackIntent = Intent(this, AlarmActivity::class.java).apply {
                    addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP)
                    putExtra("payload", payloadRaw)
                }
                startActivity(fallbackIntent)
            } catch (_: Throwable) {
                // System will display the high-priority heads-up / fullScreenIntent notification
            }
        }

        // Optional ring duration auto-snooze (skipped for Adhan sounds which auto-finish on completion)
        if (ringDurationSeconds > 0 && !isAdhanSoundUri(ringtoneUri)) {
            handler.postDelayed({
                val nextSnoozeCount = payload.optInt("currentSnoozeCount", 0) + 1
                val maxSnoozeCount = payload.optInt("maxSnoozeCount", 3)
                if (nextSnoozeCount > maxSnoozeCount) {
                    AlarmRepeatHelper.recordHistoryEvent(this, payload, "missed", null)
                    AlarmRepeatHelper.scheduleNextRepeatIfNeeded(this, payload)
                } else {
                    val snoozedNext = System.currentTimeMillis() + (snoozeDurationMinutes * 60_000L)
                    payload.put("triggerAtMillis", snoozedNext)
                    payload.put("currentSnoozeCount", nextSnoozeCount)
                    val alarmId = payload.optString("alarmId", "")
                    if (alarmId.isNotBlank()) {
                        getSharedPreferences("galarm_native_store", Context.MODE_PRIVATE)
                            .edit()
                            .putString("alarm_$alarmId", payload.toString())
                            .apply()
                    }
                    MainActivity.scheduleWithAlarmManager(this, payload)
                }
                sendBroadcast(Intent(ACTION_CLOSE_ACTIVITY).setPackage(packageName))
                stopSelf()
            }, ringDurationSeconds * 1000L)
        }

        return START_NOT_STICKY
    }

    private fun isScreenUnlockedAndInteractive(): Boolean {
        val pm = getSystemService(Context.POWER_SERVICE) as? PowerManager
        val km = getSystemService(Context.KEYGUARD_SERVICE) as? KeyguardManager
        val interactive = pm?.isInteractive ?: false
        val locked = km?.isKeyguardLocked ?: true
        return interactive && !locked
    }

    private fun startForegroundWithNotification(
        title: String,
        notes: String,
        snoozeMinutes: Int,
        payloadRaw: String
    ) {
        val unlockedInteractive = isScreenUnlockedAndInteractive()
        val channelId = if (unlockedInteractive) {
            "u3m_alarm_ringing_quiet_v1"
        } else {
            "u3m_alarm_ringing_channel_v2"
        }
        val nm = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val channel = if (unlockedInteractive) {
                NotificationChannel(
                    channelId,
                    "U3m Alarm Active",
                    NotificationManager.IMPORTANCE_LOW
                ).apply {
                    description = "Quiet foreground notification while alarm screen is open"
                    setSound(null, null)
                    enableVibration(false)
                    lockscreenVisibility = android.app.Notification.VISIBILITY_PUBLIC
                }
            } else {
                NotificationChannel(
                    channelId,
                    "U3m Alarm Alerts",
                    NotificationManager.IMPORTANCE_HIGH
                ).apply {
                    description = "Full-screen and heads-up alarm ringing notifications"
                    setSound(null, null)
                    enableVibration(false)
                    setBypassDnd(true)
                    lockscreenVisibility = android.app.Notification.VISIBILITY_PUBLIC
                }
            }
            nm.createNotificationChannel(channel)
        }

        val fullScreenIntent = Intent(this, AlarmActivity::class.java).apply {
            addFlags(
                Intent.FLAG_ACTIVITY_NEW_TASK or
                    Intent.FLAG_ACTIVITY_CLEAR_TOP or
                    Intent.FLAG_ACTIVITY_SINGLE_TOP
            )
            putExtra("payload", payloadRaw)
        }
        val fullScreenPi = PendingIntent.getActivity(
            this,
            9001,
            fullScreenIntent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )

        val doneIntent = Intent(this, AlarmRingingService::class.java).apply {
            action = ACTION_DONE
            putExtra("payload", payloadRaw)
        }
        val donePi = PendingIntent.getService(
            this,
            9002,
            doneIntent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )

        val snoozeIntent = Intent(this, AlarmRingingService::class.java).apply {
            action = ACTION_SNOOZE
            putExtra("payload", payloadRaw)
        }
        val snoozePi = PendingIntent.getService(
            this,
            9003,
            snoozeIntent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )

        val bodyText = if (notes.isNotBlank()) notes else "Alarm is ringing — tap Stop/Done or Snooze"

        val builder = NotificationCompat.Builder(this, channelId)
            .setSmallIcon(android.R.drawable.ic_lock_idle_alarm)
            .setContentTitle(title)
            .setContentText(bodyText)
            .setStyle(
                NotificationCompat.BigTextStyle()
                    .setBigContentTitle(title)
                    .bigText(bodyText)
            )
            .setPriority(if (unlockedInteractive) NotificationCompat.PRIORITY_LOW else NotificationCompat.PRIORITY_MAX)
            .setCategory(NotificationCompat.CATEGORY_ALARM)
            .setVisibility(NotificationCompat.VISIBILITY_PUBLIC)
            .setOngoing(true)
            .setAutoCancel(false)
            .setContentIntent(fullScreenPi)
            .addAction(android.R.drawable.ic_media_pause, "Stop / Done", donePi)
            .addAction(android.R.drawable.ic_popup_reminder, "Snooze (${snoozeMinutes}m)", snoozePi)

        if (!unlockedInteractive) {
            builder
                .setDefaults(NotificationCompat.DEFAULT_LIGHTS)
                .setFullScreenIntent(fullScreenPi, true)
        }

        val notification = builder.build()

        try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                startForeground(
                    1001,
                    notification,
                    ServiceInfo.FOREGROUND_SERVICE_TYPE_MEDIA_PLAYBACK
                )
            } else {
                startForeground(1001, notification)
            }
        } catch (_: Throwable) {
            try {
                startForeground(1001, notification)
            } catch (_: Throwable) {
            }
        }
    }

    private fun startAlarmAudio(
        ringtoneUri: String,
        targetVolume: Float,
        gradual: Boolean,
        ringOnVibrateSilent: Boolean
    ) {
        val candidates = mutableListOf<Uri>()
        val alarmUri = RingtoneManager.getDefaultUri(RingtoneManager.TYPE_ALARM)
        val ringtoneDefaultUri = RingtoneManager.getDefaultUri(RingtoneManager.TYPE_RINGTONE)
        val notifUri = RingtoneManager.getDefaultUri(RingtoneManager.TYPE_NOTIFICATION)

        if (ringtoneUri == "phone_notification") {
            if (notifUri != null) candidates.add(notifUri)
            if (alarmUri != null) candidates.add(alarmUri)
            if (ringtoneDefaultUri != null) candidates.add(ringtoneDefaultUri)
        } else {
            if (ringtoneUri.isNotBlank() &&
                ringtoneUri != "default" &&
                ringtoneUri != "chime" &&
                ringtoneUri != "radar"
            ) {
                if (ringtoneUri.startsWith("/")) {
                    val f = java.io.File(ringtoneUri)
                    if (f.exists()) {
                        candidates.add(Uri.fromFile(f))
                    } else if (notifUri != null) {
                        // Missing custom file -> fall back to phone's default notification tone
                        candidates.add(notifUri)
                    }
                } else {
                    try {
                        candidates.add(Uri.parse(ringtoneUri))
                    } catch (_: Exception) {
                    }
                }
            }
            if (alarmUri != null) candidates.add(alarmUri)
            if (ringtoneDefaultUri != null) candidates.add(ringtoneDefaultUri)
            if (notifUri != null && !candidates.contains(notifUri)) candidates.add(notifUri)
        }

        val usage = if (ringOnVibrateSilent) {
            AudioAttributes.USAGE_ALARM
        } else {
            AudioAttributes.USAGE_NOTIFICATION_RINGTONE
        }

        for (uri in candidates) {
            var player: MediaPlayer? = null
            try {
                player = MediaPlayer().apply {
                    setAudioAttributes(
                        AudioAttributes.Builder()
                            .setUsage(usage)
                            .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION)
                            .build()
                    )
                    setDataSource(this@AlarmRingingService, uri)
                    isLooping = true
                    prepare()
                    val initialVol = if (gradual) 0.1f else targetVolume
                    setVolume(initialVol, initialVol)
                    start()
                }
                mediaPlayer = player
                if (gradual) {
                    volumeStep = 0.1f
                    val rampRunnable = object : Runnable {
                        override fun run() {
                            volumeStep = (volumeStep + 0.1f).coerceAtMost(targetVolume)
                            mediaPlayer?.setVolume(volumeStep, volumeStep)
                            if (volumeStep < targetVolume) {
                                handler.postDelayed(this, 1500L)
                            }
                        }
                    }
                    handler.postDelayed(rampRunnable, 1500L)
                }
                return
            } catch (_: Exception) {
                try {
                    player?.release()
                } catch (_: Exception) {
                }
            }
        }
    }

    private fun startVibration() {
        vibrator = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            val vm = getSystemService(Context.VIBRATOR_MANAGER_SERVICE) as VibratorManager
            vm.defaultVibrator
        } else {
            @Suppress("DEPRECATION")
            getSystemService(Context.VIBRATOR_SERVICE) as Vibrator
        }
        val pattern = longArrayOf(0, 600, 400, 600, 400)
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            vibrator?.vibrate(VibrationEffect.createWaveform(pattern, 0))
        } else {
            @Suppress("DEPRECATION")
            vibrator?.vibrate(pattern, 0)
        }
    }

    private fun isAdhanSoundUri(uri: String): Boolean {
        return uri == "adhan_takbir" ||
            uri == "adhan_1" ||
            uri == "adhan_2" ||
            uri == "adhan_3" ||
            uri == "adhan_4"
    }

    /**
     * Plays the selected bundled Adhan audio file (res/raw/adhan_1..4.mp3) once loudly on
     * AudioAttributes.USAGE_ALARM, or stays silent if the user enabled "Mute Adhan when phone is Silent/Mute"
     * (ringOnVibrateSilent == false) and the phone is currently in Silent or Vibrate mode.
     */
    private fun playAdhanSound(
        ringtoneUri: String,
        targetVolume: Float,
        ringOnVibrateSilent: Boolean,
        vibrate: Boolean,
        payload: JSONObject
    ) {
        val am = getSystemService(Context.AUDIO_SERVICE) as AudioManager
        val ringerMode = am.ringerMode
        val isPhoneMutedOrVibrate =
            ringerMode == AudioManager.RINGER_MODE_SILENT ||
                ringerMode == AudioManager.RINGER_MODE_VIBRATE

        if (!ringOnVibrateSilent && isPhoneMutedOrVibrate) {
            // Respect phone Mute/Silent mode: do NOT play Adhan sound.
            if (ringerMode == AudioManager.RINGER_MODE_VIBRATE && vibrate) {
                startVibration()
                handler.postDelayed({
                    try { vibrator?.cancel() } catch (_: Throwable) {}
                }, 1_200L)
            }
            handler.postDelayed({
                try {
                    if (payload.optString("alarmId", "") != "test_adhan_takbir") {
                        AlarmRepeatHelper.scheduleNextRepeatIfNeeded(this@AlarmRingingService, payload)
                    }
                } catch (_: Throwable) {}
                sendBroadcast(Intent(ACTION_CLOSE_ACTIVITY).setPackage(packageName))
                stopSelf()
            }, 5_000L)
            return
        }

        if (vibrate) {
            startVibration()
            // Stop brief initial vibration after 1.5s so the Adhan audio plays cleanly
            handler.postDelayed({
                try { vibrator?.cancel() } catch (_: Throwable) {}
            }, 1_500L)
        }

        val rawName = when (ringtoneUri) {
            "adhan_1", "adhan_2", "adhan_3", "adhan_4" -> ringtoneUri
            else -> "adhan_1"
        }

        val resId = resources.getIdentifier(rawName, "raw", packageName)
        if (resId == 0) {
            startAlarmAudio("phone_notification", targetVolume, false, ringOnVibrateSilent)
            return
        }

        val usage = if (ringOnVibrateSilent) {
            AudioAttributes.USAGE_ALARM
        } else {
            AudioAttributes.USAGE_NOTIFICATION_RINGTONE
        }

        try {
            val uri = Uri.parse("android.resource://$packageName/$resId")
            val player = MediaPlayer().apply {
                setAudioAttributes(
                    AudioAttributes.Builder()
                        .setUsage(usage)
                        .setContentType(AudioAttributes.CONTENT_TYPE_MUSIC)
                        .build()
                )
                setDataSource(this@AlarmRingingService, uri)
                isLooping = false
                prepare()
                val vol = targetVolume.coerceIn(0.2f, 1.0f)
                setVolume(vol, vol)
                setOnCompletionListener {
                    try {
                        if (payload.optString("alarmId", "") != "test_adhan_takbir") {
                            AlarmRepeatHelper.scheduleNextRepeatIfNeeded(this@AlarmRingingService, payload)
                        }
                    } catch (_: Throwable) {}
                    sendBroadcast(Intent(ACTION_CLOSE_ACTIVITY).setPackage(packageName))
                    stopSelf()
                }
                setOnErrorListener { _, _, _ ->
                    startAlarmAudio("phone_notification", targetVolume, false, ringOnVibrateSilent)
                    true
                }
                start()
            }
            mediaPlayer = player
        } catch (_: Throwable) {
            startAlarmAudio("phone_notification", targetVolume, false, ringOnVibrateSilent)
        }
    }

    private fun startSpeakingTitle(title: String) {
        try {
            alarmTts?.stop()
            alarmTts?.shutdown()
            alarmTts = TextToSpeech(this) { status ->
                if (status != TextToSpeech.SUCCESS) return@TextToSpeech
                val tts = alarmTts ?: return@TextToSpeech
                try {
                    val arLoc = Locale.forLanguageTag("ar-EG")
                    val chosen = when {
                        tts.isLanguageAvailable(arLoc) >= TextToSpeech.LANG_AVAILABLE -> arLoc
                        tts.isLanguageAvailable(Locale("ar")) >= TextToSpeech.LANG_AVAILABLE -> Locale("ar")
                        else -> Locale.getDefault()
                    }
                    tts.language = chosen
                    tts.setSpeechRate(0.95f)
                    val phrase = title
                    val runnable = object : Runnable {
                        override fun run() {
                            try {
                                alarmTts?.speak(
                                    phrase,
                                    TextToSpeech.QUEUE_FLUSH,
                                    null,
                                    "alarm_speak_${System.currentTimeMillis()}"
                                )
                            } catch (_: Throwable) {}
                            handler.postDelayed(this, 8_000L)
                        }
                    }
                    speakTitleRunnable = runnable
                    handler.postDelayed(runnable, 1_500L)
                } catch (_: Throwable) {}
            }
        } catch (_: Throwable) {}
    }

    override fun onDestroy() {
        unregisterHardwareSilenceReceiver()
        handler.removeCallbacksAndMessages(null)
        try {
            alarmTts?.stop()
            alarmTts?.shutdown()
        } catch (_: Throwable) {}
        alarmTts = null
        mediaPlayer?.stop()
        mediaPlayer?.release()
        mediaPlayer = null
        vibrator?.cancel()
        super.onDestroy()
    }

    override fun onBind(intent: Intent?): IBinder? = null

    companion object {
        const val ACTION_DISMISS = "com.galarmenhanced.app.ACTION_DISMISS"
        const val ACTION_DONE = "com.galarmenhanced.app.ACTION_DONE"
        const val ACTION_SNOOZE = "com.galarmenhanced.app.ACTION_SNOOZE"
        const val ACTION_CLOSE_ACTIVITY = "com.galarmenhanced.app.ACTION_CLOSE_ACTIVITY"
    }
}
