package com.galarmenhanced.app.stickynote

import android.app.Activity
import android.content.Context
import android.graphics.Color
import android.graphics.Typeface
import android.graphics.drawable.GradientDrawable
import android.media.MediaPlayer
import android.os.Bundle
import android.text.InputType
import android.view.Gravity
import android.view.View
import android.view.ViewGroup
import android.view.WindowManager
import android.view.inputmethod.InputMethodManager
import android.widget.Button
import android.widget.EditText
import android.widget.FrameLayout
import android.widget.ImageView
import android.widget.LinearLayout
import android.widget.ScrollView
import android.widget.TextView
import android.widget.Toast
import com.galarmenhanced.app.R
import java.text.SimpleDateFormat
import java.util.Date
import java.util.Locale

/**
 * Displays the full Sticky Note matching U3m Alarm's AlarmActivity sticky note
 * (sticky_note_bg.jpg or random pastel color), with:
 * - Red X button (TOP-LEFT): closes and hides the mini icon from the home screen (restorable from Settings).
 * - Blue Pencil button (TOP-RIGHT): toggles inline edit mode with Save / Cancel buttons.
 */
class StickyNoteFullActivity : Activity() {

    companion object {
        const val EXTRA_NOTE_ID = "note_id"
    }

    private var mediaPlayer: MediaPlayer? = null
    private var isPlaying = false
    private var audioBtn: Button? = null

    private fun dp(v: Int): Int = (v * resources.displayMetrics.density).toInt()

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        window.setSoftInputMode(WindowManager.LayoutParams.SOFT_INPUT_ADJUST_RESIZE)

        val noteId = intent.getStringExtra(EXTRA_NOTE_ID)
        val note = noteId?.let { StickyNoteStore.getNoteById(this, it) }
        if (note == null) {
            finish()
            return
        }
        var currentNoteText = note.text
        var isEditing = false

        val root = FrameLayout(this).apply {
            setBackgroundColor(Color.argb(175, 10, 15, 28))
            setPadding(dp(20), dp(20), dp(20), dp(20))
            setOnClickListener { finish() }
        }

        val effectiveColor = StickyNoteStore.getEffectiveColorKey(this, note)

        val noteWrapper = FrameLayout(this).apply {
            isClickable = true
            isFocusable = true
            if (effectiveColor != "yellow") {
                rotation = -1.5f
                val bgColors = when (effectiveColor) {
                    "red" -> Pair(Color.parseColor("#FF7A7A"), Color.parseColor("#E04F4F"))
                    "light_blue" -> Pair(Color.parseColor("#7DD3FC"), Color.parseColor("#38BDF8"))
                    "green" -> Pair(Color.parseColor("#86EFAC"), Color.parseColor("#4ADE80"))
                    "pink" -> Pair(Color.parseColor("#F9A8D4"), Color.parseColor("#F472B6"))
                    else -> Pair(Color.parseColor("#FFE854"), Color.parseColor("#F4C20D"))
                }
                background = GradientDrawable().apply {
                    setColor(bgColors.first)
                    cornerRadius = dp(6).toFloat()
                    setStroke(dp(2), bgColors.second)
                }
                elevation = dp(10).toFloat()
            }
            layoutParams = FrameLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT,
                if (effectiveColor == "yellow") ViewGroup.LayoutParams.WRAP_CONTENT else dp(310),
                Gravity.CENTER
            )
        }

        val noteBgImage = ImageView(this).apply {
            setImageResource(R.drawable.sticky_note_bg)
            adjustViewBounds = true
            scaleType = ImageView.ScaleType.FIT_CENTER
            visibility = if (effectiveColor == "yellow") android.view.View.VISIBLE else android.view.View.GONE
            layoutParams = FrameLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT,
                ViewGroup.LayoutParams.WRAP_CONTENT
            )
        }

        // Top-Left X button (Gravity.TOP or Gravity.LEFT explicitly so it stays top-left in Arabic RTL too)
        val xCircleBg = GradientDrawable().apply {
            shape = GradientDrawable.OVAL
            setColor(Color.parseColor("#DC2626"))
            setStroke(dp(1), Color.WHITE)
        }
        val xButton = TextView(this).apply {
            text = "✕"
            textSize = 16f
            setTypeface(null, Typeface.BOLD)
            setTextColor(Color.WHITE)
            gravity = Gravity.CENTER
            background = xCircleBg
            elevation = dp(6).toFloat()
            layoutParams = FrameLayout.LayoutParams(dp(34), dp(34), Gravity.TOP or Gravity.LEFT).apply {
                setMargins(dp(18), dp(22), 0, 0)
            }
            setOnClickListener {
                stopAudio()
                hideKeyboard(currentFocus)
                StickyNoteStore.setVisibleOnScreen(this@StickyNoteFullActivity, note.id, false)
                StickyNoteOverlayService.startOrRefresh(this@StickyNoteFullActivity)
                finish()
            }
        }

        // Top-Right Pencil Edit button (Gravity.TOP or Gravity.RIGHT explicitly so it stays top-right in Arabic RTL too)
        val editCircleBg = GradientDrawable().apply {
            shape = GradientDrawable.OVAL
            setColor(Color.parseColor("#1D4ED8"))
            setStroke(dp(1), Color.WHITE)
        }
        val editButton = TextView(this).apply {
            text = "✎"
            textSize = 17f
            setTypeface(null, Typeface.BOLD)
            setTextColor(Color.WHITE)
            gravity = Gravity.CENTER
            background = editCircleBg
            elevation = dp(6).toFloat()
            layoutParams = FrameLayout.LayoutParams(dp(34), dp(34), Gravity.TOP or Gravity.RIGHT).apply {
                setMargins(0, dp(22), dp(18), 0)
            }
        }

        // Text overlay tilted -1.5deg matching AlarmActivity.kt
        val textOverlay = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            gravity = Gravity.CENTER_HORIZONTAL
            rotation = if (effectiveColor == "yellow") -1.5f else 0f
            setPadding(dp(34), dp(62), dp(34), dp(46))
            layoutParams = FrameLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT,
                ViewGroup.LayoutParams.MATCH_PARENT,
                Gravity.CENTER
            )
        }

        val scrollView = ScrollView(this).apply {
            layoutParams = LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT,
                0,
                1f
            )
        }

        val contentStack = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            gravity = Gravity.CENTER_HORIZONTAL
            layoutParams = ViewGroup.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT,
                ViewGroup.LayoutParams.WRAP_CONTENT
            )
        }

        val noteTextView = TextView(this).apply {
            text = currentNoteText
            textSize = 21f
            setTypeface(null, Typeface.BOLD)
            setTextColor(Color.parseColor("#2B2200"))
            gravity = Gravity.CENTER
            setPadding(0, dp(8), 0, dp(8))
        }

        val editBg = GradientDrawable().apply {
            setColor(Color.argb(215, 255, 255, 255))
            cornerRadius = dp(10).toFloat()
            setStroke(dp(1), Color.parseColor("#1D4ED8"))
        }
        val noteEditText = EditText(this).apply {
            setText(currentNoteText)
            textSize = 18f
            setTypeface(null, Typeface.BOLD)
            setTextColor(Color.parseColor("#1E1B00"))
            setHintTextColor(Color.parseColor("#78716C"))
            hint = "اكتب نص الملاحظة..."
            gravity = Gravity.CENTER_HORIZONTAL or Gravity.TOP
            minLines = 3
            inputType = InputType.TYPE_CLASS_TEXT or InputType.TYPE_TEXT_FLAG_MULTI_LINE or InputType.TYPE_TEXT_FLAG_CAP_SENTENCES
            background = editBg
            setPadding(dp(12), dp(10), dp(12), dp(10))
            visibility = View.GONE
            layoutParams = LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT,
                ViewGroup.LayoutParams.WRAP_CONTENT
            ).apply { setMargins(0, dp(4), 0, dp(6)) }
        }

        contentStack.addView(noteTextView)
        contentStack.addView(noteEditText)
        scrollView.addView(contentStack)
        textOverlay.addView(scrollView)

        // Save / Cancel row shown only while editing
        val editActionsRow = LinearLayout(this).apply {
            orientation = LinearLayout.HORIZONTAL
            gravity = Gravity.CENTER
            visibility = View.GONE
            layoutParams = LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.WRAP_CONTENT,
                ViewGroup.LayoutParams.WRAP_CONTENT
            ).apply { setMargins(0, dp(8), 0, dp(4)) }
        }

        val saveBtnBg = GradientDrawable().apply {
            setColor(Color.parseColor("#15803D"))
            cornerRadius = dp(18).toFloat()
        }
        val saveBtn = Button(this).apply {
            text = "حفظ ✓"
            textSize = 13f
            setTypeface(null, Typeface.BOLD)
            setTextColor(Color.WHITE)
            background = saveBtnBg
            isAllCaps = false
            setPadding(dp(18), dp(4), dp(18), dp(4))
            layoutParams = LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.WRAP_CONTENT,
                dp(36)
            ).apply { setMargins(dp(6), 0, dp(6), 0) }
        }

        val cancelBtnBg = GradientDrawable().apply {
            setColor(Color.argb(210, 255, 255, 255))
            cornerRadius = dp(18).toFloat()
            setStroke(dp(1), Color.parseColor("#64748B"))
        }
        val cancelBtn = Button(this).apply {
            text = "إلغاء"
            textSize = 13f
            setTypeface(null, Typeface.BOLD)
            setTextColor(Color.parseColor("#334155"))
            background = cancelBtnBg
            isAllCaps = false
            setPadding(dp(16), dp(4), dp(16), dp(4))
            layoutParams = LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.WRAP_CONTENT,
                dp(36)
            ).apply { setMargins(dp(6), 0, dp(6), 0) }
        }

        editActionsRow.addView(saveBtn)
        editActionsRow.addView(cancelBtn)
        textOverlay.addView(editActionsRow)

        fun setEditMode(enable: Boolean) {
            isEditing = enable
            if (enable) {
                noteEditText.setText(currentNoteText)
                noteEditText.setSelection(currentNoteText.length)
                noteTextView.visibility = View.GONE
                noteEditText.visibility = View.VISIBLE
                editActionsRow.visibility = View.VISIBLE
                editButton.text = "✓"
                editButton.background = GradientDrawable().apply {
                    shape = GradientDrawable.OVAL
                    setColor(Color.parseColor("#15803D"))
                    setStroke(dp(1), Color.WHITE)
                }
                noteEditText.requestFocus()
                showKeyboard(noteEditText)
            } else {
                noteTextView.text = currentNoteText
                noteEditText.visibility = View.GONE
                editActionsRow.visibility = View.GONE
                noteTextView.visibility = View.VISIBLE
                editButton.text = "✎"
                editButton.background = editCircleBg
                hideKeyboard(noteEditText)
            }
        }

        fun saveCurrentEdit() {
            val trimmed = noteEditText.text.toString().trim()
            if (trimmed.isEmpty() && note.audioPath.isNullOrBlank()) {
                Toast.makeText(this, "الملاحظة لا يمكن أن تكون فارغة", Toast.LENGTH_SHORT).show()
                return
            }
            val updated = StickyNoteStore.updateNoteText(this, note.id, trimmed)
            if (updated != null) {
                currentNoteText = updated.text
                Toast.makeText(this, "تم حفظ التعديل ✓", Toast.LENGTH_SHORT).show()
            }
            setEditMode(false)
        }

        editButton.setOnClickListener {
            if (isEditing) saveCurrentEdit() else setEditMode(true)
        }
        saveBtn.setOnClickListener { saveCurrentEdit() }
        cancelBtn.setOnClickListener { setEditMode(false) }

        val audioPath = note.audioPath
        if (!audioPath.isNullOrBlank()) {
            val btnBg = GradientDrawable().apply {
                setColor(Color.argb(180, 255, 255, 255))
                cornerRadius = dp(20).toFloat()
                setStroke(dp(1), Color.argb(80, 124, 45, 18))
            }
            val btn = Button(this).apply {
                text = "▶ تشغيل التسجيل الصوتي"
                setTextColor(Color.parseColor("#7C2D12"))
                background = btnBg
                isAllCaps = false
                setPadding(dp(16), dp(6), dp(16), dp(6))
                layoutParams = LinearLayout.LayoutParams(
                    ViewGroup.LayoutParams.WRAP_CONTENT,
                    ViewGroup.LayoutParams.WRAP_CONTENT
                ).apply { setMargins(0, dp(10), 0, dp(6)) }
                setOnClickListener { toggleAudio(audioPath) }
            }
            audioBtn = btn
            textOverlay.addView(btn)
        }

        val timeStr = SimpleDateFormat("hh:mm a", Locale.getDefault()).format(Date(note.createdAt))
        val timeView = TextView(this).apply {
            text = timeStr
            textSize = 13f
            setTextColor(Color.parseColor("#6B5600"))
            gravity = Gravity.CENTER
            setPadding(0, dp(6), 0, 0)
        }
        textOverlay.addView(timeView)

        noteWrapper.addView(noteBgImage)
        noteWrapper.addView(textOverlay)
        noteWrapper.addView(xButton)
        noteWrapper.addView(editButton)

        root.addView(noteWrapper)
        setContentView(root)
    }

    private fun showKeyboard(view: View) {
        view.post {
            val imm = getSystemService(Context.INPUT_METHOD_SERVICE) as? InputMethodManager
            imm?.showSoftInput(view, InputMethodManager.SHOW_IMPLICIT)
        }
    }

    private fun hideKeyboard(view: View?) {
        val target = view ?: currentFocus ?: return
        val imm = getSystemService(Context.INPUT_METHOD_SERVICE) as? InputMethodManager
        imm?.hideSoftInputFromWindow(target.windowToken, 0)
    }

    private fun toggleAudio(path: String) {
        if (isPlaying) {
            stopAudio()
            return
        }
        runCatching {
            val mp = MediaPlayer().apply {
                setDataSource(path)
                prepare()
                start()
                setOnCompletionListener { stopAudio() }
            }
            mediaPlayer = mp
            isPlaying = true
            audioBtn?.text = "⏹ إيقاف الصوت"
        }
    }

    private fun stopAudio() {
        runCatching {
            mediaPlayer?.stop()
            mediaPlayer?.release()
        }
        mediaPlayer = null
        isPlaying = false
        audioBtn?.text = "▶ تشغيل التسجيل الصوتي"
    }

    override fun onDestroy() {
        stopAudio()
        super.onDestroy()
    }
}
