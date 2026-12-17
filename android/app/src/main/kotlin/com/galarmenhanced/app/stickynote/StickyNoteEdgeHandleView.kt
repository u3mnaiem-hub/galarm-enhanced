package com.galarmenhanced.app.stickynote

import android.content.Context
import android.graphics.Canvas
import android.graphics.Color
import android.graphics.Paint
import android.graphics.RectF
import android.view.View

/**
 * Slim translucent edge pill on the side of the screen.
 * Consumes taps inside our overlay window so triple-tapping it NEVER triggers
 * the launcher's Double-Tap-to-Lock gesture.
 */
class StickyNoteEdgeHandleView(context: Context) : View(context) {

    private val density = context.resources.displayMetrics.density
    private fun dp(v: Float): Float = v * density

    private val bgPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
        color = Color.argb(115, 250, 204, 21)
        style = Paint.Style.FILL
    }

    private val borderPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
        color = Color.argb(175, 234, 179, 8)
        style = Paint.Style.STROKE
        strokeWidth = dp(1f)
    }

    private val barPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
        color = Color.argb(210, 61, 49, 0)
        style = Paint.Style.FILL
    }

    override fun onMeasure(widthMeasureSpec: Int, heightMeasureSpec: Int) {
        setMeasuredDimension(dp(18f).toInt(), dp(68f).toInt())
    }

    override fun onDraw(canvas: Canvas) {
        super.onDraw(canvas)
        val rect = RectF(dp(1f), dp(2f), width - dp(1f), height - dp(2f))
        val radius = dp(9f)
        canvas.drawRoundRect(rect, radius, radius, bgPaint)
        canvas.drawRoundRect(rect, radius, radius, borderPaint)

        // Subtle vertical grip line in the center
        val barRect = RectF(
            width / 2f - dp(1.5f),
            height / 2f - dp(14f),
            width / 2f + dp(1.5f),
            height / 2f + dp(14f)
        )
        canvas.drawRoundRect(barRect, dp(1.5f), dp(1.5f), barPaint)
    }
}
