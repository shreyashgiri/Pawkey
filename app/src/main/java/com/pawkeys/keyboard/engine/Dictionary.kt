package com.pawkeys.keyboard.engine

import java.io.InputStream
import kotlin.math.abs
import kotlin.math.ln
import kotlin.math.min

data class Suggestion(
    val word: String,
    val score: Double,
    /** True when [word] is a fix for a typo rather than a completion of what was typed. */
    val isCorrection: Boolean = false,
    /** Set for text-shortcut expansions so the strip can show them differently. */
    val isShortcut: Boolean = false,
    /** The answer to a sum typed before the cursor ("12*3" → 36). */
    val isCalculation: Boolean = false,
    /** The rest of the word being typed, shown in grey; space accepts it. */
    val isInline: Boolean = false,
    /** What you actually typed before Autocorrect changed it; tap to undo. */
    val isRevert: Boolean = false,
)

/**
 * Where each letter of the typed word was actually tapped, and where the letter keys
 * are, so corrections can use real touch positions (spatial autocorrect).
 */
class Touches(
    val points: List<Pair<Float, Float>>,
    val centers: Map<Char, Pair<Float, Float>>,
    val keyWidth: Float,
)

/**
 * Word list with frequency-based completion and proximity-aware typo correction.
 * Pure Kotlin so it can be unit tested on the JVM.
 */
class Dictionary private constructor(entries: List<Pair<String, Int>>) {
    constructor(stream: InputStream) : this(parse(stream))

    private val words: Array<String>
    private val freqs: IntArray
    /** Lower-case, apostrophe-free form, used for matching "dont" against "don't". */
    private val keys: Array<String>
    /** Indices into [words], sorted by [keys] for prefix range lookups. */
    private val sorted: IntArray
    private val byKey = HashMap<String, Int>()
    private val byLower = HashMap<String, Int>()
    /** Word indices by key length, then by first letter, so a typo check only looks
     *  at words of a similar length that start near the typed letter. */
    private val byLength = HashMap<Int, IntArray>()
    private val byLengthFirst = HashMap<Int, HashMap<Char, IntArray>>()

    init {
        words = Array(entries.size) { entries[it].first }
        freqs = IntArray(entries.size) { entries[it].second }
        keys = Array(words.size) { normalize(words[it]) }
        for (i in words.indices) {
            byKey.putIfAbsent(keys[i], i)
            byLower.putIfAbsent(words[i].lowercase(), i)
        }
        sorted = words.indices.sortedBy { keys[it] }.toIntArray()
        val lists = HashMap<Int, HashMap<Char, MutableList<Int>>>()
        for (i in words.indices) {
            val k = keys[i]
            if (k.isEmpty()) continue
            lists.getOrPut(k.length) { HashMap() }.getOrPut(k[0]) { ArrayList() }.add(i)
        }
        for ((len, firsts) in lists) {
            byLengthFirst[len] = HashMap<Char, IntArray>().apply { for ((c, l) in firsts) put(c, l.toIntArray()) }
            byLength[len] = firsts.values.flatten().toIntArray()
        }
    }

    val size get() = words.size

    fun contains(word: String) = byLower.containsKey(word.lowercase())

    fun frequency(word: String): Int = byLower[word.lowercase()]?.let { freqs[it] } ?: 0

    /** Iterates every word with its frequency and normalized key (used by glide typing). */
    fun forEachWord(block: (word: String, key: String, freq: Int) -> Unit) {
        for (i in words.indices) block(words[i], keys[i], freqs[i])
    }

    /**
     * Returns up to [limit] suggestions for [typed], best first.
     * [extra] lets the caller mix in learned words (word -> pseudo frequency).
     */
    fun suggest(
        typed: String,
        limit: Int = 3,
        extra: Map<String, Int> = emptyMap(),
        blocked: (String) -> Boolean = { false },
        touches: Touches? = null,
    ): List<Suggestion> {
        if (typed.isEmpty()) return emptyList()
        val key = normalize(typed)
        if (key.isEmpty()) return emptyList()
        val best = HashMap<String, Suggestion>()

        fun offer(word: String, score: Double, correction: Boolean) {
            if (blocked(word) && !word.equals(typed, ignoreCase = true)) return
            val prev = best[word.lowercase()]
            if (prev == null || prev.score < score) best[word.lowercase()] = Suggestion(word, score, correction)
        }

        // Exact (or apostrophe-insensitive) match.
        byLower[typed.lowercase()]?.let { offer(words[it], 100.0 + ln(freqs[it].toDouble()), false) }
        byKey[key]?.let { if (!words[it].equals(typed, true)) offer(words[it], 50.0 + ln(freqs[it].toDouble()), true) }

        // Completions: words that start with what was typed.
        val (from, to) = prefixRange(key)
        for (p in from until to) {
            val i = sorted[p]
            val extraLen = keys[i].length - key.length
            if (extraLen == 0) continue
            offer(words[i], ln(freqs[i].toDouble()) - 1.0 - extraLen * 0.35, false)
        }

        val spatial = touches != null && touches.points.size == key.length && key.length >= 2 && touches.keyWidth > 0f

        // Corrections: proximity-weighted edit distance on similar-length words.
        if (key.length >= 2) {
            val maxDist = if (key.length <= 3) 1.0 else if (key.length <= 6) 1.6 else 2.2
            for (len in key.length - 2..key.length + 2) {
                // With tap positions, same-length words are scored spatially below instead.
                if (spatial && len == key.length) continue
                val firsts = byLengthFirst[len] ?: continue
                for ((first, list) in firsts) {
                    if (first != key[0] && !KeyProximity.adjacent(first, key[0])) continue
                    for (i in list) {
                        val k = keys[i]
                        if (k == key) continue
                        val d = KeyProximity.editDistance(key, k, maxDist)
                        if (d <= maxDist) offer(words[i], ln(freqs[i].toDouble()) - d * 4.0, true)
                    }
                }
            }
        }

        // Spatial: score same-length words by how far each tap was from that word's keys.
        // A tap on the edge between two keys is nearly as good as either.
        if (spatial && touches != null) {
            val kw2 = touches.keyWidth * touches.keyWidth
            for (i in byLength[key.length] ?: IntArray(0)) {
                val k = keys[i]
                if (k == key) continue
                var cost = 0.0
                var ok = true
                for (j in k.indices) {
                    val c = touches.centers[k[j]]
                    if (c == null) { ok = false; break }
                    val (tx, ty) = touches.points[j]
                    val d2 = ((tx - c.first) * (tx - c.first) + (ty - c.second) * (ty - c.second)) / kw2
                    if (d2 > 2.6f) { ok = false; break }
                    cost += d2
                }
                if (ok) offer(words[i], ln(freqs[i].toDouble()) - cost * SPATIAL_WEIGHT, true)
            }
        }

        // Missing spaces: "thecat" -> "the cat", and a bottom-row letter hit instead
        // of the spacebar: "thebcat" -> "the cat".
        if (key.length >= 4 && !byLower.containsKey(typed.lowercase()) && key.all { it in 'a'..'z' }) {
            fun part(w: String) = byLower[w]?.takeIf { (w.length >= 2 || w == "a" || w == "i") && freqs[it] >= 1500 }
            var split = false
            for (cut in 1 until key.length) {
                val l = part(key.substring(0, cut)) ?: continue
                val r = part(key.substring(cut)) ?: continue
                offer(words[l] + " " + words[r], minOf(ln(freqs[l].toDouble()), ln(freqs[r].toDouble())) - 1.5, true)
                split = true
            }
            // Only when no clean split exists, so "thecat" isn't read as "the at".
            if (!split) for (cut in 1 until key.length - 1) {
                if (key[cut] !in "cvbnm") continue
                val l = part(key.substring(0, cut)) ?: continue
                val r = part(key.substring(cut + 1)) ?: continue
                offer(words[l] + " " + words[r], minOf(ln(freqs[l].toDouble()), ln(freqs[r].toDouble())) - 2.0, true)
            }
        }

        for ((word, freq) in extra) {
            val wk = normalize(word)
            when {
                wk == key -> offer(word, 100.0 + ln(freq.toDouble()) + 2, false)
                wk.startsWith(key) -> offer(word, ln(freq.toDouble()) + 1.0 - (wk.length - key.length) * 0.35, false)
                key.length >= 3 && abs(wk.length - key.length) <= 2 -> {
                    val d = KeyProximity.editDistance(key, wk, 1.6)
                    if (d <= 1.6) offer(word, ln(freq.toDouble()) + 1.0 - d * 4.0, true)
                }
            }
        }

        return best.values.sortedByDescending { it.score }.take(limit).map { it.copy(word = matchCase(typed, it.word)) }
    }

    /**
     * The word autocorrect should replace [typed] with, or null when [typed] should be
     * left alone (it's a known word, too short, or no candidate is convincing).
     */
    fun autocorrect(
        typed: String,
        extra: Map<String, Int> = emptyMap(),
        blocked: (String) -> Boolean = { false },
        touches: Touches? = null,
    ): String? {
        if (typed.length < 2 && typed != "i") return null
        if (typed == "i") return "I"
        if (contains(typed) || extra.keys.any { it.equals(typed, true) }) return null
        if (typed.any { it.isDigit() }) return null
        // A word typed in ALL CAPS is probably an acronym the dictionary doesn't know.
        if (typed.length > 1 && typed.all { it.isUpperCase() }) return null
        return pick(typed, suggest(typed, 2, extra, blocked, touches).firstOrNull())
    }

    /**
     * Same as [autocorrect], but reuses suggestions already worked out for [typed]
     * (the suggestion bar's), so each key press searches the word list only once.
     */
    fun autocorrectFrom(typed: String, found: List<Suggestion>, extra: Map<String, Int> = emptyMap()): String? {
        if (typed.length < 2 && typed != "i") return null
        if (typed == "i") return "I"
        if (contains(typed) || extra.keys.any { it.equals(typed, true) }) return null
        if (typed.any { it.isDigit() }) return null
        if (typed.length > 1 && typed.all { it.isUpperCase() }) return null
        return pick(typed, found.firstOrNull())
    }

    private fun pick(typed: String, top: Suggestion?): String? {
        if (top == null || !top.isCorrection) return null
        if (top.word.equals(typed, true)) return null
        return top.word
    }

    private fun prefixRange(prefix: String): Pair<Int, Int> {
        var lo = 0
        var hi = sorted.size
        while (lo < hi) {
            val mid = (lo + hi) ushr 1
            if (keys[sorted[mid]] < prefix) lo = mid + 1 else hi = mid
        }
        val start = lo
        hi = sorted.size
        while (lo < hi) {
            val mid = (lo + hi) ushr 1
            if (keys[sorted[mid]].startsWith(prefix)) lo = mid + 1 else hi = mid
        }
        return start to lo
    }

    companion object {
        /** How much one key-width² of tap error costs, in log-frequency units. */
        private const val SPATIAL_WEIGHT = 2.0

        /** Lower case, no apostrophes and no accents: "Don't" → "dont", "está" → "esta". */
        fun normalize(word: String): String {
            val sb = StringBuilder(word.length)
            var plain = true
            for (c in word) {
                if (c == '\'' || c == '’') continue
                if (c.code > 0x7F) plain = false
                sb.append(c.lowercaseChar())
            }
            if (plain) return sb.toString()
            return java.text.Normalizer.normalize(sb, java.text.Normalizer.Form.NFD).filter { Character.getType(it) != Character.NON_SPACING_MARK.toInt() }
        }

        private fun parse(stream: InputStream): List<Pair<String, Int>> {
            val out = ArrayList<Pair<String, Int>>(32000)
            stream.bufferedReader().useLines { lines ->
                lines.forEach { line ->
                    val tab = line.indexOf('\t')
                    if (tab > 0) out += line.substring(0, tab) to (line.substring(tab + 1).trim().toIntOrNull() ?: 1)
                }
            }
            return out
        }

        /** Word counts are scaled to the English list's size so languages mix fairly. */
        private const val ENGLISH_TOTAL = 709_307_655.0

        /**
         * One dictionary for several languages (bilingual typing): each list is scaled to the
         * same size, then merged; a word in two languages keeps its higher frequency.
         */
        fun merged(streams: List<InputStream>): Dictionary {
            if (streams.size == 1) return Dictionary(streams[0])
            val best = LinkedHashMap<String, Int>()
            for (st in streams) {
                val list = parse(st)
                val total = list.sumOf { it.second.toDouble() }.coerceAtLeast(1.0)
                val scale = ENGLISH_TOTAL / total
                for ((w, f) in list) {
                    val v = (f * scale).toLong().coerceIn(1, Int.MAX_VALUE.toLong()).toInt()
                    if ((best[w] ?: 0) < v) best[w] = v
                }
            }
            return Dictionary(best.entries.map { it.key to it.value }.sortedByDescending { it.second })
        }

        /** Applies the capitalisation the user typed ("Hel" -> "Hello", "HEL" -> "HELLO"). */
        fun matchCase(typed: String, word: String): String = when {
            typed.length > 1 && typed.all { !it.isLetter() || it.isUpperCase() } -> word.uppercase()
            typed.firstOrNull()?.isUpperCase() == true -> word.replaceFirstChar { it.uppercaseChar() }
            else -> word
        }
    }
}

/** Physical layout of the keyboard (QWERTY unless set), used to weigh "near miss" typos as cheaper. */
object KeyProximity {
    private val pos = HashMap<Char, Pair<Float, Float>>()
    /** adjacent(a, b) for ASCII letters, worked out once per layout (this runs per letter
     *  of every typo check, so it must not touch a map). */
    private val near = BooleanArray(128 * 128)

    init { setRows(listOf("qwertyuiop", "asdfghjkl", "zxcvbnm")) }

    /** Letter rows, top to bottom; each row is centred under a ten-key row. */
    fun setRows(rows: List<String>) {
        pos.clear()
        rows.forEachIndexed { r, row ->
            val offset = (10 - row.length) / 2f
            row.forEachIndexed { i, c -> pos[c] = i + offset to r.toFloat() }
        }
        near.fill(false)
        for ((a, pa) in pos) for ((b, pb) in pos) {
            if (a.code >= 128 || b.code >= 128) continue
            val dx = pa.first - pb.first
            val dy = pa.second - pb.second
            near[a.code * 128 + b.code] = dx * dx + dy * dy <= 1.6f * 1.6f
        }
    }

    fun adjacent(a: Char, b: Char): Boolean =
        a.code < 128 && b.code < 128 && near[a.code * 128 + b.code]

    private fun subCost(a: Char, b: Char) = when {
        a == b -> 0.0
        adjacent(a, b) -> 0.55
        else -> 1.0
    }

    /** Damerau-Levenshtein distance where hitting a neighbouring key costs less. */
    fun editDistance(a: String, b: String, cutoff: Double = Double.MAX_VALUE): Double {
        val n = a.length
        val m = b.length
        var prev2 = DoubleArray(m + 1)
        var prev = DoubleArray(m + 1) { it.toDouble() }
        var cur = DoubleArray(m + 1)
        for (i in 1..n) {
            cur[0] = i.toDouble()
            var rowMin = cur[0]
            for (j in 1..m) {
                var v = min(prev[j] + 1.0, cur[j - 1] + 1.0)
                v = min(v, prev[j - 1] + subCost(a[i - 1], b[j - 1]))
                if (i > 1 && j > 1 && a[i - 1] == b[j - 2] && a[i - 2] == b[j - 1]) v = min(v, prev2[j - 2] + 0.7)
                cur[j] = v
                if (v < rowMin) rowMin = v
            }
            if (rowMin > cutoff) return rowMin
            val t = prev2; prev2 = prev; prev = cur; cur = t
        }
        return prev[m]
    }
}
