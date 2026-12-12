import CoreGraphics
import Foundation

struct Suggestion: Equatable {
    var word: String
    var score: Double = 0
    /// A fix for a typo rather than a completion of what was typed.
    var isCorrection = false
    /// A Tricks expansion, shown with ↪.
    var isShortcut = false
    /// The answer to a sum typed before the cursor ("12*3" → 36).
    var isCalculation = false
    /// The rest of the word being typed, shown in grey; space accepts it.
    var isInline = false
    /// What you typed before Autocorrect changed it; tap to undo.
    var isRevert = false
}

/// Where each letter of the typed word was tapped, and where the letter keys are.
struct Touches {
    let points: [CGPoint]
    let centers: [UInt8: CGPoint]
    let keyWidth: CGFloat
}

/// Word list with frequency-ranked completion and keyboard-proximity typo correction.
/// Same algorithm as the Android app's Dictionary.kt.
final class WordDictionary {
    private var words: [String] = []
    private var freqs: [Int] = []
    /// Lower-case, apostrophe-free form as bytes ("don't" -> "dont").
    private var keys: [[UInt8]] = []
    private var sorted: [Int] = []
    private var byKey: [[UInt8]: Int] = [:]
    private var byLower: [String: Int] = [:]
    /// Word indices by key length, then by first letter, so a typo check only looks at
    /// words of a similar length that start near the typed letter.
    private var byLength: [Int: [Int]] = [:]
    private var byLengthFirst: [Int: [UInt8: [Int]]] = [:]

    convenience init(text: String) {
        self.init(entries: Self.parse(text))
    }

    /// Word counts are scaled to the English list's size so languages mix fairly.
    private static let englishTotal = 709_307_655.0

    /// One dictionary for several languages (bilingual typing): each list is scaled to the
    /// same size, then merged; a word in two languages keeps its higher frequency.
    convenience init(texts: [String]) {
        if texts.count == 1 { self.init(text: texts[0]); return }
        var best: [String: Int] = [:]
        for t in texts {
            let list = Self.parse(t)
            let total = max(1, list.reduce(0.0) { $0 + Double($1.1) })
            let scale = WordDictionary.englishTotal / total
            for (w, f) in list {
                let v = Int(min(Double(Int32.max), max(1, Double(f) * scale)))
                if (best[w] ?? 0) < v { best[w] = v }
            }
        }
        self.init(entries: best.sorted { $0.value > $1.value }.map { ($0.key, $0.value) })
    }

    private static func parse(_ text: String) -> [(String, Int)] {
        var out: [(String, Int)] = []
        out.reserveCapacity(32000)
        for line in text.split(separator: "\n", omittingEmptySubsequences: true) {
            guard let tab = line.firstIndex(of: "\t") else { continue }
            out.append((String(line[..<tab]), Int(line[line.index(after: tab)...].trimmingCharacters(in: .whitespaces)) ?? 1))
        }
        return out
    }

    private init(entries: [(String, Int)]) {
        words = entries.map { $0.0 }
        freqs = entries.map { $0.1 }
        keys = words.map { WordDictionary.normalize($0) }
        for i in words.indices {
            if byKey[keys[i]] == nil { byKey[keys[i]] = i }
            let l = words[i].lowercased()
            if byLower[l] == nil { byLower[l] = i }
        }
        sorted = Array(words.indices).sorted { WordDictionary.less(keys[$0], keys[$1]) }
        for i in words.indices {
            guard let f = keys[i].first else { continue }
            byLengthFirst[keys[i].count, default: [:]][f, default: []].append(i)
            byLength[keys[i].count, default: []].append(i)
        }
    }

    var count: Int { words.count }

    func contains(_ word: String) -> Bool { byLower[word.lowercased()] != nil }

    func forEachWord(_ body: (String, [UInt8], Int) -> Void) {
        for i in words.indices { body(words[i], keys[i], freqs[i]) }
    }

    func suggest(_ typed: String, limit: Int = 3, extra: [String: Int] = [:], blocked: (String) -> Bool = { _ in false }, touches: Touches? = nil) -> [Suggestion] {
        if typed.isEmpty { return [] }
        let key = WordDictionary.normalize(typed)
        if key.isEmpty { return [] }
        var best: [String: Suggestion] = [:]

        func offer(_ word: String, _ score: Double, _ correction: Bool) {
            if blocked(word) && word.lowercased() != typed.lowercased() { return }
            let k = word.lowercased()
            if let prev = best[k], prev.score >= score { return }
            best[k] = Suggestion(word: word, score: score, isCorrection: correction)
        }

        if let i = byLower[typed.lowercased()] { offer(words[i], 100 + log(Double(freqs[i])), false) }
        if let i = byKey[key], words[i].lowercased() != typed.lowercased() { offer(words[i], 50 + log(Double(freqs[i])), true) }

        // Completions.
        let (from, to) = prefixRange(key)
        if from < to {
            for p in from..<to {
                let i = sorted[p]
                let extraLen = keys[i].count - key.count
                if extraLen == 0 { continue }
                offer(words[i], log(Double(freqs[i])) - 1.0 - Double(extraLen) * 0.35, false)
            }
        }

        let spatial = touches.map { $0.points.count == key.count && key.count >= 2 && $0.keyWidth > 0 } ?? false

        // Corrections.
        if key.count >= 2 {
            let maxDist = key.count <= 3 ? 1.0 : (key.count <= 6 ? 1.6 : 2.2)
            let first = key[0]
            for len in (key.count - 2)...(key.count + 2) {
                // With tap positions, same-length words are scored spatially below instead.
                if spatial && len == key.count { continue }
                guard let firsts = byLengthFirst[len] else { continue }
                for (f, list) in firsts where f == first || KeyProximity.adjacent(f, first) {
                    for i in list {
                        let k = keys[i]
                        if k == key { continue }
                        let d = KeyProximity.editDistance(key, k, cutoff: maxDist)
                        if d <= maxDist { offer(words[i], log(Double(freqs[i])) - d * 4.0, true) }
                    }
                }
            }
        }

        // Spatial: how far each tap was from this word's keys.
        if spatial, let t = touches {
            let kw2 = Double(t.keyWidth * t.keyWidth)
            for i in byLength[key.count] ?? [] where keys[i] != key {
                var cost = 0.0
                var ok = true
                for (j, ch) in keys[i].enumerated() {
                    guard let c = t.centers[ch] else { ok = false; break }
                    let p = t.points[j]
                    let d2 = Double((p.x - c.x) * (p.x - c.x) + (p.y - c.y) * (p.y - c.y)) / kw2
                    if d2 > 2.6 { ok = false; break }
                    cost += d2
                }
                if ok { offer(words[i], log(Double(freqs[i])) - cost * 2.0, true) }
            }
        }

        // Missing spaces: "thecat" -> "the cat"; "thebcat" -> "the cat" (bottom-row letter for space).
        if key.count >= 4 && byLower[typed.lowercased()] == nil && key.allSatisfy({ $0 >= 97 && $0 <= 122 }) {
            func part(_ b: ArraySlice<UInt8>) -> Int? {
                let w = String(decoding: b, as: UTF8.self)
                guard let i = byLower[w], (w.count >= 2 || w == "a" || w == "i"), freqs[i] >= 1500 else { return nil }
                return i
            }
            var split = false
            for cut in 1..<key.count {
                guard let l = part(key[..<cut]), let r = part(key[cut...]) else { continue }
                offer(words[l] + " " + words[r], min(log(Double(freqs[l])), log(Double(freqs[r]))) - 1.5, true)
                split = true
            }
            if !split && key.count >= 3 {
                for cut in 1..<(key.count - 1) where "cvbnm".utf8.contains(key[cut]) {
                    guard let l = part(key[..<cut]), let r = part(key[(cut + 1)...]) else { continue }
                    offer(words[l] + " " + words[r], min(log(Double(freqs[l])), log(Double(freqs[r]))) - 2.0, true)
                }
            }
        }

        for (word, freq) in extra {
            let wk = WordDictionary.normalize(word)
            if wk == key { offer(word, 100 + log(Double(freq)) + 2, false) }
            else if wk.starts(with: key) { offer(word, log(Double(freq)) + 1 - Double(wk.count - key.count) * 0.35, false) }
            else if key.count >= 3 && abs(wk.count - key.count) <= 2 {
                let d = KeyProximity.editDistance(key, wk, cutoff: 1.6)
                if d <= 1.6 { offer(word, log(Double(freq)) + 1 - d * 4.0, true) }
            }
        }

        return best.values.sorted { $0.score > $1.score }.prefix(limit).map {
            var s = $0
            s.word = WordDictionary.matchCase(typed, s.word)
            return s
        }
    }

    /// The word Auto-fix should replace [typed] with, or nil to leave it alone.
    func autocorrect(_ typed: String, extra: [String: Int] = [:], blocked: (String) -> Bool = { _ in false }, touches: Touches? = nil) -> String? {
        if typed == "i" { return "I" }
        if typed.count < 2 { return nil }
        if contains(typed) || extra.keys.contains(where: { $0.lowercased() == typed.lowercased() }) { return nil }
        if typed.contains(where: { $0.isNumber }) { return nil }
        if typed.count > 1 && typed.allSatisfy({ $0.isUppercase }) { return nil }
        return pick(typed, suggest(typed, limit: 2, extra: extra, blocked: blocked, touches: touches).first)
    }

    /// Same as autocorrect, but reuses suggestions already worked out for `typed` (the
    /// suggestion bar's), so each key press searches the word list only once.
    func autocorrect(_ typed: String, from found: [Suggestion], extra: [String: Int] = [:]) -> String? {
        if typed == "i" { return "I" }
        if typed.count < 2 { return nil }
        if contains(typed) || extra.keys.contains(where: { $0.lowercased() == typed.lowercased() }) { return nil }
        if typed.contains(where: { $0.isNumber }) { return nil }
        if typed.count > 1 && typed.allSatisfy({ $0.isUppercase }) { return nil }
        return pick(typed, found.first)
    }

    private func pick(_ typed: String, _ top: Suggestion?) -> String? {
        guard let top, top.isCorrection else { return nil }
        if top.word.lowercased() == typed.lowercased() { return nil }
        return top.word
    }

    private func prefixRange(_ prefix: [UInt8]) -> (Int, Int) {
        var lo = 0, hi = sorted.count
        while lo < hi {
            let mid = (lo + hi) / 2
            if WordDictionary.less(keys[sorted[mid]], prefix) { lo = mid + 1 } else { hi = mid }
        }
        let start = lo
        hi = sorted.count
        while lo < hi {
            let mid = (lo + hi) / 2
            if keys[sorted[mid]].starts(with: prefix) { lo = mid + 1 } else { hi = mid }
        }
        return (start, lo)
    }

    static func less(_ a: [UInt8], _ b: [UInt8]) -> Bool { a.lexicographicallyPrecedes(b) }

    /// Lower case, no apostrophes and no accents: "Don't" → "dont", "está" → "esta".
    static func normalize(_ word: String) -> [UInt8] {
        var out: [UInt8] = []
        out.reserveCapacity(word.utf8.count)
        var w = word.lowercased()
        if w.utf8.contains(where: { $0 > 0x7F }) {
            w = w.folding(options: .diacriticInsensitive, locale: nil)
        }
        for c in w.utf8 where c != UInt8(ascii: "'") { out.append(c) }
        // Curly apostrophe (U+2019 = E2 80 99) is dropped too.
        if let r = out.firstRange(of: [0xE2, 0x80, 0x99]) { out.removeSubrange(r) }
        return out
    }

    static func matchCase(_ typed: String, _ word: String) -> String {
        if typed.count > 1 && typed.allSatisfy({ !$0.isLetter || $0.isUppercase }) { return word.uppercased() }
        if typed.first?.isUppercase == true { return word.prefix(1).uppercased() + word.dropFirst() }
        return word
    }
}

/// QWERTY geometry: hitting a neighbouring key counts as a smaller mistake.
enum KeyProximity {
    private static var pos: [UInt8: (Float, Float)] = rowsToPositions(["qwertyuiop", "asdfghjkl", "zxcvbnm"])
    /// adjacent(a, b) for every byte pair, worked out once per layout: typo checks ask
    /// this for every letter of thousands of words, so it must not touch a dictionary.
    private static var near: [Bool] = table(pos)

    /** Letter rows of the current layout, top to bottom; each centred under a ten-key row. */
    static func setRows(_ rows: [String]) { pos = rowsToPositions(rows); near = table(pos) }

    private static func table(_ pos: [UInt8: (Float, Float)]) -> [Bool] {
        var t = [Bool](repeating: false, count: 256 * 256)
        for (a, pa) in pos {
            for (b, pb) in pos {
                let dx = pa.0 - pb.0, dy = pa.1 - pb.1
                t[Int(a) << 8 | Int(b)] = dx * dx + dy * dy <= 1.6 * 1.6
            }
        }
        return t
    }

    private static func rowsToPositions(_ rows: [String]) -> [UInt8: (Float, Float)] {
        var m: [UInt8: (Float, Float)] = [:]
        for (r, row) in rows.enumerated() {
            let offset = Float(10 - row.utf8.count) / 2
            for (i, c) in row.utf8.enumerated() { m[c] = (Float(i) + offset, Float(r)) }
        }
        return m
    }

    static func adjacent(_ a: UInt8, _ b: UInt8) -> Bool { near[Int(a) << 8 | Int(b)] }

    static func editDistance(_ a: [UInt8], _ b: [UInt8], cutoff: Double = .greatestFiniteMagnitude) -> Double {
        let n = a.count, m = b.count
        if n == 0 { return Double(m) }
        if m == 0 { return Double(n) }
        var prev2 = [Double](repeating: 0, count: m + 1)
        var prev = (0...m).map(Double.init)
        var cur = [Double](repeating: 0, count: m + 1)
        let near = Self.near
        for i in 1...n {
            cur[0] = Double(i)
            var rowMin = cur[0]
            for j in 1...m {
                let sub: Double = a[i - 1] == b[j - 1] ? 0 : (near[Int(a[i - 1]) << 8 | Int(b[j - 1])] ? 0.55 : 1)
                var v = min(prev[j] + 1, cur[j - 1] + 1)
                v = min(v, prev[j - 1] + sub)
                if i > 1 && j > 1 && a[i - 1] == b[j - 2] && a[i - 2] == b[j - 1] { v = min(v, prev2[j - 2] + 0.7) }
                cur[j] = v
                if v < rowMin { rowMin = v }
            }
            if rowMin > cutoff { return rowMin }
            (prev2, prev, cur) = (prev, cur, prev2)
        }
        return prev[m]
    }
}
