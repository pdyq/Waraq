import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:waraq/data/storage_usage.dart';

void main() {
  test('directoryBytes sums files recursively and ignores missing folders', () async {
    final dir = await Directory.systemTemp.createTemp('waraq-storage-');
    addTearDown(() => dir.delete(recursive: true));
    await File(p.join(dir.path, 'a.db')).writeAsBytes(List.filled(100, 1));
    final sub = Directory(p.join(dir.path, 'audio'));
    await sub.create();
    await File(p.join(sub.path, 'b.mp3')).writeAsBytes(List.filled(250, 2));
    expect(await directoryBytes(dir), 350);
    expect(await directoryBytes(Directory(p.join(dir.path, 'missing'))), 0);
  });

  test('formatStorageBytes formats B, KB, MB and GB', () {
    expect(formatStorageBytes(0), '0 B');
    expect(formatStorageBytes(512), '512 B');
    expect(formatStorageBytes(2048), '2 KB');
    expect(formatStorageBytes(5 * 1024 * 1024), '5.0 MB');
    expect(formatStorageBytes(2 * 1024 * 1024 * 1024), '2.00 GB');
  });
}
