package com.galarmenhanced.app

import android.Manifest
import android.app.Activity
import android.app.AlarmManager
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import androidx.core.app.NotificationCompat
import android.content.ContentValues
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.media.AudioAttributes
import android.media.MediaPlayer
import android.media.MediaRecorder
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.os.Environment
import android.os.PowerManager
import android.provider.DocumentsContract
import android.provider.MediaStore
import android.provider.Settings
import androidx.core.app.ActivityCompat
import androidx.core.content.ContextCompat
import androidx.core.content.FileProvider
import com.galarmenhanced.app.alarm.AlarmReceiver
import com.galarmenhanced.app.alarm.AlarmRepeatHelper
import com.galarmenhanced.app.alarm.AlarmRingingService
import com.galarmenhanced.app.alarm.LocationAlarmHelper
import com.galarmenhanced.app.alarm.PreAlarmReceiver
import com.galarmenhanced.app.alarm.SharedAlarmSyncReceiver
import com.galarmenhanced.app.alarm.U3mAlarmWidgetProvider
import com.galarmenhanced.app.stickynote.StickyNoteChannel
import com.galarmenhanced.app.voice.VoiceAssistantChannel
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import org.json.JSONArray
import org.json.JSONObject
import java.io.File

class MainActivity : FlutterActivity() {
    private val channelName = "com.galarmenhanced/alarm"
    private var voiceChannel: VoiceAssistantChannel? = null
    private var stickyNoteChannel: StickyNoteChannel? = null
    private var pendingBackupContent: String? = null
    private var pendingBackupResult: MethodChannel.Result? = null
    private var pendingFolderImportResult: MethodChannel.Result? = null
    private var pendingOpenVoiceFromWidget: Boolean = false
    private var pendingSharedLocationText: String? = null
    private var voiceMemoRecorder: MediaRecorder? = null
    private var voiceMemoFilePath: String? = null
    private var adhanPreviewPlayer: MediaPlayer? = null

    companion object {
        private const val REQ_SAVE_BACKUP = 2005
        private const val REQ_PICK_NOTES_FOLDER = 2006

        fun scheduleWithAlarmManager(context: Context, payload: JSONObject): Boolean {
            val am = context.getSystemService(Context.ALARM_SERVICE) as AlarmManager
            val requestCode = payload.getInt("requestCode")
            val triggerAtMillis = payload.getLong("triggerAtMillis")

            val intent = Intent(context, AlarmReceiver::class.java).apply {
                putExtra("payload", payload.toString())
            }
            val pendingIntent = PendingIntent.getBroadcast(
                context,
                requestCode,
                intent,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
            )
            val showIntent = Intent(context, MainActivity::class.java)
            val showPendingIntent = PendingIntent.getActivity(
                context,
                requestCode,
                showIntent,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
            )
            val info = AlarmManager.AlarmClockInfo(triggerAtMillis, showPendingIntent)

            return try {
                am.setAlarmClock(info, pendingIntent)
                true
            } catch (_: SecurityException) {
                try {
                    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                        am.setExactAndAllowWhileIdle(
                            AlarmManager.RTC_WAKEUP,
                            triggerAtMillis,
                            pendingIntent
                        )
                    } else {
                        am.setExact(AlarmManager.RTC_WAKEUP, triggerAtMillis, pendingIntent)
                    }
                    true
                } catch (_: SecurityException) {
                    // Fallback when exact alarm permission is revoked by user/OEM:
                    // still schedule an allow-while-idle alarm instead of silently dropping it.
                    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                        am.setAndAllowWhileIdle(
                            AlarmManager.RTC_WAKEUP,
                            triggerAtMillis,
                            pendingIntent
                        )
                    } else {
                        am.set(AlarmManager.RTC_WAKEUP, triggerAtMillis, pendingIntent)
                    }
                    true
                }
            }
        }
    }

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        if (intent?.getBooleanExtra("open_voice", false) == true) {
            pendingOpenVoiceFromWidget = true
        }
        captureSharedLocationIntent(intent)
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            if (ContextCompat.checkSelfPermission(
                    this,
                    Manifest.permission.POST_NOTIFICATIONS
                ) != PackageManager.PERMISSION_GRANTED
            ) {
                ActivityCompat.requestPermissions(
                    this,
                    arrayOf(Manifest.permission.POST_NOTIFICATIONS),
                    1001
                )
            }
        }
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        if (intent.getBooleanExtra("open_voice", false)) {
            pendingOpenVoiceFromWidget = true
        }
        captureSharedLocationIntent(intent)
    }

    private fun captureSharedLocationIntent(intent: Intent?) {
        if (intent == null) return
        when (intent.action) {
            Intent.ACTION_SEND -> {
                if (intent.type?.startsWith("text/") == true) {
                    val text = intent.getStringExtra(Intent.EXTRA_TEXT)
                    if (!text.isNullOrBlank()) {
                        pendingSharedLocationText = text
                    }
                }
            }
            Intent.ACTION_VIEW -> {
                val uri = intent.data
                if (uri != null && uri.scheme.equals("geo", ignoreCase = true)) {
                    pendingSharedLocationText = uri.toString()
                }
            }
        }
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        voiceChannel = VoiceAssistantChannel(this).also { it.register(flutterEngine) }
        stickyNoteChannel = StickyNoteChannel(this).also { it.register(flutterEngine) }

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, channelName)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "scheduleExactAlarm" -> {
                        val args = call.arguments as? Map<*, *> ?: emptyMap<String, Any>()
                        val ok = scheduleExactAlarm(args)
                        result.success(ok)
                    }
                    "cancelAlarm" -> {
                        val requestCode = (call.argument<Number>("requestCode"))?.toInt() ?: 0
                        val alarmId = call.argument<String>("alarmId") ?: ""
                        cancelAlarm(requestCode, alarmId)
                        result.success(true)
                    }
                    "stopRinging" -> {
                        stopService(Intent(this, AlarmRingingService::class.java))
                        result.success(true)
                    }
                    "testAdhanTakbir" -> {
                        try {
                            val soundKey = call.argument<String>("soundKey") ?: "adhan_1"
                            val ringOnSilent = call.argument<Boolean>("ringOnVibrateSilent") ?: true
                            val safeKey = when (soundKey) {
                                "adhan_1", "adhan_2", "adhan_3", "adhan_4" -> soundKey
                                else -> "adhan_1"
                            }
                            stopAdhanPreviewPlayer()
                            val testPayload = JSONObject().apply {
                                put("alarmId", "test_adhan_takbir")
                                put("title", "تجربة صوت الأذان")
                                put("notes", "اللهُ أكبرُ، اللهُ أكبر")
                                put("ringtoneUri", safeKey)
                                put("volume", 1.0)
                                put("gradualVolume", false)
                                put("vibrate", true)
                                put("ringOnVibrateSilent", ringOnSilent)
                                put("ringDurationSeconds", 0)
                                put("snoozeDurationMinutes", 5)
                            }
                            val serviceIntent = Intent(this, AlarmRingingService::class.java).apply {
                                putExtra("payload", testPayload.toString())
                            }
                            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                                startForegroundService(serviceIntent)
                            } else {
                                startService(serviceIntent)
                            }
                            result.success(true)
                        } catch (_: Throwable) {
                            result.success(false)
                        }
                    }
                    "previewAdhanSound" -> {
                        val soundKey = call.argument<String>("soundKey") ?: "adhan_1"
                        result.success(playAdhanPreviewPlayer(soundKey))
                    }
                    "stopAdhanPreview" -> {
                        stopAdhanPreviewPlayer()
                        result.success(true)
                    }
                    "finishAndRemoveTask" -> {
                        try {
                            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.LOLLIPOP) {
                                finishAndRemoveTask()
                            } else {
                                finish()
                            }
                        } catch (_: Throwable) {
                            try { finish() } catch (_: Throwable) {}
                        }
                        result.success(true)
                    }
                    "consumeHistoryEvents" -> {
                        result.success(AlarmRepeatHelper.consumeHistoryEvents(this))
                    }
                    "canScheduleExactAlarms" -> {
                        val am = getSystemService(Context.ALARM_SERVICE) as AlarmManager
                        val allowed = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                            am.canScheduleExactAlarms()
                        } else true
                        result.success(allowed)
                    }
                    "openExactAlarmSettings" -> {
                        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                            startActivity(
                                Intent(Settings.ACTION_REQUEST_SCHEDULE_EXACT_ALARM).apply {
                                    data = Uri.parse("package:$packageName")
                                }
                            )
                        }
                        result.success(true)
                    }
                    "canUseFullScreenIntent" -> {
                        val nm = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
                        val allowed = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.UPSIDE_DOWN_CAKE) {
                            nm.canUseFullScreenIntent()
                        } else true
                        result.success(allowed)
                    }
                    "openFullScreenIntentSettings" -> {
                        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.UPSIDE_DOWN_CAKE) {
                            startActivity(
                                Intent(Settings.ACTION_MANAGE_APP_USE_FULL_SCREEN_INTENT).apply {
                                    data = Uri.parse("package:$packageName")
                                }
                            )
                        }
                        result.success(true)
                    }
                    "canDrawOverlays" -> {
                        val allowed = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                            Settings.canDrawOverlays(this)
                        } else true
                        result.success(allowed)
                    }
                    "openOverlaySettings" -> {
                        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                            try {
                                startActivity(
                                    Intent(Settings.ACTION_MANAGE_OVERLAY_PERMISSION).apply {
                                        data = Uri.parse("package:$packageName")
                                    }
                                )
                            } catch (_: Throwable) {}
                        }
                        result.success(true)
                    }
                    "isIgnoringBatteryOptimizations" -> {
                        val pm = getSystemService(Context.POWER_SERVICE) as PowerManager
                        result.success(pm.isIgnoringBatteryOptimizations(packageName))
                    }
                    "requestIgnoreBatteryOptimizations" -> {
                        startActivity(
                            Intent(Settings.ACTION_REQUEST_IGNORE_BATTERY_OPTIMIZATIONS).apply {
                                data = Uri.parse("package:$packageName")
                            }
                        )
                        result.success(true)
                    }
                    "openAppNotificationSettings" -> {
                        startActivity(
                            Intent(Settings.ACTION_APP_NOTIFICATION_SETTINGS).apply {
                                putExtra(Settings.EXTRA_APP_PACKAGE, packageName)
                            }
                        )
                        result.success(true)
                    }
                    "isNotificationPolicyAccessGranted" -> {
                        val nm = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
                        result.success(nm.isNotificationPolicyAccessGranted)
                    }
                    "openNotificationPolicySettings" -> {
                        startActivity(Intent(Settings.ACTION_NOTIFICATION_POLICY_ACCESS_SETTINGS))
                        result.success(true)
                    }
                    "saveBackupToDownloads" -> {
                        val fileName = call.argument<String>("fileName") ?: "u3m_alarms_backup.json"
                        val content = call.argument<String>("content") ?: ""
                        val savedPath = saveBackupToDownloads(fileName, content)
                        result.success(savedPath)
                    }
                    "saveBackupWithPicker" -> {
                        val fileName = call.argument<String>("fileName") ?: "u3m_alarms_backup.json"
                        val content = call.argument<String>("content") ?: ""
                        pendingBackupContent = content
                        pendingBackupResult = result
                        val intent = Intent(Intent.ACTION_CREATE_DOCUMENT).apply {
                            addCategory(Intent.CATEGORY_OPENABLE)
                            type = "application/json"
                            putExtra(Intent.EXTRA_TITLE, fileName)
                        }
                        try {
                            startActivityForResult(intent, REQ_SAVE_BACKUP)
                        } catch (_: Exception) {
                            pendingBackupContent = null
                            pendingBackupResult = null
                            result.success(false)
                        }
                    }
                    "shareBackupFile" -> {
                        val fileName = call.argument<String>("fileName") ?: "u3m_alarms_backup.json"
                        val content = call.argument<String>("content") ?: ""
                        val ok = shareBackupFile(fileName, content)
                        result.success(ok)
                    }
                    "startSharedAlarmSync" -> {
                        val projectId = call.argument<String>("projectId") ?: ""
                        val uid = call.argument<String>("uid") ?: ""
                        val phone = call.argument<String>("phone") ?: ""
                        val name = call.argument<String>("name") ?: ""
                        val idToken = call.argument<String>("idToken") ?: ""
                        getSharedPreferences("galarm_native_store", Context.MODE_PRIVATE)
                            .edit()
                            .putString("sync_project_id", projectId)
                            .putString("sync_uid", uid)
                            .putString("sync_phone", phone)
                            .putString("sync_name", name)
                            .putString("sync_id_token", idToken)
                            .apply()
                        SharedAlarmSyncReceiver.startPolling(this)
                        result.success(true)
                    }
                    "consumeOpenVoiceFlag" -> {
                        val flag = pendingOpenVoiceFromWidget
                        pendingOpenVoiceFromWidget = false
                        result.success(flag)
                    }
                    "consumeSharedLocationText" -> {
                        val shared = pendingSharedLocationText
                        pendingSharedLocationText = null
                        result.success(shared)
                    }
                    "shareFile" -> {
                        val path = call.argument<String>("path") ?: ""
                        val mime = call.argument<String>("mimeType") ?: "text/plain"
                        val title = call.argument<String>("title") ?: "U3m Note"
                        val pkg = call.argument<String>("packageName")
                        val ok = try {
                            val srcFile = File(path)
                            val uri = FileProvider.getUriForFile(
                                this,
                                "$packageName.fileprovider",
                                srcFile
                            )
                            val sendIntent = Intent(Intent.ACTION_SEND).apply {
                                type = mime
                                putExtra(Intent.EXTRA_STREAM, uri)
                                putExtra(Intent.EXTRA_SUBJECT, title)
                                addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
                                if (!pkg.isNullOrBlank()) {
                                    setPackage(pkg)
                                }
                            }
                            try {
                                startActivity(sendIntent)
                            } catch (_: Exception) {
                                sendIntent.`package` = null
                                startActivity(Intent.createChooser(sendIntent, title))
                            }
                            true
                        } catch (_: Exception) {
                            false
                        }
                        result.success(ok)
                    }
                    "shareTextToApp" -> {
                        val title = call.argument<String>("title") ?: "U3m Note"
                        val text = call.argument<String>("text") ?: ""
                        val pkg = call.argument<String>("packageName")
                        val ok = try {
                            val sendIntent = Intent(Intent.ACTION_SEND).apply {
                                type = "text/plain"
                                putExtra(Intent.EXTRA_SUBJECT, title)
                                putExtra(Intent.EXTRA_TEXT, text)
                                if (!pkg.isNullOrBlank()) {
                                    setPackage(pkg)
                                }
                            }
                            try {
                                startActivity(sendIntent)
                            } catch (_: Exception) {
                                sendIntent.`package` = null
                                startActivity(Intent.createChooser(sendIntent, title))
                            }
                            true
                        } catch (_: Exception) {
                            false
                        }
                        result.success(ok)
                    }
                    "openExternalApp" -> {
                        val pkg = call.argument<String>("packageName") ?: ""
                        val ok = try {
                            val launch = packageManager.getLaunchIntentForPackage(pkg)
                            if (launch != null) {
                                startActivity(launch)
                                true
                            } else {
                                false
                            }
                        } catch (_: Exception) {
                            false
                        }
                        result.success(ok)
                    }
                    "pickNotesFolder" -> {
                        pendingFolderImportResult?.success(null)
                        pendingFolderImportResult = result
                        try {
                            val intent = Intent(Intent.ACTION_OPEN_DOCUMENT_TREE).apply {
                                addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
                            }
                            @Suppress("DEPRECATION")
                            startActivityForResult(intent, REQ_PICK_NOTES_FOLDER)
                        } catch (_: Exception) {
                            pendingFolderImportResult = null
                            result.error("PICK_FAILED", "Could not open folder picker", null)
                        }
                    }
                    "hasLocationPermission" -> {
                        result.success(
                            mapOf(
                                "foreground" to LocationAlarmHelper.hasLocationPermission(this),
                                "background" to LocationAlarmHelper.hasBackgroundLocationPermission(this)
                            )
                        )
                    }
                    "requestLocationPermission" -> {
                        val bg = call.argument<Boolean>("background") ?: false
                        if (!LocationAlarmHelper.hasLocationPermission(this)) {
                            ActivityCompat.requestPermissions(
                                this,
                                arrayOf(
                                    Manifest.permission.ACCESS_FINE_LOCATION,
                                    Manifest.permission.ACCESS_COARSE_LOCATION
                                ),
                                1002
                            )
                        } else if (bg && Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q &&
                            !LocationAlarmHelper.hasBackgroundLocationPermission(this)
                        ) {
                            ActivityCompat.requestPermissions(
                                this,
                                arrayOf(Manifest.permission.ACCESS_BACKGROUND_LOCATION),
                                1003
                            )
                        }
                        result.success(true)
                    }
                    "getCurrentLocation" -> {
                        if (!LocationAlarmHelper.hasLocationPermission(this)) {
                            ActivityCompat.requestPermissions(
                                this,
                                arrayOf(
                                    Manifest.permission.ACCESS_FINE_LOCATION,
                                    Manifest.permission.ACCESS_COARSE_LOCATION
                                ),
                                1002
                            )
                            result.success(null)
                        } else {
                            val loc = LocationAlarmHelper.getBestLastKnownLocation(this)
                            if (loc != null) {
                                result.success(
                                    mapOf(
                                        "lat" to loc.latitude,
                                        "lng" to loc.longitude,
                                        "accuracy" to loc.accuracy.toDouble()
                                    )
                                )
                            } else {
                                result.success(null)
                            }
                        }
                    }
                    "showStatusNotification" -> {
                        val title = call.argument<String>("title") ?: "U3m Alarm"
                        val body = call.argument<String>("body") ?: ""
                        val notifId = (call.argument<Number>("id"))?.toInt()
                            ?: (System.currentTimeMillis() % 100000).toInt()
                        showStatusNotification(title, body, notifId)
                        result.success(true)
                    }
                    "setWidgetOpacity" -> {
                        val opacity = (call.argument<Number>("opacity"))?.toFloat()?.coerceIn(0f, 1f) ?: 0.75f
                        getSharedPreferences("galarm_native_store", Context.MODE_PRIVATE)
                            .edit()
                            .putFloat("widget_opacity", opacity)
                            .apply()
                        U3mAlarmWidgetProvider.updateAllWidgets(this)
                        result.success(true)
                    }
                    "startVoiceMemoRecord" -> {
                        val started = startVoiceMemoRecord()
                        result.success(started)
                    }
                    "stopVoiceMemoRecord" -> {
                        val path = stopVoiceMemoRecord()
                        result.success(path)
                    }
                    else -> result.notImplemented()
                }
            }
    }

    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        if (requestCode == REQ_SAVE_BACKUP) {
            val res = pendingBackupResult
            val content = pendingBackupContent
            pendingBackupResult = null
            pendingBackupContent = null
            if (resultCode == Activity.RESULT_OK && data?.data != null && content != null) {
                try {
                    contentResolver.openOutputStream(data.data!!)?.use { out ->
                        out.write(content.toByteArray(Charsets.UTF_8))
                    }
                    res?.success(true)
                } catch (_: Exception) {
                    res?.success(false)
                }
            } else {
                res?.success(false)
            }
        } else if (requestCode == REQ_PICK_NOTES_FOLDER) {
            val res = pendingFolderImportResult
            pendingFolderImportResult = null
            val treeUri = if (resultCode == Activity.RESULT_OK) data?.data else null
            if (treeUri == null) {
                res?.success(null)
                return
            }
            Thread {
                val arr = JSONArray()
                var outPath = ""
                try {
                    val rootDocId = DocumentsContract.getTreeDocumentId(treeUri)
                    readNotesFromTree(treeUri, rootDocId, arr, 0)
                    val outFile = File(cacheDir, "imported_notes_batch.json")
                    outFile.writeText(arr.toString(), Charsets.UTF_8)
                    outPath = outFile.absolutePath
                } catch (_: Exception) {
                }
                runOnUiThread {
                    res?.success(outPath)
                }
            }.start()
        }
    }

    private fun readNotesFromTree(
        treeUri: Uri,
        parentDocId: String,
        out: JSONArray,
        depth: Int
    ) {
        if (depth > 5 || out.length() >= 1000) return
        val allowedExts = setOf("txt", "md", "html", "htm", "json")
        val childrenUri = DocumentsContract.buildChildDocumentsUriUsingTree(treeUri, parentDocId)
        val projection = arrayOf(
            DocumentsContract.Document.COLUMN_DOCUMENT_ID,
            DocumentsContract.Document.COLUMN_DISPLAY_NAME,
            DocumentsContract.Document.COLUMN_MIME_TYPE
        )
        contentResolver.query(childrenUri, projection, null, null, null)?.use { cursor ->
            while (cursor.moveToNext() && out.length() < 1000) {
                val docId = cursor.getString(0) ?: continue
                val name = cursor.getString(1) ?: ""
                val mime = cursor.getString(2) ?: ""
                if (mime == DocumentsContract.Document.MIME_TYPE_DIR) {
                    readNotesFromTree(treeUri, docId, out, depth + 1)
                } else {
                    val ext = name.substringAfterLast('.', "").lowercase()
                    if (ext in allowedExts || mime.startsWith("text/")) {
                        try {
                            val docUri = DocumentsContract.buildDocumentUriUsingTree(treeUri, docId)
                            val bytes = contentResolver.openInputStream(docUri)?.use { input ->
                                input.readBytes()
                            } ?: continue
                            // Skip binary ZIP/SDOCX files (magic bytes PK\x03\x04)
                            if (bytes.size >= 4 &&
                                bytes[0] == 0x50.toByte() &&
                                bytes[1] == 0x4B.toByte() &&
                                bytes[2] == 0x03.toByte() &&
                                bytes[3] == 0x04.toByte()
                            ) {
                                continue
                            }
                            val content = String(bytes, Charsets.UTF_8)
                            if (content.isNotBlank()) {
                                out.put(
                                    JSONObject().apply {
                                        put("name", name)
                                        put("content", content)
                                    }
                                )
                            }
                        } catch (_: Exception) {
                        }
                    }
                }
            }
        }
    }

    private fun saveBackupToDownloads(fileName: String, content: String): String? {
        return try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                val values = ContentValues().apply {
                    put(MediaStore.Downloads.DISPLAY_NAME, fileName)
                    put(MediaStore.Downloads.MIME_TYPE, "application/json")
                    put(MediaStore.Downloads.RELATIVE_PATH, Environment.DIRECTORY_DOWNLOADS)
                }
                val uri = contentResolver.insert(MediaStore.Downloads.EXTERNAL_CONTENT_URI, values)
                    ?: return null
                contentResolver.openOutputStream(uri)?.use { out ->
                    out.write(content.toByteArray(Charsets.UTF_8))
                }
                "Download/$fileName"
            } else {
                @Suppress("DEPRECATION")
                val dir = Environment.getExternalStoragePublicDirectory(Environment.DIRECTORY_DOWNLOADS)
                if (!dir.exists()) dir.mkdirs()
                val file = File(dir, fileName)
                file.writeText(content, Charsets.UTF_8)
                file.absolutePath
            }
        } catch (_: Exception) {
            null
        }
    }

    private fun shareBackupFile(fileName: String, content: String): Boolean {
        return try {
            val backupDir = File(cacheDir, "backups").apply { mkdirs() }
            val file = File(backupDir, fileName)
            file.writeText(content, Charsets.UTF_8)
            val uri = FileProvider.getUriForFile(
                this,
                "$packageName.fileprovider",
                file
            )
            val shareIntent = Intent(Intent.ACTION_SEND).apply {
                type = "application/json"
                putExtra(Intent.EXTRA_STREAM, uri)
                putExtra(Intent.EXTRA_SUBJECT, "U3m Alarm Backup")
                addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
            }
            startActivity(Intent.createChooser(shareIntent, "Share Backup"))
            true
        } catch (_: Exception) {
            false
        }
    }

    private fun showStatusNotification(title: String, body: String, notifId: Int) {
        try {
            val channelId = "u3m_buddy_status_channel"
            val nm = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                val ch = NotificationChannel(
                    channelId,
                    "Buddy & Group Reactions",
                    NotificationManager.IMPORTANCE_HIGH
                ).apply {
                    description = "Instant heads-up alerts when a buddy stops, snoozes, or misses an alarm"
                    enableVibration(true)
                }
                nm.createNotificationChannel(ch)
            }
            val openIntent = Intent(this, MainActivity::class.java).apply {
                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP)
            }
            val pi = PendingIntent.getActivity(
                this,
                notifId,
                openIntent,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
            )
            val notif = NotificationCompat.Builder(this, channelId)
                .setSmallIcon(android.R.drawable.ic_lock_idle_alarm)
                .setContentTitle(title)
                .setContentText(body)
                .setStyle(NotificationCompat.BigTextStyle().bigText(body))
                .setPriority(NotificationCompat.PRIORITY_HIGH)
                .setAutoCancel(true)
                .setContentIntent(pi)
                .build()
            nm.notify(notifId, notif)
        } catch (_: Throwable) {}
    }

    private fun startVoiceMemoRecord(): Boolean {
        if (ContextCompat.checkSelfPermission(this, Manifest.permission.RECORD_AUDIO) !=
            PackageManager.PERMISSION_GRANTED
        ) {
            ActivityCompat.requestPermissions(
                this,
                arrayOf(Manifest.permission.RECORD_AUDIO),
                2026
            )
            return false
        }
        return try {
            stopVoiceMemoRecord()
            val dir = File(filesDir, "ringtones").apply { mkdirs() }
            val outFile = File(dir, "voice_memo_${System.currentTimeMillis()}.m4a")
            val rec = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                MediaRecorder(this)
            } else {
                @Suppress("DEPRECATION")
                MediaRecorder()
            }
            rec.apply {
                setAudioSource(MediaRecorder.AudioSource.MIC)
                setOutputFormat(MediaRecorder.OutputFormat.MPEG_4)
                setAudioEncoder(MediaRecorder.AudioEncoder.AAC)
                setAudioEncodingBitRate(96000)
                setAudioSamplingRate(44100)
                setOutputFile(outFile.absolutePath)
                prepare()
                start()
            }
            voiceMemoRecorder = rec
            voiceMemoFilePath = outFile.absolutePath
            true
        } catch (_: Throwable) {
            voiceMemoRecorder = null
            voiceMemoFilePath = null
            false
        }
    }

    private fun stopVoiceMemoRecord(): String? {
        val rec = voiceMemoRecorder ?: return null
        val path = voiceMemoFilePath
        voiceMemoRecorder = null
        voiceMemoFilePath = null
        return try {
            rec.stop()
            rec.release()
            if (path != null && File(path).exists() && File(path).length() > 0) path else null
        } catch (_: Throwable) {
            try {
                rec.release()
            } catch (_: Throwable) {}
            null
        }
    }

    override fun onDestroy() {
        stopAdhanPreviewPlayer()
        stopVoiceMemoRecord()
        voiceChannel?.dispose()
        voiceChannel = null
        stickyNoteChannel?.dispose()
        stickyNoteChannel = null
        super.onDestroy()
    }

    private fun scheduleExactAlarm(args: Map<*, *>): Boolean {
        val rawRequestCode = (args["requestCode"] as? Number)?.toInt() ?: return false
        val alarmId = args["alarmId"] as? String ?: return false
        val requestCode = if (alarmId.isNotBlank()) alarmId.hashCode() else rawRequestCode
        val title = args["title"] as? String ?: "Alarm"
        val notes = args["notes"] as? String ?: ""
        val triggerAtMillis = (args["triggerAtMillis"] as? Number)?.toLong() ?: return false
        val ringtoneUri = args["ringtoneUri"] as? String ?: "default"
        val volume = (args["volume"] as? Number)?.toFloat() ?: 0.85f
        val gradualVolume = args["gradualVolume"] as? Boolean ?: true
        val vibrate = args["vibrate"] as? Boolean ?: true
        val ringOnVibrateSilent = args["ringOnVibrateSilent"] as? Boolean ?: true
        val ringDurationSeconds = (args["ringDurationSeconds"] as? Number)?.toInt() ?: 0
        val snoozeDurationMinutes = (args["snoozeDurationMinutes"] as? Number)?.toInt() ?: 5
        val maxSnoozeCount = (args["maxSnoozeCount"] as? Number)?.toInt() ?: 3
        val currentSnoozeCount = (args["currentSnoozeCount"] as? Number)?.toInt() ?: 0
        val repeatRuleJson = args["repeatRuleJson"] as? String ?: ""
        val creatorTimezoneId = args["creatorTimezoneId"] as? String ?: "UTC"
        val startAtMillis = (args["startAtMillis"] as? Number)?.toLong() ?: triggerAtMillis
        val occurrenceCount = (args["occurrenceCount"] as? Number)?.toInt() ?: 0
        val preAlarmMinutes = (args["preAlarmMinutes"] as? Number)?.toInt() ?: 0
        val wakeChallenge = args["wakeChallenge"] as? String ?: "none"
        val speakTitleOnRing = args["speakTitleOnRing"] as? Boolean ?: false
        val checklistItemsJson = args["checklistItemsJson"] as? String ?: "[]"
        val useDate = args["useDate"] as? Boolean ?: true
        val useTime = args["useTime"] as? Boolean ?: true
        val useLocation = args["useLocation"] as? Boolean ?: false
        val locationPlaceName = args["locationPlaceName"] as? String ?: ""
        val locationLat = (args["locationLat"] as? Number)?.toDouble()
        val locationLng = (args["locationLng"] as? Number)?.toDouble()
        val locationRadiusMeters = (args["locationRadiusMeters"] as? Number)?.toInt() ?: 150
        val locationDelayMinutes = (args["locationDelayMinutes"] as? Number)?.toInt() ?: 25
        val locationTimeoutMinutes = (args["locationTimeoutMinutes"] as? Number)?.toInt() ?: 60
        val locationTimeMode = args["locationTimeMode"] as? String ?: "any"
        val locationStartMinutes = (args["locationStartMinutes"] as? Number)?.toInt() ?: 480
        val locationEndMinutes = (args["locationEndMinutes"] as? Number)?.toInt() ?: 1080

        // Persist alarm metadata so BootCompletedReceiver can reschedule after reboot/timezone change
        val prefs = getSharedPreferences("galarm_native_store", Context.MODE_PRIVATE)
        val payload = JSONObject().apply {
            put("requestCode", requestCode)
            put("alarmId", alarmId)
            put("title", title)
            put("notes", notes)
            put("triggerAtMillis", triggerAtMillis)
            put("ringtoneUri", ringtoneUri)
            put("volume", volume.toDouble())
            put("gradualVolume", gradualVolume)
            put("vibrate", vibrate)
            put("ringOnVibrateSilent", ringOnVibrateSilent)
            put("ringDurationSeconds", ringDurationSeconds)
            put("snoozeDurationMinutes", snoozeDurationMinutes)
            put("maxSnoozeCount", maxSnoozeCount)
            put("currentSnoozeCount", currentSnoozeCount)
            put("repeatRuleJson", repeatRuleJson)
            put("creatorTimezoneId", creatorTimezoneId)
            put("startAtMillis", startAtMillis)
            put("occurrenceCount", occurrenceCount)
            put("preAlarmMinutes", preAlarmMinutes)
            put("wakeChallenge", wakeChallenge)
            put("speakTitleOnRing", speakTitleOnRing)
            put("checklistItemsJson", checklistItemsJson)
            put("useDate", useDate)
            put("useTime", useTime)
            put("useLocation", useLocation)
            put("locationPlaceName", locationPlaceName)
            if (locationLat != null) put("locationLat", locationLat)
            if (locationLng != null) put("locationLng", locationLng)
            put("locationRadiusMeters", locationRadiusMeters)
            put("locationDelayMinutes", locationDelayMinutes)
            put("locationTimeoutMinutes", locationTimeoutMinutes)
            put("locationTimeMode", locationTimeMode)
            put("locationStartMinutes", locationStartMinutes)
            put("locationEndMinutes", locationEndMinutes)
        }
        prefs.edit()
            .putString("alarm_$alarmId", payload.toString())
            .putLong("synced_shared_$alarmId", startAtMillis)
            .apply()

        val hasLocation = useLocation && locationLat != null && locationLng != null
        val ok = if (hasLocation) {
            scheduleOrCancelPreAlarm(requestCode, alarmId, title, triggerAtMillis, 0)
            LocationAlarmHelper.scheduleLocationAlarm(this, payload)
        } else {
            LocationAlarmHelper.cancelLocationAlarm(this, alarmId)
            scheduleOrCancelPreAlarm(requestCode, alarmId, title, triggerAtMillis, preAlarmMinutes)
            scheduleWithAlarmManager(this, payload)
        }
        U3mAlarmWidgetProvider.updateAllWidgets(this)
        return ok
    }

    private fun scheduleOrCancelPreAlarm(
        requestCode: Int,
        alarmId: String,
        title: String,
        triggerAtMillis: Long,
        preAlarmMinutes: Int
    ) {
        val am = getSystemService(Context.ALARM_SERVICE) as AlarmManager
        val preCode = requestCode xor 0x5A5A
        val preIntent = Intent(this, PreAlarmReceiver::class.java).apply {
            putExtra("alarmId", alarmId)
            putExtra("title", title)
            putExtra("preAlarmMinutes", preAlarmMinutes)
        }
        val pi = PendingIntent.getBroadcast(
            this,
            preCode,
            preIntent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )
        am.cancel(pi)
        if (preAlarmMinutes > 0) {
            val preTime = triggerAtMillis - (preAlarmMinutes * 60_000L)
            if (preTime > System.currentTimeMillis() + 5_000L) {
                try {
                    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                        am.setExactAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, preTime, pi)
                    } else {
                        am.setExact(AlarmManager.RTC_WAKEUP, preTime, pi)
                    }
                } catch (_: SecurityException) {
                    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                        am.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, preTime, pi)
                    } else {
                        am.set(AlarmManager.RTC_WAKEUP, preTime, pi)
                    }
                }
            }
        }
    }

    private fun cancelAlarm(requestCode: Int, alarmId: String) {
        val am = getSystemService(Context.ALARM_SERVICE) as AlarmManager
        val effectiveCode = if (alarmId.isNotBlank()) alarmId.hashCode() else requestCode
        val intent = Intent(this, AlarmReceiver::class.java)
        val pi = PendingIntent.getBroadcast(
            this,
            effectiveCode,
            intent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )
        am.cancel(pi)
        // Cancel any associated pre-alarm reminder
        val prePi = PendingIntent.getBroadcast(
            this,
            effectiveCode xor 0x5A5A,
            Intent(this, PreAlarmReceiver::class.java),
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )
        am.cancel(prePi)
        if (alarmId.isNotBlank()) {
            LocationAlarmHelper.cancelLocationAlarm(this, alarmId)
        }
        getSharedPreferences("galarm_native_store", Context.MODE_PRIVATE)
            .edit()
            .remove("alarm_$alarmId")
            .apply()
        U3mAlarmWidgetProvider.updateAllWidgets(this)
    }

    private fun playAdhanPreviewPlayer(soundKey: String): Boolean {
        stopAdhanPreviewPlayer()
        val safeKey = when (soundKey) {
            "adhan_1", "adhan_2", "adhan_3", "adhan_4" -> soundKey
            else -> "adhan_1"
        }
        val resId = resources.getIdentifier(safeKey, "raw", packageName)
        if (resId == 0) return false
        return try {
            val uri = Uri.parse("android.resource://$packageName/$resId")
            val mp = MediaPlayer().apply {
                setAudioAttributes(
                    AudioAttributes.Builder()
                        .setUsage(AudioAttributes.USAGE_ALARM)
                        .setContentType(AudioAttributes.CONTENT_TYPE_MUSIC)
                        .build()
                )
                setDataSource(this@MainActivity, uri)
                isLooping = false
                prepare()
                setVolume(1.0f, 1.0f)
                setOnCompletionListener {
                    stopAdhanPreviewPlayer()
                }
                start()
            }
            adhanPreviewPlayer = mp
            true
        } catch (_: Throwable) {
            stopAdhanPreviewPlayer()
            false
        }
    }

    private fun stopAdhanPreviewPlayer() {
        try {
            adhanPreviewPlayer?.stop()
        } catch (_: Throwable) {}
        try {
            adhanPreviewPlayer?.release()
        } catch (_: Throwable) {}
        adhanPreviewPlayer = null
    }
}
