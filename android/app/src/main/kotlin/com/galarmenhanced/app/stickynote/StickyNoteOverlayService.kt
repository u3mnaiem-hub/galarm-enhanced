package com.galarmenhanced.app.stickynote

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.Context
import android.content.Intent
import android.graphics.PixelFormat
import android.os.Build
import android.os.IBinder
import android.provider.Settings
import android.view.Gravity
import android.view.MotionEvent
import android.view.View
import android.view.WindowManager
import androidx.core.app.NotificationCompat
import com.galarmenhanced.app.MainActivity
import com.galarmenhanced.app.R
import kotlin.math.hypot

class StickyNoteOverlayService : Service() {

    companion object {
        const val ACTION_REFRESH = "com.galarmenhanced.app.stickynote.ACTION_REFRESH"
        const val ACTION_STOP = "com.galarmenhanced.app.stickynote.ACTION_STOP"
        const val ACTION_HOME_STATE = "com.galarmenhanced.app.stickynote.ACTION_HOME_STATE"
        const val EXTRA_IS_HOME = "is_home"
        private const val CHANNEL_ID = "u3m_sticky_note_channel"
        private const val NOTIF_ID = 7741

        fun startOrRefresh(context: Context) {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M && !Settings.canDrawOverlays(context)) {
                return
            }
            val intent = Intent(context, StickyNoteOverlayService::class.java).apply {
                action = ACTION_REFRESH
            }
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                context.startForegroundService(intent)
            } else {
                context.startService(intent)
            }
        }

        fun stop(context: Context) {
            context.stopService(Intent(context, StickyNoteOverlayService::class.java))
        }

        fun notifyHomeState(context: Context, isHome: Boolean) {
            if (!StickyNoteStore.isServiceEnabled(context)) return
            val intent = Intent(context, StickyNoteOverlayService::class.java).apply {
                action = ACTION_HOME_STATE
                putExtra(EXTRA_IS_HOME, isHome)
            }
            runCatching { context.startService(intent) }
        }
    }

    private lateinit var windowManager: WindowManager
    private val activeViews = mutableMapOf<String, Pair<View, WindowManager.LayoutParams>>()
    private var edgeHandlePair: Pair<View, WindowManager.LayoutParams>? = null
    private val edgeTapTimestamps = mutableListOf<Long>()
    private var hasHomeSignal = false
    private var isCurrentlyOnHome = true

    override fun onCreate() {
        super.onCreate()
        windowManager = getSystemService(Context.WINDOW_SERVICE) as WindowManager
        createNotificationChannel()
        startForeground(NOTIF_ID, buildNotification())
    }

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        when (intent?.action) {
            ACTION_STOP -> {
                removeAllOverlays()
                stopForeground(STOP_FOREGROUND_REMOVE)
                stopSelf()
                return START_NOT_STICKY
            }
            ACTION_HOME_STATE -> {
                hasHomeSignal = true
                isCurrentlyOnHome = intent.getBooleanExtra(EXTRA_IS_HOME, true)
                syncOverlays()
            }
            else -> {
                val nm = getSystemService(NotificationManager::class.java)
                nm?.notify(NOTIF_ID, buildNotification())
                syncOverlays()
            }
        }
        return START_STICKY
    }

    override fun onDestroy() {
        removeAllOverlays()
        super.onDestroy()
    }

    override fun onBind(intent: Intent?): IBinder? = null

    private fun createNotificationChannel() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val nm = getSystemService(NotificationManager::class.java)
            val channel = NotificationChannel(
                CHANNEL_ID,
                "U3m Sticky Notes",
                NotificationManager.IMPORTANCE_LOW
            ).apply {
                description = "Keeps floating mini sticky notes active on your home screen"
                setShowBadge(false)
            }
            nm.createNotificationChannel(channel)
        }
    }

    private fun buildNotification(): Notification {
        val openAppIntent = PendingIntent.getActivity(
            this,
            7742,
            Intent(this, MainActivity::class.java),
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )

        val builder = NotificationCompat.Builder(this, CHANNEL_ID)
            .setSmallIcon(R.mipmap.ic_launcher)
            .setContentTitle("U3m Sticky Note")
            .setContentText("الملاحظات الصفراء العائمة نشطة")
            .setOngoing(true)
            .setPriority(NotificationCompat.PRIORITY_LOW)
            .setContentIntent(openAppIntent)

        if (StickyNoteStore.isNotifActionEnabled(this)) {
            val captureIntent = PendingIntent.getActivity(
                this,
                7743,
                Intent(this, StickyNoteCaptureActivity::class.java).apply {
                    addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP)
                },
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
            )
            builder.addAction(
                0,
                "➕ ملاحظة سريعة",
                captureIntent
            )
        }

        return builder.build()
    }

    private fun syncOverlays() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M && !Settings.canDrawOverlays(this)) {
            removeAllOverlays()
            return
        }

        val homeOnly = StickyNoteStore.isHomeScreenOnly(this)
        if (homeOnly && hasHomeSignal && !isCurrentlyOnHome) {
            removeAllOverlays()
            return
        }

        syncEdgeHandle()

        val visibleNotes = StickyNoteStore.getNotes(this).filter { it.isVisibleOnScreen }
        val visibleIds = visibleNotes.map { it.id }.toSet()

        val toRemove = activeViews.keys.filter { it !in visibleIds }
        for (id in toRemove) {
            activeViews.remove(id)?.let { (view, _) ->
                runCatching { windowManager.removeView(view) }
            }
        }

        val overlayType = overlayWindowType()

        for (note in visibleNotes) {
            if (activeViews.containsKey(note.id)) continue
            val miniView = StickyNoteMiniView(this)
            val params = WindowManager.LayoutParams(
                WindowManager.LayoutParams.WRAP_CONTENT,
                WindowManager.LayoutParams.WRAP_CONTENT,
                overlayType,
                WindowManager.LayoutParams.FLAG_NOT_FOCUSABLE or
                    WindowManager.LayoutParams.FLAG_LAYOUT_IN_SCREEN,
                PixelFormat.TRANSLUCENT
            ).apply {
                gravity = Gravity.TOP or Gravity.START
                x = note.posX.toInt()
                y = note.posY.toInt()
            }

            attachTouchAndDrag(miniView, note.id, params)
            runCatching {
                windowManager.addView(miniView, params)
                activeViews[note.id] = miniView to params
            }
        }
    }

    private fun syncEdgeHandle() {
        val enabled = StickyNoteStore.isEdgeTriggerEnabled(this)
        if (!enabled) {
            edgeHandlePair?.let { (view, _) ->
                runCatching { windowManager.removeView(view) }
            }
            edgeHandlePair = null
            return
        }
        if (edgeHandlePair != null) return

        val handleView = StickyNoteEdgeHandleView(this)
        val params = WindowManager.LayoutParams(
            WindowManager.LayoutParams.WRAP_CONTENT,
            WindowManager.LayoutParams.WRAP_CONTENT,
            overlayWindowType(),
            WindowManager.LayoutParams.FLAG_NOT_FOCUSABLE or
                WindowManager.LayoutParams.FLAG_LAYOUT_IN_SCREEN,
            PixelFormat.TRANSLUCENT
        ).apply {
            gravity = Gravity.TOP or Gravity.RIGHT
            x = 0
            y = StickyNoteStore.getEdgeHandleY(this@StickyNoteOverlayService)
        }

        var initialY = 0
        var initialTouchY = 0f
        var initialTouchX = 0f

        handleView.setOnTouchListener { _, event ->
            when (event.actionMasked) {
                MotionEvent.ACTION_DOWN -> {
                    initialY = params.y
                    initialTouchY = event.rawY
                    initialTouchX = event.rawX
                    true
                }
                MotionEvent.ACTION_MOVE -> {
                    val dy = (event.rawY - initialTouchY).toInt()
                    params.y = (initialY + dy).coerceAtLeast(100)
                    runCatching { windowManager.updateViewLayout(handleView, params) }
                    true
                }
                MotionEvent.ACTION_UP -> {
                    val dist = hypot(
                        (event.rawX - initialTouchX).toDouble(),
                        (event.rawY - initialTouchY).toDouble()
                    )
                    if (dist < 14.0) {
                        val now = System.currentTimeMillis()
                        edgeTapTimestamps.removeAll { now - it > 700L }
                        edgeTapTimestamps.add(now)
                        if (edgeTapTimestamps.size >= 3) {
                            edgeTapTimestamps.clear()
                            val captureIntent = Intent(
                                this@StickyNoteOverlayService,
                                StickyNoteCaptureActivity::class.java
                            ).apply {
                                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP)
                            }
                            startActivity(captureIntent)
                        }
                    } else {
                        StickyNoteStore.setEdgeHandleY(this@StickyNoteOverlayService, params.y)
                    }
                    true
                }
                else -> false
            }
        }

        runCatching {
            windowManager.addView(handleView, params)
            edgeHandlePair = handleView to params
        }
    }

    private fun overlayWindowType(): Int =
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            WindowManager.LayoutParams.TYPE_APPLICATION_OVERLAY
        } else {
            @Suppress("DEPRECATION")
            WindowManager.LayoutParams.TYPE_PHONE
        }

    private fun attachTouchAndDrag(
        view: View,
        noteId: String,
        params: WindowManager.LayoutParams
    ) {
        var initialX = 0
        var initialY = 0
        var initialTouchX = 0f
        var initialTouchY = 0f

        view.setOnTouchListener { _, event ->
            when (event.actionMasked) {
                MotionEvent.ACTION_DOWN -> {
                    initialX = params.x
                    initialY = params.y
                    initialTouchX = event.rawX
                    initialTouchY = event.rawY
                    true
                }
                MotionEvent.ACTION_MOVE -> {
                    val dx = (event.rawX - initialTouchX).toInt()
                    val dy = (event.rawY - initialTouchY).toInt()
                    params.x = (initialX + dx).coerceAtLeast(0)
                    params.y = (initialY + dy).coerceAtLeast(60)
                    runCatching { windowManager.updateViewLayout(view, params) }
                    true
                }
                MotionEvent.ACTION_UP -> {
                    val dist = hypot(
                        (event.rawX - initialTouchX).toDouble(),
                        (event.rawY - initialTouchY).toDouble()
                    )
                    if (dist < 12.0) {
                        val openIntent = Intent(this, StickyNoteFullActivity::class.java).apply {
                            addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                            putExtra(StickyNoteFullActivity.EXTRA_NOTE_ID, noteId)
                        }
                        startActivity(openIntent)
                    } else {
                        StickyNoteStore.updatePosition(
                            this,
                            noteId,
                            params.x.toFloat(),
                            params.y.toFloat()
                        )
                    }
                    true
                }
                else -> false
            }
        }
    }

    private fun removeAllOverlays() {
        for ((_, pair) in activeViews) {
            runCatching { windowManager.removeView(pair.first) }
        }
        activeViews.clear()
        edgeHandlePair?.let { (view, _) ->
            runCatching { windowManager.removeView(view) }
        }
        edgeHandlePair = null
    }
}
