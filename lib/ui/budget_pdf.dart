import 'dart:typed_data';

import '../data/budget_models.dart';
import '../data/pdf.dart';
import 'dates.dart';

/// The budget as a PDF file: people, cars and accommodations.
Uint8List budgetPdf(Budget b, {required String title, required String clubName}) {
  String share(double v) => v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toStringAsFixed(2);
  double sum(double Function(BudgetLine) f) => b.lines.fold(0, (s, l) => s + f(l));
  final status = b.isFinal
      ? 'Closed${b.finalizedAt == null ? '' : ' on ${fmtDate(b.finalizedAt!)}'}'
      : 'Draft';

  final people = PdfTable(
    heading: 'People',
    note: 'Total > 0: owes the club. Total < 0: the club owes them.',
    header: [
      'Name',
      if (b.hasClasses) 'Class',
      'Travel 0–1', 'Accom. 0–1', 'Car',
      'Due: entry fee', 'Due: travel', 'Due: accom.', 'Due: other',
      'Owed: waiver', 'Owed: car', 'Owed: other', 'Total',
    ],
    rows: [
      for (final l in b.lines)
        [
          l.name + (l.cancelledLate ? ' (cancelled late)' : ''),
          if (b.hasClasses) l.className ?? '–',
          share(l.travelShare), share(l.accommodationShare), l.drivesCar ? 'yes' : 'no',
          l.fee, b.travelCost(l), b.accommodationCost(l), l.otherDue,
          l.waiver, b.carRefund(l), l.other, b.total(l),
        ],
    ],
    footer: [
      'Total',
      if (b.hasClasses) '',
      share(b.travelShares), share(b.accommodationShares), '',
      sum((l) => l.fee), sum(b.travelCost), sum(b.accommodationCost),
      sum((l) => l.otherDue), sum((l) => l.waiver), sum(b.carRefund),
      sum((l) => l.other), sum(b.total),
    ],
    rightFrom: b.hasClasses ? 2 : 1,
  );

  final cars = PdfTable(
    heading: 'Cars',
    header: ['Car of', 'Km', '€ per km', 'Highway', 'Other', 'Car total'],
    rows: [
      for (final (l, c) in b.drivers)
        [l.name, share(c.km), c.euroPerKm.toStringAsFixed(3), c.highway, c.other, c.cost],
    ],
    footer: ['Total', '', '', '', '', b.carsTotal],
    rightFrom: 1,
  );

  final accommodations = PdfTable(
    heading: 'Accommodation',
    header: ['Accommodation', 'Total cost'],
    rows: [
      for (final a in b.accommodations) [a.name.isEmpty ? '–' : a.name, a.total],
    ],
    footer: ['Total', b.accommodationTotal],
    rightFrom: 1,
  );

  return buildPdf(
    title: '$clubName – Budget: $title',
    subtitle: '$status · made on ${fmtDateTime(DateTime.now())} · amounts in €',
    landscape: true,
    tables: [
      people,
      if (b.drivers.isNotEmpty) cars,
      if (b.accommodations.isNotEmpty) accommodations,
    ],
  );
}
