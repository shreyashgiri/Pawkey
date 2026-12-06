package com.pawkeys.keyboard

import android.graphics.Canvas
import android.graphics.Paint
import android.graphics.Path
import android.os.SystemClock
import kotlin.math.hypot
import kotlin.math.max
import kotlin.math.min
import kotlin.math.sin

/**
 * The Prowl (swipe typing) trail: a smooth, tapering curve that follows the finger,
 * with a little cat face following the fingertip. Everything is drawn in code so
 * it takes the current coat's accent colour.
 */
class ProwlTrail(private val density: Float) {
    private val xs = ArrayList<Float>()
    private val ys = ArrayList<Float>()
    private val path = Path()
    private val trailPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
        style = Paint.Style.STROKE; strokeCap = Paint.Cap.ROUND; strokeJoin = Paint.Join.ROUND
    }
    private val catFill = Paint(Paint.ANTI_ALIAS_FLAG)
    private val catStroke = Paint(Paint.ANTI_ALIAS_FLAG).apply {
        style = Paint.Style.STROKE; strokeCap = Paint.Cap.ROUND; strokeJoin = Paint.Join.ROUND
    }
    private val catPath = Path()

    // Cat state.
    private var catX = 0f
    private var catY = 0f
    private var look = 0f
    private var tilt = 0f
    private var phase = 0f
    private var hasCat = false

    /** After the finger lifts the trail fades out instead of vanishing. */
    private var fadeStart = 0L
    var showCat = true

    private fun dp(v: Float) = v * density
    private val catSize get() = dp(28f)
    /** The cat runs a little above the fingertip so the finger doesn't hide it. */
    private val catLift get() = dp(30f)

    val isAnimating: Boolean
        get() = xs.isNotEmpty() && (fadeStart == 0L || SystemClock.uptimeMillis() - fadeStart < FADE_MS)

    fun start(x: Float, y: Float) {
        xs.clear(); ys.clear()
        fadeStart = 0L
        xs += x; ys += y
        catX = x; catY = y - catLift
        phase = 0f; look = 0f; tilt = 0f
        hasCat = true
    }

    fun add(x: Float, y: Float) {
        xs += x; ys += y
        chase(0.35f)
    }

    /** Finger lifted: keep the trail for a short fade. */
    fun release() {
        if (xs.isNotEmpty()) fadeStart = SystemClock.uptimeMillis()
    }

    fun clear() {
        xs.clear(); ys.clear(); hasCat = false; fadeStart = 0L
    }

    /** Moves the cat's face part of the way towards the fingertip; its eyes look where it's going. */
    private fun chase(amount: Float) {
        if (xs.isEmpty()) return
        val tx = xs.last()
        val ty = ys.last() - catLift
        val dx = (tx - catX) * amount
        val dy = (ty - catY) * amount
        catX += dx
        catY += dy
        phase += hypot(dx, dy) / (catSize * 0.5f)
        look += ((dx / dp(4f)).coerceIn(-1f, 1f) - look) * 0.3f
        val target = (dx / dp(3f)).coerceIn(-1f, 1f) * 10f
        tilt += (target - tilt) * 0.25f
    }

    /** Draws the trail and cat; returns true while another frame is needed. */
    fun draw(canvas: Canvas, color: Int, eyeColor: Int): Boolean {
        if (xs.size < 2) return false
        val fade = if (fadeStart == 0L) 1f else 1f - (SystemClock.uptimeMillis() - fadeStart) / FADE_MS.toFloat()
        if (fade <= 0f) { clear(); return false }
        if (fadeStart == 0L) chase(0.25f)
        drawCurve(canvas, color, fade)
        if (showCat && hasCat) drawCat(canvas, color, eyeColor, fade)
        return true
    }

    private fun drawCurve(canvas: Canvas, color: Int, fade: Float) {
        // Draw the newest ~90 points in chunks that get wider and stronger towards
        // the finger, each chunk smoothed with quadratic curves through midpoints.
        val n = xs.size
        val from = max(0, n - 90)
        val chunks = 10
        val per = max(2, (n - from) / chunks)
        trailPaint.color = color
        var start = from
        var i = 0
        while (start < n - 1) {
            val end = min(n - 1, start + per)
            val t = (i + 1f) / chunks
            trailPaint.strokeWidth = dp(1.5f) + dp(4.5f) * t.coerceAtMost(1f)
            trailPaint.alpha = ((40 + 170 * t.coerceAtMost(1f)) * fade).toInt()
            // Flat ends where chunks meet (round ones overlap and show as dots);
            // only the newest chunk gets a round tip under the finger.
            trailPaint.strokeCap = if (end == n - 1) Paint.Cap.ROUND else Paint.Cap.BUTT
            path.reset()
            path.moveTo(xs[start], ys[start])
            for (k in start + 1 until end) {
                val mx = (xs[k] + xs[k + 1]) / 2f
                val my = (ys[k] + ys[k + 1]) / 2f
                path.quadTo(xs[k], ys[k], mx, my)
            }
            path.lineTo(xs[end], ys[end])
            canvas.drawPath(path, trailPaint)
            start = end
            i++
        }
    }

    /** A small cat face: round head, pointed ears, eyes that look where it's heading, a nose and whiskers. */
    private fun drawCat(canvas: Canvas, color: Int, eyeColor: Int, fade: Float) {
        val s = catSize
        val alpha = (255 * fade).toInt()
        catFill.color = color; catFill.alpha = alpha
        catFill.style = Paint.Style.FILL

        canvas.save()
        canvas.translate(catX, catY + sin(phase) * 0.03f * s)
        canvas.rotate(tilt)

        // Ears, then the head over their base.
        for (side in listOf(-1f, 1f)) {
            catPath.reset()
            catPath.moveTo(side * 0.48f * s, -0.06f * s)
            catPath.lineTo(side * 0.42f * s, -0.56f * s)
            catPath.quadTo(side * 0.40f * s, -0.64f * s, side * 0.33f * s, -0.58f * s)
            catPath.lineTo(side * 0.04f * s, -0.30f * s)
            catPath.close()
            canvas.drawPath(catPath, catFill)
        }
        canvas.drawOval(-0.5f * s, -0.38f * s, 0.5f * s, 0.40f * s, catFill)

        // Whiskers.
        catStroke.color = color; catStroke.alpha = (alpha * 0.8f).toInt()
        catStroke.strokeWidth = 0.035f * s
        for (side in listOf(-1f, 1f)) {
            canvas.drawLine(side * 0.40f * s, 0.10f * s, side * 0.74f * s, 0.03f * s, catStroke)
            canvas.drawLine(side * 0.40f * s, 0.18f * s, side * 0.74f * s, 0.22f * s, catStroke)
        }

        // Eyes and nose, in the background colour, glancing the way the cat moves.
        catFill.style = Paint.Style.FILL
        catFill.color = eyeColor; catFill.alpha = alpha
        val lx = look * 0.05f * s
        canvas.drawOval(-0.25f * s + lx, -0.10f * s, -0.12f * s + lx, 0.07f * s, catFill)
        canvas.drawOval(0.12f * s + lx, -0.10f * s, 0.25f * s + lx, 0.07f * s, catFill)
        catPath.reset()
        catPath.moveTo(-0.06f * s + lx * 0.6f, 0.13f * s); catPath.lineTo(0.06f * s + lx * 0.6f, 0.13f * s); catPath.lineTo(lx * 0.6f, 0.20f * s); catPath.close()
        canvas.drawPath(catPath, catFill)
        canvas.restore()
    }

    companion object {
        private const val FADE_MS = 260L
    }
}
