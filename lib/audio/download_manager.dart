import 'dart:async';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../data/database.dart';

enum DownloadState { queued, downloading, paused, complete, failed }

extension DownloadStateX on DownloadState {
  static DownloadState fromDb(String value) => DownloadState.values.firstWhere(
        (state) => state.name == value,
        orElse: () => DownloadState.failed,
      );

  bool get isTerminal =>
      this == DownloadState.complete || this == DownloadState.failed;
}

class DownloadRecord {
  const DownloadRecord({
    required this.reciter,
    required this.chapter,
    required this.state,
    required this.progress,
    required this.bytes,
    this.path,
  });

  final int reciter;
  final int chapter;
  final DownloadState state;
  final double progress;
  final int bytes;
  final String? path;

  bool get isReady => state == DownloadState.complete;
}

int? totalBytesFromContentRange(String? header) {
  if (header == null) return null;
  final match = RegExp(r'/(\d+)\s*$').firstMatch(header);
  if (match == null) return null;
  return int.tryParse(match.group(1)!);
}

String downloadKey(int reciter, int chapter) => '$reciter/$chapter';

class DownloadManager {
  DownloadManager({
    required this.db,
    required Dio dio,
    Future<Directory> Function()? directoryResolver,
  })  : _dio = dio,
        _directoryResolver = directoryResolver ?? _defaultDirectory;

  final WaraqDb db;
  final Dio _dio;
  final Future<Directory> Function() _directoryResolver;

  final List<({int reciter, int chapter, String url})> _queue = [];
  final Map<String, CancelToken> _cancel = {};
  final Set<String> _running = {};
  final StreamController<void> _changes = StreamController.broadcast();
  static const int _maxConcurrent = 2;

  Stream<void> get changes => _changes.stream;

  static Future<Directory> _defaultDirectory() async {
    return getApplicationSupportDirectory();
  }

  List<DownloadRecord> all() {
    final rows = db.db.select(
      'SELECT reciter, chapter, state, progress, bytes, path FROM downloads '
      'ORDER BY reciter, chapter',
    );
    return [
      for (final row in rows)
        DownloadRecord(
          reciter: row['reciter'] as int,
          chapter: row['chapter'] as int,
          state: DownloadStateX.fromDb(row['state'] as String),
          progress: (row['progress'] as num).toDouble(),
          bytes: row['bytes'] as int,
          path: row['path'] as String?,
        ),
    ];
  }

  DownloadRecord? record(int reciter, int chapter) {
    final rows = db.db.select(
      'SELECT reciter, chapter, state, progress, bytes, path FROM downloads '
      'WHERE reciter = ? AND chapter = ?',
      [reciter, chapter],
    );
    if (rows.isEmpty) return null;
    final row = rows.first;
    return DownloadRecord(
      reciter: row['reciter'] as int,
      chapter: row['chapter'] as int,
      state: DownloadStateX.fromDb(row['state'] as String),
      progress: (row['progress'] as num).toDouble(),
      bytes: row['bytes'] as int,
      path: row['path'] as String?,
    );
  }

  Future<String?> localPath(int reciter, int chapter) async {
    final current = record(reciter, chapter);
    if (current == null || !current.isReady || current.path == null) {
      return null;
    }
    final file = File(current.path!);
    return await file.exists() ? file.path : null;
  }

  Future<void> enqueue(int reciter, int chapter, String url) async {
    final existing = record(reciter, chapter);
    if (existing?.state == DownloadState.downloading) return;
    _upsert(reciter, chapter, DownloadState.queued, 0, existing?.bytes ?? 0,
        existing?.path);
    _queue.add((reciter: reciter, chapter: chapter, url: url));
    _notify();
    _pump();
  }

  void cancel(int reciter, int chapter) {
    final key = downloadKey(reciter, chapter);
    _cancel[key]?.cancel('cancelled');
    _queue.removeWhere(
      (item) => item.reciter == reciter && item.chapter == chapter,
    );
    _upsert(reciter, chapter, DownloadState.paused, 0,
        record(reciter, chapter)?.bytes ?? 0, record(reciter, chapter)?.path);
    _notify();
  }

  Future<void> delete(int reciter, int chapter) async {
    cancel(reciter, chapter);
    final current = record(reciter, chapter);
    if (current?.path != null) {
      final file = File(current!.path!);
      if (await file.exists()) {
        await file.delete();
      }
    }
    db.db.execute(
      'DELETE FROM downloads WHERE reciter = ? AND chapter = ?',
      [reciter, chapter],
    );
    _notify();
  }

  void _pump() {
    while (_running.length < _maxConcurrent && _queue.isNotEmpty) {
      final job = _queue.removeAt(0);
      final key = downloadKey(job.reciter, job.chapter);
      if (_running.contains(key)) continue;
      _running.add(key);
      unawaited(_download(job.reciter, job.chapter, job.url).whenComplete(() {
        _running.remove(key);
        _pump();
      }));
    }
  }

  Future<void> _download(int reciter, int chapter, String url) async {
    final key = downloadKey(reciter, chapter);
    final token = CancelToken();
    _cancel[key] = token;
    final dir = await _directoryResolver();
    final folder = Directory(p.join(dir.path, 'audio', '$reciter'));
    if (!await folder.exists()) {
      await folder.create(recursive: true);
    }
    final path = p.join(folder.path, '${chapter.toString().padLeft(3, '0')}.mp3');
    final file = File(path);
    var existingBytes = await file.exists() ? await file.length() : 0;

    _upsert(reciter, chapter, DownloadState.downloading, 0, existingBytes, path);
    _notify();

    try {
      final response = await _dio.get<ResponseBody>(
        url,
        cancelToken: token,
        options: Options(
          responseType: ResponseType.stream,
          followRedirects: true,
          headers: {
            if (existingBytes > 0) 'Range': 'bytes=$existingBytes-',
          },
          validateStatus: (status) => status != null && status < 400,
        ),
      );
      final status = response.statusCode ?? 200;
      if (status == 200 && existingBytes > 0) {
        existingBytes = 0;
        await file.writeAsBytes(const []);
      }
      final total = totalBytesFromContentRange(
            response.headers.value('content-range'),
          ) ??
          (response.headers.value('content-length') == null
              ? null
              : int.tryParse(response.headers.value('content-length')!)! +
                  existingBytes);

      final sink = file.openWrite(mode: FileMode.append);
      var written = existingBytes;
      var lastReported = -1.0;
      await for (final chunk in response.data!.stream) {
        sink.add(chunk);
        written += chunk.length;
        final progress =
            total == null || total == 0 ? 0.0 : (written / total).clamp(0.0, 1.0);
        if (progress - lastReported >= 0.01 || progress >= 1) {
          lastReported = progress.toDouble();
          _upsert(reciter, chapter, DownloadState.downloading,
              lastReported, written, path);
          _notify();
        }
      }
      await sink.flush();
      await sink.close();
      _upsert(reciter, chapter, DownloadState.complete, 1, written, path);
      _notify();
    } on DioException catch (error) {
      final cancelled = CancelToken.isCancel(error);
      _upsert(
        reciter,
        chapter,
        cancelled ? DownloadState.paused : DownloadState.failed,
        0,
        await file.exists() ? await file.length() : 0,
        path,
      );
      _notify();
    } on FileSystemException {
      _upsert(reciter, chapter, DownloadState.failed, 0,
          await file.exists() ? await file.length() : 0, path);
      _notify();
    } finally {
      _cancel.remove(key);
    }
  }

  void _upsert(
    int reciter,
    int chapter,
    DownloadState state,
    double progress,
    int bytes,
    String? path,
  ) {
    db.db.execute(
      'INSERT INTO downloads(reciter, chapter, path, bytes, state, progress) '
      'VALUES(?, ?, ?, ?, ?, ?) ON CONFLICT(reciter, chapter) DO UPDATE SET '
      'path = excluded.path, bytes = excluded.bytes, state = excluded.state, '
      'progress = excluded.progress',
      [reciter, chapter, path, bytes, state.name, progress],
    );
  }

  void _notify() {
    if (!_changes.isClosed) _changes.add(null);
  }

  Future<void> dispose() async {
    for (final token in _cancel.values) {
      token.cancel('disposed');
    }
    _cancel.clear();
    await _changes.close();
  }
}
