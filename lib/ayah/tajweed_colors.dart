import 'package:flutter/material.dart';

import '../content/tajweed.dart';

Color? tajweedColorForRule(String rule, {required bool dark}) {
  final group = tajweedRuleGroup(rule);
  if (group == null) return null;
  return (dark ? _night : _paper)[group];
}

Color tajweedColorOf(BuildContext context, String rule) {
  final dark = Theme.of(context).brightness == Brightness.dark;
  return tajweedColorForRule(rule, dark: dark) ??
      Theme.of(context).colorScheme.onSurface;
}

const Map<String, Color> _paper = {
  'madda': Color(0xFFC62828),
  'ghunnah': Color(0xFFE65100),
  'qalaqah': Color(0xFFC2185B),
  'idgham': Color(0xFF2E7D32),
  'ikhafa': Color(0xFF6A1B9A),
  'iqlab': Color(0xFF00796B),
  'ham_wasl': Color(0xFF1565C0),
  'laam': Color(0xFF1565C0),
  'silent': Color(0xFF1565C0),
};

const Map<String, Color> _night = {
  'madda': Color(0xFFFF8A80),
  'ghunnah': Color(0xFFFFB74D),
  'qalaqah': Color(0xFFFF80AB),
  'idgham': Color(0xFF81C784),
  'ikhafa': Color(0xFFCE93D8),
  'iqlab': Color(0xFF4DB6AC),
  'ham_wasl': Color(0xFF64B5F6),
  'laam': Color(0xFF64B5F6),
  'silent': Color(0xFF64B5F6),
};


/// Rule-group → colour map for the QVP page styling API.
Map<String, Color> tajweedGroupColors({required bool dark}) {
  final palette = dark ? _night : _paper;
  return Map<String, Color>.unmodifiable(palette);
}
