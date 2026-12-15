import 'package:flutter/foundation.dart';

import '../content/models.dart';

@immutable
class AudioCursor {
  const AudioCursor({required this.ayah, this.wordPosition, this.offsetMs = 0});

  final int ayah;
  final int? wordPosition;
  final int offsetMs;

  @override
  bool operator ==(Object other) =>
      other is AudioCursor &&
      other.ayah == ayah &&
      other.wordPosition == wordPosition;

  @override
  int get hashCode => Object.hash(ayah, wordPosition);
}

class ChapterTimeline {
  ChapterTimeline(List<AudioSegment> segments)
      : _segments = [...segments]..sort((a, b) => a.startMs.compareTo(b.startMs));

  final List<AudioSegment> _segments;

  bool get isEmpty => _segments.isEmpty;

  int get startMs => _segments.isEmpty ? 0 : _segments.first.startMs;

  int get endMs => _segments.isEmpty ? 0 : _segments.last.endMs;

  AudioCursor? at(Duration position) {
    final ms = position.inMilliseconds;
    if (_segments.isEmpty) return null;
    if (ms < _segments.first.startMs) {
      return AudioCursor(ayah: _segments.first.ayah, offsetMs: ms);
    }
    for (final segment in _segments) {
      if (ms >= segment.startMs && ms < segment.endMs) {
        return AudioCursor(
          ayah: segment.ayah,
          wordPosition: _wordAt(segment, ms),
          offsetMs: ms - segment.startMs,
        );
      }
    }
    final last = _segments.last;
    return AudioCursor(ayah: last.ayah, offsetMs: ms - last.endMs);
  }

  int segmentStartFor(int ayah) {
    for (final segment in _segments) {
      if (segment.ayah == ayah) return segment.startMs;
    }
    return startMs;
  }

  int segmentEndFor(int ayah) {
    for (final segment in _segments) {
      if (segment.ayah == ayah) return segment.endMs;
    }
    return endMs;
  }

  int? _wordAt(AudioSegment segment, int ms) {
    int? current;
    for (final word in segment.words) {
      if (ms >= word.startMs && ms < word.endMs) return word.position;
      if (ms >= word.startMs) current = word.position;
    }
    return current;
  }
}
