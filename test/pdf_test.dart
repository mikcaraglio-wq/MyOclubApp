import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:myoclub_app/data/budget_models.dart';
import 'package:myoclub_app/data/reports.dart';
import 'package:myoclub_app/ui/budget_pdf.dart';

/// Set PDF_OUT to a folder to look at the files made by these tests.
void _keep(String name, List<int> bytes) {
  final dir = Platform.environment['PDF_OUT'];
  if (dir != null) File('$dir/$name').writeAsBytesSync(bytes);
}

void main() {
  test('A long report makes a PDF of several pages', () {
    final bytes = reportPdf(Report(
      title: 'Città di Cuneo – Sprint',
      subtitle: '21/02/2027 · 90 registered',
      landscape: true,
      header: ['Surname', 'Name', 'Category', 'Note', 'A question with a long label', 'Amount'],
      rows: [
        for (var i = 0; i < 90; i++)
          ['Rossi $i', 'Niccolò', '✓', i == 3 ? 'long note ' * 60 : 'Kovačič € 5\nline 2', null, -i / 3],
        ['x' * 400, '', '', 'long note ' * 1500, null, 0.0],
      ],
    ));
    _keep('report.pdf', bytes);
    final text = latin1.decode(bytes);
    expect(text, startsWith('%PDF-'));
    expect(text.trimRight(), endsWith('%%EOF'));
    expect(int.parse(RegExp(r'/Count (\d+)').firstMatch(text)![1]!), greaterThan(2));
    // startxref points at the table of the objects, and that at each object.
    final start = int.parse(RegExp(r'startxref\n(\d+)').firstMatch(text)![1]!);
    expect(text.substring(start), startsWith('xref'));
    final offsets = RegExp(r'(\d{10}) 00000 n').allMatches(text).toList();
    for (var i = 0; i < offsets.length; i++) {
      expect(text.substring(int.parse(offsets[i][1]!)), startsWith('${i + 1} 0 obj'));
    }
  });

  test('Empty report and budget make a PDF', () {
    _keep('empty.pdf', reportPdf(const Report(title: 'Empty', header: ['A'], rows: [])));
    final b = Budget(lines: [
      BudgetLine(athleteId: 'a', name: 'Verdi Anna', className: 'W14', defaultTravel: 1,
          defaultAccommodation: 0.5, defaultDrives: true, defaultEntryFee: 7),
      BudgetLine(athleteId: 'b', name: 'Rossi Ugo', className: 'M45', defaultTravel: 1,
          defaultAccommodation: 1, defaultDrives: false, defaultEntryFee: 15),
    ], hasClasses: true, accommodations: [BudgetAccommodation(name: 'Hotel', total: 120)]);
    final bytes = budgetPdf(b, title: 'Coppa Italia', clubName: 'Club');
    _keep('budget.pdf', bytes);
    expect(latin1.decode(bytes), startsWith('%PDF-'));
  });

  test('The budget of a trip with several races makes a PDF', () {
    final b = Budget(hasClasses: false, hasDepartures: true, blocks: [
      for (var i = 1; i <= 10; i++) BudgetBlock(name: 'Dinner $i', clubAmount: 10.0 * i),
    ], accommodations: [
      BudgetAccommodation(name: 'Hut', total: 90, paidBy: 'b'),
    ], races: [
      for (var i = 1; i <= 4; i++)
        BudgetRace(id: 'r$i', title: 'Coppa Italia $i – Middle', date: DateTime(2027, 5, i)),
    ], lines: [
      BudgetLine(athleteId: 'a', name: 'Verdi Anna', raceClasses: {'r1': 'W14', 'r2': 'W16'},
          defaultTravel: 1, defaultRaceFees: {'r1': 7, 'r2': 7}, raceFees: {'r3': 12.5}, defaultDeparture: 'torino',
          defaultDrives: true),
      BudgetLine(athleteId: 'b', name: 'Rossi Ugo', defaultDeparture: 'cuneo'),
      BudgetLine(athleteId: 'c', name: 'Neri Eva'),
    ]);
    final bytes = budgetPdf(b, title: 'Coppa Italia', clubName: 'Club');
    _keep('trip_budget.pdf', bytes);
    expect(latin1.decode(bytes), startsWith('%PDF-'));
  });
}
