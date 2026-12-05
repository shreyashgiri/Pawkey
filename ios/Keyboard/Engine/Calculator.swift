import Foundation

/// Inline calculator: finds a sum at the end of the text ("12*3", "(4+6)/4=",
/// "15% of 80") and works it out, so the suggestion bar can offer "= 36".
enum Calculator {
    struct Result: Equatable { let expression: String; let value: String; let endsWithEquals: Bool }

    private static let tail = try! NSRegularExpression(pattern: "[0-9.()+\\-*/×÷x^%\\s]*=?\\s*$")
    private static let percentOf = try! NSRegularExpression(pattern: "(\\d+(?:\\.\\d+)?)\\s*%\\s*of\\s*(\\d+(?:\\.\\d+)?)\\s*=?\\s*$", options: .caseInsensitive)
    private static let date = try! NSRegularExpression(pattern: "^\\d{1,4}([/-])\\d{1,4}\\1\\d{1,4}$")
    private static let phone = try! NSRegularExpression(pattern: "^\\d{3,}(-\\d{3,})+$")

    static func find(_ text: String) -> Result? {
        let ns = text as NSString
        let all = NSRange(location: 0, length: ns.length)
        if let m = percentOf.firstMatch(in: text, range: all) {
            let a = Double(ns.substring(with: m.range(at: 1))) ?? 0, b = Double(ns.substring(with: m.range(at: 2))) ?? 0
            let whole = ns.substring(with: m.range)
            return Result(expression: whole.trimmingCharacters(in: .whitespaces), value: format(a / 100 * b),
                          endsWithEquals: whole.trimmingCharacters(in: .whitespaces).hasSuffix("="))
        }
        guard let m = tail.firstMatch(in: text, range: all) else { return nil }
        let raw = ns.substring(with: m.range)
        var expr = raw.trimmingCharacters(in: .whitespaces)
        let equals = expr.hasSuffix("=")
        if equals { expr = String(expr.dropLast()).trimmingCharacters(in: .whitespaces) }
        // Start at the first digit, bracket, minus or dot; a letter right before means it's part of a word.
        guard let start = expr.firstIndex(where: { $0.isNumber || "(-.".contains($0) }) else { return nil }
        expr = String(expr[start...])
        guard let first = expr.first else { return nil }
        let offset = (raw as NSString).range(of: String(first)).location
        let before = ns.substring(to: m.range.location + (offset == NSNotFound ? 0 : offset))
        if let c = before.last, c.isLetter { return nil }
        guard expr.contains(where: { $0.isNumber }), let last = expr.last, last.isNumber || last == ")" || last == "%" else { return nil }
        // Needs an operator between numbers (a lone "-5" or "2026" isn't a sum).
        guard expr.dropFirst().contains(where: { "+-*/×÷x^%".contains($0) }) else { return nil }
        let compact = expr.replacingOccurrences(of: " ", with: "")
        let cr = NSRange(location: 0, length: (compact as NSString).length)
        if date.firstMatch(in: compact, range: cr) != nil || phone.firstMatch(in: compact, range: cr) != nil { return nil }
        guard let v = evaluate(expr), v.isFinite else { return nil }
        return Result(expression: expr, value: format(v), endsWithEquals: equals)
    }

    static func evaluate(_ expression: String) -> Double? {
        var p = Parser(Array(expression.replacingOccurrences(of: " ", with: "")
            .replacingOccurrences(of: "×", with: "*").replacingOccurrences(of: "÷", with: "/").replacingOccurrences(of: "x", with: "*")))
        guard let v = p.sum(), p.i == p.s.count else { return nil }
        return v
    }

    static func format(_ v: Double) -> String {
        if v == v.rounded() && abs(v) < 1e15 { return String(Int64(v)) }
        var s = String(format: "%.10g", v)
        if s.contains("."), !s.contains("e") {
            while s.hasSuffix("0") { s.removeLast() }
            if s.hasSuffix(".") { s.removeLast() }
        }
        return s
    }

    private struct Parser {
        let s: [Character]
        var i = 0
        init(_ s: [Character]) { self.s = s }
        private var peek: Character { i < s.count ? s[i] : "\0" }

        mutating func sum() -> Double? {
            guard var v = product() else { return nil }
            while peek == "+" || peek == "-" {
                let op = s[i]; i += 1
                guard let r = product() else { return nil }
                v = op == "+" ? v + r : v - r
            }
            return v
        }

        private mutating func product() -> Double? {
            guard var v = power() else { return nil }
            while peek == "*" || peek == "/" {
                let op = s[i]; i += 1
                guard let r = power() else { return nil }
                v = op == "*" ? v * r : v / r
            }
            return v
        }

        private mutating func power() -> Double? {
            guard let b = unary() else { return nil }
            if peek == "^" {
                i += 1
                guard let e = power() else { return nil }
                return pow(b, e)
            }
            return b
        }

        private mutating func unary() -> Double? {
            if peek == "-" { i += 1; return unary().map { -$0 } }
            if peek == "+" { i += 1; return unary() }
            guard var v = atom() else { return nil }
            while peek == "%" { i += 1; v /= 100 }
            return v
        }

        private mutating func atom() -> Double? {
            if peek == "(" {
                i += 1
                guard let v = sum(), peek == ")" else { return nil }
                i += 1
                return v
            }
            let start = i
            while peek.isNumber || peek == "." { i += 1 }
            guard i > start else { return nil }
            return Double(String(s[start..<i]))
        }
    }
}
