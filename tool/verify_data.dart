import 'dart:convert';
import 'dart:io';

const int kExpectedAyahs = 6236;
const int kExpectedPages = 604;

Future<void> main() async {
  var failures = 0;

  void check(String label, bool ok, String detail) {
    final mark = ok ? 'ok  ' : 'FAIL';
    stdout.writeln('$mark $label: $detail');
    if (!ok) failures++;
  }

  final pagesDir = Directory('assets/qvp/pages');
  final pages = pagesDir.existsSync()
      ? pagesDir
          .listSync()
          .whereType<File>()
          .where((file) => RegExp(r'^\d{3}\.qvp$').hasMatch(file.uri.pathSegments.last))
          .length
      : 0;
  check('pages', pages == kExpectedPages, '$pages qvp files');

  final atlas = File('assets/qvp/atlas.qva');
  check(
    'atlas',
    atlas.existsSync() && atlas.lengthSync() > 0,
    atlas.existsSync() ? '${atlas.lengthSync()} bytes' : 'missing',
  );

  final versionFile = File('assets/qvp/VERSION.json');
  if (versionFile.existsSync()) {
    final decoded = jsonDecode(await versionFile.readAsString());
    check(
      'version',
      decoded is Map,
      decoded is Map ? '${decoded['source'] ?? decoded['data_version'] ?? 'unknown'}' : 'unreadable',
    );
  }

  final indexFile = File('assets/qvp/search_index.json');
  if (!indexFile.existsSync()) {
    check('search index', false, 'missing; run tool/build_search_index.dart');
  } else {
    final decoded = jsonDecode(await indexFile.readAsString());
    final ayahs = decoded is Map && decoded['ayahs'] is List
        ? (decoded['ayahs'] as List)
        : const [];
    final pagesInIndex = <int>{
      for (final record in ayahs)
        if (record is Map && record['p'] is int) record['p'] as int,
    };
    check('index ayahs', ayahs.length == kExpectedAyahs, '${ayahs.length}');
    check(
      'index pages',
      pagesInIndex.length == kExpectedPages,
      '${pagesInIndex.length}',
    );
    check(
      'index size',
      indexFile.lengthSync() > 1000000,
      '${(indexFile.lengthSync() / (1024 * 1024)).toStringAsFixed(1)} MB',
    );
  }

  if (failures > 0) {
    stderr.writeln('\n$failures check(s) failed.');
    exitCode = 1;
  } else {
    stdout.writeln('\nAll data checks passed.');
  }
}
