import 'dart:io';

import 'package:path/path.dart' as p;

/// Recursively sums file sizes below [directory]. Missing folders count as 0.
Future<int> directoryBytes(Directory directory) async {
  if (!await directory.exists()) return 0;
  var total = 0;
  await for (final entity in directory.list(
    recursive: true,
    followLinks: false,
  )) {
    if (entity is File) {
      try {
        total += await entity.length();
      } on FileSystemException {
        // File disappeared or is unreadable; keep summing the rest.
      }
    }
  }
  return total;
}

/// User-visible storage used by the app inside [supportDirectory]: the SQLite
/// database (including its WAL/SHM sidecars), downloaded audio and any other
/// files created under app support. Bundled assets are not counted.
Future<int> appStorageBytes(String supportPath) {
  return directoryBytes(Directory(supportPath));
}

String formatStorageBytes(int bytes) {
  if (bytes < 1024) return '$bytes B';
  if (bytes < 1024 * 1024) return '${(bytes / 1024).round()} KB';
  if (bytes < 1024 * 1024 * 1024) {
    return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
  }
  return '${(bytes / (1024 * 1024 * 1024)).toStringAsFixed(2)} GB';
}

/// The standard database filename inside [supportPath].
String databasePathIn(String supportPath) => p.join(supportPath, 'waraq.sqlite');
