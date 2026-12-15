import 'dart:async';
import 'dart:io';

import 'package:audio_service/audio_service.dart';
import 'package:audio_session/audio_session.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:just_audio/just_audio.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import 'app/app.dart';
import 'app/providers.dart';
import 'audio/audio_controller.dart';
import 'data/database.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
    await SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    SystemChrome.setSystemUIOverlayStyle(
      const SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        systemNavigationBarColor: Colors.transparent,
        systemNavigationBarContrastEnforced: false,
      ),
    );
  }

  final handler = await AudioService.init(
    builder: () => WaraqAudioHandler(AudioPlayer()),
    config: const AudioServiceConfig(
      androidNotificationChannelId: 'app.waraq.playback',
      androidNotificationChannelName: 'Waraq playback',
      androidNotificationIcon: 'drawable/ic_stat_waraq',
      androidNotificationOngoing: true,
      androidStopForegroundOnPause: true,
    ),
  );

  // Recitation is spoken audio: playback category, pauses and resumes around
  // interruptions, and pauses when headphones are unplugged.
  final session = await AudioSession.instance;
  await session.configure(const AudioSessionConfiguration.speech());

  Color? accent;
  if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
    try {
      final value = await const MethodChannel('app.waraq/system')
          .invokeMethod<int>('accentColor');
      if (value != null) accent = Color(value | 0xFF000000);
    } on Object {
      accent = null;
    }
  }

  final support = await getApplicationSupportDirectory();
  final db = WaraqDb.open(p.join(support.path, 'waraq.sqlite'));

  final cover = File(p.join(support.path, 'cover.png'));
  if (!await cover.exists()) {
    final data = await rootBundle.load('assets/images/cover.png');
    await cover.writeAsBytes(
      data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes),
      flush: true,
    );
  }
  handler.artUri = Uri.file(cover.path);

  runApp(
    ProviderScope(
      overrides: [
        dbProvider.overrideWithValue(db),
        audioHandlerProvider.overrideWithValue(handler),
        systemAccentProvider.overrideWith((ref) => accent),
      ],
      child: const WaraqApp(),
    ),
  );
}
