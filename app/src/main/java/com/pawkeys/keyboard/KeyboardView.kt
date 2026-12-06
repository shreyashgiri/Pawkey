package com.pawkeys.keyboard

import android.annotation.SuppressLint
import android.content.Context
import android.graphics.Canvas
import android.graphics.LinearGradient
import android.graphics.Path
import android.graphics.Paint
import android.graphics.RectF
import android.graphics.Shader
import android.graphics.Typeface
import android.graphics.drawable.Drawable
import android.os.Handler
import android.os.Looper
import android.os.SystemClock
import android.util.TypedValue
import android.view.MotionEvent
import android.view.View
import androidx.core.content.ContextCompat
import kotlin.math.abs
import kotlin.math.hypot
import kotlin.math.max
import kotlin.math.min

enum class ShiftState { OFF, ON, LOCKED }
enum class Flick { LEFT, RIGHT, UP, DOWN }

/**
 * Draws the keys and turns touches into key presses and gestures:
 *  - tap / long-press popups with alternative characters
 *  - Fleksy flicks (swipe right = space, left = delete word, up/down = cycle suggestions)
 *  - Samsung swipe typing ("glide"), spacebar cursor control and delete-key swipe selection
 */
@SuppressLint("ViewConstructor")
class KeyboardView(context: Context, private val listener: Listener) : View(context) {

    interface Listener {
        /** Finger went down on a key: play sound / vibration. */
        fun onKeyDown(key: Key)
        fun onKey(key: Key)
        fun onPopupText(key: Key, text: String)
        fun onFlick(flick: Flick)
        fun onSpaceCursor(steps: Int)
        fun onSpaceLongPress()
        /** Holding space turned the keys into a trackpad. */
        fun onTrackpadStart()
        /** Trackpad moved by [dx] characters and [dy] lines. */
        fun onTrackpad(dx: Int, dy: Int)
        /** Live preview while swiping left from the delete key; [words] grows as the finger moves. */
        fun onDeleteSwipe(words: Int)
        fun onDeleteSwipeEnd(words: Int)
        fun onGlide(xs: FloatArray, ys: FloatArray)
        /** Two fingers swiped down (true) or up (false): Minimal and Invisible modes. */
        fun onTwoFingerSwipe(down: Boolean)
    }

    var theme: KeyboardTheme = KeyboardTheme.CALICO
        set(v) { field = v; invalidate() }
    var layout: KeyboardLayout? = null
        set(v) {
            field = v
            cancelGesture()
            // Position the new keys now: a same-sized layout (symbols 1/2 -> 2/2)
            // won't trigger onSizeChanged, so its keys would never be placed.
            if (width > 0) layoutKeys()
            requestLayout()
            invalidate()
        }
    var shiftState = ShiftState.OFF
        set(v) { if (field != v) { field = v; invalidate() } }
    var enterIcon = R.drawable.ic_keyboard_return
        set(v) { field = v; invalidate() }
    var spaceLabel = "pawkeys"
    /** Set when typing in other or several languages ("English · Español"); shown on the spacebar. */
    var languageLabel: String? = null
        set(v) { field = v; invalidate() }
    /** Breed (style): key shape, spacing, enter key and labels. */
    var breed: Breed = Breed.PAWKEYS
        set(v) { field = v; requestLayout(); invalidate() }
    /** Text for iPhone-style enter keys ("return", "Send", "Search"...). */
    var enterLabel = "return"
        set(v) { field = v; invalidate() }
    /** True when the field has an action (send/search/go...); iPhone colours those keys blue. */
    var enterIsAction = false
        set(v) { field = v; invalidate() }
    var showHints = false
    var keyBorders = false
    var heightScale = 1f
        set(v) { field = v; requestLayout() }
    var gestureMode = "both"
    var spaceCursor = true
    /** Hold space for a trackpad (otherwise holding space switches keyboards). */
    var trackpad = true
    var deleteSwipe = true
    var keyPreview = true
    var longPressMs = 300L
    var pawTrail = true
    /** Minimal mode: the bottom row is a slim strip (123 · space · enter). */
    var slimLastRow = false
        set(v) { field = v; requestLayout(); invalidate() }
    /** Typing effect on each key tap: "none", "pop", "ripple" or "glow". */
    var tapEffect = "none"
    private class TapFx(val rect: RectF, val x: Float, val y: Float, val start: Long)
    private val effects = ArrayList<TapFx>()
    private val fxPaint = Paint(Paint.ANTI_ALIAS_FLAG)
    private val fxPath = Path()
    /** Invisible mode: keys still work but aren't drawn. */
    var invisible = false
        set(v) { field = v; invalidate() }

    private val dm = resources.displayMetrics
    private fun dp(v: Float) = v * dm.density
    private fun sp(v: Float) = TypedValue.applyDimension(TypedValue.COMPLEX_UNIT_SP, v, dm)

    // Spacing comes from the breed; PawKeys' own is the most spacious.
    private val rowHeight get() = dp(breed.rowDp) * heightScale
    private val padTop get() = dp(breed.padTopDp)
    private val padBottom get() = dp(breed.padBottomDp)
    private val padSide get() = dp(breed.padSideDp)
    private val gapH get() = dp(breed.gapHDp)
    private val gapV get() = dp(breed.gapVDp)
    private val radius get() = dp(breed.radiusDp)
    /** iPhone: a strip under the keys with emoji (left) and mic (right); not in minimal mode. */
    private val stripHeight get() = if (slimLastRow) 0f else dp(breed.homeStripDp)
    private val stripKeys = listOf(
        Key(Codes.EMOJI, "", type = KeyType.FUNCTION, icon = R.drawable.ic_mood),
        Key(Codes.VOICE, "", type = KeyType.FUNCTION, icon = R.drawable.ic_mic),
    )

    private val regular = Typeface.create("sans-serif", Typeface.NORMAL)
    private val medium = Typeface.create("sans-serif-medium", Typeface.NORMAL)

    /** Where the last tapped key was touched (for spatial autocorrect). */
    var lastTap: Pair<Float, Float>? = null
        private set

    /** Width of one key unit in px (a letter key's width). */
    var unitWidth = 0f
        private set

    private val keyPaint = Paint(Paint.ANTI_ALIAS_FLAG)
    private val borderPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply { style = Paint.Style.STROKE; strokeWidth = dp(1f) }
    private val labelPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply { textAlign = Paint.Align.CENTER }
    private val hintPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply { textAlign = Paint.Align.RIGHT }
    private val tmpRect = RectF()
    private val rimRect = RectF()
    private val rimPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply { style = Paint.Style.STROKE; strokeWidth = dp(0.7f) }
    private val prowl = ProwlTrail(dm.density)
    private val icons = HashMap<Int, Drawable>()

    // ---- gesture state ----
    /** SWIPE = "Flicks + Prowl" mode, before we know which one the finger is doing. */
    private enum class Mode { NONE, TAP, POPUP, SPACE_CURSOR, TRACKPAD, DELETE_SWIPE, DELETE_REPEAT, GLIDE, FLICK, SWIPE, TWO_PENDING, TWO_SWIPE, CONSUMED }

    // Two fingers: is it fast typing (one lifts) or a two-finger swipe (both move)?
    private var secondPointer = -1
    private var secondX = 0f
    private var secondY = 0f

    private var mode = Mode.NONE
    private var activePointer = -1
    private var downKey: Key? = null
    private var downX = 0f
    private var downY = 0f
    private var downTime = 0L
    private var lastCursorX = 0f
    private var deleteWords = 0
    private var pressedKey: Key? = null
    private var previewKey: Key? = null
    private val traceX = ArrayList<Float>()
    private val traceY = ArrayList<Float>()

    private var popupKey: Key? = null
    private var popupItems: List<String> = emptyList()
    private val popupCells = ArrayList<RectF>()
    private var popupSelected = 0

    private val handler = Handler(Looper.getMainLooper())
    private val longPress = Runnable { onLongPress() }
    private var repeatCount = 0
    private val repeat = object : Runnable {
        override fun run() {
            val key = downKey ?: return
            mode = Mode.DELETE_REPEAT
            listener.onKey(key)
            repeatCount++
            handler.postDelayed(this, if (repeatCount > 15) 30L else 60L)
        }
    }
    private val hidePreview = Runnable { previewKey = null; invalidate() }

    // ---- layout ----

    override fun onMeasure(widthMeasureSpec: Int, heightMeasureSpec: Int) {
        val width = MeasureSpec.getSize(widthMeasureSpec)
        val rows = layout?.rows?.size ?: 4
        setMeasuredDimension(width, desiredHeight(rows))
    }

    fun desiredHeight(rows: Int = layout?.rows?.size ?: 4) =
        (padTop + padBottom + stripHeight + rows * rowHeight - if (slimLastRow) rowHeight * (1 - SLIM_ROW) else 0f).toInt()

    override fun onSizeChanged(w: Int, h: Int, oldw: Int, oldh: Int) = layoutKeys()

    override fun onLayout(changed: Boolean, left: Int, top: Int, right: Int, bottom: Int) {
        if (changed) layoutKeys()
    }

    private fun layoutKeys() {
        val rows = layout?.rows ?: return
        val avail = width - 2 * padSide
        val maxUnits = rows.maxOf { r -> r.sumOf { it.width.toDouble() } }.toFloat()
        unitWidth = avail / maxUnits
        rows.forEachIndexed { r, row ->
            val units = row.sumOf { it.width.toDouble() }.toFloat()
            var x = padSide + (maxUnits - units) * unitWidth / 2f
            val top = padTop + r * rowHeight
            val h = if (slimLastRow && r == rows.size - 1) rowHeight * SLIM_ROW else rowHeight
            for (key in row) {
                val w = key.width * unitWidth
                key.bounds.set(x, top, x + w, top + h)
                x += w
            }
        }
        val stripTop = padTop + rows.size * rowHeight
        stripKeys[0].bounds.set(padSide, stripTop, padSide + 2f * unitWidth, stripTop + stripHeight)
        stripKeys[1].bounds.set(width - padSide - 2f * unitWidth, stripTop, width - padSide, stripTop + stripHeight)
    }

    /** Centre of every letter key, for the glide decoder. */
    fun letterCenters(): Map<Char, Pair<Float, Float>> {
        val map = HashMap<Char, Pair<Float, Float>>()
        layout?.rows?.forEach { row -> row.forEach { k -> if (k.isLetter) map[k.code.toChar()] = k.bounds.centerX() to k.bounds.centerY() } }
        return map
    }

    private fun keyAt(x: Float, y: Float): Key? {
        val rows = layout?.rows ?: return null
        if (rows.isEmpty()) return null
        if (stripHeight > 0f && y >= stripKeys[0].bounds.top) return stripKeys.firstOrNull { x >= it.bounds.left && x < it.bounds.right }
        val r = rows.indexOfFirst { it.isNotEmpty() && y < it[0].bounds.bottom }.let { if (it < 0) rows.size - 1 else it }
        val row = rows[r]
        return row.firstOrNull { x >= it.bounds.left && x < it.bounds.right }
            ?: row.minByOrNull { min(abs(x - it.bounds.left), abs(x - it.bounds.right)) }
    }

    // ---- drawing ----

    private fun icon(res: Int): Drawable = icons.getOrPut(res) { ContextCompat.getDrawable(context, res)!!.mutate() }

    override fun onDraw(canvas: Canvas) {
        // Not drawColor(): the parents don't clip us (so previews can float above
        // the top row), and drawColor would paint over the suggestion strip too.
        if (theme.glass) {
            keyPaint.shader = LinearGradient(0f, 0f, 0f, height.toFloat(), theme.background, theme.backgroundBottom, Shader.TileMode.CLAMP)
            canvas.drawRect(0f, 0f, width.toFloat(), height.toFloat(), keyPaint)
            keyPaint.shader = null
        } else {
            keyPaint.color = theme.background
            canvas.drawRect(0f, 0f, width.toFloat(), height.toFloat(), keyPaint)
        }
        val rows = layout?.rows ?: return
        if (invisible) {
            // Keys still work; only a quiet hint shows where the keyboard is.
            labelPaint.color = theme.hintText
            labelPaint.textSize = sp(12f)
            labelPaint.typeface = regular
            canvas.drawText("Invisible keyboard · two-finger swipe up to show keys", width / 2f, padTop + sp(14f), labelPaint)
        } else {
            for (row in rows) for (key in row) drawKey(canvas, key)
            if (stripHeight > 0f) for (key in stripKeys) drawStripKey(canvas, key)
            drawEffects(canvas)
        }
        drawTrail(canvas)
        if (!invisible) previewKey?.let { drawPreview(canvas, it) }
        if (popupKey != null) drawPopup(canvas)
    }

    /** iPhone strip: a bare icon, with a soft circle while pressed. */
    private fun drawStripKey(canvas: Canvas, key: Key) {
        val cx = key.bounds.centerX()
        val cy = key.bounds.centerY()
        if (key === pressedKey) {
            keyPaint.color = theme.keyPressed
            canvas.drawCircle(cx, cy, dp(19f), keyPaint)
        }
        drawIcon(canvas, key.icon, cx, cy, dp(27f), theme.keyText)
    }

    private fun drawKey(canvas: Canvas, key: Key) {
        tmpRect.set(key.bounds.left + gapH, key.bounds.top + gapV, key.bounds.right - gapH, key.bounds.bottom - gapV)
        if (breed == Breed.IPHONE && key.type == KeyType.FUNCTION && key.width >= 1.4f && key.width < 2f &&
            layout?.id != LayoutId.NUMPAD && layout?.id != LayoutId.PHONE) {
            // iPhone shift/delete (and #+=) are narrower, with more room next to the letters.
            if (key.bounds.left < width / 2f) tmpRect.right -= dp(8.5f) else tmpRect.left += dp(8.5f)
        }
        val pressed = key === pressedKey
        val isEnter = key.code == Codes.ENTER
        // How the enter key looks depends on the breed.
        val enterAccent = when (breed.enter) {
            Breed.EnterStyle.ACCENT, Breed.EnterStyle.PILL -> true
            Breed.EnterStyle.FUNCTION -> false
            Breed.EnterStyle.IOS_TEXT -> enterIsAction
        }
        val bg = when {
            isEnter && enterAccent -> if (pressed) blend(theme.accent, theme.keyPressed) else theme.accent
            pressed -> theme.keyPressed
            key.type == KeyType.FUNCTION || key.type == KeyType.ACTION -> theme.functionKey
            else -> theme.key
        }
        val r = if (isEnter && breed.enter == Breed.EnterStyle.PILL) tmpRect.height() / 2f else radius
        if (breed.keyShadow) {
            // iPhone keys sit on a thin darker edge.
            keyPaint.color = theme.border
            tmpRect.offset(0f, dp(1f))
            canvas.drawRoundRect(tmpRect, r, r, keyPaint)
            tmpRect.offset(0f, -dp(1f))
        }
        keyPaint.color = bg
        canvas.drawRoundRect(tmpRect, r, r, keyPaint)
        if (theme.glass && !(isEnter && enterAccent)) drawGlassRim(canvas, r)
        if ((keyBorders && !breed.keyShadow) || theme.id == KeyboardTheme.HIGH_CONTRAST.id) {
            borderPaint.color = theme.border
            canvas.drawRoundRect(tmpRect, r, r, borderPaint)
        }
        if (mode == Mode.TRACKPAD) return  // trackpad: blank keys
        val fg = if (isEnter && enterAccent) theme.onAccent else theme.keyText
        val cx = tmpRect.centerX()
        val cy = tmpRect.centerY()

        if (isEnter && breed.enter == Breed.EnterStyle.IOS_TEXT && !enterIsAction) {
            // iOS 26: a plain return key shows the return arrow.
            drawIcon(canvas, R.drawable.ic_keyboard_return, cx, cy, dp(24f), fg)
            return
        }
        if (isEnter && breed.enter == Breed.EnterStyle.IOS_TEXT) {
            labelPaint.color = fg
            labelPaint.textSize = sp(15.5f)
            labelPaint.typeface = regular
            canvas.drawText(enterLabel, cx, cy - (labelPaint.descent() + labelPaint.ascent()) / 2f, labelPaint)
            return
        }

        when {
            key.code == Codes.SHIFT -> {
                val (res, tint) = when (shiftState) {
                    ShiftState.OFF -> R.drawable.ic_shift to fg
                    // iPhone fills the arrow in the key's text colour; others use the accent.
                    ShiftState.ON -> R.drawable.ic_shift_fill1 to if (breed == Breed.IPHONE) fg else theme.accent
                    ShiftState.LOCKED -> R.drawable.ic_shift_lock_fill1 to if (breed == Breed.IPHONE) fg else theme.accent
                }
                drawIcon(canvas, res, cx, cy, dp(if (breed == Breed.IPHONE) 25f else 22f), tint)
            }
            key.code == Codes.ENTER -> drawIcon(canvas, enterIcon, cx, cy, dp(22f), fg)
            key.type == KeyType.SPACE -> drawSpace(canvas, cx, cy)
            key.icon != 0 -> drawIcon(canvas, key.icon, cx, cy, dp(if (breed == Breed.IPHONE) 25f else 22f), fg)
            else -> {
                val label = if (key.isLetter && shiftState != ShiftState.OFF) key.label.uppercase() else key.label
                val ios = breed == Breed.IPHONE
                val size = when {
                    key.type == KeyType.FUNCTION -> sp(if (ios) 17f else 14f)
                    label.length > 1 -> sp(16f)
                    layout?.id == LayoutId.NUMPAD || layout?.id == LayoutId.PHONE -> sp(23f)
                    else -> sp(if (ios) 23.5f else 21f)
                } * min(1.1f, max(0.85f, heightScale))
                labelPaint.color = fg
                labelPaint.textSize = size
                labelPaint.letterSpacing = if (key.type == KeyType.FUNCTION && !ios) 0.04f else 0f
                labelPaint.typeface = if (key.type == KeyType.FUNCTION && !ios) medium else regular
                canvas.drawText(label, cx, cy - (labelPaint.descent() + labelPaint.ascent()) / 2f, labelPaint)
                labelPaint.letterSpacing = 0f
                val hint = key.hint
                // Corner hints are optional; the phone pad's letters always show.
                if (hint != null && (showHints || hint.length > 1)) {
                    hintPaint.color = theme.hintText
                    hintPaint.textSize = sp(9.5f)
                    hintPaint.typeface = regular
                    canvas.drawText(hint, tmpRect.right - dp(6f), tmpRect.top + dp(4f) - hintPaint.ascent(), hintPaint)
                }
            }
        }
    }

    /** PawKeys shows a quiet wordmark; other breeds use their own spacebar label. */
    private fun drawSpace(canvas: Canvas, cx: Float, cy: Float) {
        val native = if (languageLabel != null && breed != Breed.IPHONE) languageLabel else breed.spaceLabel
        labelPaint.color = if (breed == Breed.IPHONE) theme.keyText else theme.hintText
        labelPaint.textSize = sp(if (native != null) 14f else 11.5f)
        labelPaint.typeface = if (native != null) regular else medium
        labelPaint.letterSpacing = if (native != null) 0f else 0.12f
        canvas.drawText(native ?: spaceLabel, cx, cy - (labelPaint.descent() + labelPaint.ascent()) / 2f, labelPaint)
        labelPaint.letterSpacing = 0f
    }

    private fun drawIcon(canvas: Canvas, res: Int, cx: Float, cy: Float, size: Float, tint: Int) {
        val d = icon(res)
        d.setTint(tint)
        val h = (size / 2f).toInt()
        d.setBounds((cx - h).toInt(), (cy - h).toInt(), (cx + h).toInt(), (cy + h).toInt())
        d.draw(canvas)
    }

    private fun drawPreview(canvas: Canvas, key: Key) {
        val w = (key.bounds.width() - 2 * gapH) * 1.15f
        val h = rowHeight * 1.05f
        val left = (key.bounds.centerX() - w / 2f).coerceIn(0f, width - w)
        val bottom = key.bounds.top + gapV - dp(4f)
        tmpRect.set(left, bottom - h, left + w, bottom)
        keyPaint.color = theme.popup
        keyPaint.setShadowLayer(dp(10f), 0f, dp(3f), 0x26000000)
        canvas.drawRoundRect(tmpRect, radius * 1.2f, radius * 1.2f, keyPaint)
        keyPaint.clearShadowLayer()
        labelPaint.color = theme.keyText
        labelPaint.textSize = sp(28f)
        labelPaint.typeface = regular
        val label = if (key.isLetter && shiftState != ShiftState.OFF) key.label.uppercase() else key.label
        canvas.drawText(label, tmpRect.centerX(), tmpRect.centerY() - (labelPaint.descent() + labelPaint.ascent()) / 2f, labelPaint)
    }

    private fun drawPopup(canvas: Canvas) {
        if (popupCells.isEmpty()) return
        tmpRect.set(popupCells.minOf { it.left }, popupCells.minOf { it.top }, popupCells.maxOf { it.right }, popupCells.maxOf { it.bottom })
        tmpRect.inset(-dp(4f), -dp(4f))
        keyPaint.color = theme.popup
        keyPaint.setShadowLayer(dp(14f), 0f, dp(4f), 0x30000000)
        canvas.drawRoundRect(tmpRect, radius * 1.2f, radius * 1.2f, keyPaint)
        keyPaint.clearShadowLayer()
        popupItems.forEachIndexed { i, text ->
            val cell = popupCells[i]
            val selected = i == popupSelected
            if (selected) {
                keyPaint.color = theme.accent
                canvas.drawRoundRect(cell, radius, radius, keyPaint)
            }
            labelPaint.color = if (selected) theme.onAccent else theme.keyText
            labelPaint.textSize = if (text.length > 2) sp(14f) else sp(20f)
            labelPaint.typeface = regular
            canvas.drawText(text, cell.centerX(), cell.centerY() - (labelPaint.descent() + labelPaint.ascent()) / 2f, labelPaint)
        }
    }

    private fun addEffect(key: Key, x: Float, y: Float) {
        if (tapEffect == "none" || invisible) return
        val r = RectF(key.bounds.left + gapH, key.bounds.top + gapV, key.bounds.right - gapH, key.bounds.bottom - gapV)
        effects.add(TapFx(r, x, y, SystemClock.uptimeMillis()))
        if (effects.size > 12) effects.removeAt(0)
    }

    /** Pop: the key's outline swells and fades. Ripple: a ring spreads from the finger. Glow: the key lights up in the accent colour. */
    private fun drawEffects(canvas: Canvas) {
        if (effects.isEmpty()) return
        val now = SystemClock.uptimeMillis()
        val duration = when (tapEffect) { "ripple" -> 320L; "glow" -> 260L; else -> 200L }
        effects.removeAll { now - it.start >= duration }
        for (fx in effects) {
            val t = (now - fx.start) / duration.toFloat()
            val fade = 1f - t
            when (tapEffect) {
                "pop" -> {
                    val grow = 1f + 0.18f * t
                    val w = fx.rect.width() * grow / 2f
                    val h = fx.rect.height() * grow / 2f
                    tmpRect.set(fx.rect.centerX() - w, fx.rect.centerY() - h, fx.rect.centerX() + w, fx.rect.centerY() + h)
                    fxPaint.style = Paint.Style.FILL
                    fxPaint.color = withAlpha(theme.accent, 0.28f * fade)
                    canvas.drawRoundRect(tmpRect, radius * grow, radius * grow, fxPaint)
                }
                "ripple" -> {
                    canvas.save()
                    fxPath.reset()
                    fxPath.addRoundRect(fx.rect, radius, radius, Path.Direction.CW)
                    canvas.clipPath(fxPath)
                    fxPaint.style = Paint.Style.FILL
                    fxPaint.color = withAlpha(theme.accent, 0.32f * fade)
                    val reach = Math.hypot(fx.rect.width().toDouble(), fx.rect.height().toDouble()).toFloat()
                    canvas.drawCircle(fx.x, fx.y, reach * (0.25f + 0.85f * t), fxPaint)
                    canvas.restore()
                }
                "glow" -> {
                    fxPaint.style = Paint.Style.STROKE
                    fxPaint.strokeWidth = dp(2f)
                    fxPaint.color = withAlpha(theme.accent, 0.9f * fade)
                    canvas.drawRoundRect(fx.rect, radius, radius, fxPaint)
                    fxPaint.style = Paint.Style.FILL
                    fxPaint.color = withAlpha(theme.accent, 0.18f * fade)
                    canvas.drawRoundRect(fx.rect, radius, radius, fxPaint)
                }
            }
        }
        postInvalidateOnAnimation()
    }

    /** iOS 26 glass keys: a thin bright rim along the top that fades towards the bottom. */
    private fun drawGlassRim(canvas: Canvas, r: Float) {
        val inset = dp(0.35f)
        rimRect.set(tmpRect.left + inset, tmpRect.top + inset, tmpRect.right - inset, tmpRect.bottom - inset)
        rimPaint.shader = LinearGradient(0f, tmpRect.top, 0f, tmpRect.top + tmpRect.height() * 0.55f,
            theme.border, theme.border and 0x00FFFFFF, Shader.TileMode.CLAMP)
        canvas.drawRoundRect(rimRect, r, r, rimPaint)
        rimPaint.shader = null
    }

    private fun withAlpha(color: Int, a: Float): Int = (((color ushr 24) * a.coerceIn(0f, 1f)).toInt() shl 24) or (color and 0xFFFFFF)

    private fun drawTrail(canvas: Canvas) {
        prowl.showCat = pawTrail
        if (prowl.draw(canvas, theme.accent, theme.background)) postInvalidateOnAnimation()
    }

    private fun blend(a: Int, b: Int): Int {
        val r = ((a shr 16 and 0xFF) + (b shr 16 and 0xFF)) / 2
        val g = ((a shr 8 and 0xFF) + (b shr 8 and 0xFF)) / 2
        val bl = ((a and 0xFF) + (b and 0xFF)) / 2
        return (0xFF shl 24) or (r shl 16) or (g shl 8) or bl
    }

    // ---- touch handling ----

    @SuppressLint("ClickableViewAccessibility")
    override fun onTouchEvent(e: MotionEvent): Boolean {
        when (e.actionMasked) {
            MotionEvent.ACTION_DOWN -> start(e, 0)
            MotionEvent.ACTION_POINTER_DOWN -> {
                if (mode == Mode.TAP && e.pointerCount == 2 && downKey?.type != KeyType.SPACE && downKey?.code != Codes.DELETE) {
                    // Second finger while the first is still down: wait and see whether
                    // it's fast typing (one lifts) or a two-finger swipe (both move).
                    handler.removeCallbacks(longPress)
                    handler.removeCallbacks(repeat)
                    mode = Mode.TWO_PENDING
                    secondPointer = e.getPointerId(e.actionIndex)
                    secondX = e.getX(e.actionIndex)
                    secondY = e.getY(e.actionIndex)
                    return true
                }
                if (mode == Mode.TWO_PENDING || mode == Mode.TWO_SWIPE) return true
                // Fast typing: finish the first tap now, then follow the new finger.
                if (mode == Mode.TAP) finishTap()
                else if (mode != Mode.NONE && downKey?.code != Codes.SHIFT) return true
                start(e, e.actionIndex)
            }
            MotionEvent.ACTION_MOVE -> {
                if (mode == Mode.TWO_PENDING) { checkTwoFingerSwipe(e); return true }
                if (mode == Mode.TWO_SWIPE) return true
                val idx = e.findPointerIndex(activePointer)
                if (idx >= 0) move(e.getX(idx), e.getY(idx))
            }
            MotionEvent.ACTION_POINTER_UP -> {
                val id = e.getPointerId(e.actionIndex)
                when {
                    mode == Mode.TWO_PENDING -> rolloverTap(id)
                    mode == Mode.TWO_SWIPE -> { listener.onTwoFingerSwipe(twoDown); mode = Mode.CONSUMED }
                    id == activePointer -> up(e.getX(e.actionIndex), e.getY(e.actionIndex))
                }
            }
            MotionEvent.ACTION_UP -> when {
                mode == Mode.TWO_SWIPE -> { listener.onTwoFingerSwipe(twoDown); resetGesture() }
                mode == Mode.TWO_PENDING -> { finishTap(); resetGesture() }
                e.getPointerId(e.actionIndex) == activePointer -> up(e.x, e.y)
                else -> resetGesture()
            }
            MotionEvent.ACTION_CANCEL -> cancelGesture()
        }
        return true
    }

    private var twoDown = true

    /** Both fingers moved the same way by more than half a row: a two-finger swipe. */
    private fun checkTwoFingerSwipe(e: MotionEvent) {
        val i1 = e.findPointerIndex(activePointer)
        val i2 = e.findPointerIndex(secondPointer)
        if (i1 < 0 || i2 < 0) return
        val dy1 = e.getY(i1) - downY
        val dy2 = e.getY(i2) - secondY
        val min = rowHeight * 0.5f
        if (abs(dy1) > min && abs(dy2) > min && (dy1 > 0) == (dy2 > 0)) {
            mode = Mode.TWO_SWIPE
            twoDown = dy1 > 0
            pressedKey = null
            previewKey = null
            invalidate()
        }
    }

    /** Fast typing with two thumbs: type the first key, then the second. */
    private fun rolloverTap(liftedId: Int) {
        val second = keyAt(secondX, secondY)
        finishTap()
        if (liftedId == activePointer) {
            // The second finger is still down: follow it as a normal tap.
            beginAt(secondPointer, secondX, secondY)
        } else {
            if (second != null) { lastTap = secondX to secondY; listener.onKeyDown(second); listener.onKey(second) }
            resetGesture()
        }
    }

    private fun start(e: MotionEvent, index: Int) = beginAt(e.getPointerId(index), e.getX(index), e.getY(index))

    private fun beginAt(pointerId: Int, x: Float, y: Float) {
        handler.removeCallbacks(longPress)
        handler.removeCallbacks(repeat)
        activePointer = pointerId
        downX = x
        downY = y
        downTime = SystemClock.uptimeMillis()
        lastCursorX = downX
        fingerX = x
        fingerY = y
        deleteWords = 0
        repeatCount = 0
        traceX.clear(); traceY.clear()
        traceX += downX; traceY += downY
        val key = keyAt(downX, downY) ?: run { mode = Mode.NONE; return }
        downKey = key
        pressedKey = key
        mode = Mode.TAP
        listener.onKeyDown(key)
        when (key.code) {
            Codes.SHIFT -> {
                // Shift acts on press so it can be held while tapping a letter.
                listener.onKey(key)
                mode = Mode.CONSUMED
            }
            Codes.DELETE -> handler.postDelayed(repeat, 380)
            else -> handler.postDelayed(longPress, if (key.type == KeyType.SPACE) 450 else longPressMs)
        }
        if (keyPreview && key.type == KeyType.CHAR && layout?.id != LayoutId.NUMPAD && layout?.id != LayoutId.PHONE) {
            handler.removeCallbacks(hidePreview)
            previewKey = key
        } else {
            previewKey = null
        }
        invalidate()
    }

    private var fingerX = 0f
    private var fingerY = 0f
    private var lastCursorY = 0f

    private fun move(x: Float, y: Float) {
        fingerX = x
        fingerY = y
        val key = downKey ?: return
        val dx = x - downX
        val dy = y - downY
        when (mode) {
            Mode.TAP -> {
                val dist = hypot(dx, dy)
                when {
                    key.type == KeyType.SPACE && spaceCursor && abs(dx) > unitWidth * 0.45f -> {
                        handler.removeCallbacks(longPress)
                        mode = Mode.SPACE_CURSOR
                        lastCursorX = downX
                        pressedKey = null
                        move(x, y)
                    }
                    key.code == Codes.DELETE && deleteSwipe && dx < -unitWidth * 0.5f && repeatCount == 0 -> {
                        handler.removeCallbacks(repeat)
                        mode = Mode.DELETE_SWIPE
                        move(x, y)
                    }
                    key.type == KeyType.CHAR && gestureMode == "glide" && key.isLetter && dist > unitWidth * 0.6f -> {
                        handler.removeCallbacks(longPress)
                        mode = Mode.GLIDE
                        pressedKey = null
                        previewKey = null
                        prowl.start(traceX[0], traceY[0])
                        for (i in 1 until traceX.size) prowl.add(traceX[i], traceY[i])
                        addTrace(x, y)
                    }
                    key.type == KeyType.CHAR && gestureMode == "both" && key.isLetter && dist > unitWidth * 0.6f -> {
                        // Flick or Prowl? Decided by speed, length and straightness.
                        handler.removeCallbacks(longPress)
                        mode = Mode.SWIPE
                        pressedKey = null
                        previewKey = null
                        addTrace(x, y)
                    }
                    key.type == KeyType.CHAR && gestureMode == "fleksy" && dist > unitWidth * 0.7f -> {
                        handler.removeCallbacks(longPress)
                        mode = Mode.FLICK
                        pressedKey = null
                        previewKey = null
                        invalidate()
                    }
                    key.type == KeyType.CHAR && dist > unitWidth * 0.6f -> {
                        // Finger slid onto another key: follow it like Samsung does.
                        val now = keyAt(x, y)
                        if (now != null && now !== key && now.type == KeyType.CHAR) {
                            handler.removeCallbacks(longPress)
                            downKey = now; pressedKey = now
                            if (previewKey != null) previewKey = now
                            downX = x; downY = y
                            handler.postDelayed(longPress, longPressMs)
                            invalidate()
                        }
                    }
                }
            }
            Mode.SPACE_CURSOR -> {
                val step = unitWidth * 0.4f
                val steps = ((x - lastCursorX) / step).toInt()
                if (steps != 0) {
                    lastCursorX += steps * step
                    listener.onSpaceCursor(steps)
                }
            }
            Mode.TRACKPAD -> {
                val stepX = unitWidth * 0.33f
                val stepY = rowHeight * 0.75f
                val sx = ((x - lastCursorX) / stepX).toInt()
                val sy = ((y - lastCursorY) / stepY).toInt()
                if (sx != 0) lastCursorX += sx * stepX
                if (sy != 0) lastCursorY += sy * stepY
                if (sx != 0 || sy != 0) listener.onTrackpad(sx, sy)
            }
            Mode.DELETE_SWIPE -> {
                val words = max(0, (-dx / (unitWidth * 0.8f)).toInt())
                if (words != deleteWords) {
                    deleteWords = words
                    listener.onDeleteSwipe(words)
                }
            }
            Mode.GLIDE -> addTrace(x, y)
            Mode.SWIPE -> {
                addTrace(x, y)
                if (looksLikeProwl()) {
                    // Clearly drawing a word: switch to Prowl and show the trail.
                    mode = Mode.GLIDE
                    prowl.start(traceX[0], traceY[0])
                    for (i in 1 until traceX.size) prowl.add(traceX[i], traceY[i])
                    invalidate()
                }
            }
            Mode.POPUP -> {
                val idx = popupCells.indexOfFirst { x >= it.left && x < it.right && y >= it.top - rowHeight && y < it.bottom + rowHeight }
                val sel = if (idx >= 0) idx else popupCells.indices.minByOrNull { abs(popupCells[it].centerX() - x) + abs(popupCells[it].centerY() - y) } ?: 0
                if (sel != popupSelected) { popupSelected = sel; invalidate() }
            }
            else -> Unit
        }
    }

    private fun addTrace(x: Float, y: Float) {
        traceX += x; traceY += y
        if (mode == Mode.GLIDE) prowl.add(x, y)
        invalidate()
    }

    private fun up(x: Float, y: Float) {
        handler.removeCallbacks(longPress)
        handler.removeCallbacks(repeat)
        val key = downKey
        when (mode) {
            Mode.TAP -> if (key != null) finishTap()
            Mode.POPUP -> {
                val pk = popupKey
                val text = popupItems.getOrNull(popupSelected)
                if (pk != null && text != null) {
                    listener.onPopupText(pk, if (pk.isLetter && shiftState != ShiftState.OFF) text.uppercase() else text)
                }
            }
            Mode.DELETE_SWIPE -> listener.onDeleteSwipeEnd(deleteWords)
            Mode.GLIDE -> {
                addTrace(x, y)
                prowl.release()
                listener.onGlide(traceX.toFloatArray(), traceY.toFloatArray())
            }
            Mode.SWIPE -> {
                addTrace(x, y)
                if (isFlick()) {
                    val dx = x - downX
                    val dy = y - downY
                    listener.onFlick(
                        if (abs(dx) >= abs(dy)) (if (dx > 0) Flick.RIGHT else Flick.LEFT)
                        else (if (dy > 0) Flick.DOWN else Flick.UP)
                    )
                } else {
                    listener.onGlide(traceX.toFloatArray(), traceY.toFloatArray())
                }
            }
            Mode.FLICK -> {
                val dx = x - downX
                val dy = y - downY
                if (hypot(dx, dy) > unitWidth * 0.7f) {
                    listener.onFlick(
                        if (abs(dx) >= abs(dy)) (if (dx > 0) Flick.RIGHT else Flick.LEFT)
                        else (if (dy > 0) Flick.DOWN else Flick.UP)
                    )
                } else if (key != null) {
                    lastTap = downX to downY
                    listener.onKey(key)
                }
            }
            else -> Unit
        }
        resetGesture()
    }

    private fun swipeLength(): Float {
        var len = 0f
        for (i in 1 until traceX.size) len += hypot(traceX[i] - traceX[i - 1], traceY[i] - traceY[i - 1])
        return len
    }

    /** How straight the swipe is: 1 = a straight line, lower = curved or turning. */
    private fun straightness(): Float {
        val len = swipeLength()
        if (len <= 0f) return 1f
        return hypot(traceX.last() - traceX.first(), traceY.last() - traceY.first()) / len
    }

    /** A flick is quick, short and straight. */
    private fun isFlick(): Boolean =
        SystemClock.uptimeMillis() - downTime < FLICK_MAX_MS && swipeLength() < unitWidth * FLICK_MAX_KEYS && straightness() > 0.85f

    /** Anything slow, long or turning is a word being drawn. */
    private fun looksLikeProwl(): Boolean {
        val len = swipeLength()
        return SystemClock.uptimeMillis() - downTime > FLICK_MAX_MS || len > unitWidth * FLICK_MAX_KEYS ||
            (len > unitWidth * 1.2f && straightness() < 0.85f)
    }

    private fun finishTap() {
        val key = downKey ?: return
        lastTap = downX to downY
        addEffect(key, downX, downY)
        handler.removeCallbacks(longPress)
        handler.removeCallbacks(repeat)
        listener.onKey(key)
        pressedKey = null
        handler.postDelayed(hidePreview, 60)
        mode = Mode.NONE
        invalidate()
    }

    private fun onLongPress() {
        val key = downKey ?: return
        if (mode != Mode.TAP) return
        if (key.type == KeyType.SPACE) {
            pressedKey = null
            previewKey = null
            if (trackpad) {
                // Like iPhone: the keys go blank and the whole keyboard moves the cursor.
                mode = Mode.TRACKPAD
                lastCursorX = fingerX
                lastCursorY = fingerY
                listener.onTrackpadStart()
            } else {
                mode = Mode.CONSUMED
                listener.onSpaceLongPress()
            }
            invalidate()
            return
        }
        if (key.popupChars.isEmpty()) return
        showPopup(key)
    }

    private fun showPopup(key: Key) {
        mode = Mode.POPUP
        previewKey = null
        popupKey = key
        popupItems = key.popupChars
        popupSelected = 0
        popupCells.clear()
        val cellW = max(key.bounds.width() - 2 * gapH, dp(34f)).let { if (popupItems.any { it.length > 2 }) max(it, dp(48f)) else it }
        val cellH = rowHeight * 0.92f
        // As many per row as fit across the keyboard; wrap the rest.
        val fit = max(1, ((width - dp(16f)) / cellW).toInt())
        val rowsN = (popupItems.size + fit - 1) / fit
        val perRow = (popupItems.size + rowsN - 1) / rowsN
        val totalW = perRow * cellW
        val left = (key.bounds.centerX() - cellW / 2f).coerceAtMost(width - totalW - dp(4f)).coerceAtLeast(dp(4f))
        // Float above the key, but never higher than the suggestion strip (the window ends there).
        val bottom = max(key.bounds.top + gapV - dp(6f), rowsN * cellH - dp(42f))
        for (i in popupItems.indices) {
            val r = i / perRow
            val c = i % perRow
            val top = bottom - (rowsN - r) * cellH
            popupCells += RectF(left + c * cellW, top, left + (c + 1) * cellW, top + cellH)
        }
        listener.onKeyDown(key)
        invalidate()
    }

    private fun resetGesture() {
        mode = Mode.NONE
        downKey = null
        pressedKey = null
        popupKey = null
        popupCells.clear()
        activePointer = -1
        traceX.clear(); traceY.clear()
        handler.postDelayed(hidePreview, 60)
        invalidate()
    }

    fun cancelGesture() {
        prowl.clear()
        handler.removeCallbacks(longPress)
        handler.removeCallbacks(repeat)
        if (mode == Mode.DELETE_SWIPE) listener.onDeleteSwipeEnd(0)
        previewKey = null
        resetGesture()
    }

    override fun onDetachedFromWindow() {
        super.onDetachedFromWindow()
        handler.removeCallbacksAndMessages(null)
    }

    companion object {
        /** Flicks are faster than this and shorter than this many keys; anything else is Prowl. */
        const val FLICK_MAX_MS = 260L
        const val FLICK_MAX_KEYS = 2.4f
        /** Height of the slim bottom row in Minimal mode, as a fraction of a row. */
        const val SLIM_ROW = 0.62f
    }
}
