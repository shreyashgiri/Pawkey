# Store listings: PawKeys Flex Keyboard

Everything to paste into Google Play Console and App Store Connect. Screenshots are
in [`play/`](play) (1080×1920) and [`appstore/`](appstore) (1290×2796, iPhone 6.9").
Regenerate them with `python3 tools/store_screenshots.py <ios-renders-folder>`.
iOS upload: change `ios/APPSTORE_UPLOAD` and push (workflow `ios-appstore.yml`, signing via `tools/asc_signing.py`).
Play hi-res icon (`play/icon-512.png`) and feature graphic (`play/feature-graphic.png`, 1024×500): `python3 tools/store_graphics.py`.

- Privacy policy: https://ttmmsplit.in/apps/pawkeys/privacy
- Support: https://ttmmsplit.in/apps/pawkeys/support
- Contact email: ttmmsplitcat@gmail.com
- Price: paid, one-time. Nothing inside the app is paid, and there are no ads.
- Category: Tools (Play) · Utilities (App Store)
- IDs: Android package `com.pawkeys.keyboard` · iOS app `in.ttmmsplit.pawkeys`, keyboard extension `in.ttmmsplit.pawkeys.keyboard` (team WFZ54GQMF8)

---

## Google Play

**App name** (max 30): `PawKeys Flex Keyboard`

**Short description** (max 80):
`Swipe typing, smart autocorrect, iPhone & Samsung styles, themes, cat stickers.`

**Full description** (max 4000):

```
PawKeys Flex Keyboard is a fast, private keyboard with a calm design and a little cat charm.

TYPE YOUR WAY
• Swipe to type (Prowl) or tap: both work together
• Flicks: swipe right for space, left to delete a word, up and down for the next suggestion
• Pick a style: iPhone glass, Samsung, Google or the minimal PawKeys look
• QWERTY, AZERTY, QWERTZ, Dvorak and Colemak

SMART, NOT PUSHY
• Autocorrect that looks at where you tapped, and fixes missing spaces ("thecat" → "the cat")
• Finish the word: the rest of the word shows in grey; press space to accept
• Corrected words are underlined, and one tap undoes the change
• Next-word suggestions that learn how you write, on your phone
• Smart quotes and dashes, double-space full stop, auto capitals
• Type in two languages at once: English, Spanish, French, German, Portuguese, Italian

GET MORE DONE
• Hold the space bar for a trackpad cursor
• Text editing panel: select, copy, cut, paste, jump by word
• Clipboard history with pinned clips
• Translate as you type, on the device
• Voice typing
• Inline calculator: type 12*3 and the answer appears
• One-time codes from notifications, pasted in one tap
• Text shortcuts: omw → On my way!

MAKE IT YOURS
• Calm themes, light and dark, plus high contrast
• Keyboard sizes, one-handed mode and a floating keyboard
• Key sounds: click, kitten, cat or duck
• Minimal and invisible modes: swipe down with two fingers
• Whiskers: 12 original cat stickers

PRIVATE
• No ads, no accounts, no tracking
• What you type stays on your phone. PawKeys Flex never sends your typing anywhere.
• Learned words stay on your phone, and you can clear them at any time

One price, everything included.
```

**App category:** Tools · **Tags:** Keyboard, Productivity
**Contains ads:** No · **In-app purchases:** No

### Data safety form

Answer for the app as built (ML Kit is the only part that talks to Google, and only
when you use Translate):

| Question | Answer |
|---|---|
| Does your app collect or share any of the required user data types? | **Yes** (ML Kit, see below) |
| Is all user data encrypted in transit? | **Yes** |
| Do you provide a way for users to request that their data be deleted? | **No** (none is stored by you; ML Kit diagnostics are Google's) |
| **App info and performance → Diagnostics** | Collected, not shared. Purpose: Analytics. Optional? No (only when Translate is used). Processed ephemerally: No. |
| **Device or other IDs** | Collected, not shared. Purpose: Analytics. (ML Kit uses a Firebase Installations ID.) |
| Messages, contacts, audio, personal info, location, web history | **Not collected** |

Why: Google's ML Kit Translation SDK sends diagnostics (the chosen languages, device
model and OS) to Google, over HTTPS, and doesn't share it with third parties
(source: developers.google.com/ml-kit/android-data-disclosure). Typed text and
translations are never sent. Voice typing uses the phone's own speech service, which
the app doesn't receive audio from.

### Permissions to explain if Play asks

- **Input method (keyboard).** It's a keyboard.
- **Notification access (optional, off until the user turns it on).** Reads incoming notifications on the device only to find one-time codes and offer them above the keys. Nothing is stored or sent.
- **Microphone (optional).** Voice typing, through the phone's speech recognizer.
- **Internet.** Only to download Translate language packs (ML Kit).

### Content rating (IARC questionnaire)

Category: Utility, productivity, communication or other. Answer **No** to violence,
sexuality, language, controlled substances, gambling, user-generated content sharing,
location sharing and purchases. Expected rating: Everyone / PEGI 3.

### Target audience

18+ is simplest (keyboards can be used anywhere); the app is fine for all ages. Not designed for children.

---

## App Store (iPhone)

**Name** (max 30): `PawKeys Flex Keyboard`
**Subtitle** (max 30): `Swipe, autocorrect & themes`
**Promotional text** (max 170): `New: iPhone glass style, hold space for a trackpad, finish-the-word suggestions and smart quotes.`
**Keywords** (max 100, comma separated, no spaces):
`keyboard,swipe,typing,autocorrect,themes,stickers,cat,samsung,gboard,translate,clipboard,fonts`
**Description:** use the Google Play full description above, but replace the
"PRIVATE" section with:

```
PRIVATE
• No ads, no accounts, no tracking, no data collected
• What you type stays on your iPhone
• "Allow Full Access" is only for key sounds, the clipboard, stickers and paste. PawKeys Flex never sends what you type anywhere.
```

and drop these lines, which are Android-only: "One-time codes from notifications",
"Voice typing", "floating keyboard", "Text editing panel: … cut" (keep "select, copy, paste").

**Category:** Utilities (secondary: Productivity) · **Age rating:** 4+
**Price:** pick a tier (same price as Play).

### App Privacy ("nutrition label")

**Data Not Collected.** The iPhone version translates with Apple's on-device
translation and sends nothing anywhere. The privacy manifests in `ios/Privacy/` say the same.

### Notes for App Review

```
PawKeys Flex Keyboard is a custom keyboard. To try it:
1. Open the PawKeys Flex app and tap "Open Settings".
2. Keyboards → turn on PawKeys Flex Keyboard. (Allow Full Access is optional.)
3. In any text field, hold the globe key and choose PawKeys Flex Keyboard.

The keyboard works fully without Full Access. With Full Access it can also play key
sounds, show clipboard history and copy stickers for pasting. It never sends typed
text off the device, has no network features, and collects no data. Number and
decimal fields get a number pad. No login is needed.
```

### Export compliance

Uses no encryption beyond Apple's (ITSAppUsesNonExemptEncryption = NO is already in the app).
