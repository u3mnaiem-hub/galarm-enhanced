package com.galarmenhanced.app.alarm

import android.app.Activity
import android.app.KeyguardManager
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.graphics.Color
import android.graphics.drawable.GradientDrawable
import android.hardware.Sensor
import android.hardware.SensorEvent
import android.hardware.SensorEventListener
import android.hardware.SensorManager
import android.os.Build
import android.os.Bundle
import android.text.InputType
import android.view.Gravity
import android.view.KeyEvent
import android.view.WindowManager
import android.widget.Button
import android.widget.CheckBox
import android.widget.EditText
import android.widget.LinearLayout
import android.widget.ScrollView
import android.widget.TextView
import org.json.JSONArray
import org.json.JSONObject
import java.text.SimpleDateFormat
import java.util.Date
import java.util.Locale
import kotlin.math.sqrt
import kotlin.random.Random

class AlarmActivity : Activity(), SensorEventListener {
    private var currentPayloadRaw: String = "{}"
    private var activeChallenge: String = "none"
    private var mathExpectedAnswer: Int = 0
    private var mathInputView: EditText? = null
    private var mathErrorView: TextView? = null

    private var sensorManager: SensorManager? = null
    private var shakeCount: Int = 0
    private val shakeTarget: Int = 8
    private var lastShakeTimeMs: Long = 0L
    private var shakeStatusView: TextView? = null

    private val closeReceiver = object : BroadcastReceiver() {
        override fun onReceive(context: Context?, intent: Intent?) {
            finish()
        }
    }

    private fun silenceAlarmNow() {
        try {
            val doneIntent = Intent(this, AlarmRingingService::class.java).apply {
                action = AlarmRingingService.ACTION_DONE
                putExtra("payload", currentPayloadRaw)
            }
            startService(doneIntent)
        } catch (_: Throwable) {}
        finish()
    }

    override fun dispatchKeyEvent(event: KeyEvent): Boolean {
        if (event.action == KeyEvent.ACTION_DOWN) {
            if (event.keyCode == KeyEvent.KEYCODE_VOLUME_DOWN ||
                event.keyCode == KeyEvent.KEYCODE_POWER
            ) {
                // Only allow instant hardware silence when no wake-up challenge is active
                if (activeChallenge == "none") {
                    silenceAlarmNow()
                    return true
                }
            }
        }
        return super.dispatchKeyEvent(event)
    }

    override fun onKeyDown(keyCode: Int, event: KeyEvent?): Boolean {
        if (keyCode == KeyEvent.KEYCODE_VOLUME_DOWN ||
            keyCode == KeyEvent.KEYCODE_POWER
        ) {
            if (activeChallenge == "none") {
                silenceAlarmNow()
                return true
            }
        }
        return super.onKeyDown(keyCode, event)
    }

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        configureLockScreenFlags()
        val filter = IntentFilter(AlarmRingingService.ACTION_CLOSE_ACTIVITY)
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            registerReceiver(closeReceiver, filter, Context.RECEIVER_NOT_EXPORTED)
        } else {
            registerReceiver(closeReceiver, filter)
        }
        renderAlarmUi(intent)
    }

    override fun onNewIntent(intent: Intent?) {
        super.onNewIntent(intent)
        if (intent != null) {
            setIntent(intent)
            renderAlarmUi(intent)
        }
    }

    override fun onDestroy() {
        try {
            unregisterReceiver(closeReceiver)
        } catch (_: Exception) {}
        try {
            sensorManager?.unregisterListener(this)
        } catch (_: Exception) {}
        super.onDestroy()
    }

    override fun onSensorChanged(event: SensorEvent?) {
        if (activeChallenge != "shake" || event == null) return
        val x = event.values[0]
        val y = event.values[1]
        val z = event.values[2]
        val accel = sqrt((x * x + y * y + z * z).toDouble()) - SensorManager.GRAVITY_EARTH
        val now = System.currentTimeMillis()
        if (accel > 10.5 && now - lastShakeTimeMs > 320L) {
            lastShakeTimeMs = now
            shakeCount++
            shakeStatusView?.text = "هزّ الهاتف لإيقاف المنبّه • $shakeCount / $shakeTarget"
            if (shakeCount >= shakeTarget) {
                try {
                    sensorManager?.unregisterListener(this)
                } catch (_: Throwable) {}
                silenceAlarmNow()
            }
        }
    }

    override fun onAccuracyChanged(sensor: Sensor?, accuracy: Int) {}

    private fun configureLockScreenFlags() {
        window.addFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O_MR1) {
            setShowWhenLocked(true)
            setTurnScreenOn(true)
            val km = getSystemService(Context.KEYGUARD_SERVICE) as? KeyguardManager
            km?.requestDismissKeyguard(this, null)
        } else {
            @Suppress("DEPRECATION")
            window.addFlags(
                WindowManager.LayoutParams.FLAG_SHOW_WHEN_LOCKED or
                    WindowManager.LayoutParams.FLAG_TURN_SCREEN_ON or
                    WindowManager.LayoutParams.FLAG_DISMISS_KEYGUARD
            )
        }
    }

    private fun renderAlarmUi(currentIntent: Intent) {
        try {
            sensorManager?.unregisterListener(this)
        } catch (_: Throwable) {}
        shakeCount = 0
        mathInputView = null
        mathErrorView = null
        shakeStatusView = null

        val payloadRaw = currentIntent.getStringExtra("payload") ?: "{}"
        currentPayloadRaw = payloadRaw
        val payload = JSONObject(payloadRaw)
        val title = payload.optString("title", "Alarm").ifBlank { "Alarm" }
        val notes = payload.optString("notes", "")
        val snoozeMinutes = payload.optInt("snoozeDurationMinutes", 5)
        val currentSnoozeCount = payload.optInt("currentSnoozeCount", 0)
        val triggerMillis = payload.optLong("triggerAtMillis", System.currentTimeMillis())
        activeChallenge = payload.optString("wakeChallenge", "none")

        val timeFmt = SimpleDateFormat("hh:mm a", Locale.getDefault())
        val currentTimeStr = timeFmt.format(Date())
        val originalTimeStr = timeFmt.format(Date(triggerMillis))

        val root = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            gravity = Gravity.CENTER
            setBackgroundColor(Color.parseColor("#11131A"))
            setPadding(56, 72, 56, 72)
        }

        val appHeaderView = TextView(this).apply {
            text = "U3m Alarm"
            textSize = 16f
            setTextColor(Color.parseColor("#80CBC4"))
            gravity = Gravity.CENTER
            setPadding(0, 0, 0, 12)
        }

        val timeView = TextView(this).apply {
            text = currentTimeStr
            textSize = 48f
            setTextColor(Color.WHITE)
            gravity = Gravity.CENTER
        }

        val titleView = TextView(this).apply {
            text = title
            textSize = 26f
            setTextColor(Color.parseColor("#80CBC4"))
            gravity = Gravity.CENTER
            setPadding(0, 20, 0, 10)
        }

        val descriptionText = buildString {
            if (notes.isNotBlank()) {
                append(notes)
            }
            if (currentSnoozeCount > 0) {
                if (isNotEmpty()) append("\n\n")
                append("Original: $originalTimeStr • Snooze #$currentSnoozeCount")
            }
        }

        val notesView = TextView(this).apply {
            text = if (descriptionText.isNotBlank()) descriptionText else "Alarm is ringing"
            textSize = 16f
            setTextColor(Color.parseColor("#E0E0E0"))
            gravity = Gravity.CENTER
            setPadding(16, 4, 16, 28)
        }

        val lp = LinearLayout.LayoutParams(
            LinearLayout.LayoutParams.MATCH_PARENT,
            LinearLayout.LayoutParams.WRAP_CONTENT
        ).apply {
            setMargins(0, 12, 0, 12)
        }

        root.addView(appHeaderView)
        root.addView(timeView)
        root.addView(titleView)
        root.addView(notesView)

        // Optional interactive checklist inside the alarm screen
        val checklistRaw = payload.optString("checklistItemsJson", "[]")
        try {
            val arr = JSONArray(checklistRaw)
            if (arr.length() > 0) {
                val listBox = LinearLayout(this).apply {
                    orientation = LinearLayout.VERTICAL
                    background = GradientDrawable().apply {
                        shape = GradientDrawable.RECTANGLE
                        cornerRadius = 20f
                        setColor(Color.parseColor("#1E293B"))
                    }
                    setPadding(24, 16, 24, 16)
                    layoutParams = lp
                }
                for (i in 0 until arr.length()) {
                    val itemText = arr.optString(i, "").trim()
                    if (itemText.isEmpty()) continue
                    val cb = CheckBox(this).apply {
                        text = itemText
                        textSize = 16f
                        setTextColor(Color.WHITE)
                        setPadding(8, 8, 8, 8)
                    }
                    listBox.addView(cb)
                }
                root.addView(listBox)
            }
        } catch (_: Throwable) {}

        if (activeChallenge == "math") {
            val a = Random.nextInt(6, 24)
            val b = Random.nextInt(4, 19)
            mathExpectedAnswer = a + b

            val challengeTitle = TextView(this).apply {
                text = "تحدّي الاستيقاظ: كم ناتج $a + $b ؟"
                textSize = 20f
                setTextColor(Color.parseColor("#FDE047"))
                gravity = Gravity.CENTER
                setPadding(0, 8, 0, 12)
            }
            val input = EditText(this).apply {
                hint = "اكتب الإجابة هنا"
                setHintTextColor(Color.parseColor("#94A3B8"))
                setTextColor(Color.WHITE)
                textSize = 22f
                gravity = Gravity.CENTER
                inputType = InputType.TYPE_CLASS_NUMBER
                background = GradientDrawable().apply {
                    shape = GradientDrawable.RECTANGLE
                    cornerRadius = 20f
                    setColor(Color.parseColor("#1E293B"))
                    setStroke(3, Color.parseColor("#FDE047"))
                }
                setPadding(24, 24, 24, 24)
                layoutParams = lp
            }
            val errView = TextView(this).apply {
                text = ""
                textSize = 14f
                setTextColor(Color.parseColor("#F87171"))
                gravity = Gravity.CENTER
            }
            mathInputView = input
            mathErrorView = errView
            root.addView(challengeTitle)
            root.addView(input)
            root.addView(errView)
        } else if (activeChallenge == "shake") {
            val shakeView = TextView(this).apply {
                text = "هزّ الهاتف لإيقاف المنبّه • 0 / $shakeTarget"
                textSize = 20f
                setTextColor(Color.parseColor("#FDE047"))
                gravity = Gravity.CENTER
                setPadding(16, 20, 16, 20)
                background = GradientDrawable().apply {
                    shape = GradientDrawable.RECTANGLE
                    cornerRadius = 20f
                    setColor(Color.parseColor("#1E293B"))
                    setStroke(3, Color.parseColor("#FDE047"))
                }
                layoutParams = lp
            }
            shakeStatusView = shakeView
            root.addView(shakeView)

            sensorManager = getSystemService(Context.SENSOR_SERVICE) as? SensorManager
            val accel = sensorManager?.getDefaultSensor(Sensor.TYPE_ACCELEROMETER)
            if (accel != null) {
                sensorManager?.registerListener(this, accel, SensorManager.SENSOR_DELAY_UI)
            } else {
                activeChallenge = "none"
            }
        }

        if (activeChallenge != "shake") {
            val doneBtn = Button(this).apply {
                text = if (activeChallenge == "math") "تأكيد الإجابة وإيقاف / Stop" else "Stop / Done"
                textSize = 18f
                setTextColor(Color.WHITE)
                background = GradientDrawable().apply {
                    shape = GradientDrawable.RECTANGLE
                    cornerRadius = 32f
                    setColor(Color.parseColor("#00897B"))
                }
                setPadding(32, 28, 32, 28)
                layoutParams = lp
                setOnClickListener {
                    if (activeChallenge == "math") {
                        val entered = mathInputView?.text?.toString()?.trim()?.toIntOrNull()
                        if (entered == mathExpectedAnswer) {
                            silenceAlarmNow()
                        } else {
                            mathErrorView?.text = "إجابة غير صحيحة، حاول مرة أخرى"
                        }
                    } else {
                        silenceAlarmNow()
                    }
                }
            }
            root.addView(doneBtn)
        }

        val snoozeBtn = Button(this).apply {
            text = "Snooze ($snoozeMinutes min)"
            textSize = 18f
            setTextColor(Color.WHITE)
            background = GradientDrawable().apply {
                shape = GradientDrawable.RECTANGLE
                cornerRadius = 32f
                setColor(Color.parseColor("#3949AB"))
            }
            setPadding(32, 28, 32, 28)
            layoutParams = lp
            setOnClickListener {
                val snoozeIntent = Intent(this@AlarmActivity, AlarmRingingService::class.java).apply {
                    action = AlarmRingingService.ACTION_SNOOZE
                    putExtra("payload", payloadRaw)
                }
                startService(snoozeIntent)
                finish()
            }
        }

        root.addView(snoozeBtn)
        val scroll = ScrollView(this).apply {
            isFillViewport = true
            setBackgroundColor(Color.parseColor("#11131A"))
            addView(root)
        }
        setContentView(scroll)
    }
}
