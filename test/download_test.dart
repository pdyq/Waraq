import 'package:flutter_test/flutter_test.dart';
import 'package:waraq/audio/download_manager.dart';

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
}
