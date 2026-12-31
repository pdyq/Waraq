import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:forui/forui.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

import '../data/settings.dart';
import '../l10n/app_localizations.dart';
import '../l10n/locale_names.dart';
import 'app_icon.dart';
import 'forui_theme.dart';
import 'numerals.dart';
import 'providers.dart';
import 'router.dart';
import 'theme.dart';

class WaraqApp extends ConsumerStatefulWidget {
  const WaraqApp({super.key});

  @override
  ConsumerState<WaraqApp> createState() => _WaraqAppState();
}

class _WaraqAppState extends ConsumerState<WaraqApp>
    with WidgetsBindingObserver {
  DateTime? _lastAutoSyncAttempt;
  bool _wakelock = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _autoSync();
      unawaited(applyAppIcon(ref.read(settingsProvider).appIcon));
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _applyWakelock(ref.read(settingsProvider).keepScreenOn);
      _refreshAccent();
      _autoSync();
    } else if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.inactive ||
        state == AppLifecycleState.detached) {
      _applyWakelock(false);
    }
  }

  void _applyWakelock(bool enabled) {
    if (_wakelock == enabled) return;
    _wakelock = enabled;
    unawaited(WakelockPlus.toggle(enable: enabled).catchError((Object _) {}));
  }

  void _autoSync() {
    final interval = ref.read(settingsProvider).autoSyncInterval;
    if (interval.maxAge == null) return;
    final now = DateTime.now();
    final previous = _lastAutoSyncAttempt;
    if (previous != null && now.difference(previous) < const Duration(minutes: 15)) {
      return;
    }
    _lastAutoSyncAttempt = now;
    unawaited(
      ref.read(syncServiceProvider).update(maxAge: interval.maxAge),
    );
  }

  /// The system accent can change in Settings while the app is backgrounded.
  Future<void> _refreshAccent() async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return;
    try {
      final value = await const MethodChannel('app.waraq/system')
          .invokeMethod<int>('accentColor');
      if (!mounted || value == null) return;
      final color = Color(value | 0xFF000000);
      if (ref.read(systemAccentProvider) != color) {
        ref.read(systemAccentProvider.notifier).state = color;
      }
    } on Object {
      // Keep the previous accent if the platform channel is unavailable.
    }
  }

  @override
  Widget build(BuildContext context) {
    final settings = ref.watch(settingsProvider);
    _applyWakelock(settings.keepScreenOn);
    final router = ref.watch(routerProvider);
    // The mushaf paper theme drives the whole app's brightness. We don't follow
    // the system light/dark setting: paper and sepia read as light, night reads
    // as dark.
    final brightness =
        settings.theme == PaperTheme.night || settings.theme == PaperTheme.evening
            ? Brightness.dark
            : Brightness.light;
    final accent = defaultTargetPlatform == TargetPlatform.android
        ? (ref.watch(systemAccentProvider) ?? kAndroidAccentFallback)
        : null;
    final language = normalizeUiLanguage(
      settings.uiLanguage,
      includeExperimental: settings.experimentalUiTranslation,
    );
    final foruiTheme = buildForuiTheme(
      brightness: brightness,
      paper: settings.theme,
      arabicUi: language == 'ar',
      accent: accent,
    );
    return MaterialApp.router(
      onGenerateTitle: (context) => AppLocalizations.of(context).appTitle,
      debugShowCheckedModeBanner: false,
      routerConfig: router,
      theme: buildWaraqTheme(
        brightness: brightness,
        paper: settings.theme,
        arabicUi: language == 'ar',
        accent: accent,
      ),
      themeMode: ThemeMode.light,
      builder: (context, child) => FTheme(
        data: foruiTheme,
        child: FToaster(
          child: FTooltipGroup(
            child: NumeralScope(
              style: settings.numeralStyle,
              child: MediaQuery(
                data: MediaQuery.of(context)
                    .copyWith(platformBrightness: brightness),
                child: child!,
              ),
            ),
          ),
        ),
      ),
      locale: localeFromTag(language),
      localizationsDelegates: const [
        AppLocalizations.delegate,
        ...FLocalizations.localizationsDelegates,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      supportedLocales: AppLocalizations.supportedLocales,
    );
  }
}
