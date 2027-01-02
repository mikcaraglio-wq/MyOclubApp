import 'dart:typed_data';

import '../l10n/l10n.dart';
import 'activity_models.dart';
import 'models.dart';
import 'pdf.dart';
import 'travel_models.dart';
import 'trip_models.dart';

/// A table to download as CSV or PDF. Cells are text, numbers (amounts)
/// or null (empty).
class Report {
  final String title;

  /// One line under the title in the PDF (date, totals, …).
  final String subtitle;
  final List<String> header;
  final List<List<Object?>> rows;

  /// A landscape page in the PDF (wide tables).
  final bool landscape;

  const Report({
    required this.title,
    required this.header,
    required this.rows,
    this.subtitle = '',
    this.landscape = false,
  });

  String fileName(String extension) => fileNameFrom(title, extension);

  /// CSV as Excel opens it in Italy: ";" between fields, "," for decimals,
  /// Windows line ends. The caller adds the UTF-8 byte order mark.
  String toCsv() {
    String cell(Object? v) {
      final s = switch (v) {
        null => '',
        double d => d.toStringAsFixed(2).replaceAll('.', ','),
        _ => v.toString(),
      };
      return RegExp(r'[;"\r\n]').hasMatch(s) ? '"${s.replaceAll('"', '""')}"' : s;
    }

    return [header, ...rows].map((r) => r.map(cell).join(';')).join('\r\n');
  }
}

/// A file name made from a title: letters, digits and dashes only.
String fileNameFrom(String title, String extension) {
  final base = title
      .toLowerCase()
      .replaceAll(RegExp(r'[àáâä]'), 'a')
      .replaceAll(RegExp(r'[èéêë]'), 'e')
      .replaceAll(RegExp(r'[ìíîï]'), 'i')
      .replaceAll(RegExp(r'[òóôö]'), 'o')
      .replaceAll(RegExp(r'[ùúûü]'), 'u')
      .replaceAll(RegExp(r'[^a-z0-9]+'), '-')
      .replaceAll(RegExp(r'^-+|-+$'), '');
  return '${base.isEmpty ? 'report' : base}.$extension';
}

Uint8List reportPdf(Report r) => buildPdf(
      title: r.title,
      subtitle: r.subtitle,
      landscape: r.landscape,
      tables: [PdfTable(header: r.header, rows: r.rows)],
    );

/// The person's details that FISO entries need, in the column order used by
/// every registration report.
List<String> get _personHeader => [tr('Surname'), tr('Name#first name'), tr('Year'), tr('Sex'), tr('FISO card'), tr('SI card')];

List<Object?> _personCells(Athlete? a, {required String fallbackName, String? siCard}) => [
      a?.lastName ?? fallbackName,
      a?.firstName ?? '',
      a?.birthYear?.toString(),
      a?.sex,
      a?.federationNumber,
      (siCard?.isNotEmpty ?? false) ? siCard : a?.siCard,
    ];

/// Travel and accommodation columns, only for the questions that are asked.
/// [place]: whether people are asked where they leave from.
List<String> _travelHeader(bool travel, bool accommodation, {required bool place}) => [
      if (travel) ...[
        tr('Travels with the club'),
        if (place) tr('Leaves from'),
        tr('Places in their car'),
      ],
      if (accommodation) tr('Accommodation with the club'),
    ];

List<Object?> _travelCells(TravelAnswers t, bool travel, bool accommodation,
    {required bool place}) {
  String yesNo(bool? v) => v == null ? '' : (v ? tr('yes') : tr('no'));
  return [
    if (travel) ...[
      yesNo(t.withClub),
      if (place) departures[t.departure],
      // "yes" for registrations made before the places were asked.
      t.drivesCar ? (t.carSeats?.toString() ?? tr('yes')) : null,
    ],
    if (accommodation) yesNo(t.accommodation),
  ];
}

int _byName(Athlete? a, Athlete? b, String an, String bn) {
  final c = (a?.lastName ?? an).toLowerCase().compareTo((b?.lastName ?? bn).toLowerCase());
  return c != 0 ? c : (a?.firstName ?? '').toLowerCase().compareTo((b?.firstName ?? '').toLowerCase());
}

/// Who is registered for an activity (not the cancelled ones), by category
/// and surname (people just coming along last), with the answers to the form.
/// [people]: everyone in the club by id, for card numbers and birth year.
Report activityReport(Activity activity, List<Question> questions,
    List<Registration> registrations, Map<String, Athlete> people) {
  final active = registrations.where((r) => r.isActive).toList()
    ..sort((a, b) {
      if (a.comingAlong != b.comingAlong) return a.comingAlong ? 1 : -1;
      final c = (a.category ?? '~').compareTo(b.category ?? '~');
      return c != 0
          ? c
          : _byName(people[a.athleteId], people[b.athleteId], a.athleteName ?? '',
              b.athleteName ?? '');
    });
  final event = activity.isEvent;
  final along = active.where((r) => r.comingAlong).length;
  return Report(
    title: activity.title,
    subtitle: [
      _date(activity.startsAt),
      if (activity.location != null) activity.location!,
      if (event)
        tr('{0} taking part', [active.length - along])
      else
        tr('{0} registered', [active.length - along]),
      if (along > 0) tr('{0} just coming along', [along]),
    ].join(' · '),
    landscape: true,
    // An event has no SI card and no category.
    header: [
        if (event) ..._personHeader.take(5) else ...[..._personHeader, tr('Category')],
        ..._travelHeader(activity.askTravel, activity.askAccommodation,
            place: hasDeparture(activity.type)),
        tr('Note'), tr('Direttivo note'),
        for (final q in questions) q.label],
    rows: [
      for (final r in active)
        [
          ..._personCells(people[r.athleteId],
              fallbackName: r.athleteName ?? '?', siCard: r.siCard).take(event ? 5 : 6),
          if (!event)
            r.comingAlong
                ? comingAlongLabel
                : r.category == null ? null : categoryLabel(r.category!),
          ..._travelCells(r.travel, activity.askTravel, activity.askAccommodation,
              place: hasDeparture(activity.type)),
          r.notes,
          r.adminNote,
          for (final q in questions)
            r.answers.containsKey(q.id) ? answerText(q, r.answers[q.id]) : null,
        ],
    ],
  );
}

/// Everyone on a trip: one column per race with their category (empty =
/// not in that race), then travel, accommodation and notes.
Report tripReport(Trip trip, List<TripPerson> tripPeople, Map<String, Athlete> people) {
  final list = [...tripPeople]
    ..sort((a, b) => _byName(people[a.athleteId], people[b.athleteId], a.name, b.name));
  return Report(
    title: trip.title,
    subtitle: [
      if (trip.races.isNotEmpty) _date(trip.races.first.startsAt),
      if (trip.location != null) trip.location!,
      tr('{0} people', [list.length]),
    ].join(' · '),
    landscape: true,
    header: [
      ..._personHeader,
      for (final r in trip.races) '${r.title} (${_date(r.startsAt)})',
      ..._travelHeader(trip.askTravel, trip.askAccommodation, place: true),
      tr('Note'), tr('Direttivo note'),
    ],
    rows: [
      for (final p in list)
        [
          ..._personCells(people[p.athleteId], fallbackName: p.name),
          for (final r in trip.races)
            p.races.containsKey(r.id)
                ? (p.races[r.id] == null ? '✓' : categoryLabel(p.races[r.id]!))
                : null,
          ..._travelCells(p.travel, trip.askTravel, trip.askAccommodation, place: true),
          p.notes,
          p.adminNote,
        ],
    ],
  );
}

/// Every person's balance, family by family. Amount > 0: owes the club.
/// [balances]: athlete id → (approved balance, pending).
Report balancesReport(String clubName, List<Family> families,
    Map<String, (double, double)> balances, {required DateTime now}) {
  var total = 0.0;
  final rows = <List<Object?>>[];
  for (final f in families) {
    for (final a in f.people) {
      final (balance, pending) = balances[a.id] ?? (0.0, 0.0);
      total += balance;
      rows.add([f.name, a.lastName, a.firstName, balance, pending == 0 ? null : pending]);
    }
  }
  return Report(
    title: tr('{0} – balances', [clubName]),
    subtitle: tr('{0} · amounts in € · > 0 owes the club, < 0 credit · '
        'total {1}', [_date(now), total.toStringAsFixed(2)]),
    header: [tr('Family'), tr('Surname'), tr('Name#first name'), tr('Balance'), tr('Waiting for approval')],
    rows: rows,
  );
}

/// All entries of the club balance, oldest first. [entries] carry the
/// person's name; [titles] maps activity and trip ids to their titles.
Report movementsReport(String clubName, List<LedgerEntry> entries,
    Map<String, String> titles, {required DateTime now}) {
  final statuses = {
    'approved': tr('approved'),
    'pending': tr('waiting'),
    'rejected': tr('rejected'),
  };
  final list = [...entries]..sort((a, b) => a.createdAt.compareTo(b.createdAt));
  return Report(
    title: tr('{0} – balance entries', [clubName]),
    subtitle: tr('{0} · amounts in € · > 0 owed to the club, < 0 paid or credit', [_date(now)]),
    landscape: true,
    header: [tr('Date'), tr('Person'), tr('Kind'), tr('Activity / trip'), tr('Description'), tr('Amount'), tr('Status')],
    rows: [
      for (final e in list)
        [
          _date(e.createdAt.toLocal()),
          e.athleteName,
          ledgerKinds[e.kind] ?? e.kind,
          titles[e.tripId] ?? titles[e.activityId],
          e.description,
          e.amount,
          statuses[e.status] ?? e.status,
        ],
    ],
  );
}

String _date(DateTime d) =>
    '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year}';
