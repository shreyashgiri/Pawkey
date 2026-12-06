package com.pawkeys.keyboard

import android.app.Activity
import android.inputmethodservice.InputMethodService
import android.text.InputType
import android.view.inputmethod.EditorInfo
import android.widget.EditText
import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Before
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.Robolectric
import org.robolectric.RobolectricTestRunner
import org.robolectric.annotation.Config
import org.robolectric.shadows.ShadowLooper

/** Drives the real keyboard service against a real EditText. */
@RunWith(RobolectricTestRunner::class)
@Config(sdk = [34])
class TypingTest {
    private lateinit var ime: PawKeysIME
    private lateinit var field: EditText
    private lateinit var keys: Map<Int, Key>

    @Before fun setUp() {
        // FileProvider caches its folder per authority in a static; each Robolectric
        // test gets a new data folder, so clear it (on a phone the folder never changes).
        runCatching {
            androidx.core.content.FileProvider::class.java.declaredFields
                .filter { java.lang.reflect.Modifier.isStatic(it.modifiers) && Map::class.java.isAssignableFrom(it.type) }
                .forEach { it.isAccessible = true; (it.get(null) as MutableMap<*, *>).clear() }
        }
        val activity = Robolectric.buildActivity(Activity::class.java).setup().get()
        field = EditText(activity).apply {
            inputType = InputType.TYPE_CLASS_TEXT or InputType.TYPE_TEXT_FLAG_CAP_SENTENCES
        }
        activity.setContentView(field)
        field.requestFocus()

        ime = Robolectric.setupService(PawKeysIME::class.java)
        val info = EditorInfo()
        val ic = field.onCreateInputConnection(info)
        // Hook the service up to the field the way the framework would.
        InputMethodService::class.java.getDeclaredField("mStartedInputConnection").apply { isAccessible = true }.set(ime, ic)
        InputMethodService::class.java.getDeclaredField("mInputEditorInfo").apply { isAccessible = true }.set(ime, info)
        ime.onCreateInputView()
        ime.onStartInputView(info, false)
        waitForDictionary()
        keys = Layouts.build(LayoutId.QWERTY, false, FieldVariant.TEXT).rows.flatten().associateBy { it.code }
    }

    private fun waitForDictionary() {
        val f = PawKeysIME::class.java.getDeclaredField("glide").apply { isAccessible = true }
        repeat(200) { if (f.get(ime) != null) return; Thread.sleep(25) }
        error("dictionary didn't load")
    }

    private fun type(s: String) {
        for (ch in s) {
            when (ch) {
                ' ' -> ime.onKey(keys.getValue(Codes.SPACE))
                '⌫' -> ime.onKey(keys.getValue(Codes.DELETE))
                else -> ime.onKey(keys[ch.lowercaseChar().code] ?: Key(ch.code, ch.toString()))
            }
            ShadowLooper.idleMainLooper()
        }
    }

    private val text get() = field.text.toString()

    @Test fun autocorrectsOnSpaceAndCapitalises() {
        type("teh cat ")
        assertEquals("The cat ", text)
    }

    @Test fun backspaceUndoesAutocorrect() {
        type("teh ")
        assertEquals("The ", text)
        type("⌫")
        assertEquals("Teh", text)
        type(" ")
        assertEquals("Teh ", text)
    }

    @Test fun doubleSpaceAddsFullStop() {
        type("hi  there")
        assertEquals("Hi. There", text)
    }

    @Test fun fleksySwipeGestures() {
        type("hello")
        ime.onFlick(Flick.RIGHT)
        assertEquals("Hello ", text)
        ime.onFlick(Flick.RIGHT)
        assertEquals("Hello. ", text)
        ime.onFlick(Flick.DOWN)
        assertEquals("Hello, ", text)
        type("my friend")
        ime.onFlick(Flick.LEFT)
        assertEquals("Hello, my ", text)
        ime.onFlick(Flick.LEFT)
        assertEquals("Hello, ", text)
    }

    @Test fun smartPunctuationMovesTheSpace() {
        type("hello")
        ime.onFlick(Flick.RIGHT)
        type("!")
        assertEquals("Hello! ", text)
    }

    @Test fun pickingASuggestionAddsASpace() {
        type("kitt")
        ime.onSuggestionPicked(0, com.pawkeys.keyboard.engine.Suggestion("Kitten", 0.0))
        assertEquals("Kitten ", text)
        type("is")
        assertEquals("Kitten is", text)
    }

    @Test fun backspaceDeletesAndResumesTheWord() {
        type("cat is ")
        type("⌫⌫")
        assertEquals("Cat i", text)
        type("t ")
        assertEquals("Cat it ", text)
    }

    @Test fun textShortcutIsOffered() {
        type("omw")
        ime.onSuggestionPicked(0, com.pawkeys.keyboard.engine.Suggestion("On my way! 🐾", 0.0, isShortcut = true))
        assertEquals("On my way! 🐾 ", text)
    }

    /** Regression: an app restarting input used to leave the keys unpositioned (blank keyboard). */
    @Test fun keysStayVisibleWhenInputRestarts() {
        val view = ime.onCreateInputView()
        val info = EditorInfo().apply { inputType = InputType.TYPE_CLASS_TEXT }
        ime.onStartInputView(info, false)
        fun layout() {
            view.measure(android.view.View.MeasureSpec.makeMeasureSpec(1080, android.view.View.MeasureSpec.EXACTLY),
                android.view.View.MeasureSpec.makeMeasureSpec(0, android.view.View.MeasureSpec.UNSPECIFIED))
            view.layout(0, 0, view.measuredWidth, view.measuredHeight)
        }
        layout()
        type("a")
        ime.onStartInputView(info, true)
        layout()
        val kv = generateSequence(listOf(view)) { level ->
            level.flatMap { v -> (v as? android.view.ViewGroup)?.let { g -> (0 until g.childCount).map { g.getChildAt(it) } } ?: emptyList() }
                .ifEmpty { null }
        }.flatten().filterIsInstance<KeyboardView>().first()
        val q = kv.letterCenters().getValue('q')
        val p = kv.letterCenters().getValue('p')
        assert(p.first > q.first) { "keys not laid out: q=$q p=$p" }
    }

    @Test fun groomSelectCopyPaste() {
        type("hello world")
        ime.home(select = false)
        ime.selectionMode(true)
        repeat(5) { ime.moveCursor(1, 0, select = true) }
        assertEquals("Hello", field.text.substring(field.selectionStart, field.selectionEnd))
        ime.copy()
        ime.end(select = false)
        ime.paste()
        assertEquals("Hello worldHello", text)
        ime.selectAll()
        assertEquals(0, field.selectionStart)
        assertEquals(text.length, field.selectionEnd)
        ime.cut()
        assertEquals("", text)
        ime.paste()
        assertEquals("Hello worldHello", text)
    }

    @Test fun groomMovesCursorOverEmojiWhole() {
        type("a")
        ime.insertEmoji("😺")
        ime.moveCursor(-1, 0, select = false)
        assertEquals(1, field.selectionStart)
        ime.moveCursor(-1, 0, select = false)
        assertEquals(0, field.selectionStart)
    }

    @Test fun typingWithEverySoundStyle() {
        val prefs = Prefs(ime)
        prefs.sound = true
        for (style in listOf("click", "kitten", "cat", "duck", "system")) {
            prefs.soundStyle = style
            ime.onKeyDown(keys.getValue('a'.code))
            ime.onKeyDown(keys.getValue(Codes.DELETE))
        }
        type("ok")
        assertEquals("Ok", text)
    }

    @Test fun stickerFallsBackToClipboardInTextOnlyField() {
        ime.sendSticker(com.pawkeys.keyboard.stickers.StickerArt.pack.first())
        val clip = ime.getSystemService(android.content.ClipboardManager::class.java).primaryClip!!
        val uri = clip.getItemAt(0).uri!!
        assertEquals("com.pawkeys.keyboard.files", uri.authority)
        assert(java.io.File(ime.cacheDir, "share/pawkeys_hi.png").length() > 1000)
    }

    /** Stands in for ML Kit: "translates" by tagging the text with the target language. */
    private class FakeTranslator : com.pawkeys.keyboard.translate.TextTranslator {
        override fun prepare(from: String, to: String, done: (String?) -> Unit) = done(null)
        override fun translate(text: String, from: String, to: String, done: (String?, String?) -> Unit) = done("[$to] $text", null)
        override fun close() = Unit
    }

    @Test fun translateTypesIntoTheBarAndInsertsTheTranslation() {
        ime.translator = FakeTranslator()
        ime.onCreateInputView()
        ime.onStartInputView(EditorInfo().apply { inputType = InputType.TYPE_CLASS_TEXT or InputType.TYPE_TEXT_FLAG_CAP_SENTENCES }, false)
        ime.onToolbarAction(CandidateStrip.ToolbarAction.TRANSLATE)
        assert(ime.translating)
        type("good morning")
        assertEquals("", text) // nothing reaches the app until Insert
        ShadowLooper.idleMainLooper(300, java.util.concurrent.TimeUnit.MILLISECONDS)
        ime.onKey(keys.getValue(Codes.ENTER))
        assertEquals("[hi] Good morning", text)
        // Swap and close.
        ime.onSwapLanguages()
        assertEquals("hi", Prefs(ime).translateFrom)
        ime.onCloseTranslate()
        assert(!ime.translating)
        type(" ok")
        assertEquals("[hi] Good morning ok", text)
    }

    private fun speech(text: String) = android.os.Bundle().apply {
        putStringArrayList(android.speech.SpeechRecognizer.RESULTS_RECOGNITION, arrayListOf(text))
    }

    @Test fun voiceTypingShowsWordsLiveAndCommitsThem() {
        org.robolectric.Shadows.shadowOf(ime.application).grantPermissions(android.Manifest.permission.RECORD_AUDIO)
        ime.recognitionAvailable = { true }
        ime.onCreateInputView()
        ime.onStartInputView(EditorInfo().apply { inputType = InputType.TYPE_CLASS_TEXT or InputType.TYPE_TEXT_FLAG_CAP_SENTENCES }, false)
        type("hi.")
        ime.onToolbarAction(CandidateStrip.ToolbarAction.VOICE)
        assert(ime.listening)
        ShadowLooper.idleMainLooper()
        val rec = org.robolectric.Shadows.shadowOf(org.robolectric.shadows.ShadowSpeechRecognizer.getLatestSpeechRecognizer())
        rec.triggerOnPartialResults(speech("see you"))
        assertEquals("Hi. See you", text)
        rec.triggerOnResults(speech("see you soon"))
        assertEquals("Hi. See you soon", text)
        assert(!ime.listening)
    }

    @Test fun flicksAndProwlTogether() {
        Prefs(ime).gestureMode = "both"
        val root = ime.onCreateInputView()
        ime.onStartInputView(EditorInfo().apply { inputType = InputType.TYPE_CLASS_TEXT }, false)
        root.measure(android.view.View.MeasureSpec.makeMeasureSpec(1080, android.view.View.MeasureSpec.EXACTLY),
            android.view.View.MeasureSpec.makeMeasureSpec(0, android.view.View.MeasureSpec.UNSPECIFIED))
        root.layout(0, 0, root.measuredWidth, root.measuredHeight)
        val kv = generateSequence(listOf(root)) { level ->
            level.flatMap { v -> (v as? android.view.ViewGroup)?.let { g -> (0 until g.childCount).map { g.getChildAt(it) } } ?: emptyList() }
                .ifEmpty { null }
        }.flatten().filterIsInstance<KeyboardView>().first()
        val c = kv.letterCenters()
        fun touch(action: Int, p: Pair<Float, Float>) {
            val e = android.view.MotionEvent.obtain(0, android.os.SystemClock.uptimeMillis(), action, p.first, p.second, 0)
            kv.dispatchTouchEvent(e); e.recycle()
        }

        // Prowl: a long swipe through h-e-l-o draws the word.
        val path = "helo".map { c.getValue(it) }
        touch(android.view.MotionEvent.ACTION_DOWN, path[0])
        for (i in 0 until path.size - 1) for (st in 1..8) {
            val t = st / 8f
            touch(android.view.MotionEvent.ACTION_MOVE, path[i].first + (path[i + 1].first - path[i].first) * t to path[i].second + (path[i + 1].second - path[i].second) * t)
        }
        touch(android.view.MotionEvent.ACTION_UP, path.last())
        assertEquals("hello", text.lowercase())

        // Flick: a quick, short swipe right on a letter is a space.
        val g = c.getValue('g')
        touch(android.view.MotionEvent.ACTION_DOWN, g)
        touch(android.view.MotionEvent.ACTION_MOVE, g.first + kv.unitWidth * 0.8f to g.second)
        touch(android.view.MotionEvent.ACTION_UP, g.first + kv.unitWidth * 1.2f to g.second)
        assertEquals("hello ", text.lowercase())
    }

    @Test fun iphoneStyleHasEmojiUnderTheKeys() {
        // iOS 26: 123 · space · return, with emoji and mic in a strip below.
        val bottom = Layouts.build(LayoutId.QWERTY, false, FieldVariant.TEXT, Breed.IPHONE).rows.last().map { it.code }
        assertEquals(listOf(Codes.SYMBOLS, Codes.SPACE, Codes.ENTER), bottom)
        Prefs(ime).breed = Breed.IPHONE
        ShadowLooper.idleMainLooper()
        ime.onCreateInputView()
        ime.onStartInputView(EditorInfo().apply { inputType = InputType.TYPE_CLASS_TEXT }, false)
        val live = PawKeysIME::class.java.getDeclaredField("root").apply { isAccessible = true }.get(ime) as android.view.View
        val kv = keyboardFor(live)
        val y = kv.layout!!.rows.last()[0].bounds.bottom + 10f
        for (action in listOf(android.view.MotionEvent.ACTION_DOWN, android.view.MotionEvent.ACTION_UP)) {
            val e = android.view.MotionEvent.obtain(0, android.os.SystemClock.uptimeMillis(), action, kv.unitWidth * 0.8f, y, 0)
            kv.dispatchTouchEvent(e); e.recycle()
        }
        val panel = PawKeysIME::class.java.getDeclaredField("panel").apply { isAccessible = true }.get(ime)
        assertEquals("EMOJI", panel.toString())
    }

    @Test fun otherLayoutsTypeAndGlide() {
        for (name in listOf("dvorak", "azerty", "colemak", "qwertz")) {
            Prefs(ime).keyLayout = name
            ShadowLooper.idleMainLooper()
            field.setText("")
            ime.onCreateInputView()
            ime.onStartInputView(EditorInfo().apply { inputType = InputType.TYPE_CLASS_TEXT }, false)
            // Starting may rebuild the view after a style change; use the live one.
            val live = PawKeysIME::class.java.getDeclaredField("root").apply { isAccessible = true }.get(ime) as android.view.View
            val kv = keyboardFor(live)
            assertEquals(Layouts.lettersFor(name)[0][1], kv.layout!!.rows[0][1].label[0])
            val c = kv.letterCenters()
            fun touch(action: Int, p: Pair<Float, Float>) {
                val e = android.view.MotionEvent.obtain(0, android.os.SystemClock.uptimeMillis(), action, p.first, p.second, 0)
                kv.dispatchTouchEvent(e); e.recycle()
            }
            // Prowl through t-h-e-r-e on this layout.
            val path = "there".map { c.getValue(it) }
            touch(android.view.MotionEvent.ACTION_DOWN, path[0])
            for (i in 0 until path.size - 1) for (st in 1..8) {
                val t = st / 8f
                touch(android.view.MotionEvent.ACTION_MOVE, path[i].first + (path[i + 1].first - path[i].first) * t to path[i].second + (path[i + 1].second - path[i].second) * t)
            }
            touch(android.view.MotionEvent.ACTION_UP, path.last())
            assertEquals(name, "there", text.lowercase().trim())
        }
        Prefs(ime).keyLayout = "qwerty"
        com.pawkeys.keyboard.engine.KeyProximity.setRows(Layouts.lettersFor("qwerty"))
    }

    @Test fun calculatorAnswerAndBackToLetters() {
        type("12")
        ime.onKey(Key('*'.code, "*"))
        type("3")
        ShadowLooper.idleMainLooper()
        val strip = PawKeysIME::class.java.getDeclaredField("currentSuggestions").apply { isAccessible = true }.get(ime) as List<*>
        val answer = strip.first() as com.pawkeys.keyboard.engine.Suggestion
        assertEquals("36", answer.word)
        ime.onSuggestionPicked(0, answer)
        assertEquals("12*3 = 36", text)

        // Symbols, then a symbol and a space: back on the letters.
        field.setText("")
        ime.onKey(Key(Codes.SYMBOLS, ""))
        ime.onKey(Key('!'.code, "!"))
        ime.onKey(keys.getValue(Codes.SPACE))
        val layoutId = PawKeysIME::class.java.getDeclaredField("layoutId").apply { isAccessible = true }.get(ime)
        assertEquals(LayoutId.QWERTY, layoutId)
    }

    @Test fun predictsTheNextWordOutOfTheBox() {
        type("how are ")
        val list = PawKeysIME::class.java.getDeclaredField("currentSuggestions").apply { isAccessible = true }.get(ime) as List<*>
        assertEquals("you", (list.first() as com.pawkeys.keyboard.engine.Suggestion).word)
    }

    @Test fun oneTimeCodeChipPastesOnce() {
        ime.onCreateInputView()
        ime.onStartInputView(EditorInfo().apply { inputType = InputType.TYPE_CLASS_NUMBER }, false)
        com.pawkeys.keyboard.otp.OtpStore.offer("482910", "Messages")
        ShadowLooper.idleMainLooper()
        ime.onToolbarAction(CandidateStrip.ToolbarAction.OTP_PASTE)
        assertEquals("482910", text)
        assertEquals(null, com.pawkeys.keyboard.otp.OtpStore.current)
    }

    @Test fun spatialAutocorrectFromRealTaps() {
        Prefs(ime).gestureMode = "both"
        val root = ime.onCreateInputView()
        ime.onStartInputView(EditorInfo().apply { inputType = InputType.TYPE_CLASS_TEXT }, false)
        root.measure(android.view.View.MeasureSpec.makeMeasureSpec(1080, android.view.View.MeasureSpec.EXACTLY),
            android.view.View.MeasureSpec.makeMeasureSpec(0, android.view.View.MeasureSpec.UNSPECIFIED))
        root.layout(0, 0, root.measuredWidth, root.measuredHeight)
        val kv = generateSequence(listOf(root)) { level ->
            level.flatMap { v -> (v as? android.view.ViewGroup)?.let { g -> (0 until g.childCount).map { g.getChildAt(it) } } ?: emptyList() }
                .ifEmpty { null }
        }.flatten().filterIsInstance<KeyboardView>().first()
        val c = kv.letterCenters()
        fun tap(p: Pair<Float, Float>) {
            for (action in listOf(android.view.MotionEvent.ACTION_DOWN, android.view.MotionEvent.ACTION_UP)) {
                val e = android.view.MotionEvent.obtain(0, android.os.SystemClock.uptimeMillis(), action, p.first, p.second, 0)
                kv.dispatchTouchEvent(e); e.recycle()
            }
        }
        // "f" registered, but the tap was on the f/g edge, nudged towards g.
        val f = c.getValue('f'); val g = c.getValue('g')
        tap((f.first + g.first) / 2 - 2f to f.second)
        tap(c.getValue('o'))
        tap(c.getValue('t'))
        ime.onKey(keys.getValue(Codes.SPACE))
        assertEquals("got ", text.lowercase())
    }

    private fun keyboardFor(root: android.view.View): KeyboardView {
        root.measure(android.view.View.MeasureSpec.makeMeasureSpec(1080, android.view.View.MeasureSpec.EXACTLY),
            android.view.View.MeasureSpec.makeMeasureSpec(0, android.view.View.MeasureSpec.UNSPECIFIED))
        root.layout(0, 0, root.measuredWidth, root.measuredHeight)
        return generateSequence(listOf(root)) { level ->
            level.flatMap { v -> (v as? android.view.ViewGroup)?.let { g -> (0 until g.childCount).map { g.getChildAt(it) } } ?: emptyList() }
                .ifEmpty { null }
        }.flatten().filterIsInstance<KeyboardView>().first()
    }

    /** A touch event with [points] fingers down (ids 0..n-1). */
    private fun multi(kv: KeyboardView, action: Int, points: List<Pair<Float, Float>>, ids: List<Int> = points.indices.toList()) {
        val props = points.indices.map { i -> android.view.MotionEvent.PointerProperties().apply { id = ids[i]; toolType = android.view.MotionEvent.TOOL_TYPE_FINGER } }
        val coords = points.map { p -> android.view.MotionEvent.PointerCoords().apply { x = p.first; y = p.second; pressure = 1f; size = 1f } }
        val e = android.view.MotionEvent.obtain(0, android.os.SystemClock.uptimeMillis(), action, points.size,
            props.toTypedArray(), coords.toTypedArray(), 0, 0, 1f, 1f, 0, 0, 0, 0)
        kv.dispatchTouchEvent(e)
        e.recycle()
    }

    private fun pointerAction(action: Int, index: Int) = action or (index shl android.view.MotionEvent.ACTION_POINTER_INDEX_SHIFT)

    @Test fun twoFingerSwipeDownGoesMinimalAndRolloverStillTypes() {
        val root = ime.onCreateInputView()
        ime.onStartInputView(EditorInfo().apply { inputType = InputType.TYPE_CLASS_TEXT }, false)
        var kv = keyboardFor(root)
        val c = kv.letterCenters()
        val a = c.getValue('a'); val s = c.getValue('s'); val k = c.getValue('k')
        val M = android.view.MotionEvent.ACTION_MOVE

        // Fast typing: a down, s down, a up, s up -> "as".
        multi(kv, android.view.MotionEvent.ACTION_DOWN, listOf(a))
        multi(kv, pointerAction(android.view.MotionEvent.ACTION_POINTER_DOWN, 1), listOf(a, s))
        multi(kv, pointerAction(android.view.MotionEvent.ACTION_POINTER_UP, 0), listOf(a, s))
        multi(kv, android.view.MotionEvent.ACTION_UP, listOf(s), ids = listOf(1))
        assertEquals("as", text.lowercase())

        // Two fingers down on s and k, both slide down a row: Minimal mode.
        val drop = 200f
        multi(kv, android.view.MotionEvent.ACTION_DOWN, listOf(s))
        multi(kv, pointerAction(android.view.MotionEvent.ACTION_POINTER_DOWN, 1), listOf(s, k))
        multi(kv, M, listOf(s.first to s.second + drop, k.first to k.second + drop))
        multi(kv, pointerAction(android.view.MotionEvent.ACTION_POINTER_UP, 0), listOf(s.first to s.second + drop, k.first to k.second + drop))
        multi(kv, android.view.MotionEvent.ACTION_UP, listOf(k.first to k.second + drop), ids = listOf(1))
        assertEquals("minimal", Prefs(ime).viewMode)
        assertEquals("as", text.lowercase())
        Prefs(ime).viewMode = "full"
    }

    @Test fun smartQuotesAndDashes() {
        type("\"hi\" it's a -- b")
        assertEquals("“Hi” it’s a — b", text)
    }

    private fun suggestions(): List<com.pawkeys.keyboard.engine.Suggestion> {
        val f = PawKeysIME::class.java.getDeclaredField("currentSuggestions").apply { isAccessible = true }
        @Suppress("UNCHECKED_CAST") return f.get(ime) as List<com.pawkeys.keyboard.engine.Suggestion>
    }

    @Test fun greyCompletionIsAcceptedWithSpace() {
        type("tomorr")
        val inline = suggestions().firstOrNull { it.isInline }
        assertEquals("Tomorrow", inline?.word)
        type(" ")
        assertEquals("Tomorrow ", text)
        // A whole word on its own isn't completed: "the" stays "the".
        type("the ")
        assertEquals("Tomorrow the ", text)
    }

    @Test fun correctedWordIsUnderlinedAndCanBeUndone() {
        type("teh ")
        assertEquals("The ", text)
        val t = field.text
        assertEquals(0, android.view.inputmethod.BaseInputConnection.getComposingSpanStart(t))
        assertEquals(3, android.view.inputmethod.BaseInputConnection.getComposingSpanEnd(t))
        val revert = suggestions().first()
        assertTrue(revert.isRevert)
        ime.onSuggestionPicked(0, revert)
        assertEquals("Teh ", text)
        // The underline ends with the next key, and the word isn't replaced.
        type("cat ")
        assertEquals("Teh cat ", text)
        // (Undoing taught it "teh".) Another fix, then a key: the fixed word stays.
        type("becuase ")
        type("x")
        assertEquals("Teh cat because x", text)
    }

    @Test fun holdSpaceForTrackpad() {
        type("hello world")
        val root = ime.onCreateInputView()
        ime.onStartInputView(EditorInfo().apply { inputType = InputType.TYPE_CLASS_TEXT }, true)
        val kv = keyboardFor(root)
        val space = kv.layout!!.rows.flatten().first { it.code == Codes.SPACE }.bounds
        val x = space.centerX(); val y = space.centerY()
        fun ev(action: Int, px: Float, py: Float) {
            val e = android.view.MotionEvent.obtain(0, android.os.SystemClock.uptimeMillis(), action, px, py, 0)
            kv.dispatchTouchEvent(e); e.recycle()
        }
        val end = field.selectionStart
        ev(android.view.MotionEvent.ACTION_DOWN, x, y)
        ShadowLooper.idleMainLooper(700, java.util.concurrent.TimeUnit.MILLISECONDS)
        // Slide left three steps without lifting: the cursor moves three characters.
        ev(android.view.MotionEvent.ACTION_MOVE, x - kv.unitWidth * 0.33f * 3.2f, y)
        ev(android.view.MotionEvent.ACTION_UP, x - kv.unitWidth * 0.33f * 3.2f, y)
        assertEquals(end - 3, field.selectionStart)
        assertEquals("Hello world", text)
    }
}
