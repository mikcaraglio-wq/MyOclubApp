import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'de.dart';
import 'it.dart';

/// The languages a club can choose (code in clubs.language → its own name).
const languages = {'en': 'English', 'it': 'Italiano', 'de': 'Deutsch'};

const _translations = {'it': italian, 'de': german};

/// The language the app is shown in: the one of the open club. Before a club
/// is opened (sign-in, invitation): the last one used on this device, or else
/// the language of the browser. Change it with [setLanguage].
final appLanguage = ValueNotifier<String>('en');

/// Translates an English text. The English text itself is the key in it.dart
/// and de.dart; a missing translation shows the English.
///
/// Values go in as {0}, {1}…: `tr('Cancel {0}?', [name])`, so a translation
/// can put them in another order.
///
/// When one English word needs two translations, a note after "#" tells them
/// apart and is never shown: `tr('Name#first name')`.
String tr(String english, [List<Object?> values = const []]) {
  final text = _translations[appLanguage.value]?[english] ??
      (english.contains('#') ? english.substring(0, english.indexOf('#')) : english);
  if (values.isEmpty) return text;
  return text.replaceAllMapped(
      RegExp(r'\{(\d)\}'), (m) => '${values[int.parse(m[1]!)]}');
}

/// Messages of the server with a changing part in them.
const serverPatterns = [
  'This athlete cannot run in category {0} in this race',
  'For security purposes, you can only request this after {0} seconds.',
];

/// Translates an error message of the database or the login service, which
/// always arrives in English. Unknown messages stay as they are.
String trServer(String message) {
  for (final pattern in serverPatterns) {
    final [before, after] = pattern.split('{0}');
    if (message.length > before.length + after.length &&
        message.startsWith(before) &&
        message.endsWith(after)) {
      return tr(pattern,
          [message.substring(before.length, message.length - after.length)]);
    }
  }
  return tr(message);
}

const _storageKey = 'language';

/// Called once, before the app is shown.
Future<void> loadLanguage() async {
  String? saved;
  try {
    saved = (await SharedPreferences.getInstance()).getString(_storageKey);
  } catch (_) {
    // The browser does not allow storage: use its language.
  }
  final code = saved ?? PlatformDispatcher.instance.locale.languageCode;
  if (languages.containsKey(code)) appLanguage.value = code;
}

/// Shows the app in another language and remembers it on this device.
Future<void> setLanguage(String code) async {
  if (!languages.containsKey(code)) return;
  appLanguage.value = code;
  try {
    await (await SharedPreferences.getInstance()).setString(_storageKey, code);
  } catch (_) {
    // Not essential: opening the club sets it again.
  }
}
