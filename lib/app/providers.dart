import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../audio/audio_controller.dart';
import '../audio/download_manager.dart';
import '../core/refs.dart';
import '../data/database.dart';
import '../data/settings.dart';
import '../data/settings_repository.dart';
import '../content/content_repository.dart';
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

final audioHandlerProvider = Provider<WaraqAudioHandler>(
  (ref) => throw StateError('audioHandlerProvider must be overridden in main()'),
);

final qfClientProvider = Provider<QfClient>((ref) => QfClient());

final contentRepositoryProvider = Provider<ContentRepository>(
  (ref) => ContentRepository(
    db: ref.watch(dbProvider),
    client: ref.watch(qfClientProvider),
  ),
);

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
  Timer? _hideTimer;
  static const Duration autoHide = Duration(seconds: 4);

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
    if (state.chromeVisible) {
      hideChrome();
    } else {
      showChrome();
    }
  }

  void showChrome() {
    state = state.copyWith(chromeVisible: true);
    _hideTimer?.cancel();
    _hideTimer = Timer(autoHide, hideChrome);
  }

  void hideChrome() {
    _hideTimer?.cancel();
    state = state.copyWith(chromeVisible: false);
  }

  void selectAyah(AyahRef ayah) {
    state = state.copyWith(activeAyah: ayah, chromeVisible: false);
    _hideTimer?.cancel();
  }

  void clearAyah() {
    state = state.copyWith(clearAyah: true);
  }

  @override
  void dispose() {
    _hideTimer?.cancel();
    super.dispose();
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

final audioControllerProvider = Provider<AudioController>((ref) {
  final controller = AudioController(
    handler: ref.watch(audioHandlerProvider),
    client: ref.watch(qfClientProvider),
    downloads: ref.watch(downloadManagerProvider),
  );
  ref.onDispose(controller.dispose);
  return controller;
});

final jumpRequestProvider = StateProvider<int?>((ref) => null);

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
