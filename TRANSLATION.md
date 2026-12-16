# Translating Waraq

Each UI locale lives in its own JSON file using Flutter's ARB format:
`lib/l10n/app_<code>.arb` (for example `app_en.arb` is the English template and
`app_ar.arb` is Arabic). Adding a locale only means adding one JSON file — no
Dart code changes are required.

## Adding or updating a translation

1. Copy `lib/l10n/app_en.arb` to `lib/l10n/app_<code>.arb` (use the ISO language
   code: `id`, `ur`, `tr`, `fr`, `bn`…).
2. Translate only the string values. Keep every JSON key exactly as it is, and
   leave `@key` metadata/placeholders intact (they are used by `gen-l10n`).
3. Preserve placeholders such as `{version}`, `{page}`, `{from}`, `{to}` and
   numbered plurals/ICU syntax exactly.
4. Do not translate Quran text, surah names, tafsir, translation credits,
   edition names, URLs, or licence names in the About screen.
5. Add the native language name to `lib/l10n/locale_names.dart`, e.g.
   `'id': 'Bahasa Indonesia'`. The Settings language picker is generated from
   `AppLocalizations.supportedLocales`, so the new locale appears as soon as
   its ARB file exists.
6. Regenerate and verify:

   ```sh
   fvm flutter gen-l10n
   fvm flutter analyze
   fvm flutter test
   ```

7. Run the app, switch the language in Settings, and check Arabic/RTL layouts,
   long labels, dialogs, sheets, and the mushaf controls. Attach screenshots to
   your pull request when possible.

## Guidelines

- Keep wording short; settings subtitles and segmented controls are tight.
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

Translators are credited in the About screen and release notes. Thank you!
