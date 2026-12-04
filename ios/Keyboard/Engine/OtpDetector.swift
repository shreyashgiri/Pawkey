import Foundation

/// Finds a one-time code in a message (same rules as Android's OtpDetector.kt):
/// code wording must be nearby, and amounts, phone and account numbers are skipped.
enum OtpDetector {
    private static let keyword = try! NSRegularExpression(
        pattern: "\\b(otp|o\\.t\\.p|code|passcode|pass code|verification|verify|one[- ]?time|pin|2fa|two[- ]factor|login|log in|sign[- ]?in|security|authenticat\\w*|confirm\\w*)\\b",
        options: .caseInsensitive)
    private static let candidate = try! NSRegularExpression(pattern: "(?<![\\d.,/:₹$])(\\d{4,8})(?![\\d,/:]|\\.\\d)")
    private static let notACode = try! NSRegularExpression(
        pattern: "(rs\\.?|inr|₹|\\$|usd|eur|amt|amount|a/c|acct|account|ac no|card|xx+|no\\.|ending|balance|bal)\\s*[:.]?\\s*$",
        options: .caseInsensitive)

    static func find(_ text: String?) -> String? {
        guard let text = text, !text.isEmpty else { return nil }
        let ns = text as NSString
        let full = NSRange(location: 0, length: ns.length)
        let keywords = keyword.matches(in: text, range: full).map { $0.range }
        guard !keywords.isEmpty else { return nil }
        var best: (String, Int)?
        for m in candidate.matches(in: text, range: full) {
            let r = m.range(at: 1)
            let start = max(0, r.location - 12)
            let before = ns.substring(with: NSRange(location: start, length: r.location - start))
            if notACode.firstMatch(in: before, range: NSRange(location: 0, length: (before as NSString).length)) != nil { continue }
            let d = keywords.map { k in
                k.location + k.length <= r.location ? r.location - (k.location + k.length)
                    : (r.location + r.length <= k.location ? k.location - (r.location + r.length) : 0)
            }.min() ?? Int.max
            if best == nil || d < best!.1 { best = (ns.substring(with: r), d) }
        }
        return best?.0
    }

    /// A copied code on its own ("482910", "G-482910", "482 910").
    static func bare(_ text: String?) -> String? {
        guard let t = text?.trimmingCharacters(in: .whitespacesAndNewlines), t.count <= 24 else { return nil }
        let digits = t.filter(\.isNumber)
        guard (4...8).contains(digits.count), t.filter({ $0.isLetter }).count <= 2 else { return find(text) }
        return digits
    }
}
