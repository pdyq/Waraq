import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:waraq/audio/download_manager.dart';
import 'package:waraq/data/database.dart';

void main() {
  test('parses the total from a content-range header', () {
    expect(totalBytesFromContentRange('bytes 0-1023/4096'), 4096);
    expect(totalBytesFromContentRange('bytes 1024-2047/4096'), 4096);
  });

  test('returns null for missing or open-ended ranges', () {
    expect(totalBytesFromContentRange(null), isNull);
    expect(totalBytesFromContentRange('bytes 0-1023/*'), isNull);
    expect(totalBytesFromContentRange('garbage'), isNull);
  });

  test('download state round trips through the database value', () {
    for (final state in DownloadState.values) {
      expect(DownloadStateX.fromDb(state.name), state);
    }
    expect(DownloadStateX.fromDb('unknown'), DownloadState.failed);
  });

  test('only complete is a terminal success state', () {
    expect(DownloadState.complete.isTerminal, isTrue);
    expect(DownloadState.failed.isTerminal, isTrue);
    expect(DownloadState.downloading.isTerminal, isFalse);
    expect(DownloadState.queued.isTerminal, isFalse);
    expect(DownloadState.paused.isTerminal, isFalse);
  });

  test('keys are unique per reciter and chapter', () {
    expect(downloadKey(7, 1), '7/1');
    expect(downloadKey(7, 1), isNot(downloadKey(7, 2)));
  });

  test('downloads keep the verse timings they were saved with', () {
    final db = WaraqDb.inMemory();
    final manager = DownloadManager(db: db, dio: Dio());
    const segments = '[{"a":1,"s":0,"e":1200,'
        '"w":[{"p":1,"s":0,"e":400},{"p":2,"s":400,"e":800}]},'
        '{"a":2,"s":1200,"e":2600,"w":[]}]';
    db.db.execute(
      'INSERT INTO downloads(reciter, chapter, path, bytes, state, progress, '
      'segments) VALUES(?, ?, ?, ?, ?, ?, ?)',
      [3, 1, '/tmp/001.mp3', 10, 'complete', 1.0, segments],
    );
    db.db.execute(
      'INSERT INTO downloads(reciter, chapter, path, bytes, state, progress) '
      'VALUES(?, ?, ?, ?, ?, ?)',
      [3, 2, '/tmp/002.mp3', 10, 'complete', 1.0],
    );

    final first = manager.record(3, 1)!;
    expect(first.segments, hasLength(2));
    expect(first.segments.first.ayah, 1);
    expect(first.segments.first.startMs, 0);
    expect(first.segments.first.endMs, 1200);
    expect(first.segments.first.words, hasLength(2));
    expect(first.segments.first.words.last.position, 2);
    expect(first.segments.last.ayah, 2);
    expect(first.segments.last.words, isEmpty);

    expect(manager.record(3, 2)!.segments, isEmpty);
    db.close();
  });
}
