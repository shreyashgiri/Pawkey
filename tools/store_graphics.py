"""Makes the Play Store hi-res icon (512x512) and feature graphic (1024x500).

    python3 tools/store_graphics.py

Output: docs/store/play/icon-512.png and docs/store/play/feature-graphic.png.
"""
import os
from PIL import Image, ImageDraw, ImageFont

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
FONTS = "/usr/share/fonts/opentype/inter/"
ICON = os.path.join(ROOT, "ios/App/Assets.xcassets/AppIcon.appiconset/icon-1024.png")
OUT = os.path.join(ROOT, "docs/store/play")
CREAM = (245, 226, 207)
ACCENT = (232, 134, 58)
INK = (52, 36, 24)


def icon():
    src = Image.open(ICON).convert("RGB")
    m = 92  # trim some of the empty margin so the cat reads at small sizes
    src.crop((m, m, 1024 - m, 1024 - m)).resize((512, 512), Image.LANCZOS).save(
        os.path.join(OUT, "icon-512.png"))


def rounded(img, r):
    mask = Image.new("L", img.size, 0)
    ImageDraw.Draw(mask).rounded_rectangle([0, 0, img.size[0] - 1, img.size[1] - 1], r, fill=255)
    out = img.convert("RGBA")
    out.putalpha(mask)
    return out


def feature():
    W, H = 1024, 500
    img = Image.new("RGB", (W, H), CREAM)
    d = ImageDraw.Draw(img)
    # keyboard render on the right, cut off at the bottom edge
    kb = Image.open(os.path.join(ROOT, "docs/ui/50_breed_iphone.png")).convert("RGB")
    kw = 470
    kb = kb.resize((kw, int(kb.height * kw / kb.width)), Image.LANCZOS)
    kb = rounded(kb, 28)
    x, y = W - kw - 40, H - kb.height + 20 if kb.height > 300 else (H - kb.height) // 2
    shadow = Image.new("RGBA", (kw + 40, kb.height + 40), (0, 0, 0, 0))
    ImageDraw.Draw(shadow).rounded_rectangle([20, 24, kw + 20, kb.height + 24], 28, fill=(120, 70, 30, 60))
    from PIL import ImageFilter
    img.paste(shadow.filter(ImageFilter.GaussianBlur(12)), (x - 20, y - 20), shadow.filter(ImageFilter.GaussianBlur(12)))
    img.paste(kb, (x, y), kb)
    # icon + text on the left
    ic = Image.open(os.path.join(OUT, "icon-512.png")).resize((112, 112), Image.LANCZOS)
    img.paste(rounded(ic, 26), (56, 70), rounded(ic, 26))
    d.text((56, 210), "PawKeys Flex", font=ImageFont.truetype(FONTS + "InterDisplay-Bold.otf", 60), fill=INK)
    d.text((56, 280), "Keyboard", font=ImageFont.truetype(FONTS + "InterDisplay-Bold.otf", 60), fill=ACCENT)
    f = ImageFont.truetype(FONTS + "Inter-Medium.otf", 24)
    d.text((58, 372), "Swipe, smart autocorrect,", font=f, fill=INK)
    d.text((58, 406), "iPhone & Samsung styles. Private.", font=f, fill=INK)
    img.save(os.path.join(OUT, "feature-graphic.png"))


if __name__ == "__main__":
    icon()
    feature()
