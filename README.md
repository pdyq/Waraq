# Waraq

A mushaf-first Quran reader for Android and iOS, built with Flutter.

Website: [waraq.pdyq.fyi](https://waraq.pdyq.fyi) · Site source: [pdyq/waraq-site](https://github.com/pdyq/waraq-site)

Waraq opens straight onto the KFGQPC Madani mushaf — no chrome, just the page. Tap once to
bring the controls back; long-press an ayah for translation, tafsir and grammar; double-tap
inside the ayah sheet for word-by-word. Landscape phones and tablets read as a two-page spread.

## Features

- Vector Mushaf (Hafs, KFGQPC Madani) with standard swipe or opt-in **Fancy page animation** (page-curl turns, with a true book spread on tablets), surah/juz/page jump and page scrubbing
- Ayah sheet: translation, tafsir, word-by-word, grammar (Quranic Arabic Corpus), copy sheet,
  bookmarks (reorder, swipe to delete), and swipe between ayahs
- Tajweed coloring in the mushaf and ayah sheet, with master/view toggles and a color guide
- Chapter recitation audio with follow-along highlighting, ranges, downloads, lock-screen
  controls and background playback
- Offline mushaf and search; content sync for Quran Foundation translations, tafsir and audio
- Word-level highlights in a dedicated pen mode (tap for one word, hold and drag for a connected
  range; yellow, red or blue) plus a Highlights tab in Bookmarks with faded Arabic previews
- Hifz/repeat playback: repeat ayah or range, times (1/3/5/10/∞), speed, and a hide-text veil
  that reveals the page while held
- Pinch-to-immersive fullscreen when chrome is off, an illustrated full-screen gesture guide,
  and a “Keep screen on” reading toggle
- Optional second translation shown under the primary translation in the ayah sheet
- Export and import your settings, bookmarks, highlights and reading position as a portable JSON file
- General settings: adaptable 2×2/1×4 theme picker, language picker, Western/Eastern numerals, and Arabic-only surah names with no romanization in Arabic mode
- UI in English, Arabic and Traditional Chinese (中文, `zh-Hant`); unreviewed AI-drafted interface locales can be gated behind the Experimental UI Translation setting
- Forui-based interface components and theming across all four reading themes
- Daylight/Sunset/Evening/Midnight themes (Daylight and Midnight use Flexoki; Sunset and Evening use Gruvbox), system accent color on Android

## Download (0.4.0 beta)

Beta builds are published on GitHub Releases:

- **Android:** signed release APK (Android 8.0 / API 26 or newer).
- **iOS:** unsigned IPA (iOS 15 or newer). It is not signed for the App Store; sideload it with
  AltStore, Sideloadly or Xcode using your own Apple ID, or build from source.

## Development

Requirements: [FVM](https://fvm.app), Xcode (iOS), Android Studio with SDK 35.

```sh
./tool/bootstrap.sh              # installs FVM SDK, fetches page data, builds indexes, tests
fvm flutter run -d <device-id>
```

The app points at `https://waraq-qf.pdyq.fyi` (with a `workers.dev` fallback) by default.
Override the content proxy with `--dart-define=WARAQ_API=https://...`. Full setup, architecture,
data pipeline, Worker deploy, CI and release steps are in [DEVELOPMENT.md](DEVELOPMENT.md);
UI translations are covered in [TRANSLATION.md](TRANSLATION.md), and planning notes for voice recitation are in [docs/voice-recitation.md](docs/voice-recitation.md).

## Privacy & license

Waraq is free software under the **GNU General Public License v3.0** — see [LICENSE](LICENSE).
The privacy policy is in [PRIVACY.md](PRIVACY.md) and at <https://waraq-qf.pdyq.fyi/privacy>.

Required attribution (also shown in the app's About screen):

- **Quran data provided by Quran Foundation.** Translations, tafsir, word-by-word, tajweed
  mark-up and audio come through the Content API via our Cloudflare Worker.
- **Mushaf pages:** King Fahd Glorious Quran Printing Complex Madani mushaf (Hafs, 1441 AH),
  vector pages from [Quran Engine](https://quran.ws) (quran.ws), used under CC BY 4.0 with
  the in-app attribution waiver.
- **Letter layers (`.qvl`):** Letter division by DigitalKhatt medinamushafanalyzer
  (commit 056191f), MIT license. Copyright (c) 2023-2026 Digitalkhatt.
  <https://github.com/DigitalKhatt/medinamushafanalyzer>
- **Grammar:** Quranic Arabic Corpus morphology v0.4 (GPL-3.0, © 2011 Kais Dukes,
  <http://corpus.quran.com>), packaged as a modified copy; it builds on Tanzil Quran Text
  (Uthmani 1.0.2, CC BY-ND 3.0).
- **Page-turn animation:** Based on [page_turn_animation](https://github.com/resengi/page_turn_animation)
  by resengi (MIT license; see `packages/page_turn_animation/LICENSE`), vendored locally and
  modified so backward drags follow the finger.
- **Flexoki themes:** The Daylight and Midnight palettes are adapted from
  [Flexoki](https://github.com/kepano/flexoki) by Steph Ango, MIT license. Midnight uses
  pure `#000000` for AMOLED screens.
- **Gruvbox themes:** The Sunset and Evening palettes are adapted from
  [Gruvbox](https://github.com/morhetz/gruvbox) by Pavel Pertsev (morhetz), MIT license.
- **Icons:** The highlight pen icon is from [Lucide](https://lucide.dev) (ISC license; see
  `assets/icons/LICENSE-lucide.txt`).
- **Fonts:** Amiri (SIL OFL 1.1, license in `assets/fonts/OFL.txt`) for Arabic UI; KFGQPC
  Uthmanic Hafs V22 from [fonts.quran.ws](https://fonts.quran.ws/fonts/uthmanic-hafs-v22/)
  for ayah text.
