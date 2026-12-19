import 'dart:async';

import 'package:audio_service/audio_service.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:just_audio/just_audio.dart';

import '../content/models.dart';
import '../content/qf_client.dart';
import '../data/audio_resume.dart';
import '../core/quran_meta.dart';
import 'download_manager.dart';
import 'playback_range.dart';
import 'timeline.dart';

@immutable
class PlaybackSnapshot {
  const PlaybackSnapshot({
    this.chapter,
    this.reciter,
    this.playing = false,
    this.position = Duration.zero,
    this.duration = Duration.zero,
    this.cursor,
    this.range,
    this.error,
    this.buffering = false,
  });

  final int? chapter;
  final int? reciter;
  final bool playing;
  final Duration position;
  final Duration duration;
  final AudioCursor? cursor;
  final PlaybackRange? range;
  final String? error;
  final bool buffering;

  PlaybackSnapshot copyWith({
    int? chapter,
    int? reciter,
    bool? playing,
    Duration? position,
    Duration? duration,
    AudioCursor? cursor,
    bool clearCursor = false,
    PlaybackRange? range,
    bool clearRange = false,
    String? error,
    bool? buffering,
    bool clearError = false,
  }) {
    return PlaybackSnapshot(
      chapter: chapter ?? this.chapter,
      reciter: reciter ?? this.reciter,
      playing: playing ?? this.playing,
      position: position ?? this.position,
      duration: duration ?? this.duration,
      cursor: clearCursor ? null : (cursor ?? this.cursor),
      range: clearRange ? null : (range ?? this.range),
      error: clearError ? null : (error ?? this.error),
      buffering: buffering ?? this.buffering,
    );
  }
}

class WaraqAudioHandler extends BaseAudioHandler with SeekHandler {
  WaraqAudioHandler(this.player) {
    player.playbackEventStream.listen(
      (_) => publishState(),
      onError: (Object error, StackTrace stack) {},
    );
  }

  final AudioPlayer player;

  /// Cover artwork shown on the lock screen and media panel.
  Uri? artUri;

  Future<void> Function()? onSkipNext;
  Future<void> Function()? onSkipPrevious;
  Future<void> Function()? onStop;

  /// Pushes the current player state to the system media controls. Controls
  /// include one-ayah stepping and stop; the compact Android view keeps
  /// previous / play-pause / next.
  void publishState() {
    if (mediaItem.value == null) return;
    playbackState.add(
      PlaybackState(
        controls: [
          MediaControl.skipToPrevious,
          if (player.playing) MediaControl.pause else MediaControl.play,
          MediaControl.skipToNext,
          MediaControl.stop,
        ],
        systemActions: const {MediaAction.seek},
        androidCompactActionIndices: const [0, 1, 2],
        processingState: switch (player.processingState) {
          ProcessingState.idle => AudioProcessingState.idle,
          ProcessingState.loading => AudioProcessingState.loading,
          ProcessingState.buffering => AudioProcessingState.buffering,
          ProcessingState.ready => AudioProcessingState.ready,
          ProcessingState.completed => AudioProcessingState.completed,
        },
        playing: player.playing,
        updatePosition: player.position,
        bufferedPosition: player.bufferedPosition,
        speed: player.speed,
        queueIndex: player.currentIndex,
      ),
    );
  }

  /// Clears the media controls without going through [stop], so internal
  /// resets do not re-enter the controller's stop callback.
  void resetState() {
    mediaItem.add(null);
    playbackState.add(
      PlaybackState(
        controls: const [],
        processingState: AudioProcessingState.idle,
        playing: false,
      ),
    );
  }

  @override
  Future<void> play() => player.play();

  @override
  Future<void> pause() => player.pause();

  @override
  Future<void> seek(Duration position) => player.seek(position);

  @override
  Future<void> skipToNext() async {
    await onSkipNext?.call();
  }

  @override
  Future<void> skipToPrevious() async {
    await onSkipPrevious?.call();
  }

  @override
  Future<void> stop() async {
    await player.stop();
    await super.stop();
    await onStop?.call();
  }
}

class AudioController {
  AudioController({
    required this.handler,
    required this.client,
    required this.downloads,
    String Function(int reciter)? reciterName,
    String Function()? uiLanguage,
    AudioResumeRepository? resumeRepository,
  })  : _reciterName = reciterName,
        _uiLanguage = uiLanguage,
        _resumeRepository = resumeRepository {
    final saved = _resumeRepository?.load();
    if (saved != null) {
      _snapshot = PlaybackSnapshot(
        chapter: saved.chapter,
        reciter: saved.reciter,
        position: Duration(milliseconds: saved.positionMs),
        cursor: saved.ayah == null ? null : AudioCursor(ayah: saved.ayah!),
      );
      _needsResumeLoad = true;
      _lastSavedResumeMs = saved.positionMs;
    }
    handler.onSkipNext = () => step(1);
    handler.onSkipPrevious = () => step(-1);
    handler.onStop = clear;
    _positionSub = handler.player.positionStream.listen(_onPosition);
    handler.player.playerStateStream.listen((state) {
      if (_wasPlaying && !state.playing) _saveResume();
      _wasPlaying = state.playing;
      _emit(
        _snapshot.copyWith(
          playing: state.playing,
          buffering: state.processingState == ProcessingState.buffering ||
              state.processingState == ProcessingState.loading,
        ),
      );
    });
    handler.player.durationStream.listen((duration) {
      if (duration != null && _snapshot.chapter != null) {
        _emit(_snapshot.copyWith(duration: duration));
      }
    });
    _processingSub = handler.player.processingStateStream.listen((state) {
      if (state == ProcessingState.completed) _onCompleted();
    });
  }

  final WaraqAudioHandler handler;
  final QfClient client;
  final DownloadManager downloads;
  final String Function(int reciter)? _reciterName;
  final String Function()? _uiLanguage;
  final AudioResumeRepository? _resumeRepository;
  bool _needsResumeLoad = false;
  bool _wasPlaying = false;
  int _lastSavedResumeMs = 0;

  PlaybackSnapshot _snapshot = const PlaybackSnapshot();
  final StreamController<PlaybackSnapshot> _states =
      StreamController.broadcast();
  ChapterTimeline _timeline = ChapterTimeline(const []);
  StreamSubscription<Duration>? _positionSub;
  StreamSubscription<ProcessingState>? _processingSub;
  PlaybackRange? _range;
  int? _rangeEndMs;
  bool _handlingEnd = false;
  bool _rangeCompleted = false;
  int _repeatsDone = 0;
  double _speed = 1.0;
  int _loadSeq = 0;
  bool _loading = false;
  bool _seeking = false;

  PlaybackSnapshot get snapshot => _snapshot;

  Stream<PlaybackSnapshot> get states => _states.stream;

  static bool _askedNotificationPermission = false;

  static Future<void> _ensureNotificationPermission() async {
    if (_askedNotificationPermission) return;
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return;
    _askedNotificationPermission = true;
    try {
      await const MethodChannel('app.waraq/system')
          .invokeMethod<bool>('requestNotificationPermission');
    } on Object {
      // Playback still works if the permission prompt is unavailable.
    }
  }

  Future<void> playChapter(
    int chapter, {
    required int reciter,
    int? startAyah,
    Duration? startPosition,
    PlaybackRange? range,
    bool autoplay = true,
  }) async {
    unawaited(_ensureNotificationPermission());
    final resumeCursor = startPosition != null ? _snapshot.cursor : null;
    final seq = ++_loadSeq;
    _loading = true;
    _range = range;
    _handlingEnd = false;
    _rangeCompleted = false;
    _repeatsDone = 0;
    _timeline = ChapterTimeline(const []);
    _rangeEndMs = null;
    try {
      _emit(_snapshot.copyWith(
        chapter: chapter,
        reciter: reciter,
        buffering: true,
        clearCursor: true,
        clearError: true,
        range: range,
        clearRange: range == null,
      ));

      final local = await downloads.localAudio(reciter, chapter);
      final audio = local ?? await client.chapterAudio(reciter, chapter);
      if (seq != _loadSeq) return;
      final timeline = ChapterTimeline(audio.segments);
      await handler.player.setUrl(audio.url);
      if (seq != _loadSeq) return;
      await handler.player.setSpeed(_speed);
      if (seq != _loadSeq) return;
      _timeline = timeline;
      _rangeEndMs = range != null &&
              range.toSurah == chapter &&
              !_timeline.isEmpty
          ? _timeline.segmentEndFor(range.toAyah)
          : null;

      final meta = surahMeta(chapter);
      handler.mediaItem.add(
        MediaItem(
          id: '$reciter/$chapter',
          album: 'Waraq',
          title: _uiLanguage?.call() == 'ar'
              ? meta.arabic
              : '${meta.latin} · ${meta.arabic}',
          artist: _reciterName?.call(reciter) ?? '',
          artUri: handler.artUri,
          duration: audio.duration,
        ),
      );
      handler.publishState();

      var startMs = startPosition != null
          ? startPosition.inMilliseconds.clamp(0, 1 << 40)
          : startAyah == null
              ? 0
              : _timeline.segmentStartFor(startAyah);
      final durationMs = audio.duration?.inMilliseconds ?? 0;
      if (durationMs > 0 && startMs >= durationMs) startMs = 0;
      final position = Duration(milliseconds: startMs);
      if (startMs > 0) {
        await handler.player.seek(position);
        if (seq != _loadSeq) return;
      }
      _needsResumeLoad = false;
      final hasStart = startAyah != null || startPosition != null;
      _emit(_snapshot.copyWith(
        chapter: chapter,
        reciter: reciter,
        buffering: false,
        position: position,
        duration: audio.duration ?? Duration.zero,
        clearError: true,
        cursor: hasStart
            ? (_timeline.at(position) ?? resumeCursor)
            : null,
        clearCursor: !hasStart,
        range: range,
        clearRange: range == null,
      ));
      _loading = false;
      _saveResume();
      if (autoplay) unawaited(handler.player.play());
    } on ContentUnavailable catch (error) {
      if (seq != _loadSeq) return;
      await _fail(error.message);
    } on Object catch (error) {
      if (seq != _loadSeq) return;
      await _fail(_friendlyError(error));
    } finally {
      if (seq == _loadSeq) _loading = false;
    }
  }

  String _friendlyError(Object error) {
    final text = error.toString();
    final cleaned = text.replaceFirst(
      RegExp(r'^[A-Za-z][A-Za-z0-9_]*Exception:?\s*'),
      '',
    );
    return cleaned.isEmpty ? text : cleaned;
  }

  void _saveResume() {
    final repository = _resumeRepository;
    final chapter = _snapshot.chapter;
    final reciter = _snapshot.reciter;
    if (repository == null ||
        chapter == null ||
        reciter == null ||
        _needsResumeLoad) {
      return;
    }
    repository.save(
      reciter,
      chapter,
      _snapshot.position.inMilliseconds,
      ayah: _snapshot.cursor?.ayah,
    );
    _lastSavedResumeMs = _snapshot.position.inMilliseconds;
  }

  Future<void> _fail(String message) async {
    _loading = false;
    _seeking = false;
    _needsResumeLoad = false;
    _range = null;
    _rangeEndMs = null;
    _handlingEnd = false;
    _rangeCompleted = false;
    _repeatsDone = 0;
    _timeline = ChapterTimeline(const []);
    try {
      await handler.player.stop();
    } on Object {
      // The failed load may have left the player in an unusable state.
    }
    handler.resetState();
    _emit(PlaybackSnapshot(error: message));
  }

  Future<void> playAyah(int chapter, int ayah, {required int reciter}) {
    return playChapter(chapter, reciter: reciter, startAyah: ayah);
  }

  Future<void> toggle() async {
    if (handler.player.playing) {
      await handler.player.pause();
      _saveResume();
      return;
    }
    if (_needsResumeLoad) {
      final chapter = _snapshot.chapter;
      final reciter = _snapshot.reciter;
      if (chapter != null && reciter != null) {
        await playChapter(
          chapter,
          reciter: reciter,
          startPosition: _snapshot.position,
        );
        return;
      }
    }
    final range = _range;
    if (_rangeCompleted && range != null) {
      _rangeCompleted = false;
      final reciter = _snapshot.reciter;
      if (_snapshot.chapter != range.fromSurah && reciter != null) {
        await playChapter(
          range.fromSurah,
          reciter: reciter,
          startAyah: range.fromAyah,
          range: range,
        );
        return;
      }
      await handler.player.seek(
        Duration(milliseconds: _timeline.segmentStartFor(range.fromAyah)),
      );
    }
    await handler.player.play();
  }

  Future<void> seekToAyah(int ayah) async {
    if (_needsResumeLoad) {
      final chapter = _snapshot.chapter;
      final reciter = _snapshot.reciter;
      if (chapter != null && reciter != null) {
        await playChapter(
          chapter,
          reciter: reciter,
          startAyah: ayah,
          autoplay: _snapshot.playing,
        );
      }
      return;
    }
    if (_timeline.isEmpty) return;
    _rangeCompleted = false;
    final position =
        Duration(milliseconds: _timeline.segmentStartFor(ayah));
    _seeking = true;
    try {
      await handler.player.seek(position);
      _emit(_snapshot.copyWith(
        position: position,
        cursor: _timeline.at(position) ?? AudioCursor(ayah: ayah),
      ));
    } finally {
      _seeking = false;
    }
  }

  Future<void> seekTo(Duration position) async {
    if (_needsResumeLoad) {
      final chapter = _snapshot.chapter;
      final reciter = _snapshot.reciter;
      if (chapter != null && reciter != null) {
        await playChapter(
          chapter,
          reciter: reciter,
          startPosition: position,
          autoplay: _snapshot.playing,
        );
      }
      return;
    }
    _rangeCompleted = false;
    _seeking = true;
    try {
      await handler.player.seek(position);
      _emit(_snapshot.copyWith(
        position: position,
        cursor: _timeline.at(position) ?? _snapshot.cursor,
      ));
    } finally {
      _seeking = false;
    }
  }

  /// Moves one ayah, wrapping across surah boundaries (1:1 ↔ 114:last).
  /// Stepping outside the active range drops the range.
  Future<void> step(int delta) async {
    final state = _snapshot;
    final chapter = state.chapter;
    final reciter = state.reciter;
    if (chapter == null || reciter == null) return;
    final currentAyah = state.cursor?.ayah ?? 1;
    final target = wrappedAyahStep(chapter, currentAyah, delta);
    final range = _range;
    final outside = range != null &&
        (compareAyahPositions(
                  target.surah,
                  target.ayah,
                  range.fromSurah,
                  range.fromAyah,
                ) <
                0 ||
            compareAyahPositions(
                  target.surah,
                  target.ayah,
                  range.toSurah,
                  range.toAyah,
                ) >
                0);
    if (outside) {
      _range = null;
      _rangeEndMs = null;
      _rangeCompleted = false;
    }
    if (target.surah == chapter) {
      _rangeCompleted = false;
      await seekToAyah(target.ayah);
      if (outside) _emit(_snapshot.copyWith(clearRange: true));
    } else {
      await playChapter(
        target.surah,
        reciter: reciter,
        startAyah: target.ayah,
        range: outside ? null : range,
        autoplay: state.playing,
      );
    }
  }

  /// Stops playback and forgets the chapter, cursor and range.
  Future<void> clear() async {
    _loadSeq++;
    _loading = false;
    _seeking = false;
    _needsResumeLoad = false;
    _resumeRepository?.clear();
    _lastSavedResumeMs = 0;
    _range = null;
    _rangeEndMs = null;
    _handlingEnd = false;
    _rangeCompleted = false;
    _repeatsDone = 0;
    _timeline = ChapterTimeline(const []);
    await handler.player.stop();
    handler.resetState();
    _emit(const PlaybackSnapshot());
  }

  Future<void> setSpeed(double speed) async {
    _speed = speed;
    await handler.player.setSpeed(speed);
  }

  /// Starts repeating the current ayah [times] times (null = forever).
  Future<void> repeatAyah({int? times}) async {
    final state = _snapshot;
    final chapter = state.chapter;
    final reciter = state.reciter;
    if (chapter == null || reciter == null) return;
    final ayah = state.cursor?.ayah ?? 1;
    await playChapter(
      chapter,
      reciter: reciter,
      startAyah: ayah,
      range: PlaybackRange(
        fromSurah: chapter,
        fromAyah: ayah,
        toSurah: chapter,
        toAyah: ayah,
        repeat: true,
        repeatCount: times,
      ),
      autoplay: true,
    );
  }

  /// Repeats the active range [times] times (null = forever).
  Future<void> repeatRange({int? times}) async {
    final state = _snapshot;
    final range = _range;
    final reciter = state.reciter;
    if (range == null || reciter == null) return;
    await playChapter(
      range.fromSurah,
      reciter: reciter,
      startAyah: range.fromAyah,
      range: range.copyWith(repeat: true, repeatCount: times, clearRepeatCount: times == null),
      autoplay: true,
    );
  }

  /// Stops repeating; playback continues normally from the current position.
  void clearRepeat() {
    if (_range == null && _snapshot.range == null) return;
    _range = null;
    _rangeEndMs = null;
    _rangeCompleted = false;
    _repeatsDone = 0;
    _emit(_snapshot.copyWith(clearRange: true));
  }

  void _onPosition(Duration position) {
    if (_snapshot.chapter == null || _loading || _seeking) return;
    final end = _rangeEndMs;
    if (end != null &&
        position.inMilliseconds >= end &&
        !_handlingEnd &&
        !_rangeCompleted) {
      unawaited(_handleRangeEnd());
    } else if (end == null &&
        _snapshot.duration > Duration.zero &&
        position >= _snapshot.duration &&
        !_handlingEnd &&
        !_rangeCompleted) {
      // Some streams stop emitting positions at the very end without a
      // ProcessingState.completed transition; roll over explicitly.
      _onCompleted();
      return;
    }
    final cursor = _timeline.at(position);
    _emit(_snapshot.copyWith(
      position: position,
      cursor: cursor ?? _snapshot.cursor,
    ));
    if ((position.inMilliseconds - _lastSavedResumeMs).abs() >= 5000) {
      _saveResume();
    }
  }

  /// The range's final ayah finished: loop back when repeating, else pause.
  Future<void> _handleRangeEnd() async {
    _handlingEnd = true;
    try {
      final range = _range;
      final reciter = _snapshot.reciter;
      final chapter = _snapshot.chapter;
      if (range != null &&
          range.repeat &&
          reciter != null &&
          range.shouldRepeatAgain(_repeatsDone + 1)) {
        _repeatsDone++;
        if (chapter == range.fromSurah) {
          await handler.player.seek(
            Duration(milliseconds: _timeline.segmentStartFor(range.fromAyah)),
          );
          await handler.player.play();
        } else {
          await playChapter(
            range.fromSurah,
            reciter: reciter,
            startAyah: range.fromAyah,
            range: range,
          );
        }
      } else {
        _rangeCompleted = true;
        await handler.player.pause();
      }
    } finally {
      _handlingEnd = false;
    }
  }

  void _onCompleted() {
    if (_handlingEnd || _rangeCompleted) return;
    _handlingEnd = true;
    unawaited(
      _advanceAfterCompletion().whenComplete(() {
        _handlingEnd = false;
      }),
    );
  }

  /// Plays endlessly by default: a finished surah rolls into the next one
  /// (wrapping at 114). A range advances through its surahs and only loops when
  /// marked repeat.
  Future<void> _advanceAfterCompletion() async {
    final chapter = _snapshot.chapter;
    final reciter = _snapshot.reciter;
    if (chapter == null || reciter == null) return;
    final range = _range;
    if (range == null) {
      await _playAdvance(chapter == 114 ? 1 : chapter + 1, reciter);
      return;
    }
    if (chapter < range.toSurah) {
      await _playAdvance(
        chapter + 1,
        reciter,
        startAyah: 1,
        range: range,
      );
      return;
    }
    if (range.repeat && range.shouldRepeatAgain(_repeatsDone + 1)) {
      _repeatsDone++;
      await _playAdvance(
        range.fromSurah,
        reciter,
        startAyah: range.fromAyah,
        range: range,
      );
    } else {
      _rangeCompleted = true;
      if (range.repeat) await handler.player.pause();
    }
  }

  /// Automatic transitions retry once: a single transient content failure
  /// should not stop an endless session.
  Future<bool> _playAdvance(
    int chapter,
    int reciter, {
    int? startAyah,
    PlaybackRange? range,
  }) async {
    for (var attempt = 0; attempt < 2; attempt++) {
      await playChapter(
        chapter,
        reciter: reciter,
        startAyah: startAyah,
        range: range,
      );
      if (_snapshot.error == null) return true;
      if (attempt == 0) {
        await Future<void>.delayed(const Duration(milliseconds: 1500));
      }
    }
    return false;
  }

  void _emit(PlaybackSnapshot snapshot) {
    _snapshot = snapshot;
    if (!_states.isClosed) _states.add(snapshot);
  }

  Future<void> dispose() async {
    _saveResume();
    await _positionSub?.cancel();
    await _processingSub?.cancel();
    await _states.close();
    await handler.player.dispose();
  }
}
