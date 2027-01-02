import 'dart:typed_data';

import '../data/budget_models.dart';
import '../data/pdf.dart';
import '../data/travel_models.dart';
import 'dates.dart';
import 'departure_colors.dart';

/// A column of a table of people: heading, cell, total.
typedef _Column = (String, Object? Function(BudgetLine), Object?);

/// The budget as a PDF file: people, club, cars and accommodations.
Uint8List budgetPdf(Budget b, {required String title, required String clubName}) {
  String share(double v) => v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toStringAsFixed(2);
  double sum(double Function(BudgetLine) f) => b.lines.fold(0, (s, l) => s + f(l));
  final status = b.isFinal
      ? 'Closed${b.finalizedAt == null ? '' : ' on ${fmtDate(b.finalizedAt!)}'}'
      : 'Draft';

  // Same colours as on the budget page: one for each place people leave from,
  // none for people not travelling with the club.
  List<int?>? colors(Iterable<BudgetLine> lines) => b.hasDepartures
      ? [for (final l in lines) l.isTravelling ? departureColors[l.leavesFrom] : null]
      : null;

  // Each column: heading, cell of a person, total of the column. The blocks
  // are separated by a thick line, as on the budget page.
  PdfTable blockTable(String heading, String? note, List<List<_Column>> blocks,
      {required int rightFrom}) {
    final used = blocks.where((k) => k.isNotEmpty).toList();
    final all = used.expand((k) => k).toList();
    final starts = <int>{};
    var at = 0;
    for (final k in used.take(used.length - 1)) {
      starts.add(at += k.length);
    }
    return PdfTable(
      heading: heading,
      note: note,
      header: [for (final c in all) c.$1],
      rows: [for (final l in b.lines) [for (final c in all) c.$2(l)]],
      footer: [for (final c in all) c.$3],
      rightFrom: rightFrom,
      rowColors: colors(b.lines),
      blockStarts: starts,
    );
  }

  _Column money(String heading, double Function(BudgetLine) f) => (heading, f, sum(f));
  final _Column name = (
    'Name',
    (l) => l.name +
        (l.cancelledLate ? ' (cancelled late)' : '') +
        (l.isRegistered ? '' : ' (not registered)'),
    'Total',
  );
  double blocksDue(BudgetLine l) => b.blocks.fold(0, (s, k) => s + b.blockCost(k, l));
  double blocksOwed(BudgetLine l) => b.blocks.fold(0, (s, k) => s + l.owedIn(k));

  final people = blockTable(
    'People',
    'Total > 0: owes the club. Total < 0: the club owes them.'
        '${b.juniorWaiver == 0 ? '' : ' Waiver from the club: € ${b.juniorWaiver.toStringAsFixed(2)}.'}'
        '${b.blocks.isEmpty ? '' : ' Other: see the next table.'}',
    [
      [name],
      [
        if (b.hasClasses) ('Class', (l) => l.className ?? '–', ''),
        for (final r in b.races) ('Class ${r.title}', (l) => l.raceClasses[r.id] ?? '–', ''),
        if (b.races.isEmpty) money('Due: entry fee', (l) => l.fee),
        for (final r in b.races) money('Due: entry fee ${r.title}', (l) => l.raceFee(r.id)),
        money('Owed: waiver', (l) => l.waiver),
      ],
      [
        if (b.hasDepartures)
          ('Leaves from', (l) => l.isTravelling ? departures[l.leavesFrom] : '–', ''),
        ('Travel 0–1', (l) => share(l.travelShare), share(b.travelShares)),
        ('Car', (l) => l.drivesCar ? 'yes' : 'no', ''),
        money('Due: travel', b.travelCost),
        money('Owed: car', b.carRefund),
      ],
      [
        ('Accom. 0–1', (l) => share(l.accommodationShare), share(b.accommodationShares)),
        money('Due: accom.', b.accommodationCost),
        money('Owed: accom.', b.accommodationPaid),
      ],
      [
        if (b.blocks.isNotEmpty || b.hasOldOther) ...[
          money('Due: other', (l) => l.otherDue + blocksDue(l)),
          money('Owed: other', (l) => l.other + blocksOwed(l)),
        ],
      ],
      [money('Total', b.total)],
    ],
    rightFrom: 1 + (b.hasClasses ? 1 : 0) + b.races.length,
  );

  // The blocks in tables of their own, four by four to fit the page.
  final others = [
    for (var i = 0; i < b.blocks.length; i += 4)
      blockTable(
        i == 0 ? 'Other costs' : 'Other costs (continued)',
        null,
        [
          [name],
          for (final k in b.blocks.skip(i).take(4))
            [
              money('Owed: ${k.name}', (l) => l.owedIn(k)),
              ('Weight 0–1', (l) => share(l.weightIn(k)), share(b.blockWeights(k))),
              money('Due: ${k.name}', (l) => b.blockCost(k, l)),
            ],
        ],
        rightFrom: 1,
      ),
  ];

  final club = PdfTable(
    heading: 'Club',
    note: 'Expenses ${b.expenses.toStringAsFixed(2)} = people '
        '${(b.expenses - b.clubCost).toStringAsFixed(2)} + club ${b.clubCost.toStringAsFixed(2)}',
    header: [
      'Club', 'Paid: entry fees', 'Paid: accom.',
      for (final k in b.blocks) 'Paid: ${k.name}',
      if (b.hasOldOther) 'Paid: other',
      'Paid in total', 'Back from the people', 'Waivers given', 'Cost for the club',
    ],
    rows: [
      [
        clubName, b.feesTotal, b.clubAccommodation,
        for (final k in b.blocks) k.clubAmount,
        if (b.hasOldOther) b.clubOldOther,
        b.clubPaid, b.peopleTotal, b.waiversTotal, b.clubCost,
      ],
    ],
    rightFrom: 1,
    rowColors: const [clubColor],
  );

  final cars = PdfTable(
    heading: 'Cars',
    header: ['Car of', if (b.hasDepartures) 'Leaves from', 'Km', '€ per km', 'Fuel', 'Highway', 'Other', 'Car total'],
    rows: [
      for (final (l, c) in b.drivers)
        [
          l.name,
          if (b.hasDepartures) departures[l.leavesFrom],
          share(c.km), c.euroPerKm.toStringAsFixed(3), c.fuel, c.highway, c.other, c.cost,
        ],
    ],
    footer: ['Total', if (b.hasDepartures) '', '', '', '', '', '', b.carsTotal],
    rightFrom: b.hasDepartures ? 2 : 1,
    rowColors: colors(b.drivers.map((d) => d.$1)),
  );

  final accommodations = PdfTable(
    heading: 'Accommodation',
    header: ['Accommodation', 'Paid by', 'Total cost'],
    rows: [
      for (final a in b.accommodations)
        [
          a.name.isEmpty ? '–' : a.name,
          a.paidBy == null
              ? 'Club'
              : b.lines.where((l) => l.athleteId == a.paidBy).firstOrNull?.name ?? '?',
          a.total,
        ],
    ],
    footer: ['Total', '', b.accommodationTotal],
    rightFrom: 2,
  );

  return buildPdf(
    title: '$clubName – Budget: $title',
    subtitle: '$status · made on ${fmtDateTime(DateTime.now())} · amounts in €',
    landscape: true,
    tables: [
      people,
      ...others,
      club,
      if (b.drivers.isNotEmpty) cars,
      if (b.accommodations.isNotEmpty) accommodations,
    ],
  );
}
