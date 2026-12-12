import UIKit

extension UIColor {
    convenience init(hex: UInt32, alpha: CGFloat = 1) {
        self.init(red: CGFloat((hex >> 16) & 0xFF) / 255, green: CGFloat((hex >> 8) & 0xFF) / 255,
                  blue: CGFloat(hex & 0xFF) / 255, alpha: alpha)
    }
}

/// A Coat is a colour theme: quiet neutrals and one accent, named after cat coats.
struct Coat {
    let id: String
    let name: String
    let isDark: Bool
    let background: UIColor
    let key: UIColor
    let functionKey: UIColor
    let keyPressed: UIColor
    let keyText: UIColor
    let hintText: UIColor
    let accent: UIColor
    let onAccent: UIColor
    let border: UIColor
    let stripText: UIColor
    let popup: UIColor
    /// Glass coats (iPhone, iOS 26 style) let the system's frosted keyboard backdrop
    /// show through: background is clear and keys are translucent.
    let glass: Bool
    /// An opaque colour close to what the background looks like (for drawing on top).
    let base: UIColor
    /// The theme's own background colour; nil for the iPhone style's coats.
    /// (Only iPhone-style keys get the glass rim.)
    let tint: UIColor?

    init(_ id: String, _ name: String, dark: Bool, bg: UInt32, key: UInt32, fn: UInt32, pressed: UInt32,
         text: UInt32, hint: UInt32, accent: UInt32, onAccent: UInt32, border: UIColor, strip: UInt32, popup: UInt32) {
        self.id = id; self.name = name; isDark = dark
        background = UIColor(hex: bg); self.key = UIColor(hex: key); functionKey = UIColor(hex: fn)
        keyPressed = UIColor(hex: pressed); keyText = UIColor(hex: text); hintText = UIColor(hex: hint)
        self.accent = UIColor(hex: accent); self.onAccent = UIColor(hex: onAccent); self.border = border
        stripText = UIColor(hex: strip); self.popup = UIColor(hex: popup)
        // Every coat is see-through over the iPhone's own keyboard backdrop, so the
        // keyboard blends with the system strip below it. High contrast stays solid.
        base = UIColor(hex: bg)
        if id == "contrast" {
            glass = false; background = base; tint = nil
        } else {
            glass = true; background = .clear; tint = base
        }
    }

    /// A glass coat: keys are white at the given opacities over the frosted backdrop.
    init(glass id: String, _ name: String, dark: Bool, base: UInt32, key: CGFloat, fn: CGFloat, pressed: CGFloat,
         text: UInt32, hint: UInt32, accent: UInt32, strip: UInt32, popup: UInt32) {
        self.id = id; self.name = name; isDark = dark; glass = true
        self.base = UIColor(hex: base); background = .clear; tint = nil
        self.key = UIColor(white: 1, alpha: key); functionKey = UIColor(white: 1, alpha: fn); keyPressed = UIColor(white: 1, alpha: pressed)
        keyText = UIColor(hex: text); hintText = UIColor(hex: hint); self.accent = UIColor(hex: accent); onAccent = .white
        border = UIColor(white: 1, alpha: dark ? 0.07 : 0)
        stripText = UIColor(hex: strip); self.popup = UIColor(hex: popup)
    }

    static let calico = Coat("calico", "Calico", dark: false, bg: 0xF1F2F5, key: 0xFFFFFF, fn: 0xE2E4E9, pressed: 0xD3D6DD,
                             text: 0x1A1B1F, hint: 0x9A9CA5, accent: 0xD9773A, onAccent: 0xFFFFFF, border: UIColor(white: 0, alpha: 0.08), strip: 0x55575E, popup: 0xFFFFFF)
    static let tuxedo = Coat("tuxedo", "Tuxedo", dark: true, bg: 0x111113, key: 0x242428, fn: 0x1A1A1D, pressed: 0x36363C,
                             text: 0xEDEDF0, hint: 0x7D7D86, accent: 0xEFA262, onAccent: 0x1A1208, border: UIColor(white: 1, alpha: 0.12), strip: 0xB9B9C0, popup: 0x2E2E33)
    static let siamese = Coat("siamese", "Siamese", dark: false, bg: 0xF4EFE7, key: 0xFFFDF9, fn: 0xE8DFD1, pressed: 0xDACDB9,
                              text: 0x2E2621, hint: 0xA39383, accent: 0x8A5A3B, onAccent: 0xFFFFFF, border: UIColor(hex: 0x2E2621, alpha: 0.08), strip: 0x5E5047, popup: 0xFFFDF9)
    static let ragdoll = Coat("ragdoll", "Ragdoll", dark: false, bg: 0xEEF1F7, key: 0xFFFFFF, fn: 0xDCE2EE, pressed: 0xC9D2E2,
                              text: 0x18202E, hint: 0x8E97A8, accent: 0x4A78E0, onAccent: 0xFFFFFF, border: UIColor(hex: 0x18202E, alpha: 0.08), strip: 0x4A5366, popup: 0xFFFFFF)
    static let panther = Coat("panther", "Panther", dark: true, bg: 0x000000, key: 0x141416, fn: 0x0A0A0B, pressed: 0x27272B,
                              text: 0xE8E8EA, hint: 0x6E6E75, accent: 0xC6A6FF, onAccent: 0x0E0718, border: UIColor(white: 1, alpha: 0.15), strip: 0xA9A9B0, popup: 0x222226)
    static let contrast = Coat("contrast", "High contrast", dark: true, bg: 0x000000, key: 0x000000, fn: 0x000000, pressed: 0x333300,
                               text: 0xFFE600, hint: 0xFFFFFF, accent: 0xFFE600, onAccent: 0x000000, border: UIColor(hex: 0xFFE600), strip: 0xFFE600, popup: 0x1A1A1A)
    static let sage = Coat("sage", "Sage", dark: false, bg: 0xEEF2EE, key: 0xFFFFFF, fn: 0xDCE5DC, pressed: 0xC8D6C8,
                          text: 0x1B241C, hint: 0x8D9A8E, accent: 0x3F8F5B, onAccent: 0xFFFFFF, border: UIColor(hex: 0x1B241C, alpha: 0.08), strip: 0x4B574C, popup: 0xFFFFFF)
    static let rose = Coat("rose", "Rose", dark: false, bg: 0xF8EEF0, key: 0xFFFFFF, fn: 0xEFDDE1, pressed: 0xE2C7CD,
                          text: 0x2A1C20, hint: 0xA48D93, accent: 0xD64F72, onAccent: 0xFFFFFF, border: UIColor(hex: 0x2A1C20, alpha: 0.08), strip: 0x5E4A50, popup: 0xFFFFFF)
    static let lavender = Coat("lavender", "Lavender", dark: false, bg: 0xF1EFF8, key: 0xFFFFFF, fn: 0xE1DCF0, pressed: 0xCEC6E6,
                          text: 0x1F1B2E, hint: 0x9690AA, accent: 0x7A5AE0, onAccent: 0xFFFFFF, border: UIColor(hex: 0x1F1B2E, alpha: 0.08), strip: 0x504A66, popup: 0xFFFFFF)
    static let midnight = Coat("midnight", "Midnight", dark: true, bg: 0x0E1424, key: 0x1C2438, fn: 0x151C2E, pressed: 0x2B3550,
                          text: 0xE6EAF4, hint: 0x7A8399, accent: 0x6EA8FF, onAccent: 0x07142B, border: UIColor(hex: 0xFFFFFF, alpha: 0.12), strip: 0xAEB6C8, popup: 0x232C42)
    static let ocean = Coat("ocean", "Ocean", dark: true, bg: 0x0B1A1C, key: 0x15292C, fn: 0x102225, pressed: 0x22393D,
                          text: 0xE2F1F1, hint: 0x6F8E90, accent: 0x3CC8B4, onAccent: 0x04201C, border: UIColor(hex: 0xFFFFFF, alpha: 0.12), strip: 0xA6C2C3, popup: 0x1B3236)
    static let graphite = Coat("graphite", "Graphite", dark: true, bg: 0x1C1C1E, key: 0x2C2C2E, fn: 0x232325, pressed: 0x3A3A3D,
                          text: 0xF2F2F4, hint: 0x8A8A90, accent: 0xFFFFFF, onAccent: 0x000000, border: UIColor(hex: 0xFFFFFF, alpha: 0.12), strip: 0xC0C0C6, popup: 0x333336)

    static let all = [calico, tuxedo, siamese, ragdoll, panther, sage, rose, lavender, midnight, ocean, graphite, contrast]

    /// "system" (Auto) follows dark mode using the breed's own colours.
    static func resolve(_ id: String, breed: Breed, dark: Bool) -> Coat {
        if id == "system" { return dark ? breed.darkCoat : breed.lightCoat }
        return all.first { $0.id == id } ?? (dark ? breed.darkCoat : breed.lightCoat)
    }
}
