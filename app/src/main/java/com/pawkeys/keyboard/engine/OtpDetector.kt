package com.pawkeys.keyboard.engine

/**
 * Finds a one-time code (OTP) in a message such as "482910 is your verification
 * code". Only messages that talk about a code count, and the number closest to
 * that wording wins, so amounts, phone and account numbers are skipped.
 */
object OtpDetector {
    private val keyword = Regex(
        "\\b(otp|o\\.t\\.p|code|passcode|pass code|verification|verify|one[- ]?time|pin|2fa|two[- ]factor|login|log in|sign[- ]?in|security|authenticat\\w*|confirm\\w*)\\b",
        RegexOption.IGNORE_CASE,
    )

    /** 4–8 digits, not part of a longer number, an amount or a date. */
    private val candidate = Regex("(?<![\\d.,/:₹$])(\\d{4,8})(?![\\d,/:]|\\.\\d)")

    /** Words right before a number that mean it's money or an account, not a code. */
    private val notACode = Regex(
        "(rs\\.?|inr|₹|\\$|usd|eur|amt|amount|a/c|acct|account|ac no|card|xx+|no\\.|ending|balance|bal)\\s*[:.]?\\s*$",
        RegexOption.IGNORE_CASE,
    )

    fun find(text: String?): String? {
        if (text.isNullOrBlank()) return null
        val keywords = keyword.findAll(text).map { it.range }.toList()
        if (keywords.isEmpty()) return null
        return candidate.findAll(text)
            .filter { m -> !notACode.containsMatchIn(text.substring(maxOf(0, m.range.first - 12), m.range.first)) }
            .minByOrNull { m -> keywords.minOf { k -> distance(k, m.range) } }
            ?.groupValues?.get(1)
    }

    private fun distance(a: IntRange, b: IntRange): Int = when {
        a.last < b.first -> b.first - a.last
        b.last < a.first -> a.first - b.last
        else -> 0
    }
}
