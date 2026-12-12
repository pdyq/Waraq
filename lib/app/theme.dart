import 'package:flutter/material.dart';

import '../data/settings.dart';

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
      return const MushafPalette(
        paper: Color(0xFFFFFDF7),
        ink: '#231F20',
        chromeSurface: Color(0xE60B2E24),
      );
    case PaperTheme.sepia:
      return const MushafPalette(
        paper: Color(0xFFF4ECD8),
        ink: '#3B2F22',
        chromeSurface: Color(0xE63B2F22),
      );
    case PaperTheme.night:
      return const MushafPalette(
        paper: Color(0xFF10130F),
        ink: '#E8E3D8',
        chromeSurface: Color(0xE62A2F28),
      );
  }
}

const Color kWaraqSeed = Color(0xFF0B3D2E);
const Color kWaraqGold = Color(0xFFD4A94E);

ThemeData buildWaraqTheme({required Brightness brightness}) {
  final scheme = ColorScheme.fromSeed(
    seedColor: kWaraqSeed,
    brightness: brightness,
  ).copyWith(secondary: kWaraqGold);
  final base = ThemeData(
    colorScheme: scheme,
    useMaterial3: true,
    visualDensity: VisualDensity.standard,
  );
  return base.copyWith(
    appBarTheme: AppBarTheme(
      backgroundColor: scheme.surface,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      centerTitle: false,
    ),
    listTileTheme: const ListTileThemeData(minVerticalPadding: 10),
  );
}
