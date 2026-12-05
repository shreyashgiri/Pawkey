import Foundation

/// Built-in next-word predictions ("how are" → you, "see you" → soon), read from
/// next_en.txt. Mixed with what the keyboard learns from your own typing.
final class NextWords {
    private var table: [String: [String]] = [:]

    init(text: String) {
        for line in text.split(whereSeparator: \.isNewline) where !line.hasPrefix("#") {
            let parts = line.split(separator: "\t").map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
            guard parts.count >= 2 else { continue }
            var seen = Set<String>()
            table[parts[0].lowercased()] = parts.dropFirst().filter { seen.insert($0).inserted }
        }
    }

    /// Likely next words after `previous` (and the word before it, when known), best first.
    func predict(_ previous: String, before: String? = nil, limit: Int = 3) -> [String] {
        let p = previous.lowercased()
        let two = before.flatMap { table["\($0.lowercased()) \(p)"] } ?? []
        return Self.merge(two, table[p] ?? [], limit: limit)
    }

    /// Your own predictions first, then the built-in ones, without repeats.
    static func merge(_ learned: [String], _ builtIn: [String], limit: Int = 3) -> [String] {
        var seen = Set<String>()
        return Array((learned + builtIn).filter { seen.insert($0.lowercased()).inserted }.prefix(limit))
    }
}
