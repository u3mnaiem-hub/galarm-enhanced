package com.galarmenhanced.app.stickynote

import android.Manifest
import android.app.Activity
import android.content.Intent
import android.content.pm.PackageManager
import android.graphics.Color
import android.graphics.drawable.GradientDrawable
import android.media.MediaRecorder
import android.os.Build
import android.os.Bundle
import android.os.Handler
import android.os.Looper
import android.speech.RecognitionListener
import android.speech.RecognizerIntent
import android.speech.SpeechRecognizer
import android.view.Gravity
import android.view.ViewGroup
import android.view.WindowManager
import android.widget.Button
import android.widget.EditText
import android.widget.FrameLayout
import android.widget.LinearLayout
import android.widget.ScrollView
import android.widget.TextView
import android.widget.Toast
import androidx.core.app.ActivityCompat
import androidx.core.content.ContextCompat
import java.io.File

class StickyNoteCaptureActivity : Activity() {

    private var mediaRecorder: MediaRecorder? = null
    private var isRecording = false
    private var recordedAudioPath: String? = null
    private var recordingSeconds = 0
    private var speechRecognizer: SpeechRecognizer? = null
    private var isDictating = false
    private var dictationBaseText = ""
    private val timerHandler = Handler(Looper.getMainLooper())
    private lateinit var micButton: Button
    private lateinit var dictateButton: Button
    private lateinit var statusLabel: TextView
    private lateinit var noteInput: EditText

    private val timerRunnable = object : Runnable {
        override fun run() {
            if (isRecording) {
                recordingSeconds++
                val m = recordingSeconds / 60
                val s = recordingSeconds % 60
                micButton.text = "⏹ إيقاف (${m}:${s.toString().padStart(2, '0')})"
                timerHandler.postDelayed(this, 1000L)
            }
        }
    }

    private fun dp(v: Int): Int = (v * resources.displayMetrics.density).toInt()

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        window.setSoftInputMode(
            WindowManager.LayoutParams.SOFT_INPUT_STATE_VISIBLE or
                WindowManager.LayoutParams.SOFT_INPUT_ADJUST_RESIZE
        )

        val root = FrameLayout(this).apply {
            setBackgroundColor(Color.argb(155, 10, 15, 28))
            setPadding(dp(18), dp(36), dp(18), dp(16))
            setOnClickListener { finish() }
        }

        val scrollWrapper = ScrollView(this).apply {
            isFillViewport = false
            layoutParams = FrameLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT,
                ViewGroup.LayoutParams.WRAP_CONTENT,
                Gravity.TOP
            )
        }

        val cardBg = GradientDrawable().apply {
            setColor(Color.parseColor("#FFF59D"))
            cornerRadius = dp(18).toFloat()
            setStroke(dp(2), Color.parseColor("#E6C200"))
        }

        val card = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            background = cardBg
            setPadding(dp(16), dp(14), dp(16), dp(14))
            isClickable = true
            isFocusable = true
            layoutParams = FrameLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT,
                ViewGroup.LayoutParams.WRAP_CONTENT
            )
        }

        val title = TextView(this).apply {
            text = "فكرة سريعة ✨"
            textSize = 19f
            setTextColor(Color.parseColor("#3D3100"))
            gravity = Gravity.CENTER
            setPadding(0, 0, 0, dp(10))
        }

        val inputBg = GradientDrawable().apply {
            setColor(Color.argb(165, 255, 255, 255))
            cornerRadius = dp(12).toFloat()
            setStroke(dp(1), Color.argb(80, 180, 150, 0))
        }

        noteInput = EditText(this).apply {
            hint = "اكتب فكرتك أو ملاحظتك هنا..."
            setHintTextColor(Color.parseColor("#8B7A2B"))
            setTextColor(Color.parseColor("#292200"))
            textSize = 16f
            minLines = 3
            maxLines = 5
            gravity = Gravity.TOP or Gravity.END
            background = inputBg
            setPadding(dp(12), dp(12), dp(12), dp(12))
            layoutParams = LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT,
                ViewGroup.LayoutParams.WRAP_CONTENT
            ).apply { setMargins(0, 0, 0, dp(12)) }
        }

        statusLabel = TextView(this).apply {
            text = ""
            textSize = 12f
            setTextColor(Color.parseColor("#15803D"))
            gravity = Gravity.END
            setPadding(0, 0, 0, dp(8))
        }

        val actionsRow = LinearLayout(this).apply {
            orientation = LinearLayout.HORIZONTAL
            layoutParams = LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT,
                ViewGroup.LayoutParams.WRAP_CONTENT
            ).apply { setMargins(0, 0, 0, dp(10)) }
        }

        val dictateBg = GradientDrawable().apply {
            setColor(Color.parseColor("#0284C7"))
            cornerRadius = dp(12).toFloat()
        }

        dictateButton = Button(this).apply {
            text = "🗣️ إملاء صوتي"
            setTextColor(Color.WHITE)
            background = dictateBg
            isAllCaps = false
            setOnClickListener { toggleDictation() }
            layoutParams = LinearLayout.LayoutParams(
                0,
                ViewGroup.LayoutParams.WRAP_CONTENT,
                1f
            ).apply { setMargins(0, 0, dp(6), 0) }
        }

        val micBg = GradientDrawable().apply {
            setColor(Color.parseColor("#D97706"))
            cornerRadius = dp(12).toFloat()
        }

        micButton = Button(this).apply {
            text = "🎙️ تسجيل صوتي"
            setTextColor(Color.WHITE)
            background = micBg
            isAllCaps = false
            setOnClickListener { toggleRecording() }
            layoutParams = LinearLayout.LayoutParams(
                0,
                ViewGroup.LayoutParams.WRAP_CONTENT,
                1f
            ).apply { setMargins(dp(6), 0, 0, 0) }
        }

        actionsRow.addView(dictateButton)
        actionsRow.addView(micButton)

        val saveBg = GradientDrawable().apply {
            setColor(Color.parseColor("#1E293B"))
            cornerRadius = dp(14).toFloat()
        }

        val saveButton = Button(this).apply {
            text = "حفظ وإغلاق على الشاشة"
            setTextColor(Color.WHITE)
            background = saveBg
            isAllCaps = false
            setOnClickListener { saveAndClose() }
            layoutParams = LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT,
                ViewGroup.LayoutParams.WRAP_CONTENT
            )
        }

        card.addView(title)
        card.addView(noteInput)
        card.addView(statusLabel)
        card.addView(actionsRow)
        card.addView(saveButton)
        scrollWrapper.addView(card)
        root.addView(scrollWrapper)
        setContentView(root)
        noteInput.requestFocus()
    }

    private fun toggleDictation() {
        if (isDictating) {
            stopDictation()
        } else {
            startDictation()
        }
    }

    private fun startDictation() {
        if (isRecording) {
            stopRecording()
        }
        if (ContextCompat.checkSelfPermission(this, Manifest.permission.RECORD_AUDIO)
            != PackageManager.PERMISSION_GRANTED
        ) {
            ActivityCompat.requestPermissions(this, arrayOf(Manifest.permission.RECORD_AUDIO), 4103)
            return
        }
        if (!SpeechRecognizer.isRecognitionAvailable(this)) {
            Toast.makeText(this, "خدمة التعرف على الصوت غير متاحة على هذا الجهاز", Toast.LENGTH_SHORT).show()
            return
        }

        dictationBaseText = noteInput.text.toString().trim()
        runCatching { speechRecognizer?.destroy() }
        speechRecognizer = SpeechRecognizer.createSpeechRecognizer(this).apply {
            setRecognitionListener(object : RecognitionListener {
                override fun onReadyForSpeech(params: Bundle?) {
                    statusLabel.setTextColor(Color.parseColor("#0284C7"))
                    statusLabel.text = "جاري الاستماع... تكلّم الآن"
                }

                override fun onBeginningOfSpeech() {}
                override fun onRmsChanged(rmsdB: Float) {}
                override fun onBufferReceived(buffer: ByteArray?) {}
                override fun onEndOfSpeech() {
                    statusLabel.text = "جاري تحويل الصوت إلى نص..."
                }

                override fun onError(error: Int) {
                    isDictating = false
                    (dictateButton.background as? GradientDrawable)?.setColor(Color.parseColor("#0284C7"))
                    dictateButton.text = "🗣️ إملاء صوتي"
                    statusLabel.setTextColor(Color.parseColor("#B45309"))
                    statusLabel.text = "لم يتم التقاط صوت، حاول مجدداً"
                }

                override fun onResults(results: Bundle?) {
                    val matches = results?.getStringArrayList(SpeechRecognizer.RESULTS_RECOGNITION)
                    val spoken = matches?.firstOrNull()?.trim().orEmpty()
                    if (spoken.isNotEmpty()) {
                        val combined = if (dictationBaseText.isEmpty()) spoken else "$dictationBaseText\n$spoken"
                        noteInput.setText(combined)
                        noteInput.setSelection(combined.length)
                        statusLabel.setTextColor(Color.parseColor("#15803D"))
                        statusLabel.text = "✓ تم الإملاء الصوتي — يمكنك التعديل أو الإضافة"
                    }
                    isDictating = false
                    (dictateButton.background as? GradientDrawable)?.setColor(Color.parseColor("#0284C7"))
                    dictateButton.text = "🗣️ إملاء صوتي"
                }

                override fun onPartialResults(partialResults: Bundle?) {
                    val matches = partialResults?.getStringArrayList(SpeechRecognizer.RESULTS_RECOGNITION)
                    val partial = matches?.firstOrNull()?.trim().orEmpty()
                    if (partial.isNotEmpty()) {
                        val combined = if (dictationBaseText.isEmpty()) partial else "$dictationBaseText\n$partial"
                        noteInput.setText(combined)
                        noteInput.setSelection(combined.length)
                    }
                }

                override fun onEvent(eventType: Int, params: Bundle?) {}
            })
        }

        val intent = Intent(RecognizerIntent.ACTION_RECOGNIZE_SPEECH).apply {
            putExtra(RecognizerIntent.EXTRA_LANGUAGE_MODEL, RecognizerIntent.LANGUAGE_MODEL_FREE_FORM)
            putExtra(RecognizerIntent.EXTRA_LANGUAGE, "ar-EG")
            putExtra(RecognizerIntent.EXTRA_PARTIAL_RESULTS, true)
            putExtra(RecognizerIntent.EXTRA_MAX_RESULTS, 1)
        }

        isDictating = true
        (dictateButton.background as? GradientDrawable)?.setColor(Color.parseColor("#DC2626"))
        dictateButton.text = "⏹ إيقاف الإملاء"
        runCatching {
            speechRecognizer?.startListening(intent)
        }.onFailure {
            isDictating = false
            (dictateButton.background as? GradientDrawable)?.setColor(Color.parseColor("#0284C7"))
            dictateButton.text = "🗣️ إملاء صوتي"
            Toast.makeText(this, "تعذر بدء الإملاء الصوتي", Toast.LENGTH_SHORT).show()
        }
    }

    private fun stopDictation() {
        isDictating = false
        runCatching { speechRecognizer?.stopListening() }
        (dictateButton.background as? GradientDrawable)?.setColor(Color.parseColor("#0284C7"))
        dictateButton.text = "🗣️ إملاء صوتي"
    }

    private fun toggleRecording() {
        if (isRecording) {
            stopRecording()
        } else {
            startRecording()
        }
    }

    private fun startRecording() {
        if (isDictating) {
            stopDictation()
        }
        if (ContextCompat.checkSelfPermission(this, Manifest.permission.RECORD_AUDIO)
            != PackageManager.PERMISSION_GRANTED
        ) {
            ActivityCompat.requestPermissions(this, arrayOf(Manifest.permission.RECORD_AUDIO), 4102)
            return
        }

        val dir = File(filesDir, "sticky_notes").apply { mkdirs() }
        val file = File(dir, "voice_${System.currentTimeMillis()}.m4a")
        recordedAudioPath = file.absolutePath

        val recorder = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            MediaRecorder(this)
        } else {
            @Suppress("DEPRECATION")
            MediaRecorder()
        }

        runCatching {
            recorder.apply {
                setAudioSource(MediaRecorder.AudioSource.MIC)
                setOutputFormat(MediaRecorder.OutputFormat.MPEG_4)
                setAudioEncoder(MediaRecorder.AudioEncoder.AAC)
                setOutputFile(file.absolutePath)
                prepare()
                start()
            }
            mediaRecorder = recorder
            isRecording = true
            recordingSeconds = 0
            (micButton.background as? GradientDrawable)?.setColor(Color.parseColor("#DC2626"))
            micButton.text = "⏹ إيقاف (0:00)"
            statusLabel.setTextColor(Color.parseColor("#15803D"))
            statusLabel.text = "جاري التسجيل الصوتي..."
            timerHandler.postDelayed(timerRunnable, 1000L)
        }.onFailure {
            Toast.makeText(this, "تعذر بدء التسجيل الصوتي", Toast.LENGTH_SHORT).show()
            recordedAudioPath = null
        }
    }

    private fun stopRecording() {
        timerHandler.removeCallbacks(timerRunnable)
        isRecording = false
        runCatching {
            mediaRecorder?.stop()
            mediaRecorder?.release()
        }
        mediaRecorder = null
        (micButton.background as? GradientDrawable)?.setColor(Color.parseColor("#D97706"))
        micButton.text = "🎙️ إعادة التسجيل الصوتي"
        statusLabel.text = "✓ تم حفظ التسجيل الصوتي (${recordingSeconds} ث)"
    }

    private fun saveAndClose() {
        if (isDictating) {
            stopDictation()
        }
        if (isRecording) {
            stopRecording()
        }
        val text = noteInput.text.toString().trim()
        if (text.isEmpty() && recordedAudioPath == null) {
            Toast.makeText(this, "اكتب فكرتك أو استخدم الإملاء/التسجيل الصوتي أولاً", Toast.LENGTH_SHORT).show()
            return
        }

        val finalText = text.ifEmpty { "🎙️ ملاحظة صوتية مسجّلة" }
        StickyNoteStore.addNote(this, finalText, recordedAudioPath)
        StickyNoteStore.setServiceEnabled(this, true)
        StickyNoteOverlayService.startOrRefresh(this)
        finish()
    }

    override fun onDestroy() {
        timerHandler.removeCallbacks(timerRunnable)
        runCatching {
            speechRecognizer?.cancel()
            speechRecognizer?.destroy()
        }
        speechRecognizer = null
        if (isRecording) {
            runCatching {
                mediaRecorder?.stop()
                mediaRecorder?.release()
            }
        }
        super.onDestroy()
    }
}
