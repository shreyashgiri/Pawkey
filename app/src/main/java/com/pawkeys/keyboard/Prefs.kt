package com.pawkeys.keyboard

import android.content.Context
import android.content.SharedPreferences
import androidx.preference.PreferenceManager

/** Typed access to the settings shown in [com.pawkeys.keyboard.settings.SettingsActivity]. */
class Prefs(context: Context) {
    val sp: SharedPreferences = PreferenceManager.getDefaultSharedPreferences(context)

    var theme: String
        get() = sp.getString(THEME, "system")!!
        set(v) = sp.edit().putString(THEME, v).apply()
    /** Keyboard style (PawKeys, Samsung, iPhone, Google). */
    var breed: Breed
        get() = Breed.from(sp.getString(BREED, Breed.PAWKEYS.id))
        set(v) = sp.edit().putString(BREED, v.id).apply()
    val keyBorders get() = sp.getBoolean(KEY_BORDERS, false)

    /** Buttons pinned to the Whisker bar, in order. */
    var toolbarButtons: List<CandidateStrip.ToolbarAction>
        get() {
            val saved = sp.getString(TOOLBAR, null) ?: return CandidateStrip.DEFAULT_BUTTONS
            return saved.split(',').mapNotNull { n -> CandidateStrip.ToolbarAction.entries.firstOrNull { it.name == n } }
                .filter { it.pinnable }
        }
        set(v) = sp.edit().putString(TOOLBAR, v.joinToString(",") { it.name }).apply()
    /** Typing languages, e.g. ["en", "es"]; more than one means bilingual typing. */
    var languages: List<String>
        get() = sp.getStringSet(LANGUAGES, null)?.let { set -> LANGUAGE_NAMES.map { it.first }.filter { it in set } }
            ?.ifEmpty { null } ?: listOf("en")
        set(v) = sp.edit().putStringSet(LANGUAGES, v.toSet()).apply()
    /** Letter layout: "qwerty", "qwertz", "azerty", "dvorak" or "colemak". */
    var keyLayout: String
        get() = sp.getString(KEY_LAYOUT, "qwerty")!!
        set(v) = sp.edit().putString(KEY_LAYOUT, v).apply()
    var numberRow: Boolean
        get() = sp.getBoolean(NUMBER_ROW, false)
        set(v) = sp.edit().putBoolean(NUMBER_ROW, v).apply()
    val hintChars get() = sp.getBoolean(HINT_CHARS, false)

    /** Keyboard height in percent of the default (Stretch). */
    var heightPercent: Int
        get() = sp.getInt(HEIGHT, 100)
        set(v) = sp.edit().putInt(HEIGHT, v.coerceIn(MIN_HEIGHT, MAX_HEIGHT)).apply()

    /** Perch: floating keyboard, with its position as fractions of the free space. */
    var floating: Boolean
        get() = sp.getBoolean(FLOATING, false)
        set(v) = sp.edit().putBoolean(FLOATING, v).apply()
    var floatX: Float
        get() = sp.getFloat(FLOAT_X, 0.5f)
        set(v) = sp.edit().putFloat(FLOAT_X, v).apply()
    var floatY: Float
        get() = sp.getFloat(FLOAT_Y, 0.85f)
        set(v) = sp.edit().putFloat(FLOAT_Y, v).apply()

    /** "full", "minimal" (no toolbar, slim bottom row) or "invisible" (keys not drawn). */
    var viewMode: String
        get() = sp.getString(VIEW_MODE, "full")!!
        set(v) = sp.edit().putString(VIEW_MODE, v).apply()

    /** "off", "left" or "right". */
    var oneHanded: String
        get() = sp.getString(ONE_HANDED, "off")!!
        set(v) = sp.edit().putString(ONE_HANDED, v).apply()

    var sound: Boolean
        get() = sp.getBoolean(SOUND, false)
        set(v) = sp.edit().putBoolean(SOUND, v).apply()

    var translateFrom: String
        get() = sp.getString(TRANSLATE_FROM, "en")!!
        set(v) = sp.edit().putString(TRANSLATE_FROM, v).apply()
    var translateTo: String
        get() = sp.getString(TRANSLATE_TO, "hi")!!
        set(v) = sp.edit().putString(TRANSLATE_TO, v).apply()

    /** "click", "kitten", "cat", "duck" or "system". */
    var soundStyle: String
        get() = sp.getString(SOUND_STYLE, "click")!!
        set(v) = sp.edit().putString(SOUND_STYLE, v).apply()
    val soundVolume get() = sp.getInt(SOUND_VOLUME, 60)
    var vibrate: Boolean
        get() = sp.getBoolean(VIBRATE, true)
        set(v) = sp.edit().putBoolean(VIBRATE, v).apply()
    val vibrateMs get() = sp.getInt(VIBRATE_MS, 12)
    val keyPreview get() = sp.getBoolean(KEY_PREVIEW, true)
    /** Typing effect: "none", "pop", "ripple" or "glow". */
    var tapEffect: String
        get() = sp.getString(TAP_EFFECT, "none")!!
        set(v) = sp.edit().putString(TAP_EFFECT, v).apply()
    val longPressMs get() = sp.getInt(LONG_PRESS_MS, 300).toLong()

    val suggestions get() = sp.getBoolean(SUGGESTIONS, true)
    val autocorrect get() = sp.getBoolean(AUTOCORRECT, true)
    val autoCap get() = sp.getBoolean(AUTO_CAP, true)
    val doubleSpacePeriod get() = sp.getBoolean(DOUBLE_SPACE_PERIOD, true)
    val smartPunctuation get() = sp.getBoolean(SMART_PUNCT, true)
    /** Curly quotes and apostrophes (“ ” ‘ ’), and -- becomes an em dash (—). */
    val smartQuotes get() = sp.getBoolean(SMART_QUOTES, true)
    /** Grey completion of the word being typed in the suggestion bar; space accepts it. */
    val inlinePrediction get() = sp.getBoolean(INLINE_PREDICTION, true)
    /** Underline an autocorrected word until the next key, with its original in the bar. */
    val underlineCorrections get() = sp.getBoolean(UNDERLINE_CORRECTIONS, true)
    val learnWords get() = sp.getBoolean(LEARN_WORDS, true)
    val blockOffensive get() = sp.getBoolean(BLOCK_OFFENSIVE, true)
    val nextWordPrediction get() = sp.getBoolean(NEXT_WORD, true)
    /** Offer the answer when a sum is typed ("12*3" → "= 36"). */
    val calculator get() = sp.getBoolean(CALCULATOR, true)
    /** After a symbol and a space, go back to the letters. */
    val autoReturn get() = sp.getBoolean(AUTO_RETURN, true)

    /** "both" (Flicks + Prowl), "fleksy" (Flicks only), "glide" (Prowl only) or "off". */
    var gestureMode: String
        get() = sp.getString(GESTURE_MODE, "both")!!
        set(v) = sp.edit().putString(GESTURE_MODE, v).apply()
    val spaceCursor get() = sp.getBoolean(SPACE_CURSOR, true)
    /** Hold the space bar to turn the keyboard into a trackpad for the cursor. */
    val spaceTrackpad get() = sp.getBoolean(SPACE_TRACKPAD, true)
    val deleteSwipe get() = sp.getBoolean(DELETE_SWIPE, true)
    val pawTrail get() = sp.getBoolean(PAW_TRAIL, true)
    val clipboardHistory get() = sp.getBoolean(CLIPBOARD_HISTORY, true)
    /** Offer one-time codes from notifications in the toolbar. */
    val otpChip get() = sp.getBoolean(OTP_CHIP, true)

    companion object {
        const val THEME = "theme"
        const val BREED = "breed"
        const val FLOATING = "floating"
        const val VIEW_MODE = "view_mode"
        const val FLOAT_X = "float_x"
        const val FLOAT_Y = "float_y"
        const val TOOLBAR = "toolbar_buttons"
        const val KEY_BORDERS = "key_borders"
        const val NUMBER_ROW = "number_row"
        const val KEY_LAYOUT = "key_layout"
        const val LANGUAGES = "languages"
        val LANGUAGE_NAMES = listOf(
            "en" to "English", "es" to "Español", "fr" to "Français", "de" to "Deutsch", "pt" to "Português", "it" to "Italiano",
        )
        /** Spacebar label: null for plain English, else the language names. */
        fun languageLabel(langs: List<String>): String? = when {
            langs == listOf("en") -> null
            langs.size == 1 -> LANGUAGE_NAMES.first { it.first == langs[0] }.second
            else -> langs.joinToString(" · ") { it.uppercase() }
        }
        const val HINT_CHARS = "hint_chars"
        const val HEIGHT = "keyboard_height"
        const val ONE_HANDED = "one_handed"
        const val SOUND = "sound"
        const val TRANSLATE_FROM = "translate_from"
        const val TRANSLATE_TO = "translate_to"
        const val SOUND_STYLE = "sound_style"
        const val SOUND_VOLUME = "sound_volume"
        const val VIBRATE = "vibrate"
        const val VIBRATE_MS = "vibrate_ms"
        const val KEY_PREVIEW = "key_preview"
        const val TAP_EFFECT = "tap_effect"
        const val LONG_PRESS_MS = "long_press_ms"
        const val SUGGESTIONS = "suggestions"
        const val AUTOCORRECT = "autocorrect"
        const val AUTO_CAP = "auto_cap"
        const val DOUBLE_SPACE_PERIOD = "double_space_period"
        const val SMART_PUNCT = "smart_punctuation"
        const val SMART_QUOTES = "smart_quotes"
        const val INLINE_PREDICTION = "inline_prediction"
        const val UNDERLINE_CORRECTIONS = "underline_corrections"
        const val LEARN_WORDS = "learn_words"
        const val BLOCK_OFFENSIVE = "block_offensive"
        const val NEXT_WORD = "next_word"
        const val CALCULATOR = "calculator"
        const val AUTO_RETURN = "auto_return"
        const val GESTURE_MODE = "gesture_mode"
        const val SPACE_CURSOR = "space_cursor"
        const val SPACE_TRACKPAD = "space_trackpad"
        const val DELETE_SWIPE = "delete_swipe"
        const val PAW_TRAIL = "paw_trail"
        const val CLIPBOARD_HISTORY = "clipboard_history"
        const val OTP_CHIP = "otp_chip"

        /** Size presets: Original, Small and Tiny. */
        val SIZE_PRESETS = listOf("Original" to 100, "Small" to 85, "Tiny" to 72)
        fun sizeName(percent: Int) = SIZE_PRESETS.firstOrNull { it.second == percent }?.first ?: "Custom ($percent%)"
        const val MIN_HEIGHT = 70
        const val MAX_HEIGHT = 140

        /** Settings that change how the keyboard looks and require rebuilding the view. */
        val VISUAL_KEYS = setOf(THEME, BREED, FLOATING, VIEW_MODE, KEY_BORDERS, NUMBER_ROW, HINT_CHARS, HEIGHT, ONE_HANDED, TAP_EFFECT, KEY_LAYOUT)
    }
}
