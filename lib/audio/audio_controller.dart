import 'dart:async';

import 'package:audio_service/audio_service.dart';
import 'package:flutter/foundation.dart';
import 'package:just_audio/just_audio.dart';

import '../content/models.dart';
import '../content/qf_client.dart';
import 'download_manager.dart';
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
    this.error,
    this.buffering = false,
  });

  final int? chapter;
  final int? reciter;
  final bool playing;
  final Duration position;
  final Duration duration;
  final AudioCursor? cursor;
  final String? error;
  final bool buffering;

  PlaybackSnapshot copyWith({
    int? chapter,
    int? reciter,
    bool? playing,
    Duration? position,
    Duration? duration,
    AudioCursor? cursor,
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
      cursor: cursor ?? this.cursor,
      error: clearError ? null : (error ?? this.error),
      buffering: buffering ?? this.buffering,
    );
  }
}

class WaraqAudioHandler extends BaseAudioHandler with SeekHandler {
  WaraqAudioHandler(this.player) {
    player.playbackEventStream.listen(
      _broadcast,
      onError: (Object error, StackTrace stack) {},
    );
  }

  final AudioPlayer player;

  void _broadcast(PlaybackEvent event) {
    playbackState.add(
      PlaybackState(
        controls: [
          if (player.playing) MediaControl.pause else MediaControl.play,
        ],
        systemActions: const {MediaAction.seek},
        androidCompactActionIndices: const [0],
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
        queueIndex: event.currentIndex,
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
  Future<void> stop() async {
    await player.stop();
    await super.stop();
  }
}

class AudioController {
  AudioController({
    required this.handler,
    required this.client,
    required this.downloads,
  }) {
    _positionSub = handler.player.positionStream.listen(_onPosition);
    handler.player.playerStateStream.listen((state) {
      _emit(
        _snapshot.copyWith(
          playing: state.playing,
          buffering: state.processingState == ProcessingState.buffering ||
              state.processingState == ProcessingState.loading,
        ),
      );
    });
    handler.player.durationStream.listen((duration) {
      if (duration != null) _emit(_snapshot.copyWith(duration: duration));
    });
  }

  final WaraqAudioHandler handler;
  final QfClient client;
  final DownloadManager downloads;

  PlaybackSnapshot _snapshot = const PlaybackSnapshot();
  final StreamController<PlaybackSnapshot> _states =
      StreamController.broadcast();
  ChapterTimeline _timeline = ChapterTimeline(const []);
  StreamSubscription<Duration>? _positionSub;

  PlaybackSnapshot get snapshot => _snapshot;

  Stream<PlaybackSnapshot> get states => _states.stream;

  Future<void> playChapter(
    int chapter, {
    required int reciter,
    int? startAyah,
  }) async {
    try {
      _emit(_snapshot.copyWith(
        chapter: chapter,
        reciter: reciter,
        buffering: true,
        clearError: true,
      ));

      final local = await downloads.localPath(reciter, chapter);
      final audio = local == null
          ? await client.chapterAudio(reciter, chapter)
          : ChapterAudio(
              reciter: reciter,
              chapter: chapter,
              url: local,
              segments: const [],
            );
      _timeline = ChapterTimeline(audio.segments);

      await handler.player.setUrl(audio.url);
      handler.mediaItem.add(
        MediaItem(
          id: '$reciter/$chapter',
          title: 'Surah $chapter',
          artist: 'Reciter $reciter',
        ),
      );

      final startMs = startAyah == null
          ? 0
          : _timeline.segmentStartFor(startAyah);
      if (startMs > 0) {
        await handler.player.seek(Duration(milliseconds: startMs));
      }
      _emit(_snapshot.copyWith(
        chapter: chapter,
        reciter: reciter,
        buffering: false,
        clearError: true,
      ));
      unawaited(handler.player.play());
    } on ContentUnavailable catch (error) {
      _emit(_snapshot.copyWith(buffering: false, error: error.message));
    } on Object catch (error) {
      _emit(_snapshot.copyWith(buffering: false, error: error.toString()));
    }
  }

  Future<void> playAyah(int chapter, int ayah, {required int reciter}) {
    return playChapter(chapter, reciter: reciter, startAyah: ayah);
  }

  Future<void> toggle() async {
    if (handler.player.playing) {
      await handler.player.pause();
    } else {
      await handler.player.play();
    }
  }

  Future<void> seekToAyah(int ayah) async {
    if (_timeline.isEmpty) return;
    await handler.player.seek(
      Duration(milliseconds: _timeline.segmentStartFor(ayah)),
    );
  }

  Future<void> setSpeed(double speed) => handler.player.setSpeed(speed);

  void _onPosition(Duration position) {
    final cursor = _timeline.at(position);
    _emit(_snapshot.copyWith(
      position: position,
      cursor: cursor ?? _snapshot.cursor,
    ));
  }

  void _emit(PlaybackSnapshot snapshot) {
    _snapshot = snapshot;
    if (!_states.isClosed) _states.add(snapshot);
  }

  Future<void> dispose() async {
    await _positionSub?.cancel();
    await _states.close();
    await handler.player.dispose();
  }
}
