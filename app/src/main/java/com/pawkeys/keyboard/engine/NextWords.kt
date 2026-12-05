package com.pawkeys.keyboard.engine

import java.io.InputStream

/**
 * Built-in next-word predictions ("how are" → you, "see you" → soon), read from
 * assets/next_en.txt. Mixed with what the keyboard learns from your own typing.
 */
class NextWords(input: InputStream) {
    private val table = HashMap<String, List<String>>()

    init {
        input.bufferedReader().forEachLine { line ->
            if (line.isBlank() || line.startsWith("#")) return@forEachLine
            val parts = line.split('\t').map { it.trim() }.filter { it.isNotEmpty() }
            if (parts.size >= 2) table[parts[0].lowercase()] = parts.drop(1).distinct()
        }
    }

    /** Likely next words after [previous] (and the word before it, when known), best first. */
    fun predict(previous: String, beforePrevious: String? = null, limit: Int = 3): List<String> {
        val p = previous.lowercase()
        val two = beforePrevious?.let { table["${it.lowercase()} $p"] }.orEmpty()
        return (two + table[p].orEmpty()).distinctBy { it.lowercase() }.take(limit)
    }

    /** Your own predictions first, then the built-in ones, without repeats. */
    companion object {
        fun merge(learned: List<String>, builtIn: List<String>, limit: Int = 3): List<String> =
            (learned + builtIn).distinctBy { it.lowercase() }.take(limit)
    }
}
