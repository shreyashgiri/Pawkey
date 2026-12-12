# PawKeys: UI guide and feature list

PawKeys Flex Keyboard ("PawKeys" for short) is a keyboard for Android and iPhone with a minimal, spacious look; Fleksy-style gestures; Samsung-keyboard features; and a light cat theme. This guide describes every part of the UI, what it's called, how it looks and how it behaves.

Every image is a real render of the app made by `ScreenshotTest`. To refresh them, run `./gradlew :app:testDebugUnitTest --tests '*ScreenshotTest*'` and copy `app/build/screenshots/*` into `docs/ui/`.

## Names

Standard features use their usual names (Suggestions, Autocorrect, Clipboard, Themes, Keyboard size, One-handed…). A few things are PawKeys' own and keep their names:

| Name | What it is |
|---|---|
| **Breeds** | Keyboard styles: PawKeys, Samsung, iPhone, Google |
| **Flicks** | Quick swipe gestures on the letters (space, delete word, next suggestion) |
| **Prowl** | Swipe typing, with a cat face on the trail |
| **Whiskers** | The built-in cat sticker pack |
| **Perch** | Floating keyboard |

## Contents
1. [Layout of the keyboard](#1-layout-of-the-keyboard)
2. [Breeds: keyboard styles](#2-breeds-keyboard-styles)
3. [The keys](#3-the-keys)
4. [Shift and caps lock](#4-shift-and-caps-lock)
5. [Symbols](#5-symbols)
6. [Layouts for special fields](#6-layouts-for-special-fields)
7. [Toolbar and suggestions](#7-toolbar-and-suggestions)
8. [Customize the toolbar](#8-customize-the-toolbar)
9. [Key pop-up and long-press](#9-key-pop-up-and-long-press)
10. [Gestures: Flicks, Prowl, Cursor control, Swipe to delete](#10-gestures-flicks-prowl-cursor-control-swipe-to-delete)
11. [Menu](#11-menu)
12. [Emoji and emoji search](#12-emoji-and-emoji-search)
13. [Stickers](#13-stickers)
14. [Clipboard](#14-clipboard)
15. [Text editing](#15-text-editing)
16. [Translate](#16-translate)
17. [Voice](#17-voice)
18. [Themes](#18-themes)
19. [Keyboard size, One-handed and Perch](#19-keyboard-size-one-handed-and-perch)
20. [Key sounds](#20-key-sounds)
21. [Settings app](#21-settings-app)
22. [Keyboard view: Minimal and Invisible](#22-keyboard-view-minimal-and-invisible)
23. [Sizes, typing effects and more themes](#23-sizes-typing-effects-and-more-themes)
24. [Layouts and languages](#24-layouts-and-languages)
25. [Smarter typing](#25-smarter-typing)
26. [One-time codes](#26-one-time-codes)
27. [Feature list](#27-feature-list)
28. [iPhone version](#28-iphone-version)

---

## 1. Layout of the keyboard

```
┌──────────────────────────────────────────────┐
│ toolbar (48dp)                           │ ← becomes the Translate, Voice, search
│ 🐾 Menu · pinned tools · ⌄ Hide  /  Suggestions   │   or Keyboard size bar while those are in use
├──────────────────────────────────────────────┤
│                                              │
│ Keys, or a panel of the same height          │ ← Menu, Emoji, Stickers, Clipboard,
│                                              │   Text editing, Themes, Breeds, languages
└──────────────────────────────────────────────┘
```

- **Panels** take exactly the keys' height, so nothing jumps when they open.
- **One-handed** narrows the keys to 82% with a side rail.
- **Perch** turns the whole keyboard into a floating card.
- **Key pop-ups** float above the top row, over the toolbar.

## 2. Breeds: keyboard styles

A breed sets the key shape, spacing, enter key, labels, bottom row and native colours. Every feature stays PawKeys' own whichever breed you pick. With the **Auto** theme each breed uses its own light/dark colours; any other theme repaints the breed in that theme.

| | Light | Dark |
|---|---|---|
| **PawKeys** (default): the most spacious, 10dp corners, accent enter key, quiet `pawkeys` wordmark on the spacebar | ![](ui/50_breed_pawkeys.png) | ![](ui/51_breed_pawkeys_dark.png) |
| **Samsung**: One UI proportions, grey enter key, `!#1`, "English (US)" | ![](ui/50_breed_samsung.png) | ![](ui/51_breed_samsung_dark.png) |
| **iPhone**: iOS 26 look, measured from a real iPhone: every key the same colour (shift, delete, 123 and return too), rounder keys, a blank spacebar, `123 · space · return` with the return arrow (blue with text for send, search and go), and emoji and mic in a strip under the keys. On the iPhone itself the emoji key stays in the row, since only Apple can draw below the keys. | ![](ui/50_breed_iphone.png) | ![](ui/51_breed_iphone_dark.png) |
| **Google**: Gboard row with an emoji key, pill-shaped enter key, `?123` | ![](ui/50_breed_google.png) | ![](ui/51_breed_google_dark.png) |

Pick a breed in **Menu → Breeds** or **Settings → Look → Breed**.

| Breeds panel | iPhone symbols page (`#+=`, blue "search") |
|---|---|
| ![](ui/52_breeds_panel.png) | ![](ui/53_breed_iphone_symbols.png) |

| | PawKeys | Samsung | iPhone | Google |
|---|---|---|---|---|
| Row height | 56dp | 54dp | 54dp | 54dp |
| Gap between keys (h × v) | 6 × 10dp | 5 × 9dp | 6 × 12dp | 6 × 10dp |
| Corner radius | 10dp | 8dp | 5.5dp | 7dp |
| Enter key | Accent, rounded | Grey, icon | Text label; blue for actions | Accent pill |
| Symbols key | `123` | `!#1` | `123` | `?123` |

## 3. The keys

![Keyboard](ui/01_keyboard.png)

- **Rows:** `q w e r t y u i o p` · `a s d f g h j k l` (inset half a key) · Shift, `z x c v b n m`, Backspace · `123`, `,`, Space, `.`, Enter.
- **Letters:** 21sp regular. Function labels are 14sp medium with slight letter spacing; icons are 22dp.
- **Colours:** letter keys use the theme's key colour; Shift, Backspace and `123` use the darker function colour.
- **Corner hints** (the long-press symbol on each key) are off by default for a cleaner look. Turn them on in Settings → Look.
- **Number row:** optional; it appears automatically in password fields.

![Number row and search action](ui/11_number_row_search.png)

## 4. Shift and caps lock

| Off | Shift (one capital) | Caps lock (double-tap) |
|---|---|---|
| ![](ui/01_keyboard.png) | ![](ui/02_shift_on.png) | ![](ui/03_caps_lock.png) |

Hold Shift while tapping a letter for a single capital. Shift turns on by itself at the start of a sentence.

## 5. Symbols

| `123` → page 1 | `=\<` → page 2 |
|---|---|
| ![](ui/04_symbols_1.png) | ![](ui/05_symbols_2.png) |

Long-press a symbol for related ones. For example, `$` gives € £ ¥ ₹ ₩ ¢, `-` gives – —, and quote marks give curly quotes.

## 6. Layouts for special fields

| Number field | Phone field |
|---|---|
| ![](ui/06_number_pad.png) | ![](ui/07_phone_pad.png) |

| Email: `@` replaces the comma | Web address: `/` replaces the comma |
|---|---|
| ![](ui/08_email.png) | ![](ui/09_url.png) |

- **Email and web fields:** Autocorrect and auto capitals are off. Long-press `.` for `.com .net .org .io`.
- **Password fields:** the number row shows automatically, there are no Suggestions, and nothing is learned.

![Password field](ui/10_password.png)

## 7. Toolbar and suggestions

**When you're not typing**, the bar holds:
- 🐾 **Menu** on the left;
- your pinned tools (default: Emoji, Clipboard, Text editing, Translate, Voice);
- ⌄ **Hide** on the right.

Icons are 21dp. The open panel's tool sits on a soft accent-coloured pill.

**While typing**, it shows three **Suggestions**:
- The strongest is in the middle, in medium weight.
- The word **Autocorrect** will use is in the accent colour, with your literal typing on the left so you can keep it.
- **Text shortcuts** expansions start with `↪`.
- Long-press a suggestion to stop PawKeys suggesting it.

| Autocorrect ready | Completions | Trick (text shortcut) |
|---|---|---|
| ![](ui/12_suggestions_autocorrect.png) | ![](ui/13_suggestions_completions.png) | ![](ui/14_suggestions_shortcut.png) |

## 8. Customize the toolbar

**Menu → Customize** switches the Menu to pinning mode:
- Tap tools to pin or unpin them. Badges number each pinned tool by its position on the bar; `+` means not pinned.
- Up to 5 tools fit. **Reset bar** restores the defaults.
- The bar above updates live.

| Customize mode | A custom bar (Emoji, Clipboard, Themes, Sound) |
|---|---|
| ![](ui/55_den_customize.png) | ![](ui/54_custom_bar.png) |

## 9. Key pop-up and long-press

| Key pop-up | Long-press a letter | Long-press `.` |
|---|---|---|
| ![](ui/15_key_preview.png) | ![](ui/16_longpress_accents.png) | ![](ui/17_longpress_punctuation.png) |

- **Key pop-up:** a white bubble with a 28sp letter and a soft shadow.
- **Long-press:** after 300ms (adjustable from 150 to 800ms) a row of alternatives appears. Slide to choose, then lift. The selected cell is filled with the accent colour. The popup wraps into two rows if needed and never leaves the screen.

## 10. Gestures: Flicks, Prowl, Cursor control, Swipe to delete

Choose under **Settings → Gestures → Swipe on letters**: **Flicks + Prowl** (default), Flicks only, Prowl only, or off. Cycle it from the Menu with the Gestures tool.

**Flicks + Prowl** tells the two apart by how you swipe:
- **Flick:** quick (under 0.26 s), short (under about 2.4 keys) and straight.
- **Prowl:** anything slower, longer or turning. The cat trail appears as soon as the swipe is clearly a word.

**Flicks** (default):

| Flick | Does |
|---|---|
| Right | Space (and applies Autocorrect) |
| Right again | Full stop + space |
| Down / up after a full stop | Cycles `. , ? ! : ;` |
| Left | Deletes the previous word |
| Down / up after a word | Swaps it for the next or previous suggestion |
| Up, with nothing to cycle | Shift |

**Prowl** (swipe typing). Draw the word across the letters:
- **Trail:** a smooth curve that's thin and faint at the tail, bold at the finger, and fades out when you lift.
- **Cat face:** a small cat face in the accent colour follows just above your fingertip. Its eyes glance the way you're swiping and it tilts gently as it moves. Turn it off in Settings → Gestures → Cat face on the trail.
- **Choosing words:** the best match is inserted with an automatic space; alternatives appear as Suggestions.
- **Backspace** straight after removes the whole word.

| Running right… | …turning left |
|---|---|
| ![](ui/18_swipe_typing.png) | ![](ui/18b_swipe_typing_turn.png) |

**These work in every mode:**
- **Cursor control:** slide along the spacebar to move the cursor.
- **Swipe to delete:** slide left from Backspace to select whole words; lift to erase them, or slide back to cancel.
- **Hold Backspace** to repeat, speeding up.
- **Long-press the spacebar** to switch keyboards.

## 11. Menu

![Menu](ui/20_paw_menu.png)

- **Layout:** five columns of tools, scrollable. Each tool is an icon in a soft circle with a small label. Tools that are switched on (One-handed, Perch, Number row, Gestures, Sound, Haptics) get an accent-tinted circle.
- **Tools:** Emoji · Stickers · Translate · Voice · Clipboard · Text editing · One-handed · Perch · Keyboard size · Themes · Breeds · Number row · Gestures (Flicks / Prowl / off) · Sound (Silent / Click / Kitten / Cat / Duck) · Haptics · Text shortcuts · Settings.

## 12. Emoji and emoji search

| Emoji (light) | Emoji (dark) | Emoji search |
|---|---|---|
| ![](ui/21_emoji.png) | ![](ui/22_emoji_dark.png) | ![](ui/65_emoji_search.png) |

- **Layout:** 8 columns with categories along the bottom: Recent, **Cats**, Smileys, Animals, Food, Activities, Travel, Objects, Symbols, Flags. Recent keeps your last 32. Emoji your phone can't draw are hidden.
- **🔍 Search** brings the keys back with a search bar: the query on top and matches underneath.
- **What you can search:**
  - every emoji by its Unicode name (e.g. "pizza", "grinning cat");
  - flags by country ("india");
  - everyday words (lol, love, party, bye…).

## 13. Stickers

| Stickers panel | The Whiskers pack |
|---|---|
| ![](ui/60_stickers_panel.png) | ![](ui/61_sticker_pack.png) |

**Whiskers** is a pack of 12 original cat-face stickers drawn in code: Hi!, LOL, Love it, OMG, Sorry, Grr, Good night, Sure, Cool, Thanks, Yum, Miss you. Each has a caption and a white die-cut outline. Tap one to send it to the app as an image. If the app doesn't accept images, it's copied so you can paste it.

## 14. Clipboard

| Clipboard | Pinned clip |
|---|---|
| ![](ui/23_clipboard.png) | ![](ui/23b_clipboard_pinned.png) |

- **Cards:** your last 30 copies, each a flat card showing two lines. Tap a card to paste it.
- **Pin and delete:** 📌 pins a clip to keep it forever; 🗑 deletes it. **Clear all** keeps pinned clips.
- **Passwords:** text marked sensitive by the app it came from (e.g. password managers) is never kept.

## 15. Text editing

| Text editing | Select mode on |
|---|---|
| ![](ui/24_text_editing.png) | ![](ui/24b_text_editing_select.png) |

- **Cursor pad:** `↑ ← → ↓` (hold to repeat), and `|<` / `>|` for the start or end of the line.
- **Select:** turns accent-coloured; the arrows then extend the selection.
- **Actions:** Select all, Copy, Cut, Paste, Undo, Redo.
- **How it works:** selection moves through the text field directly and copy/paste use the system clipboard, so they work in apps that ignore keyboard shortcut keys (including Samsung's own fields). The cursor steps over whole characters, so emoji stay intact.

## 16. Translate

| Translate bar | Language picker |
|---|---|
| ![](ui/62_translate.png) | ![](ui/63_translate_languages.png) |

- **Bar:** Translate replaces the toolbar with `[From ▾] ⇄ [To ▾] ✕` and a line showing what you type and the live translation.
- **Inserting:** your typing goes into the bar, not the app. **Insert** (or Enter) puts the translation into the app.
- **Languages:** 26 to choose from; swap direction with ⇄. The default is English → Hindi.
- **On-device:** uses Google ML Kit. Each language downloads once (~30 MB), then translation works offline and your text never leaves the phone.

## 17. Voice

![Voice](ui/64_voice.png)

- **Bar:** a mic that pulses with your voice, the words as they're recognised, and **Stop**.
- **Typing:** words appear in the app as you speak and are committed when you pause, with automatic spacing and sentence capitals.
- **Recognizer:** uses the phone's own speech recognizer. The first use asks for microphone permission. Typing any key stops listening.

## 18. Themes

![Themes panel](ui/25_themes_panel.png)

| Calico | Tuxedo | Siamese |
|---|---|---|
| ![](ui/30_theme_calico.png) | ![](ui/30_theme_tuxedo.png) | ![](ui/30_theme_siamese.png) |

| Ragdoll | Panther (pure black) | High contrast |
|---|---|---|
| ![](ui/30_theme_ragdoll.png) | ![](ui/30_theme_panther.png) | ![](ui/30_theme_contrast.png) |

| Theme | Background | Key | Function key | Text | Accent |
|---|---|---|---|---|---|
| Calico | `#F1F2F5` | `#FFFFFF` | `#E2E4E9` | `#1A1B1F` | `#D9773A` ginger |
| Tuxedo | `#111113` | `#242428` | `#1A1A1D` | `#EDEDF0` | `#EFA262` |
| Siamese | `#F4EFE7` | `#FFFDF9` | `#E8DFD1` | `#2E2621` | `#8A5A3B` seal brown |
| Ragdoll | `#EEF1F7` | `#FFFFFF` | `#DCE2EE` | `#18202E` | `#4A78E0` blue eyes |
| Panther | `#000000` | `#141416` | `#0A0A0B` | `#E8E8EA` | `#C6A6FF` lavender |
| High contrast | `#000000` | black + yellow outline | `#000000` | `#FFE600` | `#FFE600` |

**Auto** (the default) uses the breed's own light and dark colours.

## 19. Keyboard size, One-handed and Perch

| Keyboard size (keys resize live) | Keyboard size at 85% |
|---|---|
| ![](ui/26_keyboard_size.png) | ![](ui/29_size_small.png) |

| One-handed: right | One-handed: left |
|---|---|
| ![](ui/27_one_handed_right.png) | ![](ui/28_one_handed_left.png) |

**Keyboard size**
- `−` and `+` change the height in 5% steps from 70% to 140%; Reset goes back to 100%; ✓ saves.
- In landscape the keyboard is drawn at 78% of the chosen height.

**One-handed**
- The keys take 82% of the width on your side.
- The rail has "full width" and "move to the other side" buttons.

**Perch** (floating keyboard)
- The keyboard becomes a rounded card floating over the app, with a grab handle on top. Drag it anywhere; its position is remembered.
- The dock button snaps it back to normal.
- The app isn't pushed up, and touches outside the card go to the app.

![Perch](ui/66_perch.png)

## 20. Key sounds

Pick in **Settings → Feel → Sound** (with a volume slider), or tap **Sound** in the Menu to cycle through them; each plays a preview.

| Sound | Character |
|---|---|
| Click | A soft tick |
| Kitten | A tiny, high "mew" |
| Cat | A short "meow" |
| Duck | A nasal "quack" |
| Phone's keyboard sound | The system sound |

- **Origin:** all sounds are original, generated by `tools/make_sounds.py`.
- **Playback:** low-latency, with slight pitch variation per key so typing doesn't sound robotic. Backspace, space and enter use lower pitches.

## 21. Settings app

| Settings | Text shortcuts |
|---|---|
| ![](ui/40_settings.png) | ![](ui/41_text_shortcuts.png) |

**Top of the screen:** a "Try PawKeys here" box, plus **Get started** (turn PawKeys on, then switch to it). The Get started steps hide once both are done.

| Section | Settings |
|---|---|
| **Look** | Breed, Theme, Key outlines, Number row, Corner hints, Keyboard size, One-handed |
| **Typing** | Suggestions, Autocorrect, Finish the word, Underline corrected words, Next-word suggestions, Memory, Clean suggestions, Auto capitals, Double-space full stop, Smart spacing, Smart quotes and dashes, Text shortcuts, Clear memory |
| **Gestures** | Swipe on letters (Flicks / Prowl / off), Cursor control, Hold space for trackpad, Swipe to delete, Cat face on the trail |
| **Feel** | Key sound, Sound, Sound volume, Haptics, Haptic strength, Key pop-up, Long-press delay |
| **Clipboard** | Keep copied text |
| **About** | Privacy policy, Help and support (open ttmmsplit.in/apps/pawkeys) |

---

## 22. Keyboard view: Minimal and Invisible

Swipe **down with two fingers** on the keys to step from the full keyboard to **Minimal**, then **Invisible**; swipe **up with two fingers** to go back. Fast two-thumb typing still types both letters. Also in Settings → Keyboard view.

- **Minimal** hides the toolbar and shrinks the bottom row to 123 · space · enter.
- **Invisible** hides the keys but keeps them working: for people who type by memory, with autocorrect doing the rest.

| Minimal | Invisible |
|---|---|
| ![](ui/70_minimal.png) | ![](ui/71_invisible.png) |

## 23. Sizes, typing effects and more themes

**Keyboard size** has three presets, **Original**, **Small** and **Tiny**, plus − / + for fine steps (toolbar → Keyboard size, or Settings).

**Typing effect** (Settings → Typing effect): **Pop** (the key swells), **Ripple** (a circle spreads from your finger) or **Glow** (the key lights up), in the theme's accent colour.

Six new themes: **Sage**, **Rose**, **Lavender** (light) and **Midnight**, **Ocean**, **Graphite** (dark).

| Tiny, with the size bar | Ripple effect |
|---|---|
| ![](ui/72_size_tiny.png) | ![](ui/73_ripple.png) |

| Sage | Rose | Lavender |
|---|---|---|
| ![](ui/30_theme_sage.png) | ![](ui/30_theme_rose.png) | ![](ui/30_theme_lavender.png) |

| Midnight | Ocean | Graphite |
|---|---|---|
| ![](ui/30_theme_midnight.png) | ![](ui/30_theme_ocean.png) | ![](ui/30_theme_graphite.png) |

## 24. Layouts and languages

**Keyboard layout** (Settings): QWERTY, **QWERTZ**, **AZERTY**, **Dvorak** or **Colemak**. Prowl, Flicks and autocorrect all read the real key positions, so they work the same on every layout.

| AZERTY | QWERTZ |
|---|---|
| ![](ui/74_layout_azerty.png) | ![](ui/74_layout_qwertz.png) |

| Dvorak | Colemak |
|---|---|
| ![](ui/74_layout_dvorak.png) | ![](ui/74_layout_colemak.png) |

**Languages** (Settings): English, Español, Français, Deutsch, Português, Italiano. Pick two or more for **bilingual typing**: suggestions, autocorrect and Prowl use all of them at once, with no switching. Accents are optional: type `manana` and PawKeys offers **mañana**. The spacebar shows your languages (EN · ES).

![Bilingual typing](ui/75_bilingual.png)

## 25. Smarter typing

- **Spatial autocorrect.** Autocorrect looks at *where* you tapped, not just which key: a tap on the edge of f towards g makes "fot" → **got**, not "for".
- **Missing spaces.** "thecat" or "thebcat" (space bar missed) becomes **the cat**.
- **Next-word prediction out of the box.** After a space, the bar suggests the next word ("how are" → **you**), from a built-in phrase list mixed with what PawKeys learns from you (yours come first).
- **Back to letters after a symbol.** On the symbols page, typing a symbol and then a space returns you to the letters.
- **Calculator.** Type a sum like `12*3`, `(4+6)/4`, `2^10` or `15% of 80`: the answer appears in the bar; tap it to add **= 36**. Dates and phone numbers are ignored.
- **Finish the word.** While you type, the rest of a likely word shows in grey in the suggestion bar ("tomorr" + grey "ow"). Press space to accept it; keep typing to ignore it. Not shown when what you typed is already a word.
- **Underline corrected words.** When Autocorrect changes a word, the word is underlined until your next key, and what you actually typed appears in quotes in the bar (“teh”). Tap it, or press backspace, to undo. On iPhone the word is shown as marked text.
- **Smart quotes and dashes.** Quotes and apostrophes become curly (“Hi” it’s), and two hyphens become a dash (—). Off in passwords, emails and links.
- **Hold space for trackpad.** Hold the space bar until the letters disappear, then move your finger anywhere on the keyboard: the cursor follows, up and down too. Turn it off to have holding space switch keyboards instead.

Why the grey word is in the bar, not in the text box: Android and iPhone don't let keyboards draw inside an app's text box. Grey text placed there would be real text, and the app could send it.

## 26. One-time codes

When a text with a sign-in code arrives, the code appears on the toolbar: **🔑 482 910 · Paste**. One tap types it. Turn on in Settings → One-time codes (Android needs Notification access, so PawKeys can read the code; nothing leaves your phone). On iPhone, tap **Copy code** on the message notification and the code shows on the toolbar.

![One-time code chip](ui/69_otp_chip.png)

## 27. Feature list

**F** = from Fleksy · **S** = from Samsung Keyboard · **🐾** = PawKeys' own · ✅ = built and tested

### Look
| | Feature | From |
|---|---|---|
| ✅ | Minimal, spacious PawKeys breed | 🐾 |
| ✅ | Breeds: Samsung, iPhone, Google styles with native colours | 🐾 |
| ✅ | Twelve themes + Auto, key outlines, high contrast | S + 🐾 |
| ✅ | Keyboard sizes Original / Small / Tiny | F |
| ✅ | Typing effects: Pop, Ripple, Glow | F |
| ✅ | Minimal and Invisible keyboard (two-finger swipe) | F |
| ✅ | Keyboard size (keyboard size), One-handed, Perch (floating) | S |
| ✅ | Number row, corner hints | S |

### Typing
| | Feature | From |
|---|---|---|
| ✅ | Three Suggestions, best in the middle | S |
| ✅ | Autocorrect with backspace undo; typos on neighbouring keys weigh less | S/F |
| ✅ | Memory: learns new words; next-word suggestions | S |
| ✅ | Long-press a suggestion to remove it; clean suggestions | S |
| ✅ | Text shortcuts (text shortcuts) with an editor | S |
| ✅ | Auto capitals, double-space full stop, smart spacing | S/F |
| ✅ | Backspacing into a word brings its suggestions back | S |
| ✅ | Password and incognito fields: no learning | S |
| ✅ | Spatial autocorrect (uses where you tapped) and missing-space fixes | F |
| ✅ | Built-in next-word prediction | F |
| ✅ | Layouts: QWERTY, QWERTZ, AZERTY, Dvorak, Colemak | F |
| ✅ | Languages: English, Spanish, French, German, Portuguese, Italian; bilingual typing | F |
| ✅ | Back to letters after a symbol and a space | F |
| ✅ | Inline calculator in the suggestion bar | F |
| ✅ | One-time codes on the toolbar | S |

### Gestures
| | Feature | From |
|---|---|---|
| ✅ | Flicks + Prowl together (default): quick short swipes are Flicks, longer or turning ones are Prowl | 🐾 |
| ✅ | Flicks: space, full stop, delete word, cycle suggestions and punctuation | F |
| ✅ | Prowl: swipe typing with a curved trail and a cat face | S + 🐾 |
| ✅ | Cursor control, Swipe to delete, hold-to-repeat backspace, long-press space to switch keyboards | S |

### Tools
| | Feature | From |
|---|---|---|
| ✅ | Menu with every tool; customizable toolbar | S |
| ✅ | Emoji with categories, recents, a Cats tab and search | S + 🐾 |
| ✅ | Stickers: the Whiskers cat pack | S + 🐾 |
| ✅ | Clipboard: clipboard history with pins | S |
| ✅ | Text editing: cursor, select, copy, cut, paste, undo, redo | S |
| ✅ | Translate, on-device | S |
| ✅ | Voice typing | S |
| ✅ | Key sounds: click, kitten, cat, duck | 🐾 |

### Not built yet
| Feature | Notes |
|---|---|
| More languages | Each needs a word list; layouts already exist |
| Handwriting | Large separate feature |
| Bitmoji / AR emoji | Needs Snap's SDK or Samsung's own services |

---

## 28. iPhone version

The iPhone version in `ios/` uses the same design, names, word list and logic, with iPhone-native icons. Its images are rendered on GitHub's iPhone simulator. To install it, see [ios/INSTALL.md](../ios/INSTALL.md).

On iPhone the keyboard is see-through: every theme (except High contrast) sits on the iPhone's own keyboard backdrop, so the keys blend with it and with the strip Apple adds below (globe, mic), just like Apple's keyboard. The images below show the theme colour instead, because the simulator renders have no backdrop.

| PawKeys breed | iPhone breed (dark) |
|---|---|
| ![](ui/ios_breed_pawkeys.png) | ![](ui/ios_breed_iphone_dark.png) |

| Google breed | Suggestions with Autocorrect |
|---|---|
| ![](ui/ios_breed_google.png) | ![](ui/ios_hunches.png) |

| Menu | Emoji |
|---|---|
| ![](ui/ios_den.png) | ![](ui/ios_emoji.png) |

| Text editing | Stickers |
|---|---|
| ![](ui/ios_groom.png) | ![](ui/ios_stickers.png) |

![Translate bar](ui/ios_translate_bar.png)

**Differences from Android.** Apple sets these limits for keyboards:

| | iPhone |
|---|---|
| Stickers | Copied for you to paste |
| Text editing | No select mode; keyboards can't select text |
| Swipe to delete | Shows "Erase N words", then deletes on release |
| Translate | Apple's on-device translation, iOS 18+ |
| Voice, Perch | Not available on iPhone |
| Settings | Inside the keyboard (paw → Settings) |
| Sounds, haptics, Clipboard, paste | Need Allow Full Access |
