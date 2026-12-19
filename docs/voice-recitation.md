# Voice recitation — planning notes for 0.4.0

Status: **research notes, not implemented**. Captured 2026-12-19.

## Candidate: TajweedFormer V4 (Quran Lab)

- 65M-parameter streaming phoneme model for Hafs 'an 'Asim recitation; runs on-device.
- Official Flutter plugin: `quranlab_tajweedformer` on pub.dev, wrapping the Android and
  Apple SDKs. Requirements: Flutter 3.41+, Android 8.0+ (arm64/armv7), iOS 15+ and Swift
  Package Manager. Waraq currently meets these (Flutter 3.50.3, minSdk 26, iOS 15, SPM).
- The SDK returns **evidence, not verdicts**: streamed decoded tokens (consonants, short and
  long vowels, word boundaries) with timings and confidence, plus raw per-frame heads
  (`log_probs`, `inter1_log_probs`, `timing_log_probs`, `gem`, `attr_*`, etc.).
- The SDK ships no scorer or ayah locator UI. `model.calibration` and `model.reference`
  (expected units of every ayah) travel with the model.
- First use downloads ~55.5 MB (68.4 MB on disk); needs a connection once, then works
  offline. Starts on the CPU engine; supported phones may fetch an NPU/Neural Engine build
  later. Default chunk is 320 ms (`c16_l64`); fastest is 160 ms (`c8_l64`, CPU only).

### Purpose 1 — detecting where the user is reciting: feasible, app-side work

- V4 does not emit an ayah ID. Waraq would fuzzy-match the decoded phoneme stream against
  expected phoneme sequences for all 6,236 ayat, allowing partial/prefix matches for
  starting mid-ayah and continuation across ayat.
- Only commit `settled` tokens and use a confidence window/hysteresis before moving the
  page. Expect roughly 3 updates/second at the default context.
- Some ayat share identical phoneme sequences (Quran Lab reports 282); context from the
  following words resolves most ambiguity. Quran Lab's published `quran-p2g` pipeline
  reports top-1 100% up to identical-text ayat (91.52% exact) on V4 test hypotheses, but it
  is a Python pipeline, not an app-ready Dart package.
- This mode should not show tajweed judgements — only locate and highlight.

### Purpose 2 — tajweed feedback: feasible, but must be conservative

- Never diff live decoded text or treat a single head as proof of a mistake.
- Score a completed take from the whole-take heads using the calibrated CTC likelihood
  test. Default to the `strict` preset (about 0.5% false-flag target per site); offer looser
  presets only as an opt-in later.
- While reciting, show what was heard; show possible differences after the take ends, as
  "what was heard vs the ayah", never as "you recited wrong".
- Respect calibration statuses: in V4, shadda is `off`, qalqalah is `experimental`, madd
  lazim is unreliable, muttasil is the weakest lengthening class, and ghunna/tafkheem have
  no validated thresholds. Phone recordings and children's voices are the weakest inputs.
- Expected recall at `strict` is modest (roughly a third of vowel mistakes and half of
  consonant mistakes in Quran Lab's measurements), so avoid promising complete correction.
- Add an honest disclaimer: automatic tajweed feedback can be wrong and does not replace a
  qualified teacher. Never present output as a religious ruling.

## Licensing, account and privacy constraints (NPL-1.3)

- Free for apps that run the model for learners on their devices. **No charging or ads on
  any feature powered by the model**, including subscriptions/paywalls. No using outputs to
  train/fine-tune/distill other models. Protected models run only through the official SDK.
  Licence is revocable and has share-alike/no-training terms. Check GPL compatibility
  before deep integration. Sign in at sdk.quranlab.ai with Hugging Face and register the
  Waraq apps (Android signing certificate digests; iOS bundle ID + App Attest).
- Keys are per app/platform. Keep `QURANLAB_KEY` out of the repo: git-ignored
  `quranlab.json` locally, CI secret for release builds, pass with
  `--dart-define-from-file`.
- The SDK sends anonymous daily counters/failure reports; its recording-sharing prompt is
  built in. Update `PRIVACY.md`, store data disclosures, About/licence notes, and add a
  settings row for `client.sharing.openSettings()`.
- iOS App Attest and Android hardware key attestation must be checked against Waraq's
  distribution (signed APK; unsigned/sideloaded IPA) during the spike.

## Suggested pre-work before building UI

1. Product scope: separate "Follow recitation" (locator only) from "Practice / Tajweed
   feedback" (opt-in, post-take, strict first). Decide whether playback listening/AEC is in
   scope for v1 (recommended: microphone only first).
2. Spike the plugin behind a `RecitationEngine` abstraction: sample clips, first-run
   download, offline after download, CPU fallback, latency/battery, attestation, Dart
   define key handling, and microphone permission text. Test on the Android phone, iPhone
   and iPad.
3. Prototype the locator in pure Dart with tests: expected-unit index over all ayat,
   fuzzy alignment, homophone ayat, mid-ayah start, continuation, slips, and page-follow
   hysteresis.
4. Prototype the scorer with the published calibration and test vectors; always verified
   against the loaded `model.calibration`, with no flags when calibration/reference is
   absent or for another riwaya.
5. Plan first-run UX (download size, offline, mic, privacy) and keep the feature behind an
   opt-in flag.

## Alternatives

- **Zipformer Quran 3.2 (Quran Lab, earlier):** openly published weights, own runtime via
  sherpa-onnx/Core ML; less accurate/older, still app-side locator and scorer; NPL terms
  still apply.
- **Muaalem / quran-transcript phonetizer / qdat_bench (obadx):** open research models;
  less mature for calibrated real-time tajweed feedback; more infrastructure and
  validation required.
- **Whisper/fine-tuned Quran ASR:** coarse verse location only; LM bias can correct
  mistakes, so unsuitable for tajweed feedback.

## Sources

- Model card: https://huggingface.co/Quran-Lab/tajweedformer-v4
- Flutter quick start: https://sdk.quranlab.ai/docs/quickstart/flutter
- Concepts (downloads/offline/NPU): https://sdk.quranlab.ai/docs/concepts
- Build your own feedback: https://sdk.quranlab.ai/docs/feedback
- Feedback engine and test vectors: https://sdk.quranlab.ai/docs/engine
- Keys: https://sdk.quranlab.ai/docs/keys
- Licence NPL-1.3 and access terms: https://sdk.quranlab.ai/licence
