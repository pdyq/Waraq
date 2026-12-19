import 'package:flutter/widgets.dart';

import '../data/settings.dart';

export '../data/settings.dart' show NumeralStyle;

/// Makes the chosen numeral style available to every route without asking
/// each formatter to watch settings. Rebuilds when the style changes.
class NumeralScope extends InheritedWidget {
  const NumeralScope({super.key, required this.style, required super.child});

  final NumeralStyle style;

  static NumeralStyle of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<NumeralScope>()?.style ??
      NumeralStyle.western;

  @override
  bool updateShouldNotify(NumeralScope oldDelegate) =>
      oldDelegate.style != style;
}

/// Converts ASCII digits in [text] to Arabic-Indic digits for [style].
/// Everything else, including Latin letters and punctuation, is untouched.
String convertNumerals(String text, NumeralStyle style) {
  if (style != NumeralStyle.eastern) return text;
  final out = StringBuffer();
  for (final rune in text.runes) {
    if (rune >= 0x30 && rune <= 0x39) {
      out.writeCharCode(0x0660 + (rune - 0x30));
    } else {
      out.writeCharCode(rune);
    }
  }
  return out.toString();
}

/// Formats [text] for display using the user's numeral style.
String localizeNumerals(BuildContext context, String text) =>
    convertNumerals(text, NumeralScope.of(context));

/// Formats [value] for display using the user's numeral style.
String formatNumerals(BuildContext context, Object value) =>
    localizeNumerals(context, '$value');
