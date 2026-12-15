import 'dart:convert';
import 'dart:io';

import 'package:waraq/search/normalize.dart';

const int kExpectedAyahs = 6236;
const int kExpectedPages = 604;

Future<void> main(List<String> args) async {
  final source = Directory(
    args.isNotEmpty ? args.first : '.cache/qvp/sidecars',
  );
  final output = File('assets/qvp/search_index.json');
  final qpcDir = Directory('assets/qvp/qpc')..createSync(recursive: true);

  if (!source.existsSync()) {
    stderr.writeln(
      'No sidecar directory at ${source.path}. Run tool/fetch_pages.sh first.',
    );
    exitCode = 1;
    return;
  }

  final files = source
      .listSync()
      .whereType<File>()
      .where((file) => file.path.endsWith('.words.json'))
      .toList()
    ..sort((a, b) => a.path.compareTo(b.path));

  if (files.isEmpty) {
    stderr.writeln('No *.words.json files in ${source.path}.');
    exitCode = 1;
    return;
  }

  final ayahs = <String, _AyahBuilder>{};

  final qpcCount = <int, int>{};
  for (final file in files) {
    final page = _pageFromFileName(file.uri.pathSegments.last);
    if (page == null) continue;
    final decoded = jsonDecode(await file.readAsString());
    final entries = _entriesOf(decoded);
    final pageQpc = <String, String>{};
    for (final entry in entries) {
      final key = entry.key;
      final parts = key.split(':');
      if (parts.length < 3) continue;
      final ayahKey = '${parts[0]}:${parts[1]}';
      final wordIndex = int.tryParse(parts[2]);
      if (wordIndex == null) continue;
      final values = entry.value;
      final builder = ayahs.putIfAbsent(
        ayahKey,
        () => _AyahBuilder(page),
      );
      builder.words[wordIndex] = _textOf(values);
      final qpc = _qpcOf(values);
      if (qpc.isNotEmpty) pageQpc[key] = qpc;
    }
    qpcCount[page] = pageQpc.length;
    await File('${qpcDir.path}/${page.toString().padLeft(3, '0')}.json')
        .writeAsString(jsonEncode(pageQpc));
  }

  final orderedKeys = ayahs.keys.toList()
    ..sort((a, b) {
      final left = a.split(':');
      final right = b.split(':');
      final surah = int.parse(left[0]).compareTo(int.parse(right[0]));
      if (surah != 0) return surah;
      return int.parse(left[1]).compareTo(int.parse(right[1]));
    });

  final records = <Map<String, Object?>>[];
  for (final key in orderedKeys) {
    final builder = ayahs[key]!;
    final indices = builder.words.keys.toList()..sort();
    final text = indices.map((i) => builder.words[i]!.display).join(' ');
    final norm = normalizeArabic(
      indices.map((i) => builder.words[i]!.search).join(' '),
    );
    records.add({
      'k': key,
      'p': builder.page,
      't': text,
      'n': norm,
    });
  }

  final pages = records.map((r) => r['p']).toSet();
  final payload = {
    'version': 1,
    'generatedAt': DateTime.now().toUtc().toIso8601String(),
    'ayahs': records,
  };
  await output.writeAsString(jsonEncode(payload));

  final size = await output.length();
  stdout.writeln('Wrote ${output.path}');
  stdout.writeln('  ayahs:  ${records.length} (expected 6236)');
  stdout.writeln('  pages:  ${pages.length} (expected 604)');
  stdout.writeln('  bytes:  $size');
  stdout.writeln(
    '  qpc:    ${qpcCount.length} page files, '
    '${qpcCount.values.fold<int>(0, (a, b) => a + b)} words',
  );

  if (records.length != kExpectedAyahs || pages.length != kExpectedPages) {
    stderr.writeln('Unexpected counts; inspect the sidecar format.');
    exitCode = 1;
  }
}

int? _pageFromFileName(String name) {
  final match = RegExp(r'^(\d{3})\.words\.json$').firstMatch(name);
  if (match == null) return null;
  return int.tryParse(match.group(1)!);
}

class _WordForms {
  const _WordForms(this.display, this.search);

  final String display;
  final String search;
}

class _AyahBuilder {
  _AyahBuilder(this.page);

  final int page;
  final Map<int, _WordForms> words = {};
}

Iterable<MapEntry<String, Object?>> _entriesOf(Object? decoded) sync* {
  if (decoded is Map) {
    final words = decoded['words'];
    if (words is Map) {
      for (final entry in words.entries) {
        yield MapEntry(entry.key.toString(), entry.value);
      }
      return;
    }
    if (words is List) {
      for (final item in words) {
        if (item is! Map) continue;
        final key = (item['key'] ?? item['word_key'] ?? '').toString();
        if (key.isEmpty) continue;
        yield MapEntry(key, item);
      }
      return;
    }
    for (final entry in decoded.entries) {
      final key = entry.key.toString();
      if (!key.contains(':')) continue;
      yield MapEntry(key, entry.value);
    }
    return;
  }
  if (decoded is List) {
    for (final item in decoded) {
      if (item is! Map) continue;
      final key = (item['key'] ?? item['word_key'] ?? '').toString();
      if (key.isEmpty) continue;
      yield MapEntry(key, item);
    }
  }
}

String _qpcOf(Object? raw) {
  if (raw is Map) {
    final value = raw['qpc'];
    if (value is String) return value;
  }
  return '';
}

_WordForms _textOf(Object? raw) {
  if (raw is String) return _WordForms(raw, raw);
  if (raw is Map) {
    String pick(List<String> keys) {
      for (final key in keys) {
        final value = raw[key];
        if (value is String && value.trim().isNotEmpty) return value;
      }
      return '';
    }

    final display = pick(const ['rasm_uthmani', 'text', 'qpc', 'rasm']);
    final search = pick(const ['search', 'plain', 'rasm_imlai', 'text']);
    return _WordForms(display, search.isEmpty ? display : search);
  }
  return const _WordForms('', '');
}
