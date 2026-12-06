# PawKeys 🐾

A keyboard for Android and iPhone with a calm, minimal look; **Fleksy's gestures**; **Samsung Keyboard's features**; and a light cat theme.

<p>
  <img src="docs/ui/01_keyboard.png" width="49%" alt="PawKeys keyboard">
  <img src="docs/ui/18_swipe_typing.png" width="49%" alt="Prowl: swipe typing with the cat face">
</p>
<p>
  <img src="docs/ui/20_paw_menu.png" width="49%" alt="The Menu">
  <img src="docs/ui/62_translate.png" width="49%" alt="Translate">
</p>

📘 **[Full UI guide and feature list → docs/UI.md](docs/UI.md)**: every screen and feature.

## Highlights

No ads, no account, no upsells: everything is included and typing stays on your phone.

**Typing**
- Suggestions and autocorrect that look at *where* you tapped (spatial), fix missing spaces ("thecat" → "the cat") and learn your words. Backspace undoes a fix.
- Next-word prediction out of the box, mixed with what it learns from you.
- Languages: English, Spanish, French, German, Portuguese, Italian, with **bilingual typing** (no switching) and optional accents (`manana` → mañana).
- Layouts: QWERTY, QWERTZ, AZERTY, Dvorak, Colemak.
- Inline calculator (`12*3` → = 36), back to letters after a symbol and space, text shortcuts.
- One-time codes from your messages appear on the toolbar: one tap to paste.

**Gestures**
- **Flicks**: swipe right for space, left to delete a word, down/up for the next suggestion.
- **Prowl** swipe typing with a curved trail and a little cat face following your finger. Flicks and Prowl work together.
- Two-finger swipe down for **Minimal** and **Invisible** keyboards; slide the spacebar to move the cursor; slide from backspace to delete words.

**Look**
- **Breeds** (styles): PawKeys (minimal), Samsung, iPhone and Google. Features stay the same in every breed.
- Twelve themes plus Auto; keyboard sizes Original / Small / Tiny; typing effects Pop, Ripple, Glow.
- One-handed mode and **Perch** (floating keyboard).

**Tools**
- Emoji with search, **Whiskers** cat stickers, GIFs (GIPHY), on-device Translate and Voice typing.
- Clipboard history with pins, and text editing (cursor, select, copy, paste, undo).
- Key sounds: click, kitten, cat or duck.

## iPhone version 🍎

PawKeys also runs on iPhone (iOS 16+). The Swift code is in [`ios/`](ios).

**Download:** GitHub builds **PawKeys.ipa** on every change. Get it at
**https://github.com/shreyashgiri/Pawkey/releases/tag/ios-latest**

**Install:** iPhones need the .ipa signed with your Apple ID. You don't need a Mac: use **Sideloadly** on Windows. Step-by-step: **[ios/INSTALL.md](ios/INSTALL.md)**.

**Differences from Android:** Apple doesn't let keyboards insert images, use the microphone or float, so on iPhone:
- stickers and GIFs are copied for you to paste;
- there's no voice typing or Perch;
- Translate uses Apple's on-device translation (iOS 18+);
- sounds, Clipboard and paste need "Allow Full Access".

## Install and set up (Android)

1. Install the APK (see Build).
2. Open **PawKeys** and follow **Get started**: turn PawKeys on, then switch to it.
3. Optional: for GIFs, paste a free GIPHY key into **Settings → GIFs** (get one at developers.giphy.com).

## Build

**iPhone:** built by GitHub Actions on macOS (`.github/workflows/ios.yml`): XcodeGen generates the project from `ios/project.yml`, tests run on the iPhone simulator, and an unsigned .ipa is published to the `ios-latest` release.

**Android:** requires JDK 17+ and the Android SDK (API 35).

```bash
./gradlew :app:assembleDebug        # app/build/outputs/apk/debug/app-debug.apk
./gradlew :app:testDebugUnitTest    # engine, typing and screenshot tests
python3 tools/make_sounds.py        # regenerate the key sounds
```

The tests:
- `EngineTest`: Autocorrect, suggestions, Prowl decoding, learned words, emoji search.
- `TypingTest`: drives the real keyboard service against a real text field (Autocorrect and undo, Flicks, Text editing copy/paste, Translate, Voice, stickers, GIFs).
- `ScreenshotTest`: renders every screen into `app/build/screenshots/`. These renders are the images in `docs/ui`.

## Code layout

```
app/src/main/java/com/pawkeys/keyboard/
  PawKeysIME.kt        the keyboard service: typing, Autocorrect, gestures, panels, translate, voice
  KeyboardView.kt      draws the keys; taps, pop-ups, Flicks, Prowl, Scoot, Scratch
  ProwlTrail.kt        the curved swipe trail and the cat face
  CandidateStrip.kt    the toolbar (tools and suggestions)
  Breed.kt             keyboard styles      KeyboardTheme.kt  coats (colours)
  Key.kt               layouts              Feedback.kt       sounds and haptics
  engine/              dictionary, Autocorrect, Prowl decoder, learned words
  panels/              Menu, emoji (+search), Clipboard, Text editing, Themes, Breeds, Keyboard size, Perch
  stickers/ gifs/ translate/ voice/ settings/
tools/make_sounds.py   generates the click / kitten / cat / duck sounds
```

## Credits
- Word lists for all six languages come from [FrequencyWords](https://github.com/hermitdave/FrequencyWords) by Hermit Dave (CC BY-SA 4.0); see `app/src/main/assets/words.NOTICE.txt`.
- The next-word phrase list was written for PawKeys.
- Icons are from [Material Symbols](https://github.com/google/material-design-icons) (Apache 2.0).
- Translation uses [Google ML Kit](https://developers.google.com/ml-kit/language/translation).
- GIFs are powered by [GIPHY](https://giphy.com).
- Stickers, sounds and the trail cat are original to PawKeys.
