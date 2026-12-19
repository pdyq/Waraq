# Translating Waraq

Waraq's interface strings live in Flutter ARB files under `lib/l10n/`. Quran
translations, tafsir, word-by-word glosses and the mus'haf itself are content
editions downloaded separately and are **not** part of UI localization.

Current UI locales:

| Locale tag | Files | Native name | Status |
| --- | --- | --- | --- |
| `en` | `app_en.arb` | English | Template / reviewed |
| `ar` | `app_ar.arb` | العربية | Reviewed |
| `zh-Hant` | `app_zh.arb` + `app_zh_Hant.arb` | 中文 | Traditional Chinese, reviewed |

Settings store canonical **BCP 47** tags such as `zh-Hant`. Flutter's ARB filenames
use underscores: all Traditional Chinese strings live in the base
`app_zh.arb`, while `app_zh_Hant.arb` is a minimal `{"@@locale": "zh_Hant"}`
registration file so Flutter registers the `zh-Hant` script locale and
generates `AppLocalizationsZhHant extends AppLocalizationsZh` without
duplicating translations. The language picker is built from the tags in
`kLocaleNativeNames`, so `zh-Hant` appears as 中文 and the bare `zh` fallback is
not offered. A bare `zh` preference is migrated to the single registered
`zh-*` locale.

## Adding or updating a translation

1. Copy `lib/l10n/app_en.arb` to `lib/l10n/app_<locale>.arb`. Match the
   filename and `@@locale` exactly, e.g. `app_fr.arb` with `"@@locale": "fr"`.
   ARB filenames use underscores for script/region subtags (`app_zh_Hant.arb`,
   `app_pt_BR.arb`); settings and `kLocaleNativeNames` use canonical BCP 47
   tags (`zh-Hant`, `pt-BR`). Flutter's `gen-l10n` requires a base language ARB
   whenever a script/region variant exists. Keep the full strings in the base
   file (as `zh-Hant` does in `app_zh.arb`) and make the variant a
   `{"@@locale": "..."}` registration stub if the base strings already fit, or
   put full reviewed overrides in the variant when they differ.
2. Translate only the string values. Keep every JSON key exactly as it is and
   leave `@key` metadata untouched. Preserve placeholders such as `{version}`,
   `{page}`, `{from}`, `{count}` and ICU plural/select syntax exactly.
3. Do not translate Quran text, surah names, tafsir, translation credits,
   edition names, URLs, licence names, or the literal numeral samples `0123`
   and `٠١٢٣`.
4. Add the native display name to `kLocaleNativeNames` in
   `lib/l10n/locale_names.dart`, keyed by the canonical BCP 47 tag, e.g.
   `'fr': 'Français'`. The map order is the language-picker order. Only tags
   listed there are offered; a bare base fallback such as `zh` stays hidden.
5. **AI or unreviewed translations:** add the locale tag to
   `kExperimentalUiLocales` in `lib/l10n/locale_names.dart`. While that set is
   non-empty, the **Experimental UI Translation** switch appears under
   Settings → Translation and experimental locales are hidden until the user
   turns it on. After a fluent speaker has reviewed the file, remove the tag so
   it is always offered. Turning the setting off while an experimental language
   is active falls back to English. The set is currently empty (Chinese is
   reviewed), so the switch is hidden until a future unreviewed locale is added.
6. Regenerate and verify:

   ```sh
   fvm flutter gen-l10n
   fvm flutter analyze
   fvm flutter test
   ```

   `test/localization_test.dart` checks that every full ARB has the same keys
   and placeholders as `app_en.arb`, that its `@@locale` matches its filename,
   that registration-only script variants have a base fallback file, and that
   every offered locale has a native name in `kLocaleNativeNames`.
7. Run the app, enable Experimental UI Translation if needed, switch language
   in Settings, and check long labels, dialogs, sheets, onboarding, the mushaf
   controls and dialogs. Attach screenshots to your pull request when possible.

## Locale tags and code

- `uiLanguage` in `WaraqSettings` stores the canonical BCP 47 tag from the
  table above (`zh-Hant`, not `zh` or `zh_Hant`). Use `localeTag`,
  `localeFromTag` and `normalizeUiLanguage` in `lib/l10n/locale_names.dart`
  rather than calling `Locale(...)` directly; the helpers accept underscores
  and any casing and fall back to English for unknown tags.
- `availableUiLocaleIds(includeExperimental: ...)` is the single source for
  language pickers (Settings and the welcome guide). Do not hard-code locale
  lists in widgets.
- `isArabicUi(context)` drives Arabic-only behavior (for example Arabic-only
  surah names and hiding romanization). Arabic right-to-left layout also relies
  on the app locale; a new RTL locale needs its own manual audit, and likely a
  dedicated UI font instead of `kArabicFontFamily` (Amiri).
- **Numerals:** UI text is converted by `localizeNumerals` /
  `NumeralScope` according to the Western/Eastern setting. Do not bake ASCII
  digits into new localized strings when a placeholder can be used; if a label
  contains dynamic numbers, wrap the final string at the display site.
- **Grammar labels** (class, case, mood, etc.) currently live in
  `lib/content/grammar.dart` with English and Arabic labels and fall back to
  English for other UI locales. They are separate from ARB strings and are a
  known follow-up if a locale needs translated grammar terminology.
- **Quran content** additions (translations, tafsir, word-by-word) are handled
  by content editions and Content Sync, not by ARB files.

## Guidelines

- Keep wording short; settings subtitles and segmented controls are tight.
- **Never concatenate a localized word with a value in code.** Use a template key
  with named placeholders so each language can choose its own word order, e.g.
  `pageLabel` is `Page {page}` in English and `第 {page} 頁` in Traditional
  Chinese (so 600 becomes `第 600 頁`, not `頁 600`). Pass raw numbers through
  `localizeNumerals` at the display site, or localize the final formatted string.
  Existing templates include `pageLabel`, `pageRangeLabel`, `juzLabel`,
  `ayahCount`, `surahAyahMessage`, `surahAyahLabel`, `ayahWithPage`,
  `lastSyncValue`, `downloadFailedWith`, and `playbackErrorWith`. If you need a
  new combined label, add a new key rather than joining two ARB strings.
- Match the app's American English spelling in `app_en.arb` (`color`, not
  `colour`) when adding new English strings, and add them to `app_en.arb` first.
- Missing keys fall back to the template locale (`app_en.arb`) automatically,
  so a partial translation is still welcome — list any untranslated keys in
  your PR.
- For Arabic or other RTL languages, test Arabic script inside `Directionality`
  sensitive widgets (ayah references use bidi isolates already).
- Report typos or suggest better source wording in an issue at
  <https://github.com/pdyq/Waraq/issues>.

## Credits

Thank you to everyone translating Waraq. Mention your name and locale in the
pull request if you would like to be credited in About and the release notes.
