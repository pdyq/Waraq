import 'dart:ui' show Color;

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';

import '../audio/audio_controller.dart';
import '../audio/download_manager.dart';
import '../audio/playback_range.dart';
import '../core/refs.dart';
import '../data/audio_resume.dart';
import '../data/bookmarks.dart';
import '../data/database.dart';
import '../data/highlights.dart';
import '../data/settings.dart';
import '../data/storage_usage.dart';
import '../data/settings_repository.dart';
import '../l10n/locale_names.dart';
import '../content/content_repository.dart';
import '../content/grammar.dart';
import '../content/models.dart';
import '../content/sync_service.dart';
import '../content/qf_client.dart';
import '../mushaf/engine/mushaf_engine.dart';
import '../mushaf/engine/qvp_mushaf_engine.dart';
import '../mushaf/spread_math.dart';
import '../search/search_repository.dart';

final dbProvider = Provider<WaraqDb>(
  (ref) => throw StateError('dbProvider must be overridden in main()'),
);

/// Android's system accent colour. Refreshed when the app resumes.
final systemAccentProvider = StateProvider<Color?>((ref) => null);

final audioHandlerProvider = Provider<WaraqAudioHandler>(
  (ref) => throw StateError('audioHandlerProvider must be overridden in main()'),
);

final qfClientProvider = Provider<QfClient>((ref) => QfClient());

/// Whether the content service can be reached right now.
final contentReachableProvider = FutureProvider<bool>((ref) {
  return ref.watch(qfClientProvider).ping();
});

final contentRepositoryProvider = Provider<ContentRepository>(
  (ref) => ContentRepository(
    db: ref.watch(dbProvider),
    client: ref.watch(qfClientProvider),
  ),
);

/// The bundled Quranic Arabic Corpus morphology, loaded once and shared.
final grammarProvider = FutureProvider<GrammarData>((ref) {
  return GrammarData.load();
});

final searchRepositoryProvider = Provider<SearchRepository>(
  (ref) => SearchRepository(db: ref.watch(dbProvider)),
);

final mushafEngineProvider = Provider<MushafEngine>((ref) {
  final engine = QvpMushafEngine();
  ref.onDispose(engine.dispose);
  return engine;
});

final mushafReadyProvider = FutureProvider<void>((ref) async {
  final engine = ref.watch(mushafEngineProvider);
  await engine.init();
  await ref.watch(searchRepositoryProvider).ensureIndexed();
});

final pageHandleProvider =
    FutureProvider.family<MushafPageHandle, int>((ref, page) {
  return ref.watch(mushafEngineProvider).loadPage(page);
});

final settingsRepositoryProvider = Provider<SettingsRepository>(
  (ref) => SettingsRepository(ref.watch(dbProvider)),
);

final positionRepositoryProvider = Provider<PositionRepository>(
  (ref) => PositionRepository(ref.watch(dbProvider)),
);

/// Per-page tajweed mark-up for the mushaf; falls back to the local cache.
final tajweedPageProvider = FutureProvider.family<Map<String, String>, int>(
  (ref, page) => ref.watch(contentRepositoryProvider).pageTajweed(page),
);

final bookmarkRepositoryProvider = Provider<BookmarkRepository>(
  (ref) => BookmarkRepository(ref.watch(dbProvider)),
);

final bookmarksProvider =
    StateNotifierProvider<BookmarksController, List<Bookmark>>(
  (ref) => BookmarksController(ref.watch(bookmarkRepositoryProvider)),
);

final highlightRepositoryProvider = Provider<HighlightRepository>(
  (ref) => HighlightRepository(ref.watch(dbProvider)),
);

final highlightsProvider =
    StateNotifierProvider<HighlightsController, List<HighlightSpan>>(
  (ref) => HighlightsController(ref.watch(highlightRepositoryProvider)),
);

class HighlightsController extends StateNotifier<List<HighlightSpan>> {
  HighlightsController(this.repository) : super(repository.all());

  final HighlightRepository repository;

  /// Returns true when an existing entry was removed.
  bool toggleWord({
    required int page,
    required AyahRef ayah,
    required int word,
    required HighlightColor color,
  }) {
    final removed = repository.toggleWord(
      page: page,
      surah: ayah.surah,
      ayah: ayah.ayah,
      word: word,
      color: color,
    );
    state = repository.all();
    return removed != null;
  }

  void paintRange({
    required int page,
    required AyahRef startAyah,
    required int startWord,
    required AyahRef endAyah,
    required int endWord,
    required HighlightColor color,
  }) {
    repository.paintRange(
      page: page,
      startSurah: startAyah.surah,
      startAyah: startAyah.ayah,
      startWord: startWord,
      endSurah: endAyah.surah,
      endAyah: endAyah.ayah,
      endWord: endWord,
      color: color,
    );
    state = repository.all();
  }

  void remove(int id) {
    repository.remove(id);
    state = repository.all();
  }

  int removeForPages(Iterable<int> pages) {
    final count = repository.removeForPages(pages);
    state = repository.all();
    return count;
  }

  /// Rolls highlights back to a snapshot (cancel highlight mode).
  void restore(List<HighlightSpan> spans) {
    repository.replaceAll(spans);
    state = repository.all();
  }
}

/// Actual bytes used under the app support directory (DB + audio downloads).
final storageUsageProvider = FutureProvider.autoDispose<int>((ref) async {
  final dir = await getApplicationSupportDirectory();
  return appStorageBytes(dir.path);
});

class BookmarksController extends StateNotifier<List<Bookmark>> {
  BookmarksController(this.repository) : super(repository.all());

  final BookmarkRepository repository;

  void toggle(AyahRef ayah, {required int page}) {
    repository.toggle(ayah, page: page);
    state = repository.all();
  }

  void remove(String key) {
    repository.remove(key);
    state = repository.all();
  }

  void replaceAll(List<Bookmark> bookmarks) {
    repository.replaceAll(bookmarks);
    state = repository.all();
  }

  void reorder(int oldIndex, int newIndex) {
    if (newIndex > oldIndex) newIndex -= 1;
    final list = [...state];
    if (oldIndex < 0 || oldIndex >= list.length) return;
    if (newIndex < 0 || newIndex >= list.length) return;
    final item = list.removeAt(oldIndex);
    list.insert(newIndex, item);
    repository.saveOrder(list);
    state = repository.all();
  }
}


final settingsProvider =
    StateNotifierProvider<SettingsController, WaraqSettings>(
  (ref) => SettingsController(ref.watch(settingsRepositoryProvider)),
);

class SettingsController extends StateNotifier<WaraqSettings> {
  SettingsController(this.repository) : super(repository.load());

  final SettingsRepository repository;

  void update(WaraqSettings Function(WaraqSettings) transform) {
    state = transform(state);
    repository.save(state);
  }

  void setTheme(PaperTheme theme) => update((s) => s.copyWith(theme: theme));

  void setAppIcon(AppIconChoice choice) =>
      update((s) => s.copyWith(appIcon: choice));

  void setNumeralStyle(NumeralStyle style) =>
      update((s) => s.copyWith(numeralStyle: style));

  void setAlwaysShowPageNumber(bool value) =>
      update((s) => s.copyWith(alwaysShowPageNumber: value));

  void setTranslationEdition(int id) =>
      update((s) => s.copyWith(translationEdition: id));

  void setTafsirEdition(String language, int id) => update(
        (s) => s.copyWith(
          tafsirEditionByLanguage: {...s.tafsirEditionByLanguage, language: id},
        ),
      );

  void setReciter(int id) => update((s) => s.copyWith(reciter: id));

  void setWordsLanguage(String language) =>
      update((s) => s.copyWith(wordsLanguage: language));

  void setShowTransliteration(bool value) =>
      update((s) => s.copyWith(showTransliteration: value));

  void setGestureHintsSeen(bool value) =>
      update((s) => s.copyWith(gestureHintsSeen: value));

  void setTajweedColors(bool value) =>
      update((s) => s.withTajweedColors(value));

  void setTajweedMushaf(bool value) =>
      update((s) => s.withTajweedMushaf(value));

  void setTajweedAyahView(bool value) =>
      update((s) => s.withTajweedAyahView(value));

  void setAllowStretching(bool value) =>
      update((s) => s.copyWith(allowStretching: value));

  void setAutoSyncInterval(AutoSyncInterval value) =>
      update((s) => s.copyWith(autoSyncInterval: value));

  void setKeepScreenOn(bool value) =>
      update((s) => s.copyWith(keepScreenOn: value));

  void setFancyPageTurn(bool value) =>
      update((s) => s.copyWith(fancyPageTurn: value));

  void setExperimentalUiTranslation(bool value) => update((s) {
        final language = normalizeUiLanguage(
          s.uiLanguage,
          includeExperimental: value,
        );
        return s.copyWith(
          experimentalUiTranslation: value,
          uiLanguage: language,
        );
      });

  void setSecondTranslationEdition(int? id) =>
      update((s) => s.withSecondTranslationEdition(id));

  void setPlaybackSpeed(double speed) =>
      update((s) => s.copyWith(playbackSpeed: speed));

  void setHighlightColor(HighlightColor color) =>
      update((s) => s.copyWith(highlightColor: color.id));
}

@immutable
class ReaderState {
  const ReaderState({
    this.page = 1,
    this.chromeVisible = false,
    this.activeAyah,
    this.immersive = false,
    this.highlightMode = false,
  });

  final int page;
  final bool chromeVisible;
  final AyahRef? activeAyah;

  /// Fullscreen reading: system bars hidden while chrome is off.
  final bool immersive;

  /// Word highlight pen mode: chrome off, page turns locked.
  final bool highlightMode;

  int get spreadIndex => spreadIndexForPage(page);

  ReaderState copyWith({
    int? page,
    bool? chromeVisible,
    AyahRef? activeAyah,
    bool clearAyah = false,
    bool? immersive,
    bool? highlightMode,
  }) {
    return ReaderState(
      page: page ?? this.page,
      chromeVisible: chromeVisible ?? this.chromeVisible,
      activeAyah: clearAyah ? null : (activeAyah ?? this.activeAyah),
      immersive: immersive ?? this.immersive,
      highlightMode: highlightMode ?? this.highlightMode,
    );
  }
}

final readerProvider = StateNotifierProvider<ReaderController, ReaderState>(
  (ref) => ReaderController(ref)..restore(),
);

class ReaderController extends StateNotifier<ReaderState> {
  ReaderController(this.ref) : super(const ReaderState());

  final Ref ref;

  void restore() {
    final saved = ref.read(positionRepositoryProvider).load();
    if (saved != null) {
      state = state.copyWith(page: saved.page);
    }
  }

  void setPage(int page, {bool persist = true}) {
    final clamped = page.clamp(1, kMadaniPageCount);
    state = state.copyWith(page: clamped, clearAyah: true);
    if (persist) {
      ref.read(positionRepositoryProvider).save(
            clamped,
            ayahKey: ref
                .read(contentRepositoryProvider)
                .ayahKeyOnPage(clamped),
          );
    }
  }

  void toggleChrome() {
    if (state.highlightMode) return;
    state = state.copyWith(
      chromeVisible: !state.chromeVisible,
      clearAyah: true,
    );
  }

  void showChrome() {
    if (state.highlightMode) return;
    state = state.copyWith(chromeVisible: true);
  }

  void hideChrome() {
    state = state.copyWith(chromeVisible: false);
  }

  void setImmersive(bool value) {
    if (state.immersive == value) return;
    state = state.copyWith(immersive: value);
  }

  /// Pinch-out, even with chrome visible: hide chrome + system bars.
  void enterImmersive() {
    state = state.copyWith(
      immersive: true,
      chromeVisible: false,
      clearAyah: true,
    );
  }

  void enterHighlightMode() {
    state = state.copyWith(
      highlightMode: true,
      chromeVisible: false,
      clearAyah: true,
    );
  }

  void exitHighlightMode() {
    if (!state.highlightMode) return;
    state = state.copyWith(
      highlightMode: false,
      chromeVisible: true,
      clearAyah: true,
    );
  }

  void selectAyah(AyahRef ayah) {
    state = state.copyWith(activeAyah: ayah);
  }

  void clearAyah() {
    state = state.copyWith(clearAyah: true);
  }

}

final downloadManagerProvider = Provider<DownloadManager>((ref) {
  final manager = DownloadManager(
    db: ref.watch(dbProvider),
    dio: ref.watch(qfClientProvider).dio,
  );
  ref.onDispose(manager.dispose);
  return manager;
});

final audioResumeRepositoryProvider = Provider<AudioResumeRepository>(
  (ref) => AudioResumeRepository(ref.watch(dbProvider)),
);

final audioControllerProvider = Provider<AudioController>((ref) {
  final controller = AudioController(
    handler: ref.watch(audioHandlerProvider),
    client: ref.watch(qfClientProvider),
    downloads: ref.watch(downloadManagerProvider),
    resumeRepository: ref.watch(audioResumeRepositoryProvider),
    uiLanguage: () => ref.read(settingsProvider).uiLanguage,
    reciterName: (id) {
      final list = ref.read(recitersProvider).valueOrNull ?? kFallbackReciters;
      for (final reciter in list) {
        if (reciter.id == id) return reciter.name;
      }
      return kFallbackReciters.any((reciter) => reciter.id == id)
          ? kFallbackReciters.firstWhere((reciter) => reciter.id == id).name
          : '';
    },
  );
  ref.onDispose(controller.dispose);
  return controller;
});

/// Where recitation currently points: the ayah and, when the reciter's
/// segments give it, the word within that ayah.
@immutable
class PlaybackPosition {
  const PlaybackPosition({required this.ayah, this.word});

  final AyahRef ayah;
  final int? word;

  @override
  bool operator ==(Object other) =>
      other is PlaybackPosition && other.ayah == ayah && other.word == word;

  @override
  int get hashCode => Object.hash(ayah, word);
}

PlaybackPosition? _playbackPositionOf(PlaybackSnapshot state) {
  final chapter = state.chapter;
  final ayah = state.cursor?.ayah;
  if (chapter == null || ayah == null) return null;
  return PlaybackPosition(
    ayah: AyahRef(chapter, ayah),
    word: state.cursor?.wordPosition,
  );
}

final playbackPositionProvider = StreamProvider<PlaybackPosition?>((ref) {
  final controller = ref.watch(audioControllerProvider);
  Stream<PlaybackPosition?> positions() async* {
    yield _playbackPositionOf(controller.snapshot);
    await for (final state in controller.states) {
      yield _playbackPositionOf(state);
    }
  }

  return positions().distinct();
});

/// Whether the reader follows the recitation automatically. A deliberate page
/// change turns this off until the reader asks to follow again.
final followPlaybackProvider = StateProvider<bool>((ref) => true);

/// Hifz veil: hide the page text while recitation is active.
final hideTextWhilePlayingProvider = StateProvider<bool>((ref) => false);

/// The endpoint the reader is currently picking on the mushaf, if any.
final rangePickProvider = StateProvider<RangePick?>((ref) => null);

final jumpRequestProvider = StateProvider<JumpRequest?>((ref) => null);

/// A page jump. Chrome jumps are instant so the glass does not repaint over a
/// sliding mushaf; search jumps keep the animated turn.
@immutable
class JumpRequest {
  const JumpRequest(this.page, {this.animate = true});

  final int page;
  final bool animate;
}

@immutable
class PageInfo {
  const PageInfo({
    required this.page,
    this.surah,
    this.juz,
    this.firstAyahKey,
    this.lastAyahKey,
  });

  final int page;
  final int? surah;
  final int? juz;
  final String? firstAyahKey;
  final String? lastAyahKey;

  int? get firstAyah =>
      firstAyahKey == null ? null : int.tryParse(firstAyahKey!.split(':').last);

  int? get lastAyah =>
      lastAyahKey == null ? null : int.tryParse(lastAyahKey!.split(':').last);
}

final pageInfoProvider = Provider.family<PageInfo, int>((ref, page) {
  final atlas = ref.watch(mushafEngineProvider).atlas;
  final repository = ref.watch(contentRepositoryProvider);

  int? surah;
  for (var candidate = 1; candidate <= 114; candidate++) {
    if (atlas.pageOfSurah(candidate) > page) {
      surah = candidate - 1;
      break;
    }
  }
  surah ??= 114;

  final keys = repository.ayahKeysOnPage(page);
  return PageInfo(
    page: page,
    surah: surah,
    juz: atlas.juzOfPage(page),
    firstAyahKey: keys.isEmpty ? null : keys.first,
    lastAyahKey: keys.isEmpty ? null : keys.last,
  );
});

final editionsProvider =
    FutureProvider.family<List<Edition>, String>((ref, kind) {
  return ref.watch(contentRepositoryProvider).editions(kind);
});

const List<Reciter> kFallbackReciters = [
  Reciter(id: 7, name: 'Mishary Rashid Alafasy'),
  Reciter(id: 2, name: 'Abdul Basit Abdul Samad'),
  Reciter(id: 4, name: 'Abdurrahman As-Sudais'),
  Reciter(id: 5, name: 'Abu Bakr Ash-Shatri'),
  Reciter(id: 9, name: 'Mahmoud Khalil Al-Husary'),
];

final recitersProvider = FutureProvider<List<Reciter>>((ref) async {
  final client = ref.watch(qfClientProvider);
  if (!client.isConfigured) return kFallbackReciters;
  try {
    final list = await client.chapterReciters();
    return list.isEmpty ? kFallbackReciters : list;
  } on ContentUnavailable {
    return kFallbackReciters;
  }
});

final syncServiceProvider = Provider<SyncService>(
  (ref) => SyncService(
    db: ref.watch(dbProvider),
    client: ref.watch(qfClientProvider),
  ),
);

final downloadsProvider = StreamProvider<List<DownloadRecord>>((ref) async* {
  final manager = ref.watch(downloadManagerProvider);
  yield manager.all();
  await for (final _ in manager.changes) {
    yield manager.all();
  }
});
