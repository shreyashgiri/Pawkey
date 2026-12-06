import Foundation

/// Settings, stored in the keyboard's own UserDefaults (changed from the Den's Settings panel).
final class Prefs {
    private let d = UserDefaults.standard
    static let shared = Prefs()

    private func bool(_ k: String, _ def: Bool) -> Bool { d.object(forKey: k) == nil ? def : d.bool(forKey: k) }
    private func str(_ k: String, _ def: String) -> String { d.string(forKey: k) ?? def }
    private func int(_ k: String, _ def: Int) -> Int { d.object(forKey: k) == nil ? def : d.integer(forKey: k) }

    var coat: String { get { str("coat", "system") } set { d.set(newValue, forKey: "coat") } }
    var breed: Breed { get { Breed(rawValue: str("breed", "pawkeys")) ?? .pawkeys } set { d.set(newValue.rawValue, forKey: "breed") } }
    var numberRow: Bool { get { bool("numberRow", false) } set { d.set(newValue, forKey: "numberRow") } }
    var hints: Bool { get { bool("hints", false) } set { d.set(newValue, forKey: "hints") } }
    var keyOutlines: Bool { get { bool("keyOutlines", false) } set { d.set(newValue, forKey: "keyOutlines") } }
    /// Typing languages, e.g. ["en", "es"]; more than one means bilingual typing.
    var languages: [String] {
        get {
            let saved = d.stringArray(forKey: "languages") ?? ["en"]
            let list = Self.languageNames.map { $0.0 }.filter { saved.contains($0) }
            return list.isEmpty ? ["en"] : list
        }
        set { d.set(newValue, forKey: "languages") }
    }
    static let languageNames: [(String, String)] = [
        ("en", "English"), ("es", "Español"), ("fr", "Français"), ("de", "Deutsch"), ("pt", "Português"), ("it", "Italiano"),
    ]
    /// Spacebar label: nil for plain English, else the language names.
    static func languageLabel(_ langs: [String]) -> String? {
        if langs == ["en"] { return nil }
        if langs.count == 1 { return languageNames.first { $0.0 == langs[0] }?.1 }
        return langs.map { $0.uppercased() }.joined(separator: " · ")
    }
    /// Letter layout: "qwerty", "qwertz", "azerty", "dvorak" or "colemak".
    var keyLayout: String { get { str("keyLayout", "qwerty") } set { d.set(newValue, forKey: "keyLayout") } }
    /// Typing effect: "none", "pop", "ripple" or "glow".
    var tapEffect: String { get { str("tapEffect", "none") } set { d.set(newValue, forKey: "tapEffect") } }
    /// Size presets: Original, Small and Tiny.
    static let sizePresets: [(String, Int)] = [("Original", 100), ("Small", 85), ("Tiny", 72)]
    static func sizeName(_ percent: Int) -> String { sizePresets.first { $0.1 == percent }?.0 ?? "Custom (\(percent)%)" }
    /// Stretch: keyboard height in percent.
    var height: Int { get { int("height", 100) } set { d.set(min(140, max(70, newValue)), forKey: "height") } }
    /// "full", "minimal" (no toolbar, slim bottom row) or "invisible" (keys not drawn).
    var viewMode: String { get { str("viewMode", "full") } set { d.set(newValue, forKey: "viewMode") } }
    /// Single paw: "off", "left" or "right".
    var singlePaw: String { get { str("singlePaw", "off") } set { d.set(newValue, forKey: "singlePaw") } }

    var hunches: Bool { get { bool("hunches", true) } set { d.set(newValue, forKey: "hunches") } }
    var autoFix: Bool { get { bool("autoFix", true) } set { d.set(newValue, forKey: "autoFix") } }
    var memory: Bool { get { bool("memory", true) } set { d.set(newValue, forKey: "memory") } }
    /// Offer the answer when a sum is typed ("12*3" → "= 36").
    var calculator: Bool { get { bool("calculator", true) } set { d.set(newValue, forKey: "calculator") } }
    /// After a symbol and a space, go back to the letters.
    var autoReturn: Bool { get { bool("autoReturn", true) } set { d.set(newValue, forKey: "autoReturn") } }
    var nextWord: Bool { get { bool("nextWord", true) } set { d.set(newValue, forKey: "nextWord") } }
    var cleanHunches: Bool { get { bool("cleanHunches", true) } set { d.set(newValue, forKey: "cleanHunches") } }
    var autoCaps: Bool { get { bool("autoCaps", true) } set { d.set(newValue, forKey: "autoCaps") } }
    var doubleSpace: Bool { get { bool("doubleSpace", true) } set { d.set(newValue, forKey: "doubleSpace") } }
    /// Curly quotes and apostrophes, and -- makes an em dash.
    var smartQuotes: Bool { get { bool("smartQuotes", true) } set { d.set(newValue, forKey: "smartQuotes") } }
    /// Grey completion of the word being typed in the suggestion bar; space accepts it.
    var finishWord: Bool { get { bool("finishWord", true) } set { d.set(newValue, forKey: "finishWord") } }
    /// Mark the word Autocorrect changed until the next key, with the original in the bar.
    var markCorrections: Bool { get { bool("markCorrections", true) } set { d.set(newValue, forKey: "markCorrections") } }
    /// Hold space for a trackpad.
    var trackpad: Bool { get { bool("trackpad", true) } set { d.set(newValue, forKey: "trackpad") } }
    var smartSpacing: Bool { get { bool("smartSpacing", true) } set { d.set(newValue, forKey: "smartSpacing") } }

    /// "both" (Flicks + Prowl), "flicks", "prowl" or "off".
    var gestures: String { get { str("gestures", "both") } set { d.set(newValue, forKey: "gestures") } }
    var scoot: Bool { get { bool("scoot", true) } set { d.set(newValue, forKey: "scoot") } }
    var scratch: Bool { get { bool("scratch", true) } set { d.set(newValue, forKey: "scratch") } }
    var runningCat: Bool { get { bool("runningCat", true) } set { d.set(newValue, forKey: "runningCat") } }

    /// "off", "click", "kitten", "cat", "duck" or "system".
    var sound: String { get { str("sound", "system") } set { d.set(newValue, forKey: "sound") } }
    var haptics: Bool { get { bool("haptics", true) } set { d.set(newValue, forKey: "haptics") } }
    var keyPopup: Bool { get { bool("keyPopup", true) } set { d.set(newValue, forKey: "keyPopup") } }

    var toolbar: [String] {
        get { d.stringArray(forKey: "toolbar") ?? ["emoji", "stash", "groom", "translate", "stickers"] }
        set { d.set(newValue, forKey: "toolbar") }
    }
    var otpChip: Bool { get { bool("otpChip", true) } set { d.set(newValue, forKey: "otpChip") } }
    var translateFrom: String { get { str("translateFrom", "en") } set { d.set(newValue, forKey: "translateFrom") } }
    var translateTo: String { get { str("translateTo", "hi") } set { d.set(newValue, forKey: "translateTo") } }

    var tricks: [String: String] {
        get { (d.dictionary(forKey: "tricks") as? [String: String]) ?? ["omw": "On my way! 🐾", "brb": "Be right back", "ty": "Thank you!", "meow": "😺 meow~"] }
        set { d.set(newValue, forKey: "tricks") }
    }
    var emojiRecents: [String] { get { d.stringArray(forKey: "emojiRecents") ?? [] } set { d.set(Array(newValue.prefix(32)), forKey: "emojiRecents") } }
}
