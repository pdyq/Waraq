import 'package:flutter_test/flutter_test.dart';
import 'package:waraq/audio/timeline.dart';
import 'package:waraq/content/models.dart';

void main() {
  final segments = [
    const AudioSegment(
      ayah: 1,
      startMs: 0,
      endMs: 4000,
      words: [
        WordSegment(position: 1, startMs: 0, endMs: 1500),
        WordSegment(position: 2, startMs: 1500, endMs: 4000),
      ],
    ),
    const AudioSegment(ayah: 2, startMs: 4000, endMs: 9000),
  ];

  test('maps positions to ayah and word', () {
    final timeline = ChapterTimeline(segments);
    expect(timeline.at(const Duration(milliseconds: 900))?.ayah, 1);
    expect(timeline.at(const Duration(milliseconds: 900))?.wordPosition, 1);
    expect(timeline.at(const Duration(milliseconds: 2000))?.wordPosition, 2);
    expect(timeline.at(const Duration(milliseconds: 6000))?.ayah, 2);
  });

  test('boundaries are inclusive of the segment start', () {
    final timeline = ChapterTimeline(segments);
    expect(timeline.at(const Duration(milliseconds: 4000))?.ayah, 1);
    expect(timeline.at(const Duration(milliseconds: 4001))?.ayah, 2);
  });

  test('clamps outside the timeline', () {
    final timeline = ChapterTimeline(segments);
    expect(timeline.at(const Duration(milliseconds: 12000))?.ayah, 2);
  });

  test('finds the start of an ayah', () {
    final timeline = ChapterTimeline(segments);
    expect(timeline.segmentStartFor(2), 4000);
    expect(timeline.segmentStartFor(99), 0);
  });

  test('empty timeline yields no cursor', () {
    final timeline = ChapterTimeline(const []);
    expect(timeline.isEmpty, isTrue);
    expect(timeline.at(Duration.zero), isNull);
  });

  test('sorts unsorted segments', () {
    final timeline = ChapterTimeline([segments[1], segments[0]]);
    expect(timeline.startMs, 0);
    expect(timeline.endMs, 9000);
  });
}
