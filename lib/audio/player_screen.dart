import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../app/providers.dart';
import '../app/theme.dart';
import '../audio/download_manager.dart';
import '../content/models.dart';
import '../l10n/app_localizations.dart';
import 'audio_controller.dart';

class PlayerScreen extends ConsumerStatefulWidget {
  const PlayerScreen({super.key});

  @override
  ConsumerState<PlayerScreen> createState() => _PlayerScreenState();
}

class _PlayerScreenState extends ConsumerState<PlayerScreen> {
  bool _preparing = false;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final settings = ref.watch(settingsProvider);
    final controller = ref.watch(audioControllerProvider);
    final downloads = ref.watch(downloadsProvider);
    final reciters = ref.watch(recitersProvider);
    final pageInfo = ref.watch(pageInfoProvider(ref.watch(readerProvider).page));
    final surahNumber = pageInfo.surah ?? 1;

    return Scaffold(
      appBar: AppBar(title: Text(l10n.play)),
      body: StreamBuilder<PlaybackSnapshot>(
        stream: controller.states,
        initialData: controller.snapshot,
        builder: (context, snapshot) {
          final state = snapshot.data ?? controller.snapshot;
          final chapter = state.chapter ?? surahNumber;
          final duration = state.duration.inMilliseconds;
          final position = state.position.inMilliseconds.clamp(
            0,
            duration == 0 ? 0 : duration,
          );

          return ListView(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
            children: [
              Text('Surah $chapter', style: Theme.of(context).textTheme.headlineSmall),
              const SizedBox(height: 4),
              if (state.cursor != null)
                Text(
                  '${l10n.ayah} ${state.cursor!.ayah}',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              if (state.error != null)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(
                    '${l10n.playbackError}: ${state.error}',
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: Theme.of(context).colorScheme.error,
                        ),
                  ),
                ),
              const SizedBox(height: 18),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  IconButton(
                    iconSize: 30,
                    onPressed: () => controller.seekToAyah(
                      (state.cursor?.ayah ?? 1) - 1,
                    ),
                    icon: const Icon(Icons.skip_previous),
                  ),
                  const SizedBox(width: 10),
                  FilledButton.tonal(
                    onPressed: state.chapter == null
                        ? null
                        : controller.toggle,
                    child: Icon(
                      state.playing ? Icons.pause : Icons.play_arrow,
                      size: 28,
                    ),
                  ),
                  const SizedBox(width: 10),
                  IconButton(
                    iconSize: 30,
                    onPressed: () => controller.seekToAyah(
                      (state.cursor?.ayah ?? 1) + 1,
                    ),
                    icon: const Icon(Icons.skip_next),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Slider(
                value: position.toDouble(),
                max: duration == 0 ? 1 : duration.toDouble(),
                onChanged: duration == 0
                    ? null
                    : (value) => ref
                        .read(audioHandlerProvider)
                        .seek(Duration(milliseconds: value.round())),
              ),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(_clock(state.position)),
                  Text(_clock(state.duration)),
                ],
              ),
              const SizedBox(height: 18),
              FilledButton.icon(
                onPressed: _preparing
                    ? null
                    : () => _start(
                          controller,
                          chapter: chapter,
                          reciter: settings.reciter,
                        ),
                icon: const Icon(Icons.play_circle_outline),
                label: Text(
                  '${l10n.play} ${l10n.surah} $chapter',
                ),
              ),
              const SizedBox(height: 10),
              OutlinedButton.icon(
                onPressed: () => _download(chapter, settings.reciter),
                icon: const Icon(Icons.download_outlined),
                label: Text(l10n.download),
              ),
              const SizedBox(height: 22),
              _SectionTitle(text: l10n.reciter.toUpperCase()),
              reciters.when(
                loading: () => const LinearProgressIndicator(minHeight: 2),
                error: (error, stack) => Text('$error'),
                data: (list) => Column(
                  children: [
                    for (final reciter in list)
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: Icon(
                          reciter.id == settings.reciter
                              ? Icons.radio_button_checked
                              : Icons.radio_button_unchecked,
                          size: 20,
                        ),
                        title: Text(reciter.name),
                        onTap: () => ref
                            .read(settingsProvider.notifier)
                            .setReciter(reciter.id),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              _SectionTitle(text: l10n.speed.toUpperCase()),
              const SizedBox(height: 8),
              SegmentedButton<double>(
                segments: const [
                  ButtonSegment(value: 0.75, label: Text('0.75x')),
                  ButtonSegment(value: 1, label: Text('1x')),
                  ButtonSegment(value: 1.25, label: Text('1.25x')),
                  ButtonSegment(value: 1.5, label: Text('1.5x')),
                ],
                selected: {1.0},
                onSelectionChanged: (selection) =>
                    controller.setSpeed(selection.first),
              ),
              const SizedBox(height: 22),
              _SectionTitle(text: l10n.downloads.toUpperCase()),
              const SizedBox(height: 6),
              downloads.when(
                loading: () => const LinearProgressIndicator(minHeight: 2),
                error: (error, stack) => Text('$error'),
                data: (records) {
                  if (records.isEmpty) {
                    return Text(
                      l10n.noBooks,
                      style: Theme.of(context).textTheme.bodySmall,
                    );
                  }
                  return Column(
                    children: [
                      for (final record in records)
                        _DownloadRow(
                          record: record,
                          onDelete: () => ref
                              .read(downloadManagerProvider)
                              .delete(record.reciter, record.chapter),
                        ),
                    ],
                  );
                },
              ),
            ],
          );
        },
      ),
    );
  }

  Future<void> _start(
    AudioController controller, {
    required int chapter,
    required int reciter,
  }) async {
    setState(() => _preparing = true);
    await controller.playChapter(chapter, reciter: reciter);
    if (!mounted) return;
    setState(() => _preparing = false);
  }

  Future<void> _download(int chapter, int reciter) async {
    final manager = ref.read(downloadManagerProvider);
    try {
      final audio = await ref
          .read(qfClientProvider)
          .chapterAudio(reciter, chapter);
      await manager.enqueue(reciter, chapter, audio.url);
    } on ContentUnavailable catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(error.message)),
      );
    }
  }

  String _clock(Duration duration) {
    final minutes = duration.inMinutes.remainder(60).toString().padLeft(2, '0');
    final seconds = duration.inSeconds.remainder(60).toString().padLeft(2, '0');
    return '$minutes:$seconds';
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: Theme.of(context).textTheme.labelSmall?.copyWith(
            letterSpacing: 1.1,
            color: kWaraqGold,
          ),
    );
  }
}

class _DownloadRow extends StatelessWidget {
  const _DownloadRow({required this.record, required this.onDelete});

  final DownloadRecord record;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final label = 'Surah ${record.chapter}';
    return ListTile(
      contentPadding: EdgeInsets.zero,
      dense: true,
      leading: Icon(
        record.isReady ? Icons.check_circle_outline : Icons.downloading,
        size: 20,
      ),
      title: Text(label),
      subtitle: record.isReady
          ? null
          : LinearProgressIndicator(
              value: record.state == DownloadState.failed
                  ? null
                  : record.progress,
              minHeight: 2,
            ),
      trailing: IconButton(
        onPressed: onDelete,
        icon: const Icon(Icons.delete_outline),
      ),
    );
  }
}
