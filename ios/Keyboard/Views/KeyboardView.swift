import UIKit

enum ShiftState { case off, on, locked }
enum Flick { case left, right, up, down }

protocol KeyboardViewDelegate: AnyObject {
    func keyDown(_ key: Key)
    func keyTapped(_ key: Key)
    func popupChosen(_ key: Key, text: String)
    func flicked(_ flick: Flick)
    func spaceCursor(_ steps: Int)
    func spaceLongPressed()
    /// Holding space turned the keys into a trackpad.
    func trackpadStarted()
    /// The trackpad moved by `dx` characters and `dy` lines.
    func trackpadMoved(dx: Int, dy: Int)
    func deleteSwipe(words: Int)
    func deleteSwipeEnded(words: Int)
    func glided(_ points: [CGPoint])
    /// Two fingers swiped down (true) or up (false): Minimal and Invisible modes.
    func twoFingerSwipe(down: Bool)
}

/// Draws the keys and turns touches into taps, long-press popups, Flicks, Prowl
/// (swipe typing), Scoot (spacebar cursor) and Scratch (swipe-left delete).
/// It also covers the Whisker bar area (transparent, touch-through) so key pop-ups
/// and the Prowl trail can float above the top row.
final class KeyboardView: UIView {
    weak var delegate: KeyboardViewDelegate?

    var coat = Coat.calico { didSet { setNeedsDisplay() } }
    var breed = Breed.pawkeys { didSet { setNeedsLayout(); setNeedsDisplay() } }
    var layout: KeyboardLayout? { didSet { cancelGesture(); layoutKeys(); setNeedsDisplay() } }
    var shift = ShiftState.off { didSet { if shift != oldValue { setNeedsDisplay() } } }
    var enterSymbol = "return" { didSet { setNeedsDisplay() } }
    var enterLabel = "return" { didSet { setNeedsDisplay() } }
    var enterIsAction = false { didSet { setNeedsDisplay() } }
    var showHints = false
    var keyOutlines = false
    var heightScale: CGFloat = 1
    var gestures = "both"
    var scoot = true
    /// Hold space for a trackpad (otherwise holding space switches keyboards).
    var trackpad = true
    var scratch = true
    var keyPopup = true
    var runningCat = true
    /// Minimal mode: the bottom row is a slim strip (123 · space · return).
    var slimLastRow = false { didSet { layoutKeys() } }
    /// Invisible mode: keys still work but aren't drawn.
    var invisible = false { didSet { setNeedsDisplay() } }
    static let slimRow: CGFloat = 0.62
    /// Set when typing in other or several languages ("EN · ES"); shown on the spacebar.
    var languageLabel: String? { didSet { setNeedsDisplay() } }
    /// Typing effect on each key tap: "none", "pop", "ripple" or "glow".
    var tapEffect = "none"
    private struct TapFx { let rect: CGRect; let point: CGPoint; let start: CFTimeInterval }
    private var effects: [TapFx] = []
    /// Height of the transparent area above the keys (the Whisker bar).
    var topInset: CGFloat = 48 { didSet { layoutKeys() } }

    private(set) var unitWidth: CGFloat = 0
    /// Where the last tapped key was touched (for spatial autocorrect).
    private(set) var lastTap: CGPoint?
    private var rowHeight: CGFloat { breed.rowHeight * heightScale }

    var keysHeight: CGFloat {
        breed.padTop + breed.padBottom + CGFloat(layout?.rows.count ?? 4) * rowHeight - (slimLastRow ? rowHeight * (1 - Self.slimRow) : 0)
    }

    // Gesture state.
    /// .swipe = "Flicks + Prowl" mode, before we know which one the finger is doing.
    private enum Mode { case none, tap, popup, spaceCursor, trackpad, deleteSwipe, deleteRepeat, glide, flick, swipe, twoPending, twoSwipe, consumed }
    // Two fingers: fast typing (one lifts) or a two-finger swipe (both move)?
    private var secondTouch: UITouch?
    private var secondPoint = CGPoint.zero
    private var twoDown = true
    private var downTime: CFTimeInterval = 0
    static let flickMaxTime: CFTimeInterval = 0.26
    static let flickMaxKeys: CGFloat = 2.4
    private var mode = Mode.none
    private var activeTouch: UITouch?
    private var downKey: Key?
    private var downPoint = CGPoint.zero
    private var lastCursorX: CGFloat = 0
    private var lastCursorY: CGFloat = 0
    private var fingerPoint = CGPoint.zero
    private var deleteWords = 0
    private var pressedKey: Key?
    private var previewKey: Key?
    private var trace: [CGPoint] = []
    private var popupKey: Key?
    private var popupItems: [String] = []
    private var popupCells: [CGRect] = []
    private var popupSelected = 0
    private var longPressWork: DispatchWorkItem?
    private var repeatTimer: Timer?
    private var repeatCount = 0
    private let prowl = ProwlTrail()
    /// Nothing animating, so a tap can redraw just its key.
    private var prowlIdle: Bool { !prowl.isActive && displayLink == nil }
    private var displayLink: CADisplayLink?

    override init(frame: CGRect) {
        super.init(frame: frame)
        isOpaque = false
        backgroundColor = .clear
        isMultipleTouchEnabled = true
        contentMode = .redraw
    }

    required init?(coder: NSCoder) { fatalError() }

    /// Only the key area takes touches; the Whisker bar underneath gets the rest.
    override func point(inside point: CGPoint, with event: UIEvent?) -> Bool {
        point.y >= topInset && super.point(inside: point, with: event)
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        layoutKeys()
    }

    private func layoutKeys() {
        guard let rows = layout?.rows, bounds.width > 0 else { return }
        let avail = bounds.width - 2 * breed.padSide
        let maxUnits = rows.map { $0.reduce(0) { $0 + $1.width } }.max() ?? 10
        unitWidth = avail / maxUnits
        for (r, row) in rows.enumerated() {
            let units = row.reduce(0) { $0 + $1.width }
            var x = breed.padSide + (maxUnits - units) * unitWidth / 2
            let top = topInset + breed.padTop + CGFloat(r) * rowHeight
            let h = slimLastRow && r == rows.count - 1 ? rowHeight * Self.slimRow : rowHeight
            for key in row {
                key.frame = CGRect(x: x, y: top, width: key.width * unitWidth, height: h)
                x += key.width * unitWidth
            }
        }
        setNeedsDisplay()
    }

    /// Letter key centres for the Prowl decoder.
    func letterCenters() -> [UInt8: CGPoint] {
        var m: [UInt8: CGPoint] = [:]
        layout?.rows.forEach { $0.forEach { k in
            if k.isLetter, let a = k.label.lowercased().utf8.first { m[a] = CGPoint(x: k.frame.midX, y: k.frame.midY) }
        } }
        return m
    }

    private func key(at p: CGPoint) -> Key? {
        guard let rows = layout?.rows, !rows.isEmpty else { return nil }
        let r = rows.firstIndex { !$0.isEmpty && p.y < $0[0].frame.maxY } ?? rows.count - 1
        let row = rows[r]
        return row.first { p.x >= $0.frame.minX && p.x < $0.frame.maxX }
            ?? row.min { min(abs(p.x - $0.frame.minX), abs(p.x - $0.frame.maxX)) < min(abs(p.x - $1.frame.minX), abs(p.x - $1.frame.maxX)) }
    }

    // MARK: Drawing

    override func draw(_ rect: CGRect) {
        guard let ctx = UIGraphicsGetCurrentContext() else { return }
        if !coat.glass {
            coat.background.setFill()
            ctx.fill(CGRect(x: 0, y: topInset, width: bounds.width, height: bounds.height - topInset))
        }
        if invisible {
            let hint = "Invisible keyboard · two-finger swipe up to show keys" as NSString
            let attrs: [NSAttributedString.Key: Any] = [.font: UIFont.systemFont(ofSize: 12), .foregroundColor: coat.hintText]
            let sz = hint.size(withAttributes: attrs)
            hint.draw(at: CGPoint(x: (bounds.width - sz.width) / 2, y: topInset + 8), withAttributes: attrs)
        } else {
            // A tap only marks its own key (and bubble) dirty; skip the other keys.
            layout?.rows.forEach { $0.forEach { if $0.frame.intersects(rect) { drawKey(ctx, $0) } } }
        }
        let fxRunning = drawEffects(ctx)
        prowl.showCat = runningCat
        if prowl.draw(in: ctx, color: coat.accent, eye: coat.base) || fxRunning { startDisplayLink() } else { stopDisplayLink() }
        if !invisible, let k = previewKey { drawPreview(ctx, k) }
        if popupKey != nil { drawPopup(ctx) }
    }

    private func keyRect(_ k: Key) -> CGRect { k.frame.insetBy(dx: breed.gapH, dy: breed.gapV) }

    /// Redraws just a key and the space its preview bubble (with shadow) can cover,
    /// instead of the whole keyboard, so taps stay quick.
    private func setNeedsDisplay(around k: Key?) {
        guard let k else { return }
        let r = keyRect(k)
        let w = r.width * 1.15, h = rowHeight * 1.05
        let bubble = CGRect(x: r.midX - w / 2, y: r.minY - h - 4, width: w, height: h)
        setNeedsDisplay(k.frame.union(bubble).insetBy(dx: -16, dy: -16))
    }

    private func drawKey(_ ctx: CGContext, _ key: Key) {
        var r = keyRect(key)
        if breed == .iphone, key.type == .function, key.width >= 1.4, key.width < 2,
           layout?.id != .numpad, layout?.id != .phone {
            // iPhone shift/delete (and #+=) are narrower, with more room next to the letters.
            if key.frame.minX < bounds.width / 2 { r.size.width -= 8.5 } else { r.origin.x += 8.5; r.size.width -= 8.5 }
        }
        let pressed = key === pressedKey
        let isEnter = key.code == Code.enter
        let enterAccent: Bool
        switch breed.enter {
        case .accent, .pill: enterAccent = true
        case .function: enterAccent = false
        case .iosText: enterAccent = enterIsAction
        }
        let bg: UIColor
        if isEnter && enterAccent { bg = pressed ? coat.accent.withAlphaComponent(0.75) : coat.accent }
        else if pressed { bg = coat.keyPressed }
        else if key.type == .function || key.type == .action { bg = coat.functionKey }
        else { bg = coat.key }
        let radius = isEnter && breed.enter == .pill ? r.height / 2 : breed.radius
        if breed.keyShadow {
            coat.border.setFill()
            UIBezierPath(roundedRect: r.offsetBy(dx: 0, dy: 1), cornerRadius: radius).fill()
        }
        bg.setFill()
        let path = UIBezierPath(roundedRect: r, cornerRadius: radius)
        path.fill()
        if coat.glass && coat.tint == nil && !(isEnter && enterAccent) { drawGlassEdge(ctx, r, radius) }
        if (keyOutlines && !breed.keyShadow) || coat.id == Coat.contrast.id {
            coat.border.setStroke()
            path.lineWidth = 1
            path.stroke()
        }
        if mode == .trackpad { return }  // trackpad: blank keys
        let fg = isEnter && enterAccent ? coat.onAccent : coat.keyText

        if isEnter && breed.enter == .iosText && !enterIsAction {
            drawSymbol("return", in: r, color: fg)  // iOS 26: plain return shows the arrow
            return
        }
        if isEnter && breed.enter == .iosText {
            drawText(enterLabel, in: r, size: 15.5, weight: .regular, color: fg)
            return
        }
        switch key.code {
        case Code.shift:
            let (name, tint): (String, UIColor) = {
                switch shift {
                case .off: return ("shift", fg)
                case .on: return ("shift.fill", breed == .iphone ? fg : coat.accent)
                case .locked: return ("capslock.fill", breed == .iphone ? fg : coat.accent)
                }
            }()
            drawSymbol(name, in: r, color: tint)
        case Code.enter:
            drawSymbol(enterSymbol, in: r, color: fg)
        default:
            if key.type == .space {
                let native = languageLabel != nil && breed != .iphone ? languageLabel : breed.spaceLabel
                let label = native ?? "pawkeys"
                drawText(label, in: r, size: native == nil ? 11.5 : 14, weight: native == nil ? .medium : .regular,
                         color: breed == .iphone ? coat.keyText : coat.hintText, kern: native == nil ? 1.4 : 0)
            } else if let s = key.symbol {
                drawSymbol(s, in: r, color: fg)
            } else {
                let label = key.isLetter && shift != .off ? key.label.uppercased() : key.label
                let size: CGFloat
                let ios = breed == .iphone
                if key.type == .function { size = ios ? 17 : 14 }
                else if label.count > 1 { size = 16 }
                else if layout?.id == .numpad || layout?.id == .phone { size = 23 }
                else { size = ios ? 23 : 22 }
                drawText(label, in: r, size: size, weight: key.type == .function && !ios ? .medium : .regular, color: fg)
                if let h = key.hint, showHints || h.count > 1 {
                    let attrs: [NSAttributedString.Key: Any] = [.font: UIFont.systemFont(ofSize: 9.5), .foregroundColor: coat.hintText]
                    let sz = (h as NSString).size(withAttributes: attrs)
                    (h as NSString).draw(at: CGPoint(x: r.maxX - sz.width - 5, y: r.minY + 3), withAttributes: attrs)
                }
            }
        }
    }

    /// iOS 26 glass keys: a thin bright rim along the top that fades out towards the
    /// bottom, like light catching the edge of glass.
    private func drawGlassEdge(_ ctx: CGContext, _ r: CGRect, _ radius: CGFloat) {
        let rim = UIBezierPath(roundedRect: r.insetBy(dx: 0.35, dy: 0.35), cornerRadius: radius)
        rim.lineWidth = 0.7
        ctx.saveGState()
        ctx.addPath(rim.cgPath)
        ctx.setLineWidth(0.7)
        ctx.replacePathWithStrokedPath()
        ctx.clip()
        let top = coat.border, clear = coat.border.withAlphaComponent(0)
        if let g = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: [top.cgColor, clear.cgColor, clear.cgColor] as CFArray,
                              locations: [0, 0.55, 1]) {
            ctx.drawLinearGradient(g, start: CGPoint(x: r.midX, y: r.minY), end: CGPoint(x: r.midX, y: r.maxY), options: [])
        }
        ctx.restoreGState()
    }

    private func drawText(_ s: String, in r: CGRect, size: CGFloat, weight: UIFont.Weight, color: UIColor, kern: CGFloat = 0) {
        let attrs: [NSAttributedString.Key: Any] = [.font: UIFont.systemFont(ofSize: size, weight: weight), .foregroundColor: color, .kern: kern]
        let sz = (s as NSString).size(withAttributes: attrs)
        (s as NSString).draw(at: CGPoint(x: r.midX - sz.width / 2, y: r.midY - sz.height / 2), withAttributes: attrs)
    }

    private func drawSymbol(_ name: String, in r: CGRect, color: UIColor) {
        let cfg = UIImage.SymbolConfiguration(pointSize: 18, weight: .regular)
        guard let img = UIImage(systemName: name, withConfiguration: cfg)?.withTintColor(color, renderingMode: .alwaysOriginal) else { return }
        img.draw(at: CGPoint(x: r.midX - img.size.width / 2, y: r.midY - img.size.height / 2))
    }

    private func drawPreview(_ ctx: CGContext, _ key: Key) {
        let r = keyRect(key)
        let w = r.width * 1.15, h = rowHeight * 1.05
        let left = max(0, min(bounds.width - w, r.midX - w / 2))
        let box = CGRect(x: left, y: r.minY - h - 4, width: w, height: h)
        ctx.saveGState()
        ctx.setShadow(offset: CGSize(width: 0, height: 3), blur: 10, color: UIColor(white: 0, alpha: 0.18).cgColor)
        coat.popup.setFill()
        UIBezierPath(roundedRect: box, cornerRadius: breed.radius * 1.2).fill()
        ctx.restoreGState()
        let label = key.isLetter && shift != .off ? key.label.uppercased() : key.label
        drawText(label, in: box, size: 28, weight: .regular, color: coat.keyText)
    }

    private func drawPopup(_ ctx: CGContext) {
        guard let first = popupCells.first else { return }
        let box = popupCells.reduce(first) { $0.union($1) }.insetBy(dx: -4, dy: -4)
        ctx.saveGState()
        ctx.setShadow(offset: CGSize(width: 0, height: 4), blur: 14, color: UIColor(white: 0, alpha: 0.22).cgColor)
        coat.popup.setFill()
        UIBezierPath(roundedRect: box, cornerRadius: breed.radius * 1.2).fill()
        ctx.restoreGState()
        for (i, text) in popupItems.enumerated() {
            let cell = popupCells[i]
            let selected = i == popupSelected
            if selected {
                coat.accent.setFill()
                UIBezierPath(roundedRect: cell, cornerRadius: breed.radius).fill()
            }
            drawText(text, in: cell, size: text.count > 2 ? 14 : 20, weight: .regular, color: selected ? coat.onAccent : coat.keyText)
        }
    }

    private func startDisplayLink() {
        guard displayLink == nil else { return }
        let link = CADisplayLink(target: self, selector: #selector(tick(_:)))
        link.add(to: .main, forMode: .common)
        displayLink = link
    }

    private func stopDisplayLink() {
        displayLink?.invalidate()
        displayLink = nil
    }

    @objc private func tick(_ link: CADisplayLink) { setNeedsDisplay() }

    // MARK: Touches

    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) {
        for t in touches {
            if activeTouch != nil && mode == .tap && secondTouch == nil && downKey?.type != .space && downKey?.code != Code.delete {
                // Wait and see: fast typing (one lifts) or a two-finger swipe (both move).
                longPressWork?.cancel()
                repeatTimer?.invalidate()
                secondTouch = t
                secondPoint = t.location(in: self)
                mode = .twoPending
                continue
            }
            if mode == .twoPending || mode == .twoSwipe { continue }
            if activeTouch != nil {
                // Fast typing: a second finger lands before the first lifted.
                if mode == .tap { finishTap() }
                else if mode != .none && downKey?.code != Code.shift { continue }
            }
            start(t)
        }
    }

    override func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent?) {
        if mode == .twoPending, let a = activeTouch, let b = secondTouch {
            let dy1 = a.location(in: self).y - downPoint.y
            let dy2 = b.location(in: self).y - secondPoint.y
            if abs(dy1) > rowHeight * 0.5 && abs(dy2) > rowHeight * 0.5 && (dy1 > 0) == (dy2 > 0) {
                mode = .twoSwipe
                twoDown = dy1 > 0
                pressedKey = nil
                previewKey = nil
                setNeedsDisplay()
            }
            return
        }
        if mode == .twoSwipe { return }
        guard let t = activeTouch, touches.contains(t) else { return }
        move(t.location(in: self))
    }

    override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent?) {
        if mode == .twoSwipe {
            delegate?.twoFingerSwipe(down: twoDown)
            mode = .consumed
            secondTouch = nil
            if touches.count >= 2 { resetGesture() }
            return
        }
        if mode == .twoPending, let first = activeTouch, let second = secondTouch {
            // Fast typing with two thumbs: type the first key, then the second.
            let secondKey = key(at: secondPoint)
            finishTap()
            secondTouch = nil
            if touches.contains(first) && !touches.contains(second) {
                begin(second, at: secondPoint)
            } else {
                if let k = secondKey { lastTap = secondPoint; delegate?.keyDown(k); delegate?.keyTapped(k) }
                resetGesture()
            }
            return
        }
        if mode == .consumed && activeTouch.map({ !touches.contains($0) }) ?? true { resetGesture(); return }
        guard let t = activeTouch, touches.contains(t) else { return }
        up(t.location(in: self))
    }

    override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent?) {
        cancelGesture()
    }

    private func start(_ t: UITouch) { begin(t, at: t.location(in: self)) }

    private func begin(_ t: UITouch, at point: CGPoint) {
        longPressWork?.cancel()
        repeatTimer?.invalidate()
        activeTouch = t
        downPoint = point
        downTime = CACurrentMediaTime()
        lastCursorX = downPoint.x
        fingerPoint = point
        deleteWords = 0
        repeatCount = 0
        trace = [downPoint]
        guard let k = key(at: downPoint) else { mode = .none; return }
        let (oldPressed, oldPreview) = (pressedKey, previewKey)
        downKey = k
        pressedKey = k
        mode = .tap
        delegate?.keyDown(k)
        switch k.code {
        case Code.shift:
            delegate?.keyTapped(k)
            mode = .consumed
        case Code.delete:
            repeatTimer = Timer.scheduledTimer(withTimeInterval: 0.38, repeats: false) { [weak self] _ in self?.startRepeat() }
        default:
            let work = DispatchWorkItem { [weak self] in self?.longPress() }
            longPressWork = work
            DispatchQueue.main.asyncAfter(deadline: .now() + (k.type == .space ? 0.45 : 0.3), execute: work)
        }
        previewKey = keyPopup && k.type == .char && layout?.id != .numpad && layout?.id != .phone ? k : nil
        if effects.isEmpty && prowlIdle {
            setNeedsDisplay(around: oldPressed); setNeedsDisplay(around: oldPreview); setNeedsDisplay(around: k)
        } else {
            setNeedsDisplay()
        }
    }

    private func startRepeat() {
        guard let k = downKey, mode == .tap || mode == .deleteRepeat else { return }
        mode = .deleteRepeat
        delegate?.keyTapped(k)
        repeatCount += 1
        repeatTimer = Timer.scheduledTimer(withTimeInterval: repeatCount > 15 ? 0.03 : 0.06, repeats: false) { [weak self] _ in self?.startRepeat() }
    }

    private func move(_ p: CGPoint) {
        fingerPoint = p
        guard let k = downKey else { return }
        let dx = p.x - downPoint.x, dy = p.y - downPoint.y
        let dist = hypot(dx, dy)
        switch mode {
        case .tap:
            if k.type == .space && scoot && abs(dx) > unitWidth * 0.45 {
                longPressWork?.cancel()
                mode = .spaceCursor
                pressedKey = nil
                lastCursorX = downPoint.x
                move(p)
            } else if k.code == Code.delete && scratch && dx < -unitWidth * 0.5 && repeatCount == 0 {
                repeatTimer?.invalidate()
                mode = .deleteSwipe
                move(p)
            } else if k.type == .char && gestures == "prowl" && k.isLetter && dist > unitWidth * 0.6 {
                longPressWork?.cancel()
                mode = .glide
                pressedKey = nil
                previewKey = nil
                prowl.start(trace[0])
                trace.dropFirst().forEach { prowl.add($0) }
                addTrace(p)
            } else if k.type == .char && gestures == "both" && k.isLetter && dist > unitWidth * 0.6 {
                // Flick or Prowl? Decided by speed, length and straightness.
                longPressWork?.cancel()
                mode = .swipe
                pressedKey = nil
                previewKey = nil
                addTrace(p)
            } else if k.type == .char && gestures == "flicks" && dist > unitWidth * 0.7 {
                longPressWork?.cancel()
                mode = .flick
                pressedKey = nil
                previewKey = nil
                setNeedsDisplay()
            } else if k.type == .char && dist > unitWidth * 0.6, let now = key(at: p), now !== k, now.type == .char {
                // Slid onto another key: follow it.
                longPressWork?.cancel()
                downKey = now; pressedKey = now
                if previewKey != nil { previewKey = now }
                downPoint = p
                let work = DispatchWorkItem { [weak self] in self?.longPress() }
                longPressWork = work
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.3, execute: work)
                setNeedsDisplay()
            }
        case .trackpad:
            let sx = unitWidth * 0.33, sy = rowHeight * 0.75
            let mx = Int((p.x - lastCursorX) / sx), my = Int((p.y - lastCursorY) / sy)
            if mx != 0 { lastCursorX += CGFloat(mx) * sx }
            if my != 0 { lastCursorY += CGFloat(my) * sy }
            if mx != 0 || my != 0 { delegate?.trackpadMoved(dx: mx, dy: my) }
        case .spaceCursor:
            let step = unitWidth * 0.4
            let steps = Int((p.x - lastCursorX) / step)
            if steps != 0 {
                lastCursorX += CGFloat(steps) * step
                delegate?.spaceCursor(steps)
            }
        case .deleteSwipe:
            let words = max(0, Int(-dx / (unitWidth * 0.8)))
            if words != deleteWords {
                deleteWords = words
                delegate?.deleteSwipe(words: words)
            }
        case .glide:
            addTrace(p)
        case .swipe:
            addTrace(p)
            if looksLikeProwl() {
                // Clearly drawing a word: switch to Prowl and show the trail.
                mode = .glide
                prowl.start(trace[0])
                trace.dropFirst().forEach { prowl.add($0) }
                setNeedsDisplay()
            }
        case .popup:
            let idx = popupCells.firstIndex { p.x >= $0.minX && p.x < $0.maxX && p.y >= $0.minY - rowHeight && p.y < $0.maxY + rowHeight }
            let sel = idx ?? popupCells.indices.min { abs(popupCells[$0].midX - p.x) + abs(popupCells[$0].midY - p.y) < abs(popupCells[$1].midX - p.x) + abs(popupCells[$1].midY - p.y) } ?? 0
            if sel != popupSelected { popupSelected = sel; setNeedsDisplay() }
        default:
            break
        }
    }

    private func addTrace(_ p: CGPoint) {
        trace.append(p)
        if mode == .glide { prowl.add(p) }
        setNeedsDisplay()
    }

    private func up(_ p: CGPoint) {
        longPressWork?.cancel()
        repeatTimer?.invalidate()
        let k = downKey
        switch mode {
        case .tap:
            if k != nil { finishTap() }
        case .popup:
            if let pk = popupKey, popupSelected < popupItems.count {
                let t = popupItems[popupSelected]
                delegate?.popupChosen(pk, text: pk.isLetter && shift != .off ? t.uppercased() : t)
            }
        case .deleteSwipe:
            delegate?.deleteSwipeEnded(words: deleteWords)
        case .glide:
            addTrace(p)
            prowl.release()
            delegate?.glided(trace)
        case .swipe:
            addTrace(p)
            if isFlick() {
                let dx = p.x - downPoint.x, dy = p.y - downPoint.y
                delegate?.flicked(abs(dx) >= abs(dy) ? (dx > 0 ? .right : .left) : (dy > 0 ? .down : .up))
            } else {
                delegate?.glided(trace)
            }
        case .flick:
            let dx = p.x - downPoint.x, dy = p.y - downPoint.y
            if hypot(dx, dy) > unitWidth * 0.7 {
                delegate?.flicked(abs(dx) >= abs(dy) ? (dx > 0 ? .right : .left) : (dy > 0 ? .down : .up))
            } else if let k = k {
                lastTap = downPoint
                delegate?.keyTapped(k)
            }
        default:
            break
        }
        resetGesture()
    }

    private func swipeLength() -> CGFloat {
        var l: CGFloat = 0
        for i in 1..<max(1, trace.count) { l += hypot(trace[i].x - trace[i - 1].x, trace[i].y - trace[i - 1].y) }
        return l
    }

    /// 1 = a straight line, lower = curved or turning.
    private func straightness() -> CGFloat {
        let l = swipeLength()
        guard l > 0, let a = trace.first, let b = trace.last else { return 1 }
        return hypot(b.x - a.x, b.y - a.y) / l
    }

    /// A flick is quick, short and straight.
    private func isFlick() -> Bool {
        CACurrentMediaTime() - downTime < Self.flickMaxTime && swipeLength() < unitWidth * Self.flickMaxKeys && straightness() > 0.85
    }

    /// Anything slow, long or turning is a word being drawn.
    private func looksLikeProwl() -> Bool {
        let l = swipeLength()
        return CACurrentMediaTime() - downTime > Self.flickMaxTime || l > unitWidth * Self.flickMaxKeys || (l > unitWidth * 1.2 && straightness() < 0.85)
    }

    private func addEffect(_ key: Key, at p: CGPoint) {
        guard tapEffect != "none", !invisible else { return }
        effects.append(TapFx(rect: keyRect(key), point: p, start: CACurrentMediaTime()))
        if effects.count > 12 { effects.removeFirst() }
        startDisplayLink()
    }

    /// Pop: the key swells and fades. Ripple: a circle spreads from the finger. Glow: the key lights up.
    private func drawEffects(_ ctx: CGContext) -> Bool {
        guard !effects.isEmpty else { return false }
        let now = CACurrentMediaTime()
        let duration: CFTimeInterval = tapEffect == "ripple" ? 0.32 : (tapEffect == "glow" ? 0.26 : 0.2)
        effects.removeAll { now - $0.start >= duration }
        for fx in effects {
            let t = CGFloat((now - fx.start) / duration)
            let fade = 1 - t
            let radius = breed.radius
            switch tapEffect {
            case "pop":
                let grow = 1 + 0.18 * t
                let r = fx.rect.insetBy(dx: -fx.rect.width * (grow - 1) / 2, dy: -fx.rect.height * (grow - 1) / 2)
                coat.accent.withAlphaComponent(0.28 * fade).setFill()
                UIBezierPath(roundedRect: r, cornerRadius: radius * grow).fill()
            case "ripple":
                ctx.saveGState()
                UIBezierPath(roundedRect: fx.rect, cornerRadius: radius).addClip()
                let reach = hypot(fx.rect.width, fx.rect.height) * (0.25 + 0.85 * t)
                coat.accent.withAlphaComponent(0.32 * fade).setFill()
                ctx.fillEllipse(in: CGRect(x: fx.point.x - reach, y: fx.point.y - reach, width: reach * 2, height: reach * 2))
                ctx.restoreGState()
            case "glow":
                let path = UIBezierPath(roundedRect: fx.rect, cornerRadius: radius)
                coat.accent.withAlphaComponent(0.18 * fade).setFill()
                path.fill()
                path.lineWidth = 2
                coat.accent.withAlphaComponent(0.9 * fade).setStroke()
                path.stroke()
            default: break
            }
        }
        return !effects.isEmpty
    }

    private func finishTap() {
        guard let k = downKey else { return }
        lastTap = downPoint
        addEffect(k, at: downPoint)
        longPressWork?.cancel()
        repeatTimer?.invalidate()
        delegate?.keyTapped(k)
        pressedKey = nil
        mode = .none
        hidePreviewSoon()
    }

    private func hidePreviewSoon() {
        let shown = previewKey ?? downKey
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.06) { [weak self] in
            guard let self = self, self.mode != .tap else { return }
            self.previewKey = nil
            if shown != nil { self.setNeedsDisplay(around: shown) } else { self.setNeedsDisplay() }
        }
        if let shown, effects.isEmpty, prowlIdle { setNeedsDisplay(around: shown) } else { setNeedsDisplay() }
    }

    private func longPress() {
        guard let k = downKey, mode == .tap else { return }
        if k.type == .space {
            pressedKey = nil
            previewKey = nil
            if trackpad {
                // Like iPhone: the keys go blank and the whole keyboard moves the cursor.
                mode = .trackpad
                lastCursorX = fingerPoint.x
                lastCursorY = fingerPoint.y
                delegate?.trackpadStarted()
            } else {
                mode = .consumed
                delegate?.spaceLongPressed()
            }
            setNeedsDisplay()
            return
        }
        guard !k.popupChars.isEmpty else { return }
        mode = .popup
        previewKey = nil
        popupKey = k
        popupItems = k.popupChars
        popupSelected = 0
        popupCells = []
        let kr = keyRect(k)
        var cellW = max(kr.width, 34)
        if popupItems.contains(where: { $0.count > 2 }) { cellW = max(cellW, 48) }
        let cellH = rowHeight * 0.92
        let fit = max(1, Int((bounds.width - 16) / cellW))
        let rowsN = (popupItems.count + fit - 1) / fit
        let perRow = (popupItems.count + rowsN - 1) / rowsN
        let totalW = CGFloat(perRow) * cellW
        let left = max(4, min(bounds.width - totalW - 4, kr.midX - cellW / 2))
        // Float above the key, but not above the top of the keyboard.
        let bottom = max(kr.minY - 6, CGFloat(rowsN) * cellH + 4)
        for i in popupItems.indices {
            let r = i / perRow, c = i % perRow
            popupCells.append(CGRect(x: left + CGFloat(c) * cellW, y: bottom - CGFloat(rowsN - r) * cellH, width: cellW, height: cellH))
        }
        delegate?.keyDown(k)
        setNeedsDisplay()
    }

    private func resetGesture() {
        mode = .none
        secondTouch = nil
        downKey = nil
        pressedKey = nil
        popupKey = nil
        popupCells = []
        activeTouch = nil
        trace = []
        hidePreviewSoon()
    }

    func cancelGesture() {
        longPressWork?.cancel()
        repeatTimer?.invalidate()
        if mode == .deleteSwipe { delegate?.deleteSwipeEnded(words: 0) }
        prowl.clear()
        previewKey = nil
        resetGesture()
    }
}
