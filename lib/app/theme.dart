import 'package:flutter/cupertino.dart' show CupertinoPageTransitionsBuilder;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../data/settings.dart';
import 'adaptive.dart';

/// Arabic text in the app chrome (surah names, ayah sheet, search) uses Amiri.
/// The mushaf pages keep their own QVP letter forms.
const String kArabicFontFamily = 'Amiri';
const String kQuranFontFamily = 'Uthmanic Hafs';

@immutable
class MushafPalette {
  const MushafPalette({
    required this.paper,
    required this.ink,
    required this.chromeSurface,
  });

  final Color paper;
  final String ink;
  final Color chromeSurface;
}

MushafPalette paletteFor(PaperTheme theme) {
  switch (theme) {
    case PaperTheme.paper:
      // Daylight (Flexoki Light): paper #FFFCF0 with black ink.
      return const MushafPalette(
        paper: Color(0xFFFFFCF0),
        ink: '#100F0F',
        chromeSurface: Color(0xE6E6E4D9),
      );
    case PaperTheme.sepia:
      // Sunset (Gruvbox Light): bg0 paper with fg1 ink.
      return const MushafPalette(
        paper: Color(0xFFFBF1C7),
        ink: '#3C3836',
        chromeSurface: Color(0xE6EBDBB2),
      );
    case PaperTheme.evening:
      // Evening (Gruvbox Dark): bg0 paper with fg1 ink.
      return const MushafPalette(
        paper: Color(0xFF282828),
        ink: '#EBDBB2',
        chromeSurface: Color(0xE63C3836),
      );
    case PaperTheme.night:
      // Midnight (Flexoki Dark on AMOLED): pure black paper with base-200 ink.
      return const MushafPalette(
        paper: Color(0xFF000000),
        ink: '#CECDC3',
        chromeSurface: Color(0xE6000000),
      );
  }
}

/// The app chrome follows the selected paper: paper is warm near-white, sepia
/// is a cream that belongs to the sepia page, night is a dark, warm-neutral.
/// Each keeps a monochrome label so controls stay legible; colour lives on the
/// mushaf, but the surfaces carry the paper's tint.
const Color kAndroidAccentFallback = Color(0xFF4285F4);

ColorScheme waraqColorScheme(
  PaperTheme? paper,
  Brightness brightness, {
  Color? accent,
}) {
  final dark = brightness == Brightness.dark;
  late final Color surface;
  late final Color surfaceAlt;
  late final Color label;
  late final Color secondary;
  switch (paper) {
    case PaperTheme.sepia:
      // Sunset (Gruvbox Light): bg0 surface, bg1 highlight, fg1 label.
      surface = const Color(0xFFFBF1C7);
      surfaceAlt = const Color(0xFFEBDBB2);
      label = const Color(0xFF3C3836);
      secondary = const Color(0xB33C3836);
    case PaperTheme.evening:
      // Evening (Gruvbox Dark): bg0 surface, bg1 highlight, fg1 label.
      surface = const Color(0xFF282828);
      surfaceAlt = const Color(0xFF3C3836);
      label = const Color(0xFFEBDBB2);
      secondary = const Color(0xB3EBDBB2);
    case PaperTheme.night:
      // Midnight (Flexoki Dark, AMOLED): pure black surfaces with base-200 ink.
      surface = const Color(0xFF000000);
      surfaceAlt = const Color(0xFF1C1B1A);
      label = const Color(0xFFCECDC3);
      secondary = const Color(0xB3CECDC3);
    case PaperTheme.paper:
    case null:
      if (dark) {
        surface = const Color(0xFF000000);
        surfaceAlt = const Color(0xFF1C1B1A);
        label = const Color(0xFFCECDC3);
        secondary = const Color(0xB3CECDC3);
      } else {
        // Daylight (Flexoki Light): paper #FFFCF0, ui #E6E4D9, tx-2 #6F6E69.
        surface = const Color(0xFFFFFCF0);
        surfaceAlt = const Color(0xFFE6E4D9);
        label = const Color(0xFF100F0F);
        secondary = const Color(0xB36F6E69);
      }
  }
  if (accent != null) {
    final seeded = ColorScheme.fromSeed(
      seedColor: accent,
      brightness: dark ? Brightness.dark : Brightness.light,
    );
    return seeded.copyWith(
      surface: surface,
      surfaceContainerLowest: surface,
      surfaceContainerLow: surface,
      surfaceContainer: surface,
      surfaceContainerHigh: surfaceAlt,
      surfaceContainerHighest: surfaceAlt,
      onSurface: label,
      onSurfaceVariant: secondary,
      outline: surfaceAlt,
      outlineVariant: surfaceAlt,
    );
  }
  final onPrimary = dark ? Colors.black : Colors.white;
  return ColorScheme.fromSeed(
    seedColor: label,
    brightness: dark ? Brightness.dark : Brightness.light,
  ).copyWith(
    primary: label,
    onPrimary: onPrimary,
    secondary: label,
    onSecondary: onPrimary,
    surface: surface,
    surfaceTint: surface,
    surfaceContainerLowest: surface,
    surfaceContainerLow: surface,
    surfaceContainer: surface,
    surfaceContainerHigh: surfaceAlt,
    surfaceContainerHighest: surfaceAlt,
    onSurface: label,
    onSurfaceVariant: secondary,
    outline: surfaceAlt,
    outlineVariant: surfaceAlt,
  );
}

/// The canvas behind grouped lists, one step off the surface so cards separate.
Color paperCanvas(PaperTheme? paper, Brightness brightness) {
  final dark = brightness == Brightness.dark;
  switch (paper) {
    case PaperTheme.sepia:
      return const Color(0xFFF2E5BC);
    case PaperTheme.evening:
      return const Color(0xFF1D2021);
    case PaperTheme.night:
      return const Color(0xFF000000);
    case PaperTheme.paper:
    case null:
      // Flexoki bg-2 for Daylight; pure AMOLED black in dark.
      return dark ? const Color(0xFF000000) : const Color(0xFFF2F0E5);
  }
}

/// Status-bar style that stays legible over the mushaf paper, independent of the
/// system brightness. The paper can be light while the device is in dark mode,
/// which otherwise gives white icons on a cream page.
SystemUiOverlayStyle mushafSystemUiStyle(MushafPalette palette) {
  final light = palette.paper.computeLuminance() > 0.5;
  return SystemUiOverlayStyle(
    statusBarColor: Colors.transparent,
    statusBarIconBrightness: light ? Brightness.dark : Brightness.light,
    // iOS reads the background brightness: light paper means dark glyphs.
    statusBarBrightness: light ? Brightness.light : Brightness.dark,
    systemNavigationBarColor: Colors.transparent,
    systemNavigationBarIconBrightness:
        light ? Brightness.dark : Brightness.light,
  );
}

ThemeData buildWaraqTheme({
  required Brightness brightness,
  PaperTheme? paper,
  bool arabicUi = false,
  Color? accent,
}) {
  final scheme = waraqColorScheme(paper, brightness, accent: accent);
  final canvas = paperCanvas(paper, brightness);
  final baseFont = arabicUi
      ? 'Amiri'
      : (useCupertino ? 'CupertinoSystemText' : null);
  return ThemeData(
    colorScheme: scheme,
    useMaterial3: true,
    visualDensity: VisualDensity.standard,
    scaffoldBackgroundColor: canvas,
    // On Apple platforms the system font (SF) is addressed with these engine names;
    // leaving Material's default would render Roboto, which reads as Android.
    fontFamily: baseFont,
    splashFactory: useCupertino ? NoSplash.splashFactory : null,
    highlightColor: useCupertino ? Colors.transparent : null,
    pageTransitionsTheme: const PageTransitionsTheme(
      builders: {
        TargetPlatform.iOS: CupertinoPageTransitionsBuilder(),
        TargetPlatform.macOS: CupertinoPageTransitionsBuilder(),
        TargetPlatform.android: PredictiveBackPageTransitionsBuilder(),
      },
    ),
  );
}
