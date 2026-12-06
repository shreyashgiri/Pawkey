"""Makes the Play Store and App Store screenshots from the keyboard renders.

    python3 tools/store_screenshots.py <ios-renders-folder>

Android renders come from docs/ui (Robolectric ScreenshotTest); iPhone renders are
the PNGs on the ios-latest release. Output: docs/store/play/ and docs/store/appstore/.
"""
import os
import sys
from PIL import Image, ImageDraw, ImageFilter, ImageFont

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
FONTS = "/usr/share/fonts/opentype/inter/"
ACCENT = (217, 119, 58)


def font(name, size):
    return ImageFont.truetype(FONTS + name, size)


def rounded(img, r):
    mask = Image.new("L", img.size, 0)
    ImageDraw.Draw(mask).rounded_rectangle([0, 0, img.size[0] - 1, img.size[1] - 1], r, fill=255)
    out = img.convert("RGBA")
    out.putalpha(mask)
    return out


def wrap(draw, text, f, width):
    words, lines, line = text.split(), [], ""
    for w in words:
        t = (line + " " + w).strip()
        if draw.textlength(t, font=f) <= width or not line:
            line = t
        else:
            lines.append(line)
            line = w
    lines.append(line)
    return lines


def shot(src, title, subtitle, size, out, dark=False):
    W, H = size
    bg_top, bg_bot = ((22, 24, 34), (10, 11, 16)) if dark else ((252, 246, 240), (240, 237, 246))
    canvas = Image.new("RGB", size)
    d = ImageDraw.Draw(canvas)
    for y in range(H):
        t = y / H
        d.line([(0, y), (W, y)], fill=tuple(int(bg_top[i] * (1 - t) + bg_bot[i] * t) for i in range(3)))

    # Title and subtitle.
    tf = font("InterDisplay-Bold.otf", int(W * 0.074))
    sf = font("Inter-Regular.otf", int(W * 0.04))
    fg = (245, 245, 250) if dark else (26, 27, 31)
    sub = (170, 174, 190) if dark else (92, 94, 104)
    y = int(H * 0.06)
    for line in wrap(d, title, tf, W * 0.86):
        d.text(((W - d.textlength(line, font=tf)) / 2, y), line, font=tf, fill=fg)
        y += int(tf.size * 1.12)
    y += int(W * 0.018)
    for line in wrap(d, subtitle, sf, W * 0.82):
        d.text(((W - d.textlength(line, font=sf)) / 2, y), line, font=sf, fill=sub)
        y += int(sf.size * 1.35)

    # A phone: rounded frame, a short chat, a text box and the keyboard at the bottom.
    top = max(y + int(H * 0.035), int(H * 0.25))
    pw = int(W * 0.84)
    px = (W - pw) // 2
    bezel = int(pw * 0.03)
    ph = H - top + int(H * 0.2)  # runs off the bottom of the image
    shadow = Image.new("RGBA", size, (0, 0, 0, 0))
    ImageDraw.Draw(shadow).rounded_rectangle([px, top + 12, px + pw, top + ph], int(pw * 0.12), fill=(0, 0, 0, 90 if dark else 45))
    canvas.paste(shadow.filter(ImageFilter.GaussianBlur(28)), (0, 0), shadow.filter(ImageFilter.GaussianBlur(28)))
    d.rounded_rectangle([px, top, px + pw, top + ph], int(pw * 0.12), fill=(18, 18, 20))
    sx, sy, sw = px + bezel, top + bezel, pw - 2 * bezel
    screen_h = H - sy  # visible part of the screen
    kb = Image.open(src).convert("RGB")
    kh = int(kb.size[1] * sw / kb.size[0])
    kb = kb.resize((sw, kh), Image.LANCZOS)
    screen_bg = (12, 12, 14) if dark else (255, 255, 255)
    screen = Image.new("RGB", (sw, screen_h + int(pw * 0.1)), screen_bg)
    sd = ImageDraw.Draw(screen)
    bf = font("Inter-Regular.otf", int(sw * 0.042))
    kb_top = screen_h - kh - int(H * 0.012)
    # Chat bubbles above the keyboard.
    bubbles = [("Are we still on for tonight?", False), ("Yes! See you at 7", True)]
    by = max(int(sw * 0.2), kb_top - int(sw * 0.42))
    for text, mine in bubbles:
        tw = sd.textlength(text, font=bf)
        bw, bh = int(tw + sw * 0.08), int(bf.size * 2.1)
        bx = sw - bw - int(sw * 0.05) if mine else int(sw * 0.05)
        fill = ACCENT if mine else ((44, 44, 48) if dark else (236, 236, 240))
        sd.rounded_rectangle([bx, by, bx + bw, by + bh], bh // 2, fill=fill)
        sd.text((bx + sw * 0.04, by + (bh - bf.size) / 2 - bf.size * 0.12), text, font=bf,
                fill=(255, 255, 255) if mine else ((235, 235, 240) if dark else (30, 30, 34)))
        by += bh + int(sw * 0.025)
    # Text box.
    fh = int(sw * 0.1)
    fy = kb_top - fh - int(sw * 0.03)
    sd.rounded_rectangle([int(sw * 0.04), fy, sw - int(sw * 0.04), fy + fh], fh // 2,
                         outline=(70, 70, 76) if dark else (210, 210, 216), width=3, fill=screen_bg)
    sd.text((int(sw * 0.08), fy + (fh - bf.size) / 2 - bf.size * 0.12), "Message", font=bf, fill=(120, 120, 128))
    screen.paste(kb, (0, kb_top))
    screen = rounded(screen, int(pw * 0.1))
    canvas.paste(screen, (sx, sy), screen)
    os.makedirs(os.path.dirname(out), exist_ok=True)
    canvas.save(out, optimize=True)


PLAY = [
    ("50_breed_iphone.png", "Type in the style you love", "iPhone glass, Samsung, Google or PawKeys look", False),
    ("18_swipe_typing.png", "Swipe to type", "Glide across the letters and the words appear", False),
    ("12_suggestions_autocorrect.png", "Autocorrect that gets you", "Fixes typos, finishes words and learns how you write", False),
    ("24_text_editing.png", "Edit text with ease", "Hold space for a trackpad, then select, copy and paste", False),
    ("62_translate.png", "Translate as you type", "On-device translation, right in the keyboard", False),
    ("30_theme_midnight.png", "Calm themes", "Light, dark and high contrast", True),
    ("60_stickers_panel.png", "Cat stickers built in", "12 original Whiskers stickers to send", False),
    ("69_otp_chip.png", "Codes in one tap", "One-time codes appear above the keys", False),
]
APPSTORE = [
    ("ios_breed_iphone.png", "Type in the style you love", "iPhone glass, Samsung, Google or PawKeys look", False),
    ("ios_suggestions.png", "Autocorrect that gets you", "Fixes typos, finishes words and learns how you write", False),
    ("ios_groom.png", "Edit text with ease", "Hold space for a trackpad, then select, copy and paste", False),
    ("ios_breed_pawkeys_dark.png", "Calm themes", "Light, dark and high contrast", True),
    ("ios_stickers.png", "Cat stickers built in", "12 original Whiskers stickers to send", False),
    ("ios_emoji.png", "Emoji, fast", "Search emoji by name", False),
]

if __name__ == "__main__":
    ios_dir = sys.argv[1] if len(sys.argv) > 1 else os.path.join(ROOT, "docs/ui")
    for i, (src, t, s, dark) in enumerate(PLAY, 1):
        shot(os.path.join(ROOT, "docs/ui", src), t, s, (1080, 1920), os.path.join(ROOT, f"docs/store/play/{i:02d}.png"), dark)
    for i, (src, t, s, dark) in enumerate(APPSTORE, 1):
        shot(os.path.join(ios_dir, src), t, s, (1290, 2796), os.path.join(ROOT, f"docs/store/appstore/{i:02d}.png"), dark)
    print("done")
