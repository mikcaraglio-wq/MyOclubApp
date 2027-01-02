import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:myoclub_app/l10n/de.dart';
import 'package:myoclub_app/l10n/it.dart';
import 'package:myoclub_app/l10n/l10n.dart';

/// The texts written as tr('…') in the app.
Set<String> textsInTheApp() {
  // One or more strings next to each other, in single or double quotes.
  const string = r"""(?:'(?:[^'\\]|\\.)*'|"(?:[^"\\]|\\.)*")""";
  final call = RegExp(r'\btr\(\s*((?:' + string + r'\s*)+)');
  final texts = <String>{};
  for (final file in Directory('lib').listSync(recursive: true)) {
    if (file is! File || !file.path.endsWith('.dart')) continue;
    if (file.path.contains('l10n')) continue;
    for (final m in call.allMatches(file.readAsStringSync())) {
      texts.add(RegExp(string)
          .allMatches(m[1]!)
          .map((s) => s[0]!.substring(1, s[0]!.length - 1))
          .join()
          .replaceAll(r'\n', '\n')
          .replaceAllMapped(RegExp(r'\\(.)'), (e) => e[1]!));
    }
  }
  return texts;
}

/// The error messages written in the migrations ("%" is a value).
Set<String> errorsInTheDatabase() => {
      for (final file in Directory('supabase/migrations').listSync())
        for (final m in RegExp(r"raise exception\s+'((?:[^']|'')*)'")
            .allMatches((file as File).readAsStringSync()))
          m[1]!.replaceAll("''", "'").replaceFirst('%', '{0}'),
    };

void main() {
  tearDown(() => appLanguage.value = 'en');

  test('every text has an Italian and a German translation', () {
    final texts = {...textsInTheApp(), ...errorsInTheDatabase(), ...serverPatterns};
    expect(texts.length, greaterThan(500));
    expect(texts.difference(italian.keys.toSet()), isEmpty);
    expect(texts.difference(german.keys.toSet()), isEmpty);
    expect(italian.keys.toSet().difference(german.keys.toSet()), isEmpty);
    expect(german.keys.toSet().difference(italian.keys.toSet()), isEmpty);
  });

  test('translations use the same values as the English text', () {
    Set<String> values(String s) =>
        {for (final m in RegExp(r'\{\d\}').allMatches(s)) m[0]!};
    for (final t in [...italian.entries, ...german.entries]) {
      expect(values(t.value), values(t.key), reason: t.value);
      expect(t.value, isNot(contains('#')));
    }
  });

  test('tr puts values in, and falls back to English', () {
    expect(tr('Name#first name'), 'Name');
    expect(tr('{0} you paid − {1}', ['Dinner', '€ 5.00']), 'Dinner you paid − € 5.00');
    appLanguage.value = 'de';
    expect(tr('Name#first name'), 'Vorname');
    expect(tr('{0} you paid − {1}', ['{1}', '€ 5.00']), '{1}: von dir bezahlt − € 5.00');
    expect(tr('Not in the list'), 'Not in the list');
  });

  test('server messages are translated, also with a value in them', () {
    appLanguage.value = 'it';
    expect(trServer('This activity is full'), 'Questa attività è al completo');
    expect(trServer('This athlete cannot run in category M21 in this race'),
        'Questo atleta non può correre nella categoria M21 in questa gara');
    expect(trServer('Something new'), 'Something new');
  });

  test('a club can only choose languages the database accepts', () {
    final sql = File('supabase/migrations/0030_club_language.sql').readAsStringSync();
    final codes = RegExp(r"language in \(([^)]*)\)").firstMatch(sql)![1]!;
    expect(languages.keys, codes.replaceAll(RegExp("[' ]"), '').split(','));
    for (final code in languages.keys) {
      expect(Locale(code).languageCode, code);
    }
  });
}
