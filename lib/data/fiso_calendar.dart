import 'dart:convert';

import '../l10n/l10n.dart';
import 'activity_models.dart';

/// One row of the calendar file from https://www.fiso.it/gare
/// ("Scarica in formato csv").
class FisoRace {
  final DateTime date;
  final String state;
  final String discipline; // 'CO', 'MTBO', …
  final int? level; // 1–4, null for other events
  final String name;
  final String location;
  final String organiser;
  final String year;
  final String number;

  const FisoRace({
    required this.date,
    required this.state,
    required this.discipline,
    required this.level,
    required this.name,
    required this.location,
    required this.organiser,
    required this.year,
    required this.number,
  });

  /// Identifies the race in later imports. Null for rows without a number:
  /// FISO leaves those in the file but doesn't show them in its calendar.
  String? get ref => number.isEmpty ? null : 'fiso:$year:$number';

  bool get canImport =>
      ref != null &&
      state == 'DA SVOLGERE' &&
      !name.toUpperCase().contains('ANNULLAT');

  String? get format {
    final n = name.toUpperCase();
    final relay = n.contains('RELAY') || n.contains('STAFFETTA');
    if (relay) return n.contains('SPRINT') ? 'sprint_relay' : 'relay';
    if (n.contains('SPRINT')) return 'sprint';
    if (n.contains('MIDDLE')) return 'middle';
    if (n.contains('LONG')) return 'long';
    return null;
  }

  /// A championship that is also a Coppa Italia race follows the championship
  /// categories, because the rules allow no others there.
  String get kind {
    final n = name.toUpperCase();
    if (RegExp(r'CAMPIONAT[OI] ITALIAN[OI]').hasMatch(n)) return 'campionato_italiano';
    if (n.contains('COPPA ITALIA')) return 'coppa_italia';
    return 'other';
  }

  /// A draft for the club, with the default registration dates. The file has no start time, so 9:00 is a placeholder.
  Activity toDraft(String clubId, {required DateTime created}) => Activity(
        clubId: clubId,
        title: name,
        location: location,
        description: tr('Organiser: {0}\n'
            'Imported from the FISO calendar. Start time to be confirmed.', [organiser]),
        startsAt: DateTime(date.year, date.month, date.day, 9),
        raceKind: kind,
        raceFormat: format,
        raceLevel: level,
        categories: standardCategories(kind, format),
        externalRef: ref,
      )..setDefaultDates(created);
}

/// The file is Windows-1252; also accepts UTF-8 in case it was saved again.
String decodeFisoFile(List<int> bytes) {
  try {
    return utf8.decode(bytes);
  } on FormatException {
    const punctuation = {
      0x80: '€', 0x85: '…', 0x91: '‘', 0x92: '’', 0x93: '“', 0x94: '”',
      0x96: '–', 0x97: '—',
    };
    return bytes.map((b) => punctuation[b] ?? String.fromCharCode(b)).join();
  }
}

/// Reads the calendar, sorted by date. Throws [FormatException] if this isn't
/// a FISO calendar file or a line can't be read.
List<FisoRace> parseFisoCalendar(String text) {
  final lines = const LineSplitter()
      .convert(text.replaceFirst('\uFEFF', ''))
      .where((l) => l.trim().isNotEmpty)
      .toList();
  final header = lines.isEmpty ? <String>[] : lines.first.split(';');
  int column(String name) {
    final i = header.indexWhere((h) => h.trim().startsWith(name));
    if (i < 0) throw FormatException(tr('This is not a FISO calendar file.'));
    return i;
  }

  final date = column('DATA'), state = column('STATO');
  final discipline = column('DISCIPLINA'), level = column('INTERESSE');
  final name = column('NOME'), place = column('LUOGO');
  final organiser = column('SOCIET'), year = column('ANNO');
  final number = column('NUMERO');

  final races = <FisoRace>[];
  for (var i = 1; i < lines.length; i++) {
    final f = lines[i]
        .split(';')
        .map((s) => s.trim().replaceAll(RegExp(r'\s+'), ' '))
        .toList();
    final d = RegExp(r'^(\d{2})/(\d{2})/(\d{4})$')
        .firstMatch(date < f.length ? f[date] : '');
    if (f.length != header.length || d == null) {
      throw FormatException(tr('Line {0} of the file cannot be read.', [i + 1]));
    }
    races.add(FisoRace(
      date: DateTime(int.parse(d[3]!), int.parse(d[2]!), int.parse(d[1]!)),
      state: f[state],
      discipline: f[discipline],
      level: int.tryParse(RegExp(r'^(\d)').firstMatch(f[level])?[1] ?? ''),
      name: f[name],
      location: f[place],
      organiser: f[organiser],
      year: f[year],
      number: f[number],
    ));
  }
  races.sort((a, b) => a.date.compareTo(b.date));
  return races;
}
