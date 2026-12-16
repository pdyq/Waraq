import 'dart:ui' show Color;

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../audio/audio_controller.dart';
import '../audio/download_manager.dart';
import '../audio/playback_range.dart';
import '../core/refs.dart';
import '../data/audio_resume.dart';
import '../data/bookmarks.dart';
import '../data/database.dart';
import '../data/settings.dart';
import '../data/settings_repository.dart';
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
}

@immutable
class ReaderState {
  const ReaderState({
    this.page = 1,
    this.chromeVisible = false,
    this.activeAyah,
  });

  final int page;
  final bool chromeVisible;
  final AyahRef? activeAyah;

  int get spreadIndex => spreadIndexForPage(page);

  ReaderState copyWith({
    int? page,
    bool? chromeVisible,
    AyahRef? activeAyah,
    bool clearAyah = false,
  }) {
    return ReaderState(
      page: page ?? this.page,
      chromeVisible: chromeVisible ?? this.chromeVisible,
      activeAyah: clearAyah ? null : (activeAyah ?? this.activeAyah),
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
    state = state.copyWith(
      chromeVisible: !state.chromeVisible,
      clearAyah: true,
    );
  }

  void showChrome() {
    state = state.copyWith(chromeVisible: true);
  }

  void hideChrome() {
    state = state.copyWith(chromeVisible: false);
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

enum GuideStep { controls, jump, player, ayah, words }

@immutable
class GuideState {
  const GuideState({this.active = false, this.step});

  final bool active;
  final GuideStep? step;

  bool get visible => active && step != null;
}

/// Hands-on first-run guide. Steps advance when the reader performs the
/// gesture, and can also be skipped or stepped through from the bubble.
final gestureGuideProvider =
    StateNotifierProvider<GestureGuideController, GuideState>(
  (ref) => GestureGuideController(ref),
);

class GestureGuideController extends StateNotifier<GuideState> {
  GestureGuideController(this.ref) : super(const GuideState());

  final Ref ref;

  void start() {
    ref.read(readerProvider.notifier).hideChrome();
    state = const GuideState(active: true, step: GuideStep.controls);
  }

  void next() {
    final step = state.step;
    if (!state.active || step == null) return;
    final nextStep = switch (step) {
      GuideStep.controls => GuideStep.jump,
      GuideStep.jump => GuideStep.player,
      GuideStep.player => GuideStep.ayah,
      GuideStep.ayah => null,
      GuideStep.words => null,
    };
    if (nextStep == null) {
      _finish();
      return;
    }
    state = GuideState(active: true, step: nextStep);
    if (nextStep == GuideStep.jump || nextStep == GuideStep.player) {
      ref.read(readerProvider.notifier).showChrome();
    }
  }

  void skip() => _finish();

  void reportControlsShown() {
    if (state.active && state.step == GuideStep.controls) next();
  }

  void reportJumpOpened() {
    if (state.active && state.step == GuideStep.jump) next();
  }

  void reportPlayerOpened() {
    if (state.active && state.step == GuideStep.player) next();
  }

  void reportAyahOpened() {
    if (state.active && state.step == GuideStep.ayah) {
      state = const GuideState(active: true, step: GuideStep.words);
    }
  }

  void reportAyahClosed() {
    if (state.active && state.step == GuideStep.words) {
      state = const GuideState(active: true, step: GuideStep.ayah);
      ref.read(readerProvider.notifier).showChrome();
    }
  }

  void reportWordsToggled() {
    if (state.active && state.step == GuideStep.words) _finish();
  }

  void _finish() {
    if (!state.active) return;
    state = const GuideState();
    ref.read(settingsProvider.notifier).setGestureHintsSeen(true);
  }
}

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
