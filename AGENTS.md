# AGENTS.md

Rules for anyone (human or agent) changing this repo.

## Commands

Always use FVM. Plain `flutter`/`dart` are not installed.

```
fvm flutter pub get
fvm flutter gen-l10n
fvm flutter analyze
fvm flutter test
fvm dart run tool/build_search_index.dart
```

Finish a task only when `fvm flutter analyze` and `fvm flutter test` pass.

## Boundaries

- `qvp_flutter` may be imported **only** inside `lib/mushaf/engine/`. Everything else talks to
  `MushafEngine`, `MushafPageHandle`, and `MushafAtlas`.
- The Quran Foundation `client_secret` never appears in `lib/`, tests, assets, or docs. Only the
  Worker holds it; the app gets content through `WARAQ_API`.
- Offline copies of QF resources come from Content Sync only (`lib/content/sync_service.dart`).
  Do not add a bulk downloader for translations or tafsir.
- Do not ship `.qvl` letter layers or any dataset without recording its licence in `README.md`
  and the About screen. The Quranic Arabic Corpus morphology (GPL-3.0, © Kais Dukes) is bundled
  for grammar labels; keep its attribution and the corpus.quran.com link in README and About.
- Never commit `assets/qvp/pages/`, `atlas.qva`, `search_index.json`, or `.cache/`.

## Conventions

- State: Riverpod providers in `lib/app/providers.dart`. No global singletons.
- Persistence: sqlite (`lib/data/database.dart`). One source of truth, with `PRAGMA user_version`
  migrations.
- Strings: `lib/l10n/*.arb`; regenerate with `fvm flutter gen-l10n` after edits.
- Arabic text direction: set `textDirection` explicitly on Arabic widgets; never rely on locale.
- Page turns are RTL: swipe left advances to the next spread.
- New pure logic (spread math, normalization, timelines, settings) needs a test in `test/`.
