package com.pawkeys.keyboard.engine

import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.BeforeClass
import org.junit.Test
import java.io.File

class EngineTest {
    companion object {
        lateinit var dict: Dictionary
        lateinit var glide: GlideDecoder

        @BeforeClass @JvmStatic
        fun load() {
            dict = File("src/main/assets/words_en.txt").inputStream().use { Dictionary(it) }
            glide = GlideDecoder(dict)
        }

        /** Key centres of a 10-column QWERTY keyboard with 100px keys. */
        val centers: Map<Char, Pair<Float, Float>> = HashMap<Char, Pair<Float, Float>>().apply {
            "qwertyuiop".forEachIndexed { i, c -> put(c, 50f + i * 100f to 50f) }
            "asdfghjkl".forEachIndexed { i, c -> put(c, 100f + i * 100f to 150f) }
            "zxcvbnm".forEachIndexed { i, c -> put(c, 200f + i * 100f to 250f) }
        }

        /** Builds a finger trace through [word]'s keys with a little wobble. */
        fun trace(word: String): Pair<FloatArray, FloatArray> {
            val xs = ArrayList<Float>(); val ys = ArrayList<Float>()
            val pts = word.map { centers[it]!! }
            for (i in 0 until pts.size - 1) {
                for (s in 0 until 8) {
                    val t = s / 8f
                    xs += pts[i].first + (pts[i + 1].first - pts[i].first) * t + (s % 3 - 1) * 6f
                    ys += pts[i].second + (pts[i + 1].second - pts[i].second) * t + (s % 2) * 8f
                }
            }
            xs += pts.last().first; ys += pts.last().second
            return xs.toFloatArray() to ys.toFloatArray()
        }
    }

    @Test fun completesPrefixes() {
        val s = dict.suggest("hel").map { it.word }
        assertTrue(s.toString(), "hello" in s || "help" in s)
    }

    @Test fun correctsCommonTypos() {
        assertEquals("the", dict.autocorrect("teh"))
        assertEquals("don't", dict.autocorrect("dont"))
        assertEquals("I'm", dict.autocorrect("Im"))
        assertEquals("I", dict.autocorrect("i"))
        assertEquals("keyboard", dict.autocorrect("keyboarf"))
        assertEquals("Hello", dict.autocorrect("Hrllo"))
    }

    @Test fun leavesRealWordsAlone() {
        assertNull(dict.autocorrect("cat"))
        assertNull(dict.autocorrect("its"))
        assertNull(dict.autocorrect("were"))
        assertNull(dict.autocorrect("NASA"))
        assertNull(dict.autocorrect("abc123"))
    }

    @Test fun learnedWordsSuppressCorrection() {
        assertNull(dict.autocorrect("pawkeys", extra = mapOf("pawkeys" to 4000)))
    }

    @Test fun matchesCase() {
        assertEquals("HELLO", Dictionary.matchCase("HE", "hello"))
        assertEquals("Hello", Dictionary.matchCase("He", "hello"))
    }

    @Test fun decodesGlideTraces() {
        for (word in listOf("hello", "cat", "keyboard", "with", "about", "people")) {
            val (xs, ys) = trace(word)
            val result = glide.decode(xs, ys, centers, 100f)
            assertTrue("$word -> $result", word in result.take(2))
        }
    }

    @Test fun userDictionaryLearnsAndPredicts() {
        val dir = createTempDir()
        val u = UserDictionary(dir)
        u.learnBigram("good", "morning"); u.learnBigram("good", "morning"); u.learnBigram("good", "night")
        u.learnWord("pawkeys"); u.learnWord("pawkeys")
        u.save()
        val reloaded = UserDictionary(dir)
        assertEquals(listOf("morning", "night"), reloaded.predictNext("Good"))
        assertTrue("pawkeys" in reloaded.learned)
        reloaded.block("night")
        assertEquals(listOf("morning"), reloaded.predictNext("good"))
        dir.deleteRecursively()
    }

    @Test fun emojiSearchFindsByNameWordAndCountry() {
        val all = com.pawkeys.keyboard.panels.EmojiData.categories.flatMap { it.emojis }
        val search = com.pawkeys.keyboard.panels.EmojiSearch
        assertTrue("😻" in search.search("cat", all))
        assertTrue("🍕" in search.search("pizza", all))
        assertTrue("😂" in search.search("lol", all))
        assertTrue("🇮🇳" in search.search("india", all))
        assertTrue("😸" in search.search("grinning cat", all))
        assertTrue(search.search("zzqx", all).isEmpty())
    }

    @Test fun findsOneTimeCodes() {
        assertEquals("482910", OtpDetector.find("Your OTP is 482910. Do not share it with anyone."))
        assertEquals("123456", OtpDetector.find("G-123456 is your Google verification code."))
        assertEquals("123456", OtpDetector.find("123456 is your Instagram login code."))
        assertEquals("7391", OtpDetector.find("Use 7391 as your one time password for txn of Rs 2,500 at Amazon."))
        assertEquals("4471", OtpDetector.find("Call 9876543210 for help. Your code is 4471"))
        assertEquals("88231", OtpDetector.find("Rs. 1500 debited from A/c XX1234. OTP 88231 to confirm."))
        assertEquals("552013", OtpDetector.find("WhatsApp code: 552013"))
    }

    @Test fun ignoresMessagesWithoutCodes() {
        assertNull(OtpDetector.find("Rs 5000 debited from A/c XX1234 on 12-03-2026."))
        assertNull(OtpDetector.find("Meet at 1930 near gate 4"))
        assertNull(OtpDetector.find("Your order #20251234 has shipped"))
        assertNull(OtpDetector.find(null))
    }

    @Test fun spatialAutocorrectUsesWhereYouTapped() {
        // "fot": the first tap landed on the f/g edge, the last right on t.
        val taps = listOf(450f to 150f, centers.getValue('o'), centers.getValue('t'))
        assertEquals("for", dict.autocorrect("fot"))
        assertEquals("got", dict.autocorrect("fot", touches = Touches(taps, centers, 100f)))
    }

    @Test fun fixesMissingSpaces() {
        assertEquals("the cat", dict.autocorrect("thecat"))
        assertEquals("the cat", dict.autocorrect("thebcat"))
        assertNull(dict.autocorrect("together"))
    }

    @Test fun calculatorFindsSums() {
        assertEquals("36", Calculator.find("12*3")?.value)
        assertEquals("36", Calculator.find("it costs 12 x 3")?.value)
        assertEquals("2.5", Calculator.find("(4+6)/4=")?.value)
        assertEquals("1024", Calculator.find("2^10")?.value)
        assertEquals("12", Calculator.find("15% of 80")?.value)
        assertEquals("0.3333333333", Calculator.find("1÷3")?.value)
        assertNull(Calculator.find("2026"))
        assertNull(Calculator.find("call me at 555-1234"))
        assertNull(Calculator.find("on 12/03/2026"))
        assertNull(Calculator.find("box 3"))
        assertNull(Calculator.find("hello"))
    }

    @Test fun builtInNextWords() {
        val n = File("src/main/assets/next_en.txt").inputStream().use { NextWords(it) }
        assertEquals("you", n.predict("are", "how").first())
        assertTrue("soon" in n.predict("you", "see"))
        assertTrue(n.predict("thank").contains("you"))
        assertEquals(listOf("mine", "You", "so"), NextWords.merge(listOf("mine", "You"), listOf("you", "so", "much")))
    }

    @Test fun bilingualEnglishAndSpanish() {
        val d = Dictionary.merged(listOf("en", "es").map { File("src/main/assets/words_$it.txt").inputStream() })
        assertTrue(d.contains("gracias") && d.contains("thanks"))
        assertEquals("gracias", d.autocorrect("graciaz", emptyMap()))
        assertEquals("the", d.autocorrect("teh", emptyMap()))
        // Accents don't need typing: "manana" offers "mañana".
        assertTrue(d.suggest("manana", 3, emptyMap()).any { it.word == "mañana" })
    }
}
