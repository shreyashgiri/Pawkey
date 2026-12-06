import UIKit

/// The PawKeys keyboard. Same behaviour as the Android service: Hunches, Auto-fix
/// with backspace undo, Flicks, Prowl, Scoot, Scratch, Breeds and Coats.
/// iPhone keyboards edit text through `textDocumentProxy`, so the word being typed
/// is read back from the text before the cursor instead of being "composed".
final class KeyboardViewController: UIInputViewController, KeyboardViewDelegate, WhiskerBarDelegate {
    let prefs = Prefs.shared
    let feedback = Feedback()
    let memory = UserDictionary()
    private(set) var dictionary: WordDictionary?
    private(set) var nextWords: NextWords?
    private var loadedLanguages: [String] = []
    private var glide: GlideDecoder?

    let keyboardView = KeyboardView()
    let whisker = WhiskerBar()
    /// Panels and replacement bars go here (above the keyboard view's key area).
    let panelHost = UIView()
    let barHost = UIView()
    private var heightConstraint: NSLayoutConstraint?
    private var barHostHeight: NSLayoutConstraint?
    /// Height of the area above the keys: the Whisker bar, or a taller bar (search, translate).
    private(set) var topHeight: CGFloat = KeyboardViewController.barHeight
    private var keyboardLeading: NSLayoutConstraint?
    private var keyboardTrailing: NSLayoutConstraint?
    var rail: UIView?
    /// Frosted backdrop for glass coats (iPhone style).
    var glassView: UIVisualEffectView?
    static let barHeight: CGFloat = 48

    var coat = Coat.calico
    var breed = Breed.pawkeys

    // Field state.
    var layoutId = LayoutId.qwerty
    /// Something was typed on the symbols page since it opened (for returning to letters after a space).
    var typedOnSymbols = false
    private var baseLayout = LayoutId.qwerty
    private var variant = FieldVariant.text
    private var hunchesOn = true
    private var autoFixOn = true
    private var learningOn = true
    private var autoCapOn = true
    var shift = ShiftState.off
    private var manualShift = false
    private var lastShiftTap: CFTimeInterval = 0

    // Typing state.
    private struct Correction { let original: String; let corrected: String; let separator: String }
    private final class Commit { let options: [String]; var index: Int; let separator: String
        init(_ o: [String], _ i: Int, _ s: String) { options = o; index = i; separator = s } }
    private var lastCorrection: Correction?
    /// Where each letter of the current word was tapped (nil = typed another way).
    private var wordTaps: [CGPoint?] = []
    private var pendingTap: CGPoint?
    private var lastCommit: Commit?
    private var lastAutoSpace = false
    private var lastKeyWasSpace = false
    private var punctIndex = -1
    private var glideWord: String?
    /// A corrected word shown marked (underlined) in the field, as iOS "marked text".
    private var markedText: String?
    /// The grey completion offered for the word being typed; space accepts it.
    private var inlineCompletion: String?
    private var glideAlternatives: [String] = []
    private(set) var currentHunches: [Suggestion] = []
    private static let punctuation = [". ", ", ", "? ", "! ", ": ", "; "]

    // MARK: Lifecycle

    override func loadView() {
        let v = PawInputView(frame: .zero, inputViewStyle: .keyboard)
        v.allowsSelfSizing = true
        inputView = v
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        guard let root = inputView else { return }
        for v in [whisker, barHost, panelHost, keyboardView] {
            v.translatesAutoresizingMaskIntoConstraints = false
            root.addSubview(v)
        }
        whisker.delegate = self
        keyboardView.delegate = self
        keyboardView.topInset = Self.barHeight
        panelHost.isHidden = true
        barHost.isHidden = true

        keyboardLeading = keyboardView.leadingAnchor.constraint(equalTo: root.leadingAnchor)
        keyboardTrailing = keyboardView.trailingAnchor.constraint(equalTo: root.trailingAnchor)
        barHostHeight = barHost.heightAnchor.constraint(equalToConstant: Self.barHeight)
        let h = root.heightAnchor.constraint(equalToConstant: 300)
        h.priority = UILayoutPriority(999)
        heightConstraint = h
        NSLayoutConstraint.activate([
            h,
            whisker.topAnchor.constraint(equalTo: root.topAnchor),
            whisker.leadingAnchor.constraint(equalTo: root.leadingAnchor),
            whisker.trailingAnchor.constraint(equalTo: root.trailingAnchor),
            whisker.heightAnchor.constraint(equalToConstant: Self.barHeight),
            barHost.topAnchor.constraint(equalTo: root.topAnchor),
            barHost.leadingAnchor.constraint(equalTo: root.leadingAnchor),
            barHost.trailingAnchor.constraint(equalTo: root.trailingAnchor),
            barHostHeight!,
            keyboardView.topAnchor.constraint(equalTo: root.topAnchor),
            keyboardView.bottomAnchor.constraint(equalTo: root.bottomAnchor),
            keyboardLeading!, keyboardTrailing!,
            panelHost.topAnchor.constraint(equalTo: barHost.bottomAnchor),
            panelHost.leadingAnchor.constraint(equalTo: root.leadingAnchor),
            panelHost.trailingAnchor.constraint(equalTo: root.trailingAnchor),
            panelHost.bottomAnchor.constraint(equalTo: root.bottomAnchor),
        ])

        loadDictionary()
    }

    /// Loads the word lists for the chosen languages (merged for bilingual typing).
    func loadDictionary() {
        let langs = prefs.languages
        loadedLanguages = langs
        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            let texts = langs.compactMap { l in
                Bundle.main.url(forResource: "words_\(l)", withExtension: "txt").flatMap { try? String(contentsOf: $0, encoding: .utf8) }
            }
            guard !texts.isEmpty else { return }
            let d = WordDictionary(texts: texts)
            let g = GlideDecoder(dictionary: d)
            let n = Bundle.main.url(forResource: "next_en", withExtension: "txt")
                .flatMap { try? String(contentsOf: $0, encoding: .utf8) }.map { NextWords(text: $0) }
            DispatchQueue.main.async { self?.dictionary = d; self?.glide = g; self?.nextWords = n }
        }
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        feedback.hasFullAccess = hasFullAccess
        configureForField()
        applyLook()
        resetTyping()
        closePanel()
        setLayout(baseLayout)
        updateShift()
        updateHunches()
        checkForCopiedCode()
    }

    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        keyboardView.cancelGesture()
        memory.save()
    }

    override func traitCollectionDidChange(_ previous: UITraitCollection?) {
        super.traitCollectionDidChange(previous)
        applyLook()
    }

    override func textDidChange(_ textInput: UITextInput?) {
        super.textDidChange(textInput)
        // The cursor left the marked word: stop marking so new text can't replace it.
        if let m = markedText, !before.hasSuffix(m) { endMark() }
        // The app changed the text or moved the cursor: re-read the field.
        configureForField()
        if !manualShift { updateShift() }
        updateHunches()
    }

    // MARK: Look

    var isDark: Bool {
        if textDocumentProxy.keyboardAppearance == .dark { return true }
        return traitCollection.userInterfaceStyle == .dark
    }

    func applyLook() {
        breed = prefs.breed
        coat = Coat.resolve(prefs.coat, breed: breed, dark: isDark)
        inputView?.backgroundColor = coat.glass ? .clear : coat.background
        applyGlass()
        whisker.coat = coat
        whisker.tools = prefs.toolbar.compactMap { Tool(rawValue: $0) }.filter { $0.pinnable }
        keyboardView.coat = coat
        keyboardView.breed = breed
        keyboardView.showHints = prefs.hints
        keyboardView.keyOutlines = prefs.keyOutlines
        keyboardView.heightScale = CGFloat(prefs.height) / 100 * (view.bounds.width > view.bounds.height && view.bounds.height > 0 ? 0.8 : 1)
        keyboardView.gestures = prefs.gestures
        keyboardView.scoot = prefs.scoot
        keyboardView.trackpad = prefs.trackpad
        keyboardView.scratch = prefs.scratch
        keyboardView.keyPopup = prefs.keyPopup
        keyboardView.tapEffect = prefs.tapEffect
        keyboardView.languageLabel = Prefs.languageLabel(prefs.languages)
        if prefs.languages != loadedLanguages && !loadedLanguages.isEmpty { loadDictionary() }
        keyboardView.runningCat = prefs.runningCat
        keyboardView.invisible = prefs.viewMode == "invisible"
        // Minimal and Invisible hide the toolbar for the most screen space.
        let bare = prefs.viewMode != "full"
        whisker.isHidden = bare
        if barHost.isHidden {
            topHeight = bare ? 0 : Self.barHeight
            barHostHeight?.constant = topHeight
            keyboardView.topInset = topHeight
        }
        applySinglePaw()
        setLayout(layoutId)
    }

    /// iPhone style on iOS 26 uses Liquid Glass behind the keys; older iOS gets the
    /// frosted keyboard material.
    private func applyGlass() {
        guard coat.glass, let root = inputView else {
            glassView?.removeFromSuperview()
            glassView = nil
            return
        }
        if glassView == nil {
            let v = UIVisualEffectView(effect: Self.glassEffect(dark: coat.isDark))
            v.translatesAutoresizingMaskIntoConstraints = false
            v.isUserInteractionEnabled = false
            root.insertSubview(v, at: 0)
            NSLayoutConstraint.activate([
                v.topAnchor.constraint(equalTo: root.topAnchor), v.bottomAnchor.constraint(equalTo: root.bottomAnchor),
                v.leadingAnchor.constraint(equalTo: root.leadingAnchor), v.trailingAnchor.constraint(equalTo: root.trailingAnchor),
            ])
            glassView = v
        } else {
            glassView?.effect = Self.glassEffect(dark: coat.isDark)
        }
        glassView?.overrideUserInterfaceStyle = coat.isDark ? .dark : .light
    }

    static func glassEffect(dark: Bool) -> UIVisualEffect {
        #if compiler(>=6.2)
        if #available(iOS 26.0, *) { return UIGlassEffect(style: .regular) }
        #endif
        return UIBlurEffect(style: .systemThinMaterial)
    }

    private func applySinglePaw() {
        rail?.removeFromSuperview()
        rail = nil
        let side = prefs.singlePaw
        let width = view.bounds.width > 0 ? view.bounds.width : UIScreen.main.bounds.width
        let inset = side == "off" ? 0 : width * 0.18
        keyboardLeading?.constant = side == "left" || side == "off" ? 0 : inset
        keyboardTrailing?.constant = side == "right" || side == "off" ? 0 : -inset
        if side != "off", let root = inputView {
            let r = SinglePawRail(coat: coat, side: side) { [weak self] action in
                guard let self = self else { return }
                if action == "full" { self.prefs.singlePaw = "off" } else { self.prefs.singlePaw = side == "left" ? "right" : "left" }
                self.applyLook()
            }
            r.translatesAutoresizingMaskIntoConstraints = false
            root.insertSubview(r, belowSubview: keyboardView)
            NSLayoutConstraint.activate([
                r.topAnchor.constraint(equalTo: whisker.bottomAnchor),
                r.bottomAnchor.constraint(equalTo: root.bottomAnchor),
                r.widthAnchor.constraint(equalToConstant: inset),
                side == "left" ? r.trailingAnchor.constraint(equalTo: root.trailingAnchor) : r.leadingAnchor.constraint(equalTo: root.leadingAnchor),
            ])
            rail = r
        }
    }

    func setLayout(_ id: LayoutId) {
        layoutId = id
        typedOnSymbols = false
        let minimal = prefs.viewMode != "full" && id != .numpad && id != .phone
        keyboardView.slimLastRow = minimal
        KeyProximity.setRows(Layouts.letters(for: prefs.keyLayout))
        keyboardView.layout = Layouts.build(id, numberRow: prefs.numberRow, variant: variant, breed: breed, globe: needsInputModeSwitchKey,
                                            minimal: minimal, letters: prefs.keyLayout)
        keyboardView.shift = id == .qwerty ? shift : .off
        heightConstraint?.constant = topHeight + keyboardView.keysHeight
    }

    // MARK: Field

    private func configureForField() {
        let p = textDocumentProxy
        switch p.keyboardType ?? .default {
        case .numberPad, .decimalPad, .asciiCapableNumberPad: baseLayout = .numpad
        case .phonePad, .namePhonePad: baseLayout = .phone
        default: baseLayout = .qwerty
        }
        switch p.keyboardType ?? .default {
        case .emailAddress: variant = .email
        case .URL, .webSearch: variant = .url
        default: variant = .text
        }
        hunchesOn = prefs.hunches && baseLayout == .qwerty
        autoFixOn = hunchesOn && prefs.autoFix && variant == .text && p.autocorrectionType != .no
        learningOn = prefs.memory
        autoCapOn = prefs.autoCaps && variant == .text && p.autocapitalizationType != UITextAutocapitalizationType.none
        let action = p.returnKeyType ?? .default
        keyboardView.enterIsAction = ![.default, .continue].contains(action)
        keyboardView.enterLabel = {
            switch action {
            case .go: return "go"; case .google, .search, .yahoo: return "search"; case .send: return "send"
            case .next: return "next"; case .done: return "done"; case .join: return "join"; case .route: return "route"
            default: return "return"
            }
        }()
        keyboardView.enterSymbol = {
            switch action {
            case .go, .next: return "arrow.right"
            case .google, .search, .yahoo: return "magnifyingglass"
            case .send: return "paperplane"
            case .done: return "checkmark"
            default: return "return"
            }
        }()
    }

    private func resetTyping() {
        lastCorrection = nil; lastCommit = nil; lastAutoSpace = false; lastKeyWasSpace = false
        punctIndex = -1; glideWord = nil; glideAlternatives = []; currentHunches = []
        shift = .off; manualShift = false
    }

    // MARK: Text helpers

    var before: String { textDocumentProxy.documentContextBeforeInput ?? "" }
    var after: String { textDocumentProxy.documentContextAfterInput ?? "" }

    static func isWordChar(_ c: Character) -> Bool { c.isLetter || c.isNumber || c == "'" || c == "’" }

    /// The word right before the cursor (what's being typed).
    var currentWord: String {
        if let f = after.first, Self.isWordChar(f) { return "" }
        return String(before.reversed().prefix { Self.isWordChar($0) }.reversed())
    }

    func insert(_ s: String) { endMark(); textDocumentProxy.insertText(s) }
    func deleteBack(_ n: Int) { endMark(); for _ in 0..<max(0, n) { textDocumentProxy.deleteBackward() } }

    /// Ends the mark on a corrected word. Marked text is replaced by the next insert,
    /// so every edit ends it first.
    func endMark() {
        guard markedText != nil else { return }
        markedText = nil
        textDocumentProxy.unmarkText()
    }

    /// Smart quotes for this field ("“ ” ‘ ’" by what comes before).
    private func smartQuote(_ text: String) -> String {
        guard text == "\"" || text == "'", prefs.smartQuotes, variant == .text,
              textDocumentProxy.smartQuotesType != .no, textDocumentProxy.isSecureTextEntry != true else { return text }
        let prev = before.last
        let opening = prev == nil || prev!.isWhitespace || "([{“‘\"'-—/".contains(prev!)
        return text == "\"" ? (opening ? "“" : "”") : (opening ? "‘" : "’")
    }

    private var smartDashes: Bool {
        prefs.smartQuotes && variant == .text && textDocumentProxy.smartDashesType != .no && textDocumentProxy.isSecureTextEntry != true
    }

    /// The word before `previous` at the cursor ("how are |" → "how"), for two-word predictions.
    private func wordBefore(_ previous: String) -> String? {
        var b = String(before.reversed().drop { $0 == " " }.reversed())
        guard b.hasSuffix(previous) else { return nil }
        b = String(b.dropLast(previous.count).reversed().drop { $0 == " " }.reversed())
        let w = String(b.reversed().prefix { Self.isWordChar($0) }.reversed())
        return w.contains { $0.isLetter } ? w : nil
    }

    private func previousWord(skipCurrent: Bool) -> String? {
        var b = before
        if skipCurrent { b = String(b.dropLast(currentWord.count)) }
        b = String(b.reversed().drop { $0 == " " }.reversed())
        let w = String(b.reversed().prefix { Self.isWordChar($0) }.reversed())
        return w.contains { $0.isLetter } ? w : nil
    }

    /// Tap positions for the current word, when every letter was tapped on the letter layout.
    private func touches(for word: String) -> Touches? {
        guard layoutId == .qwerty, wordTaps.count == word.count, wordTaps.allSatisfy({ $0 != nil }) else { return nil }
        return Touches(points: wordTaps.compactMap { $0 }, centers: keyboardView.letterCenters(), keyWidth: keyboardView.unitWidth)
    }

    func isBlocked(_ w: String) -> Bool { memory.isBlocked(w) || (prefs.cleanHunches && Offensive.contains(w)) }

    private func learn(_ previous: String?, _ word: String, boost: Int = 1) {
        guard learningOn, !word.isEmpty else { return }
        if dictionary?.contains(word) != true && word.contains(where: { $0.isLetter }) { memory.learnWord(word, boost: boost) }
        if let p = previous { memory.learnBigram(p, word) }
    }

    // MARK: KeyboardViewDelegate

    func keyDown(_ key: Key) { feedback.key(key.code) }

    func keyTapped(_ key: Key) {
        pendingTap = keyboardView.lastTap
        if handleKeyInMode(key) { return }
        let wasSpace = lastKeyWasSpace
        if key.code != Code.space && key.code != Code.shift { lastKeyWasSpace = false }
        switch key.code {
        case Code.shift: handleShift()
        case Code.delete: handleDelete()
        case Code.enter: handleEnter()
        case Code.space: handleSpace(wasSpace)
        case Code.symbols: setLayout(.symbols)
        case Code.symbolsMore: setLayout(.symbolsMore)
        case Code.alpha: setLayout(.qwerty); updateShift()
        case Code.emoji: openTool(.emoji)
        case Code.globe: advanceToNextInputMode()
        default: handleText(key.text)
        }
    }

    func popupChosen(_ key: Key, text: String) {
        pendingTap = nil
        if key.code == 44 && text == "☺" { openTool(.emoji) } else { handleText(text) }
    }

    /// Typing goes into the Translate or search bar instead of the app while one is open.
    var textSink: ((String) -> Void)?
    var deleteSink: (() -> Void)?
    var enterSink: (() -> Void)?

    private func handleKeyInMode(_ key: Key) -> Bool {
        guard textSink != nil else { return false }
        switch key.code {
        case Code.delete: deleteSink?()
        case Code.enter: enterSink?()
        case Code.space: textSink?(" ")
        case Code.shift: handleShift()
        case Code.symbols: setLayout(.symbols)
        case Code.symbolsMore: setLayout(.symbolsMore)
        case Code.alpha: setLayout(.qwerty)
        case Code.globe: advanceToNextInputMode()
        case Code.emoji: break
        default:
            var t = key.text
            if shift != .off && t.count == 1 && t.first!.isLetter { t = t.uppercased() }
            textSink?(t)
            if shift == .on { shift = .off; keyboardView.shift = shift }
        }
        return true
    }

    private func handleText(_ raw: String) {
        punctIndex = -1
        if layoutId == .symbols || layoutId == .symbolsMore { typedOnSymbols = true }
        var text = smartQuote(raw)
        if layoutId == .qwerty && shift != .off && text.count == 1 && text.first!.isLetter { text = text.uppercased() }
        if text == "-" && smartDashes && currentWord.isEmpty && before.hasSuffix("-") {
            // Two hyphens make an em dash.
            deleteBack(1)
            insert("—")
            lastAutoSpace = false; lastCorrection = nil; lastCommit = nil
            updateHunches()
            return
        }
        // An apostrophe inside a word stays part of it ("it’s").
        let isWordChar = text.count == 1 && Self.isWordChar(text.first!) && !(text == "‘" || ((text == "'" || text == "’") && currentWord.isEmpty))
        let isPunct = text.count == 1 && ".,!?;:".contains(text)
        let word = currentWord

        if isWordChar {
            if word.isEmpty { lastCommit = nil; wordTaps = [] }
            wordTaps.append(pendingTap)
            insert(text)
            lastCorrection = nil
            lastAutoSpace = false
            glideWord = nil
            glideAlternatives = []
        } else if !word.isEmpty && text.count == 1 && ".,!?;:)\"”".contains(text) {
            // Punctuation ends the word and may trigger Auto-fix.
            commitWord(word, separator: text)
            lastAutoSpace = false
        } else if isPunct && prefs.smartSpacing && lastAutoSpace && before.hasSuffix(" ") {
            // "word |" + "." -> "word. |"
            deleteBack(1)
            insert(text + " ")
            lastCorrection = nil
            lastCommit = nil
            lastAutoSpace = true
        } else {
            insert(text)
            lastAutoSpace = false
            lastCorrection = nil
            lastCommit = nil
        }
        manualShift = false
        if shift == .on { shift = .off }
        updateShift()
        updateHunches()
    }

    /// Ends [word] with [separator], applying Auto-fix if it's a typo.
    private func commitWord(_ word: String, separator: String, acceptInline: Bool = false) {
        var final = word
        let inline = inlineCompletion
        if acceptInline, let i = inline {
            final = i
        } else if autoFixOn && glideWord == nil, let fix = dictionary?.autocorrect(word, extra: memory.learned, blocked: isBlocked, touches: touches(for: word)) {
            final = fix
        }
        if prefs.smartQuotes && variant == .text && textDocumentProxy.smartQuotesType != .no { final = final.replacingOccurrences(of: "'", with: "’") }
        inlineCompletion = nil
        let prev = previousWord(skipCurrent: true)
        if final != word && final.lowercased() != inline?.lowercased() && prefs.markCorrections && textDocumentProxy.isSecureTextEntry != true {
            // Show the fixed word marked (underlined) until the next key, like iPhone.
            deleteBack(word.count)
            let m = final + separator
            textDocumentProxy.setMarkedText(m, selectedRange: NSRange(location: (m as NSString).length, length: 0))
            markedText = m
        } else {
            if final != word {
                deleteBack(word.count)
                insert(final)
            }
            insert(separator)
        }
        lastCorrection = final != word ? Correction(original: word, corrected: final, separator: separator) : nil
        var options = [final]
        for h in currentHunches where !h.isShortcut && !options.contains(h.word) { options.append(h.word) }
        for g in glideAlternatives where !options.contains(g) { options.append(g) }
        if !options.contains(word) { options.append(word) }
        lastCommit = options.count > 1 ? Commit(options, 0, separator) : nil
        learn(prev, final)
        glideWord = nil
        glideAlternatives = []
    }

    private func handleSpace(_ wasSpace: Bool) {
        punctIndex = -1
        let word = currentWord
        if !word.isEmpty {
            commitWord(word, separator: " ", acceptInline: true)
        } else {
            let b = before
            if prefs.doubleSpace && wasSpace && variant == .text && b.count >= 2 && b.hasSuffix(" "),
               let c = b.dropLast().last, c.isLetter || c.isNumber || ")\"'".contains(c) {
                deleteBack(1)
                insert(". ")
                lastCorrection = nil
                lastCommit = nil
            } else {
                insert(" ")
            }
        }
        lastAutoSpace = false
        lastKeyWasSpace = true
        manualShift = false
        // Back to the letters after a symbol and a space ("Hi :) |").
        if typedOnSymbols && prefs.autoReturn && variant == .text && (layoutId == .symbols || layoutId == .symbolsMore) {
            setLayout(.qwerty)
        }
        updateShift()
        updateHunches()
    }

    private func handleDelete() {
        punctIndex = -1
        lastAutoSpace = false
        let b = before
        if let c = lastCorrection {
            lastCorrection = nil
            // Backspace straight after Auto-fix brings back what you typed.
            if b.hasSuffix(c.corrected + c.separator) {
                deleteBack(c.corrected.count + c.separator.count)
                insert(c.original)
                if learningOn { memory.learnWord(c.original, boost: 2) }
                lastCommit = nil
                updateHunches()
                return
            }
        }
        if let g = glideWord, b.hasSuffix(g) {
            // Backspace right after Prowl removes the whole word.
            deleteBack(g.count)
            glideWord = nil
            glideAlternatives = []
        } else {
            deleteBack(1)
            if !wordTaps.isEmpty { wordTaps.removeLast() }
        }
        lastCommit = nil
        updateShift()
        updateHunches()
    }

    private func handleEnter() {
        lastAutoSpace = false; lastCorrection = nil; lastCommit = nil; punctIndex = -1
        glideWord = nil
        insert("\n")
        updateShift()
        updateHunches()
    }

    private func handleShift() {
        let now = CACurrentMediaTime()
        switch shift {
        case .off: shift = .on
        case .on: shift = now - lastShiftTap < 0.35 ? .locked : .off
        case .locked: shift = .off
        }
        lastShiftTap = now
        manualShift = true
        keyboardView.shift = shift
    }

    func updateShift() {
        guard layoutId == .qwerty else { return }
        if shift == .locked { keyboardView.shift = shift; return }
        if manualShift && shift == .on { return }
        var caps = false
        if autoCapOn && currentWord.isEmpty {
            let b = before
            switch textDocumentProxy.autocapitalizationType ?? .sentences {
            case .allCharacters: caps = true
            case .words: caps = b.isEmpty || b.last!.isWhitespace
            default:
                let trimmed = b.reversed().drop { $0 == " " }
                caps = b.isEmpty || trimmed.isEmpty || b.hasSuffix("\n") || (b.hasSuffix(" ") && ".!?".contains(trimmed.first!))
                // An opening quote or bracket at the start of a sentence: “Hi
                if !caps, let l = b.last, "“‘\"(".contains(l) {
                    let rest = b.dropLast().reversed().drop { " “‘\"(".contains($0) }
                    caps = rest.isEmpty || ".!?\n".contains(rest.first!)
                }
            }
        }
        shift = caps ? .on : .off
        keyboardView.shift = shift
    }

    private func applyShift(_ w: String) -> String {
        switch shift {
        case .locked: return w.uppercased()
        case .on: return w.prefix(1).uppercased() + w.dropFirst()
        case .off: return w
        }
    }

    func flicked(_ flick: Flick) {
        feedback.tick()
        manualShift = false
        switch flick {
        case .right:
            let word = currentWord
            let b = before
            if !word.isEmpty {
                commitWord(word, separator: " ")
                punctIndex = -1
            } else if lastAutoSpace && punctIndex < 0 && b.hasSuffix(" "), let c = b.dropLast().last, c.isLetter || c.isNumber {
                deleteBack(1)
                insert(Self.punctuation[0])
                punctIndex = 0
                lastCommit = nil
                lastCorrection = nil
            } else {
                insert(" ")
                punctIndex = -1
            }
            lastAutoSpace = true
        case .left: deleteWordBackward()
        case .down: cycle(1)
        case .up: cycle(-1)
        }
        updateShift()
        updateHunches()
    }

    private func cycle(_ dir: Int) {
        if punctIndex >= 0 {
            let cur = Self.punctuation[punctIndex]
            if before.hasSuffix(cur) {
                let n = (punctIndex + dir + Self.punctuation.count) % Self.punctuation.count
                deleteBack(cur.count)
                insert(Self.punctuation[n])
                punctIndex = n
            }
            return
        }
        let word = currentWord
        if !word.isEmpty {
            commitWord(word, separator: " ")
            lastAutoSpace = true
        }
        if let c = lastCommit {
            let cur = c.options[c.index] + c.separator
            if before.hasSuffix(cur) {
                let n = (c.index + dir + c.options.count) % c.options.count
                deleteBack(cur.count)
                insert(c.options[n] + c.separator)
                c.index = n
                lastCorrection = nil
                return
            }
        }
        if dir < 0 { handleShift() }
    }

    private func deleteWordBackward() {
        lastCorrection = nil; lastCommit = nil; punctIndex = -1; lastAutoSpace = false
        let b = Array(before)
        guard !b.isEmpty else { return }
        var i = b.count
        while i > 0 && b[i - 1].isWhitespace { i -= 1 }
        if i > 0 && Self.isWordChar(b[i - 1]) {
            while i > 0 && Self.isWordChar(b[i - 1]) { i -= 1 }
        } else if i > 0 {
            i -= 1
        }
        deleteBack(b.count - i)
    }

    func spaceCursor(_ steps: Int) {
        endMark()
        lastCorrection = nil; lastCommit = nil; lastAutoSpace = false; glideWord = nil
        for _ in 0..<abs(steps) {
            // Move by one whole character (emoji included), measured in UTF-16 units.
            let ch = steps > 0 ? after.first : before.last
            guard let c = ch else { break }
            textDocumentProxy.adjustTextPosition(byCharacterOffset: (steps > 0 ? 1 : -1) * c.utf16.count)
        }
        feedback.tick()
    }

    func twoFingerSwipe(down: Bool) {
        feedback.tick()
        let modes = ["full", "minimal", "invisible"]
        let i = modes.firstIndex(of: prefs.viewMode) ?? 0
        let next = modes[max(0, min(modes.count - 1, down ? i + 1 : i - 1))]
        guard next != prefs.viewMode else { return }
        prefs.viewMode = next
        applyLook()
    }

    func trackpadStarted() {
        feedback.tick()
        endMark()
        lastCorrection = nil; lastCommit = nil; lastAutoSpace = false; glideWord = nil
    }

    func trackpadMoved(dx: Int, dy: Int) {
        if dx != 0 { spaceCursor(dx) }
        // Up and down: iPhone keyboards can only move along the text, so go to the same
        // column on the line above or below (lines end at returns).
        for _ in 0..<abs(dy) {
            let b = before, a = after
            let col = b.reversed().prefix { $0 != "\n" }.count
            if dy < 0 {
                guard let nl = b.lastIndex(of: "\n") else { break }
                let prevLine = b[..<nl].reversed().prefix { $0 != "\n" }.count
                let back = col + 1 + max(0, prevLine - min(col, prevLine))
                textDocumentProxy.adjustTextPosition(byCharacterOffset: -String(b.suffix(back)).utf16.count)
            } else {
                guard let nl = a.firstIndex(of: "\n") else { break }
                let rest = a[a.index(after: nl)...]
                let nextLine = rest.prefix { $0 != "\n" }.count
                let fwd = a.distance(from: a.startIndex, to: nl) + 1 + min(col, nextLine)
                textDocumentProxy.adjustTextPosition(byCharacterOffset: String(a.prefix(fwd)).utf16.count)
            }
            feedback.tick()
        }
    }

    func spaceLongPressed() {
        feedback.tick()
        advanceToNextInputMode()
    }

    func deleteSwipe(words: Int) {
        // iPhone keyboards can't select text, so Scratch shows how much will go.
        whisker.message = words == 0 ? nil : (words == 1 ? "Erase 1 word" : "Erase \(words) words")
        if words > 0 { feedback.tick() }
    }

    func deleteSwipeEnded(words: Int) {
        whisker.message = nil
        guard words > 0 else { return }
        let b = Array(before)
        var i = b.count
        for _ in 0..<words {
            while i > 0 && b[i - 1].isWhitespace { i -= 1 }
            while i > 0 && !b[i - 1].isWhitespace { i -= 1 }
        }
        deleteBack(b.count - i)
        lastCorrection = nil; lastCommit = nil
        updateShift()
        updateHunches()
    }

    func glided(_ points: [CGPoint]) {
        guard let g = glide else { return }
        let words = g.decode(points, centers: keyboardView.letterCenters(), keyWidth: keyboardView.unitWidth, extra: memory.learned)
            .filter { !isBlocked($0) }
        guard !words.isEmpty else { return }
        if let sink = textSink {
            sink(applyShift(words[0]))
            return
        }
        let word = currentWord
        if !word.isEmpty {
            commitWord(word, separator: " ")
        } else if let c = before.last, !c.isWhitespace, !"([{\"'¿¡/@#".contains(c) {
            insert(" ")
        }
        let cased = words.map(applyShift)
        insert(cased[0])
        glideWord = cased[0]
        glideAlternatives = cased
        lastAutoSpace = false; lastCorrection = nil; lastCommit = nil; punctIndex = -1
        manualShift = false
        if shift == .on { shift = .off }
        updateShift()
        updateHunches()
    }

    // MARK: Hunches

    func updateHunches() {
        inlineCompletion = nil
        guard whisker.superview != nil else { return }
        if activePanel == nil && textSink == nil && prefs.calculator && textDocumentProxy.isSecureTextEntry != true, let calc = Calculator.find(String(before.suffix(64))) {
            currentHunches = [Suggestion(word: calc.value, isCalculation: true)]
            whisker.show(hunches: currentHunches, autoIndex: -1)
            return
        }
        if activePanel != nil || textSink != nil || !hunchesOn || layoutId != .qwerty && currentWord.isEmpty {
            currentHunches = []
            whisker.showTools()
            return
        }
        if let g = glideWord, before.hasSuffix(g), !glideAlternatives.isEmpty {
            currentHunches = glideAlternatives.prefix(3).map { Suggestion(word: $0) }
            whisker.show(hunches: currentHunches, autoIndex: -1)
            return
        }
        let typed = currentWord
        if !typed.isEmpty {
            var list: [Suggestion] = []
            if let t = prefs.tricks[typed.lowercased()] { list.append(Suggestion(word: t, isShortcut: true)) }
            var correction: String?
            if let d = dictionary {
                let t = touches(for: typed)
                let found = d.suggest(typed, limit: 3, extra: memory.learned, blocked: isBlocked, touches: t)
                correction = autoFixOn ? d.autocorrect(typed, extra: memory.learned, blocked: isBlocked, touches: t) : nil
                if let c = correction {
                    list.append(Suggestion(word: c, isCorrection: true))
                    list.append(Suggestion(word: typed))
                    list += found.filter { $0.word.lowercased() != c.lowercased() && $0.word.lowercased() != typed.lowercased() }
                } else {
                    if prefs.finishWord, typed.count >= 2, !d.contains(typed), let top = found.first, !top.isCorrection,
                       top.word.count > typed.count, top.word.lowercased().hasPrefix(typed.lowercased()) {
                        // "hel" → "hel" + grey "lo"; space accepts it.
                        let inline = typed + top.word.dropFirst(typed.count)
                        inlineCompletion = inline
                        list.append(Suggestion(word: inline, isInline: true))
                    }
                    list += found
                    if !list.contains(where: { $0.word.lowercased() == typed.lowercased() }) { list.insert(Suggestion(word: typed), at: min(1, list.count)) }
                }
            } else {
                list.append(Suggestion(word: typed))
            }
            var seen = Set<String>()
            currentHunches = Array(list.filter { seen.insert($0.word.lowercased()).inserted }.prefix(3))
            let auto = correction.flatMap { c in currentHunches.firstIndex { $0.word == c } } ?? (inlineCompletion != nil ? 0 : -1)
            whisker.show(hunches: currentHunches, autoIndex: auto, typedLength: typed.count)
            return
        }
        // Right after Autocorrect changed a word, offer what you typed so a tap undoes it.
        var revert: [Suggestion] = []
        if prefs.markCorrections, let c = lastCorrection, before.hasSuffix(c.corrected + c.separator) {
            revert = [Suggestion(word: c.original, isRevert: true)]
        }
        var next: [String] = []
        if prefs.nextWord, let prev = previousWord(skipCurrent: false), before.hasSuffix(" ") {
            let learned = learningOn ? memory.predictNext(prev) : []
            let builtIn = prefs.languages.contains("en") ? (nextWords?.predict(prev, before: wordBefore(prev)) ?? []).filter { !isBlocked($0) } : []
            next = NextWords.merge(learned, builtIn)
        }
        if !next.isEmpty || !revert.isEmpty {
            currentHunches = Array((revert + next.map { Suggestion(word: applyShift($0)) }).prefix(3))
            whisker.show(hunches: currentHunches, autoIndex: -1)
            return
        }
        currentHunches = []
        whisker.showTools()
    }

    func hunchPicked(_ index: Int, _ s: Suggestion) {
        feedback.tick()
        if s.isCalculation {
            // Keep the sum as typed and add the answer: "12*3" → "12*3 = 36", "12*3=" → "12*3=36".
            let b = before
            insert(b.hasSuffix("=") ? s.word : (b.hasSuffix(" ") ? "= \(s.word)" : " = \(s.word)"))
            lastCommit = nil
            lastCorrection = nil
            updateHunches()
            return
        }
        if s.isRevert { revertCorrection(); return }
        let prev = previousWord(skipCurrent: true)
        if let g = glideWord, before.hasSuffix(g) {
            deleteBack(g.count)
            insert(s.word + " ")
            glideWord = nil
            glideAlternatives = []
        } else {
            let word = currentWord
            if word.isEmpty {
                if let c = before.last, !c.isWhitespace { insert(" ") }
            } else {
                deleteBack(word.count)
            }
            insert(s.word + " ")
        }
        if !s.isShortcut {
            var options = [s.word]
            for h in currentHunches where !h.isShortcut && !options.contains(h.word) { options.append(h.word) }
            lastCommit = Commit(options, 0, " ")
            learn(prev, s.word, boost: 2)
        } else {
            lastCommit = nil
        }
        lastCorrection = nil
        lastAutoSpace = true
        punctIndex = -1
        manualShift = false
        updateShift()
        updateHunches()
    }

    /// Puts back what you typed before Autocorrect changed it ("the " → "teh ").
    private func revertCorrection() {
        guard let c = lastCorrection else { return }
        lastCorrection = nil
        if before.hasSuffix(c.corrected + c.separator) {
            deleteBack(c.corrected.count + c.separator.count)
            insert(c.original + c.separator)
            if learningOn { memory.learnWord(c.original, boost: 2) }
        }
        lastCommit = nil
        updateShift()
        updateHunches()
    }

    func hunchLongPressed(_ s: Suggestion) {
        guard !s.isShortcut else { return }
        memory.block(s.word)
        toast("“\(s.word)” removed from suggestions")
        updateHunches()
    }

    // MARK: Tools and panels (see KeyboardViewController+Panels.swift)

    var activePanel: Tool?
    var panelView: UIView?

    // Translate state (used in KeyboardViewController+Extras.swift).
    let translateEngine = TranslateEngine()
    var translateBar: TranslateBar?
    var translateText = ""
    var translated = ""
    var translateStatus: String?
    var translateWork: DispatchWorkItem?

    func showBar(_ bar: UIView?, height: CGFloat = KeyboardViewController.barHeight) {
        barHost.subviews.forEach { $0.removeFromSuperview() }
        topHeight = bar == nil ? (prefs.viewMode == "full" ? Self.barHeight : 0) : height
        barHostHeight?.constant = topHeight
        keyboardView.topInset = topHeight
        heightConstraint?.constant = topHeight + keyboardView.keysHeight
        if let b = bar {
            b.translatesAutoresizingMaskIntoConstraints = false
            barHost.addSubview(b)
            NSLayoutConstraint.activate([
                b.topAnchor.constraint(equalTo: barHost.topAnchor), b.bottomAnchor.constraint(equalTo: barHost.bottomAnchor),
                b.leadingAnchor.constraint(equalTo: barHost.leadingAnchor), b.trailingAnchor.constraint(equalTo: barHost.trailingAnchor),
            ])
        }
        barHost.isHidden = bar == nil
    }

    func showPanel(_ v: UIView?, tool: Tool?) {
        panelView?.removeFromSuperview()
        panelView = v
        activePanel = tool
        whisker.activeTool = tool
        if let v = v {
            v.translatesAutoresizingMaskIntoConstraints = false
            panelHost.addSubview(v)
            NSLayoutConstraint.activate([
                v.topAnchor.constraint(equalTo: panelHost.topAnchor), v.bottomAnchor.constraint(equalTo: panelHost.bottomAnchor),
                v.leadingAnchor.constraint(equalTo: panelHost.leadingAnchor), v.trailingAnchor.constraint(equalTo: panelHost.trailingAnchor),
            ])
            keyboardView.cancelGesture()
        }
        panelHost.isHidden = v == nil
        keyboardView.isHidden = v != nil
        updateHunches()
    }

    func closePanel() {
        showPanel(nil, tool: nil)
        updateShift()
    }

    // MARK: Toast

    func toast(_ text: String) {
        whisker.message = text
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.8) { [weak self] in
            if self?.whisker.message == text { self?.whisker.message = nil }
        }
    }
}
