import 'dart:js_interop';

import 'package:web/web.dart' as web;

import '../data/budget_models.dart';
import 'dates.dart';

/// Opens the budget tables (people, cars, accommodations) as a printable page
/// in a new browser tab and starts the browser's print dialog, where
/// "Save as PDF" makes the PDF.
///
/// A plain HTML page instead of a PDF package: those packages almost doubled
/// the code the browser loads in debug mode, and it stopped starting.
/// Returns false if the browser blocked the new tab.
bool printBudget(Budget b, {required String title, required String clubName}) {
  final html = budgetHtml(b, title: title, clubName: clubName);
  final blob = web.Blob([html.toJS].toJS, web.BlobPropertyBag(type: 'text/html'));
  final url = web.URL.createObjectURL(blob);
  return web.window.open(url, '_blank') != null;
}

/// The page itself: plain HTML tables.
String budgetHtml(Budget b, {required String title, required String clubName}) {
  String eur(double v) => '${v < 0 ? '−' : ''}${v.abs().toStringAsFixed(2)}';
  String share(double v) => v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toStringAsFixed(2);
  String esc(String s) => s
      .replaceAll('&', '&amp;')
      .replaceAll('<', '&lt;')
      .replaceAll('>', '&gt;')
      .replaceAll('"', '&quot;');

  // One table. Every column but the first (and the class) is a number.
  String table(List<String> headers, List<List<String>> rows,
      {List<String>? footer, int textColumns = 1}) {
    String cells(List<String> r, String tag) => [
          for (var i = 0; i < r.length; i++)
            '<$tag${i >= textColumns ? ' class="n"' : ''}>${esc(r[i])}</$tag>',
        ].join();
    return '<table><thead><tr>${cells(headers, 'th')}</tr></thead><tbody>'
        '${rows.map((r) => '<tr>${cells(r, 'td')}</tr>').join()}'
        '${footer == null ? '' : '<tr class="total">${cells(footer, 'td')}</tr>'}'
        '</tbody></table>';
  }

  double sum(double Function(BudgetLine) f) => b.lines.fold(0, (s, l) => s + f(l));
  final status = b.isFinal
      ? 'Closed${b.finalizedAt == null ? '' : ' on ${fmtDate(b.finalizedAt!)}'}'
      : 'Draft';

  final people = table(
    [
      'Name',
      if (b.hasClasses) 'Class',
      'Travel 0–1', 'Accom. 0–1', 'Car',
      'Due: entry fee', 'Due: travel', 'Due: accom.', 'Due: other',
      'Owed: waiver', 'Owed: car', 'Owed: other', 'Total',
    ],
    [
      for (final l in b.lines)
        [
          l.name + (l.cancelledLate ? ' (cancelled late)' : ''),
          if (b.hasClasses) l.className ?? '–',
          share(l.travelShare), share(l.accommodationShare), l.drivesCar ? 'yes' : 'no',
          eur(l.fee), eur(b.travelCost(l)), eur(b.accommodationCost(l)), eur(l.otherDue),
          eur(l.waiver), eur(b.carRefund(l)), eur(l.other), eur(b.total(l)),
        ],
    ],
    footer: [
      'Total',
      if (b.hasClasses) '',
      share(b.travelShares), share(b.accommodationShares), '',
      eur(sum((l) => l.fee)), eur(sum(b.travelCost)), eur(sum(b.accommodationCost)),
      eur(sum((l) => l.otherDue)), eur(sum((l) => l.waiver)), eur(sum(b.carRefund)),
      eur(sum((l) => l.other)), eur(sum(b.total)),
    ],
    textColumns: b.hasClasses ? 2 : 1,
  );

  final cars = b.drivers.isEmpty
      ? '<p>No cars.</p>'
      : table(
          ['Car of', 'Km', '€ per km', 'Highway', 'Other', 'Car total'],
          [
            for (final (l, c) in b.drivers)
              [l.name, share(c.km), c.euroPerKm.toStringAsFixed(3), eur(c.highway),
                eur(c.other), eur(c.cost)],
          ],
          footer: ['Total', '', '', '', '', eur(b.carsTotal)],
        );

  final accommodations = b.accommodations.isEmpty
      ? '<p>No accommodation.</p>'
      : table(
          ['Accommodation', 'Total cost'],
          [for (final a in b.accommodations) [a.name.isEmpty ? '–' : a.name, eur(a.total)]],
          footer: ['Total', eur(b.accommodationTotal)],
        );

  return '''<!DOCTYPE html>
<html><head><meta charset="utf-8">
<title>${esc('Budget – $title')}</title>
<style>
  @page { size: A4 landscape; margin: 12mm; }
  body { font-family: sans-serif; font-size: 10px; }
  h1 { font-size: 15px; margin: 0; }
  h2 { font-size: 12px; margin: 16px 0 4px; }
  table { border-collapse: collapse; }
  th, td { border: 1px solid #999; padding: 3px 5px; }
  th { background: #ddd; }
  .n { text-align: right; }
  .total td { font-weight: bold; }
  tr { break-inside: avoid; }
</style></head>
<body onload="window.print()">
<h1>${esc('$clubName – Budget: $title')}</h1>
<div>${esc('$status · printed ${fmtDateTime(DateTime.now())} · amounts in €')}</div>
<h2>People</h2>
<div>Total &gt; 0: owes the club. Total &lt; 0: the club owes them.</div>
$people
<h2>Cars</h2>
$cars
<h2>Accommodation</h2>
$accommodations
</body></html>''';
}
