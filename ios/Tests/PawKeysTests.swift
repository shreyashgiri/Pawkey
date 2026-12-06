import UIKit
import XCTest

/// Engine checks (same expectations as the Android EngineTest) and screenshots of
/// the real keyboard views, written to $SCREENSHOT_DIR (or the temp folder).
final class PawKeysTests: XCTestCase {
    static var dict: WordDictionary = {
        let url = Bundle(for: PawKeysTests.self).url(forResource: "words_en", withExtension: "txt")!
        return WordDictionary(text: try! String(contentsOf: url, encoding: .utf8))
    }()

    func testAutoFix() {
        let d = Self.dict
        XCTAssertEqual(d.autocorrect("teh"), "the")
        XCTAssertEqual(d.autocorrect("dont"), "don't")
        XCTAssertEqual(d.autocorrect("Im"), "I'm")
        XCTAssertEqual(d.autocorrect("i"), "I")
        XCTAssertEqual(d.autocorrect("keyboarf"), "keyboard")
        XCTAssertNil(d.autocorrect("cat"))
        XCTAssertNil(d.autocorrect("its"))
        XCTAssertNil(d.autocorrect("NASA"))
    }

    func testSpatialAndMissingSpaces() {
        var centers: [UInt8: CGPoint] = [:]
        for (i, c) in "qwertyuiop".utf8.enumerated() { centers[c] = CGPoint(x: 50 + i * 100, y: 50) }
        for (i, c) in "asdfghjkl".utf8.enumerated() { centers[c] = CGPoint(x: 100 + i * 100, y: 150) }
        for (i, c) in "zxcvbnm".utf8.enumerated() { centers[c] = CGPoint(x: 200 + i * 100, y: 250) }
        let taps = [CGPoint(x: 450, y: 150), centers[UInt8(ascii: "o")]!, centers[UInt8(ascii: "t")]!]
        XCTAssertEqual(Self.dict.autocorrect("fot"), "for")
        XCTAssertEqual(Self.dict.autocorrect("fot", touches: Touches(points: taps, centers: centers, keyWidth: 100)), "got")
        XCTAssertEqual(Self.dict.autocorrect("thecat"), "the cat")
        XCTAssertEqual(Self.dict.autocorrect("thebcat"), "the cat")
    }

    func testCompletions() {
        let s = Self.dict.suggest("hel").map { $0.word }
        XCTAssertTrue(s.contains("hello") || s.contains("help"), "\(s)")
    }

    func testProwlDecoding() {
        var centers: [UInt8: CGPoint] = [:]
        for (i, c) in "qwertyuiop".utf8.enumerated() { centers[c] = CGPoint(x: 50 + i * 100, y: 50) }
        for (i, c) in "asdfghjkl".utf8.enumerated() { centers[c] = CGPoint(x: 100 + i * 100, y: 150) }
        for (i, c) in "zxcvbnm".utf8.enumerated() { centers[c] = CGPoint(x: 200 + i * 100, y: 250) }
        let g = GlideDecoder(dictionary: Self.dict)
        for word in ["hello", "cat", "keyboard", "with", "about"] {
            let pts = word.utf8.map { centers[$0]! }
            var trace: [CGPoint] = []
            for i in 0..<(pts.count - 1) {
                for s in 0..<8 {
                    let t = CGFloat(s) / 8
                    trace.append(CGPoint(x: pts[i].x + (pts[i + 1].x - pts[i].x) * t + CGFloat(s % 3 - 1) * 6,
                                         y: pts[i].y + (pts[i + 1].y - pts[i].y) * t + CGFloat(s % 2) * 8))
                }
            }
            trace.append(pts.last!)
            let result = g.decode(trace, centers: centers, keyWidth: 100)
            XCTAssertTrue(result.prefix(2).contains(word), "\(word) -> \(result)")
        }
    }

    func testOneTimeCodes() {
        XCTAssertEqual(OtpDetector.find("Your OTP is 482910. Do not share it."), "482910")
        XCTAssertEqual(OtpDetector.find("G-123456 is your Google verification code."), "123456")
        XCTAssertEqual(OtpDetector.find("Use 7391 as your one time password for txn of Rs 2,500."), "7391")
        XCTAssertNil(OtpDetector.find("Rs 5000 debited from A/c XX1234 on 12-03-2026."))
        XCTAssertEqual(OtpDetector.bare("482 910"), "482910")
        XCTAssertEqual(OtpDetector.bare("G-482910"), "482910")
        XCTAssertNil(OtpDetector.bare("hello"))
    }

    func testMinimalBottomRow() {
        let full = Layouts.build(.qwerty, numberRow: false, variant: .text, breed: .samsung, globe: false)
        let slim = Layouts.build(.qwerty, numberRow: false, variant: .text, breed: .samsung, globe: false, minimal: true)
        XCTAssertEqual(slim.rows.last?.map { $0.code }, [Code.symbols, Code.space, Code.enter])
        XCTAssertEqual(full.rows.count, slim.rows.count)
        XCTAssertGreaterThan(full.rows.last!.count, 3)
    }

    func testLetterLayouts() {
        for (name, _) in Layouts.layoutNames {
            let l = Layouts.build(.qwerty, numberRow: false, variant: .text, breed: .samsung, globe: false, letters: name)
            XCTAssertEqual(l.rows[0].map { $0.label }.joined(), Layouts.letters(for: name)[0], name)
            XCTAssertEqual(l.rows[2].first?.code, Code.shift)
        }
        KeyProximity.setRows(Layouts.letters(for: "azerty"))
        XCTAssertTrue(KeyProximity.adjacent(UInt8(ascii: "a"), UInt8(ascii: "z")))
        KeyProximity.setRows(Layouts.letters(for: "qwerty"))
        XCTAssertFalse(KeyProximity.adjacent(UInt8(ascii: "a"), UInt8(ascii: "e")))
    }

    func testCalculator() {
        XCTAssertEqual(Calculator.find("12*3")?.value, "36")
        XCTAssertEqual(Calculator.find("it costs 12 x 3")?.value, "36")
        XCTAssertEqual(Calculator.find("(4+6)/4=")?.value, "2.5")
        XCTAssertEqual(Calculator.find("2^10")?.value, "1024")
        XCTAssertEqual(Calculator.find("15% of 80")?.value, "12")
        XCTAssertEqual(Calculator.find("1÷3")?.value, "0.3333333333")
        XCTAssertNil(Calculator.find("2026"))
        XCTAssertNil(Calculator.find("call me at 555-1234"))
        XCTAssertNil(Calculator.find("on 12/03/2026"))
        XCTAssertNil(Calculator.find("box 3"))
        XCTAssertNil(Calculator.find("hello"))
    }

    func testNextWords() {
        let n = NextWords(text: "# comment\nare\tyou\twe\nhow are\tyou\tthings\nsee you\tsoon\tlater\t\n")
        XCTAssertEqual(n.predict("are", before: "how"), ["you", "things", "we"])
        XCTAssertEqual(n.predict("you", before: "see").first, "soon")
        XCTAssertEqual(NextWords.merge(["mine", "You"], ["you", "so", "much"]), ["mine", "You", "so"])
    }

    func testBilingualAndAccents() {
        let d = WordDictionary(texts: ["thanks\t1000\nthe\t5000\n", "gracias\t800\nmañana\t300\nde\t9000\n"])
        XCTAssertTrue(d.contains("gracias") && d.contains("thanks"))
        XCTAssertEqual(WordDictionary.normalize("Está"), Array("esta".utf8))
        XCTAssertTrue(d.suggest("manana", limit: 3, extra: [:], blocked: { _ in false }, touches: nil).contains { $0.word == "mañana" })
        XCTAssertEqual(Prefs.languageLabel(["en", "es"]), "EN · ES")
        XCTAssertNil(Prefs.languageLabel(["en"]))
    }

    func testEmojiSearch() {
        XCTAssertTrue(EmojiSearch.search("pizza").contains("🍕"))
        XCTAssertTrue(EmojiSearch.search("india").contains("🇮🇳"))
        XCTAssertTrue(EmojiSearch.search("lol").contains("😂"))
    }

    // MARK: Screenshots

    private var outDir: URL {
        let dir = ProcessInfo.processInfo.environment["SCREENSHOT_DIR"].map { URL(fileURLWithPath: $0) }
            ?? FileManager.default.temporaryDirectory.appendingPathComponent("pawkeys-shots")
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir
    }

    private func save(_ view: UIView, _ name: String, size: CGSize) {
        view.frame = CGRect(origin: .zero, size: size)
        view.setNeedsLayout()
        view.layoutIfNeeded()
        // There's no window in unit tests, so draw each layer's content and render the tree.
        func display(_ v: UIView) {
            v.setNeedsDisplay()
            v.layer.displayIfNeeded()
            v.subviews.forEach(display)
        }
        display(view)
        let img = UIGraphicsImageRenderer(size: size).image { ctx in view.layer.render(in: ctx.cgContext) }
        try? img.pngData()?.write(to: outDir.appendingPathComponent("\(name).png"))
    }

    /// The keyboard view plus a Whisker bar on top, the way the keyboard shows them.
    private func keyboard(_ breed: Breed, dark: Bool, _ configure: (KeyboardView, WhiskerBar) -> Void = { _, _ in }) -> UIView {
        let coat = Coat.resolve("system", breed: breed, dark: dark)
        let kv = KeyboardView()
        kv.coat = coat
        kv.breed = breed
        kv.layout = Layouts.build(.qwerty, numberRow: false, variant: .text, breed: breed, globe: false)
        kv.enterIsAction = true
        kv.enterLabel = "send"
        kv.enterSymbol = "paperplane"
        let bar = WhiskerBar()
        bar.coat = coat
        let root = UIView()
        root.backgroundColor = coat.glass ? coat.base : coat.background  // no blur in a layer render
        bar.frame = CGRect(x: 0, y: 0, width: 393, height: 48)
        root.addSubview(bar)
        root.addSubview(kv)
        kv.frame = CGRect(x: 0, y: 0, width: 393, height: 48 + kv.keysHeight)
        configure(kv, bar)
        return root
    }

    func testScreenshots() {
        for b in Breed.allCases {
            for dark in [false, true] {
                let v = keyboard(b, dark: dark)
                save(v, "ios_breed_\(b.rawValue)\(dark ? "_dark" : "")", size: CGSize(width: 393, height: 48 + (v.subviews[1] as! KeyboardView).keysHeight))
            }
        }
        let hunches = keyboard(.pawkeys, dark: false) { _, bar in
            bar.show(hunches: [Suggestion(word: "kitten", isCorrection: true), Suggestion(word: "kittem"), Suggestion(word: "kittens")], autoIndex: 0)
        }
        save(hunches, "ios_suggestions", size: CGSize(width: 393, height: 270))

        let coat = Coat.calico
        save(DenPanel(coat: coat, onTool: { _ in }, onPinsChanged: {}), "ios_den", size: CGSize(width: 393, height: 230))
        save(StickerPanel(coat: coat, onSticker: { _ in }, onBack: {}), "ios_stickers", size: CGSize(width: 393, height: 230))
        save(EmojiPanel(coat: coat, onEmoji: { _ in }, onDelete: {}, onBack: {}, onSearch: {}), "ios_emoji", size: CGSize(width: 393, height: 230))
        save(GroomPanel(coat: coat, action: { _ in }), "ios_groom", size: CGSize(width: 393, height: 230))
        let tb = TranslateBar(coat: coat, onPick: { _ in }, onSwap: {}, onInsert: {}, onClose: {})
        tb.setLanguages("en", "hi")
        tb.show(source: "Good morning, how are you?", result: "सुप्रभात, आप कैसे हैं?", status: nil)
        save(tb, "ios_translate_bar", size: CGSize(width: 393, height: 96))

        // Full sticker pack at send size.
        let sheet = UIGraphicsImageRenderer(size: CGSize(width: 1024, height: 768)).image { ctx in
            UIColor(hex: 0xE9EAEE).setFill()
            ctx.fill(CGRect(x: 0, y: 0, width: 1024, height: 768))
            for (i, st) in StickerArt.pack.enumerated() {
                StickerArt.render(st, size: 256).draw(at: CGPoint(x: (i % 4) * 256, y: (i / 4) * 256))
            }
        }
        try? sheet.pngData()?.write(to: outDir.appendingPathComponent("ios_sticker_pack.png"))
        print("Screenshots in \(outDir.path)")
    }
}
