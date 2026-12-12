# Waraq

A mushaf-first Quran reader for Android and iOS, written in Flutter.

Waraq opens straight into the mushaf: no chrome, no page number, nothing but the page. One tap
brings the indicators back. Landscape phones and tablets read as a two-page spread. Long-pressing
an ayah opens a half-screen sheet with translation, tafsir, and word-by-word.

## What is in the repo

```
lib/
  app/            shell, router, theme, Riverpod providers
  mushaf/         engine wrapper, spreads, chrome, page slots
  ayah/           the three-tab ayah sheet
  navigation/     jump sheet, settings, about
  search/         offline Arabic search (normalization + FTS5)
  content/        Quran Foundation client, cache, Content Sync
  audio/          player, downloads, timeline, mini player
  data/           sqlite schema, settings, reading position
  core/           ayah/surah refs, surah metadata, spread math
tool/             bootstrap, page-data fetch, search index, data checks
worker/           Cloudflare Worker that holds the QF credentials
test/             unit tests for spread math, search, timeline, settings
assets/qvp/       mushaf pages (fetched, not committed)
```

## The two external sources

- **Mushaf pages** — [Quran Engine](https://quran.ws) vector pages of the KFGQPC Madani mushaf
  (Hafs, v4, 1441 AH), 604 pages. Code MIT; page data CC BY 4.0 with an in-app attribution waiver.
- **Translations, tafsir, word-by-word, audio** — Quran Foundation Content API v4. The API needs
  OAuth2 client credentials, and the credentials may not live in the app, so `worker/` proxies an
  allowlist of endpoints. QF's attribution line is on the About screen.

Search is fully local: it is built from the mushaf word data and never needs the network.

## Setup

Full hand-holding version is in the plan file; the short version:

```
brew tap leoafarias/fvm
brew install fvm
fvm install stable                                            # downloads the pinned SDK
xcode-select -s /Applications/Xcode.app/Contents/Developer   # iOS
brew install --cask android-studio                            # Android
```

Then:

```
./tool/bootstrap.sh
```

The script generates `android/` and `ios/`, pins `minSdk 26` / iOS 15, fetches `pub` packages,
downloads and verifies the 604 mushaf pages, builds the search index, and runs analyze + tests.

Useful flags: `--skip-data` (no download), `--skip-tests` (no analyze/test).

## Run

```
fvm flutter devices
fvm flutter run -d <device> --dart-define=WARAQ_API=https://<worker>.workers.dev
```

Without `WARAQ_API`, the mushaf and search still work; translation, tafsir, audio and content
sync stay offline.

The first iOS build downloads a 39 MB engine framework from GitHub, so it needs network once.

## Deploy the content proxy

See `worker/README.md`. Short version:

```
cd worker
npm install
npx wrangler login
npx wrangler secret put QF_CLIENT_ID
npx wrangler secret put QF_CLIENT_SECRET
npx wrangler deploy
```

## Tests

```
fvm flutter analyze
fvm flutter test
cd worker && npm test && npm run typecheck
```

`tool/verify_data.dart` checks the page count, atlas, and search index totals.

## Licensing notes

- Quran Foundation attribution is required: "Quran data provided by Quran Foundation." It lives in
  the About screen, together with every edition and reciter.
- Offline copies of QF resources are maintained with the Content Sync API and refreshed at least
  weekly; the app never builds offline copies from ordinary API responses.
- The mushaf pages keep their provenance in `assets/qvp/VERSION.json`. Do not add letter layers
  (`.qvl`) without adding the DigitalKhatt notice described in Quran Engine's `docs/DATA.md`.
- The Quranic Arabic Corpus (GPL) is deliberately absent from v1; see the plan's v1.1 notes.

## Troubleshooting

- `fvm: command not found` — install FVM first; plain `flutter` is not used in this repo.
- `xcodebuild: error: tool requires Xcode` — install Xcode from the App Store and rerun
  `sudo xcode-select -s /Applications/Xcode.app/Contents/Developer`.
- `CocoaPods not installed` — `brew install cocoapods`.
- `No such SDK` on Android — open Android Studio once, install SDK Platform 35 and Build-Tools.
- Blank pages — run `./tool/fetch_pages.sh`; `assets/qvp/pages/` must contain 604 files.
- Empty search — run `fvm dart run tool/build_search_index.dart`.
