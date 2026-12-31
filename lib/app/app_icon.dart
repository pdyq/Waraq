import 'dart:io' show Platform;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../data/settings.dart';

const MethodChannel _iconChannel = MethodChannel('app.waraq/app_icon');

/// iOS alternate icon asset names. Sunset is the primary `AppIcon` (null).
String? alternateIconNameFor(AppIconChoice choice) => switch (choice) {
      AppIconChoice.sunset => null,
      AppIconChoice.daylight => 'AppIconDaylight',
      AppIconChoice.evening => 'AppIconEvening',
      AppIconChoice.midnight => 'AppIconMidnight',
    };

/// Android launcher icons cannot be switched at runtime from the app without
/// activity aliases; the picker is iOS-only for now.
bool get supportsSelectableAppIcon => !kIsWeb && Platform.isIOS;

/// Applies [choice] on iOS. A no-op (and true) on other platforms.
Future<bool> applyAppIcon(AppIconChoice choice) async {
  if (!supportsSelectableAppIcon) return true;
  try {
    final changed = await _iconChannel.invokeMethod<bool>(
      'setIcon',
      {'name': alternateIconNameFor(choice)},
    );
    return changed ?? false;
  } on Object {
    return false;
  }
}
