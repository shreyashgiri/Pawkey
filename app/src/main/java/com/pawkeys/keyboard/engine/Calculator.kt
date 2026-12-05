package com.pawkeys.keyboard.engine

import java.math.BigDecimal
import java.math.MathContext
import kotlin.math.pow

/**
 * Inline calculator: finds a sum at the end of the text ("12*3", "(4+6)/4=",
 * "15% of 80") and works it out, so the suggestion bar can offer "= 36".
 */
object Calculator {
    /** The maths at the end of [text] and its result, or null if there's none. */
    data class Result(val expression: String, val value: String, val endsWithEquals: Boolean)

    private val tail = Regex("[0-9.()+\\-*/×÷x^%\\s]*=?\\s*$")
    private val percentOf = Regex("(\\d+(?:\\.\\d+)?)\\s*%\\s*of\\s*(\\d+(?:\\.\\d+)?)\\s*=?\\s*$", RegexOption.IGNORE_CASE)

    fun find(text: String): Result? {
        percentOf.find(text)?.let { m ->
            val v = m.groupValues[1].toDouble() / 100 * m.groupValues[2].toDouble()
            return Result(m.value.trim(), format(v), m.value.trimEnd().endsWith("="))
        }
        val m = tail.find(text) ?: return null
        var expr = m.value.trim()
        val equals = expr.endsWith("=")
        expr = expr.removeSuffix("=").trim()
        // Start at the first digit, bracket or minus sign; a letter right before means it's part of a word.
        val start = expr.indexOfFirst { it.isDigit() || it == '(' || it == '-' || it == '.' }
        if (start < 0) return null
        expr = expr.substring(start)
        val before = text.substring(0, m.range.first + m.value.indexOf(expr))
        if (before.lastOrNull()?.isLetter() == true) return null
        if (expr.none { it.isDigit() }) return null
        if (!expr.last().isDigit() && expr.last() != ')' && expr.last() != '%') return null
        // Needs an operator between numbers (a lone "-5" or "2026" isn't a sum).
        val ops = expr.drop(1).count { it in "+-*/×÷x^%" }
        if (ops == 0) return null
        // Dates and phone numbers: "12/03/2026", "555-1234-567".
        val compact = expr.replace(" ", "")
        if (Regex("^\\d{1,4}([/-])\\d{1,4}\\1\\d{1,4}$").matches(compact)) return null
        if (Regex("^\\d{3,}(-\\d{3,})+$").matches(compact)) return null
        val value = evaluate(expr) ?: return null
        if (value.isNaN() || value.isInfinite()) return null
        return Result(expr, format(value), equals)
    }

    fun evaluate(expression: String): Double? = runCatching {
        val p = Parser(expression.replace(" ", "").replace('×', '*').replace('÷', '/').replace('x', '*'))
        val v = p.sum()
        if (p.i != p.s.length) null else v
    }.getOrNull()

    fun format(v: Double): String {
        if (v == Math.rint(v) && kotlin.math.abs(v) < 1e15) return v.toLong().toString()
        return BigDecimal(v).round(MathContext(10)).stripTrailingZeros().toPlainString()
    }

    private class Parser(val s: String) {
        var i = 0
        private fun peek() = if (i < s.length) s[i] else '\u0000'

        fun sum(): Double {
            var v = product()
            while (peek() == '+' || peek() == '-') {
                val op = s[i++]
                v = if (op == '+') v + product() else v - product()
            }
            return v
        }

        private fun product(): Double {
            var v = power()
            while (peek() == '*' || peek() == '/') {
                val op = s[i++]
                val r = power()
                v = if (op == '*') v * r else v / r
            }
            return v
        }

        private fun power(): Double {
            val b = unary()
            if (peek() == '^') { i++; return b.pow(power()) }
            return b
        }

        private fun unary(): Double {
            if (peek() == '-') { i++; return -unary() }
            if (peek() == '+') { i++; return unary() }
            var v = atom()
            while (peek() == '%') { i++; v /= 100 }
            return v
        }

        private fun atom(): Double {
            if (peek() == '(') {
                i++
                val v = sum()
                if (peek() == ')') i++ else error("missing )")
                return v
            }
            val start = i
            while (peek().isDigit() || peek() == '.') i++
            require(i > start) { "number expected" }
            return s.substring(start, i).toDouble()
        }
    }
}
