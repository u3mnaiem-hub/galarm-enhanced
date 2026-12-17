package com.galarmenhanced.app.stickynote

import android.content.Context
import android.graphics.Canvas
import android.graphics.Color
import android.graphics.Paint
import android.graphics.Path
import android.graphics.RectF
import android.view.View

/**
 * Draws a tiny yellow sticky note (~28dp x 28dp = ~1/4 the area of a normal 56dp mobile icon),
 * tilted slightly left (-8 deg), with top Scotch tape, bottom-right folded corner, and zero text.
 */
class StickyNoteMiniView(context: Context) : View(context) {

    private val density = context.resources.displayMetrics.density
    private fun dp(v: Float): Float = v * density

    private val shadowPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
        color = Color.argb(65, 0, 0, 0)
        style = Paint.Style.FILL
    }

    private val bodyPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
        color = Color.parseColor("#FFE854")
        style = Paint.Style.FILL
    }

    private val borderPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
        color = Color.argb(145, 200, 165, 10)
        style = Paint.Style.STROKE
        strokeWidth = dp(0.7f)
    }

    private val tapePaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
        color = Color.argb(175, 255, 255, 255)
        style = Paint.Style.FILL
    }

    private val tapeBorderPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
        color = Color.argb(190, 210, 210, 200)
        style = Paint.Style.STROKE
        strokeWidth = dp(0.6f)
    }

    private val foldShadowPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
        color = Color.argb(45, 0, 0, 0)
        style = Paint.Style.FILL
    }

    private val foldFlapPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
        color = Color.parseColor("#F4C20D")
        style = Paint.Style.FILL
    }

    override fun onMeasure(widthMeasureSpec: Int, heightMeasureSpec: Int) {
        val size = dp(40f).toInt()
        setMeasuredDimension(size, size)
    }

    override fun onDraw(canvas: Canvas) {
        super.onDraw(canvas)
        val cx = width / 2f
        val cy = height / 2f
        val noteSize = dp(28f)
        val half = noteSize / 2f
        val fold = dp(7.5f)

        canvas.save()
        canvas.translate(cx, cy)
        canvas.rotate(-8f)

        // Subtle drop shadow
        val shadowPath = Path().apply {
            moveTo(-half + dp(1f), -half + dp(2f))
            lineTo(half + dp(1f), -half + dp(2f))
            lineTo(half + dp(1f), half - fold + dp(2f))
            lineTo(half - fold + dp(1f), half + dp(2f))
            lineTo(-half + dp(1f), half + dp(2f))
            close()
        }
        canvas.drawPath(shadowPath, shadowPaint)

        // Main yellow sticky note body with cut bottom-right corner
        val bodyPath = Path().apply {
            moveTo(-half, -half)
            lineTo(half, -half)
            lineTo(half, half - fold)
            lineTo(half - fold, half)
            lineTo(-half, half)
            close()
        }
        canvas.drawPath(bodyPath, bodyPaint)
        canvas.drawPath(bodyPath, borderPaint)

        // Folded corner flap at bottom-right
        val foldShadow = Path().apply {
            moveTo(half - fold, half)
            lineTo(half - fold, half - fold)
            lineTo(half, half - fold)
            close()
        }
        canvas.drawPath(foldShadow, foldShadowPaint)

        val foldFlap = Path().apply {
            moveTo(half - fold, half)
            lineTo(half - fold + dp(1.2f), half - fold + dp(1.2f))
            lineTo(half, half - fold)
            close()
        }
        canvas.drawPath(foldFlap, foldFlapPaint)

        // Top Scotch tape strip
        canvas.save()
        canvas.rotate(3f, 0f, -half)
        val tapeRect = RectF(-dp(6.5f), -half - dp(3.5f), dp(6.5f), -half + dp(2.5f))
        canvas.drawRoundRect(tapeRect, dp(1f), dp(1f), tapePaint)
        canvas.drawRoundRect(tapeRect, dp(1f), dp(1f), tapeBorderPaint)
        canvas.restore()

        canvas.restore()
    }
}
