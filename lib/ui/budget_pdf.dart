import 'dart:typed_data';

import '../data/budget_models.dart';
import '../data/pdf.dart';
import '../data/travel_models.dart';
import '../l10n/l10n.dart';
import 'dates.dart';
import 'departure_colors.dart';

/// A column of a table of people: heading, cell, total.
typedef _Column = (String, Object? Function(BudgetLine), Object?);

/// The budget as a PDF file: people, club, cars and accommodations.
Uint8List budgetPdf(Budget b, {required String title, required String clubName}) {
  String share(double v) => v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toStringAsFixed(2);
  double sum(double Function(BudgetLine) f) => b.lines.fold(0, (s, l) => s + f(l));
  final status = b.isFinal
      ? (b.finalizedAt == null
          ? tr('Closed#budget')
          : tr('Closed on {0}', [fmtDate(b.finalizedAt!)]))
      : tr('Draft');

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
    tr('Name'),
    (l) => l.name +
        (l.cancelledLate ? tr(' (cancelled late)') : '') +
        (l.isRegistered ? '' : tr(' (not registered)')),
    tr('Total'),
  );
  double blocksDue(BudgetLine l) => b.blocks.fold(0, (s, k) => s + b.blockCost(k, l));
  double blocksOwed(BudgetLine l) => b.blocks.fold(0, (s, k) => s + l.owedIn(k));

  final people = blockTable(
    tr('People'),
    [
      tr('Total > 0: owes the club. Total < 0: the club owes them.'),
      if (b.juniorWaiver != 0) tr('Waiver from the club: € {0}.', [b.juniorWaiver.toStringAsFixed(2)]),
      if (b.blocks.isNotEmpty) tr('Other: see the next table.'),
    ].join(' '),
    [
      [name],
      [
        if (b.hasClasses) (tr('Class'), (l) => l.className ?? '–', ''),
        for (final r in b.races) (tr('Class {0}', [r.title]), (l) => l.raceClasses[r.id] ?? '–', ''),
        if (b.races.isEmpty) money(tr('Due: entry fee'), (l) => l.fee),
        for (final r in b.races) money(tr('Due: entry fee {0}', [r.title]), (l) => l.raceFee(r.id)),
        money(tr('Owed: waiver'), (l) => l.waiver),
      ],
      [
        if (b.hasDepartures)
          (tr('Leaves from'), (l) => l.isTravelling ? departures[l.leavesFrom] : '–', ''),
        (tr('Travel 0–1'), (l) => share(l.travelShare), share(b.travelShares)),
        (tr('Car'), (l) => l.drivesCar ? tr('yes') : tr('no'), ''),
        money(tr('Due: travel'), b.travelCost),
        money(tr('Owed: car'), b.carRefund),
      ],
      [
        (tr('Accom. 0–1'), (l) => share(l.accommodationShare), share(b.accommodationShares)),
        money(tr('Due: accom.'), b.accommodationCost),
        money(tr('Owed: accom.'), b.accommodationPaid),
      ],
      [
        if (b.blocks.isNotEmpty || b.hasOldOther) ...[
          money(tr('Due: other'), (l) => l.otherDue + blocksDue(l)),
          money(tr('Owed: other'), (l) => l.other + blocksOwed(l)),
        ],
      ],
      [money(tr('Total'), b.total)],
    ],
    rightFrom: 1 + (b.hasClasses ? 1 : 0) + b.races.length,
  );

  // The blocks in tables of their own, four by four to fit the page.
  final others = [
    for (var i = 0; i < b.blocks.length; i += 4)
      blockTable(
        i == 0 ? tr('Other costs') : tr('Other costs (continued)'),
        null,
        [
          [name],
          for (final k in b.blocks.skip(i).take(4))
            [
              money(tr('Owed: {0}', [k.name]), (l) => l.owedIn(k)),
              (tr('Weight 0–1'), (l) => share(l.weightIn(k)), share(b.blockWeights(k))),
              money(tr('Due: {0}', [k.name]), (l) => b.blockCost(k, l)),
            ],
        ],
        rightFrom: 1,
      ),
  ];

  final club = PdfTable(
    heading: tr('Club'),
    note: tr('Expenses {0} = people '
        '{1} + club {2}', [b.expenses.toStringAsFixed(2), (b.expenses - b.clubCost).toStringAsFixed(2), b.clubCost.toStringAsFixed(2)]),
    header: [
      tr('Club'), tr('Paid: entry fees'), tr('Paid: accom.'),
      for (final k in b.blocks) tr('Paid: {0}', [k.name]),
      if (b.hasOldOther) tr('Paid: other'),
      tr('Paid in total'), tr('Back from the people'), tr('Waivers given'), tr('Cost for the club'),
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
    heading: tr('Cars'),
    header: [tr('Car of'), if (b.hasDepartures) tr('Leaves from'), tr('Km'), tr('€ per km'), tr('Fuel'), tr('Highway'), tr('Other'), tr('Car total')],
    rows: [
      for (final (l, c) in b.drivers)
        [
          l.name,
          if (b.hasDepartures) departures[l.leavesFrom],
          share(c.km), c.euroPerKm.toStringAsFixed(3), c.fuel, c.highway, c.other, c.cost,
        ],
    ],
    footer: [tr('Total'), if (b.hasDepartures) '', '', '', '', '', '', b.carsTotal],
    rightFrom: b.hasDepartures ? 2 : 1,
    rowColors: colors(b.drivers.map((d) => d.$1)),
  );

  final accommodations = PdfTable(
    heading: tr('Accommodation'),
    header: [tr('Accommodation'), tr('Paid by'), tr('Total cost')],
    rows: [
      for (final a in b.accommodations)
        [
          a.name.isEmpty ? '–' : a.name,
          a.paidBy == null
              ? tr('Club')
              : b.lines.where((l) => l.athleteId == a.paidBy).firstOrNull?.name ?? '?',
          a.total,
        ],
    ],
    footer: [tr('Total'), '', b.accommodationTotal],
    rightFrom: 2,
  );

  return buildPdf(
    title: tr('{0} – Budget: {1}', [clubName, title]),
    subtitle: tr('{0} · made on {1} · amounts in €', [status, fmtDateTime(DateTime.now())]),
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
