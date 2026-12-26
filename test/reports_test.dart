import 'package:flutter_test/flutter_test.dart';
import 'package:myoclub_app/data/activity_models.dart';
import 'package:myoclub_app/data/models.dart';
import 'package:myoclub_app/data/reports.dart';

void main() {
  test('CSV for Italian Excel: semicolons, decimal comma, quoting', () {
    const r = Report(
      title: 'x',
      header: ['Name', 'Amount', 'Note'],
      rows: [
        ['Rossi; Luca', 12.5, null],
        ['Bianchi', -3.0, 'said "hi"\nbye'],
      ],
    );
    expect(
      r.toCsv(),
      'Name;Amount;Note\r\n'
      '"Rossi; Luca";12,50;\r\n'
      'Bianchi;-3,00;"said ""hi""\nbye"',
    );
  });

  test('File names keep only plain letters and digits', () {
    const r = Report(title: 'Città di Cuneo – Sprint!', header: [], rows: []);
    expect(r.fileName('csv'), 'citta-di-cuneo-sprint.csv');
  });

  test('Activity report: only active, by category then surname, card details', () {
    final activity = Activity(
        clubId: 'c', title: 'Sprint Cuneo', startsAt: DateTime(2027, 2, 21, 9));
    final q = Question(id: 'q1', label: 'Bus?', type: 'yes_no');
    Registration reg(String id, String athlete, String status, String? cat,
            {String? si, bool along = false, Map<String, dynamic> answers = const {}}) =>
        Registration(
            id: id,
            activityId: 'a',
            athleteId: athlete,
            status: status,
            category: cat,
            comingAlong: along,
            siCard: si,
            answers: answers);
    final people = {
      'p1': const Athlete(
          id: 'p1', clubId: 'c', firstName: 'Anna', lastName: 'Verdi',
          birthYear: 2012, sex: 'W', federationNumber: 'PI1', siCard: '111'),
      'p2': const Athlete(
          id: 'p2', clubId: 'c', firstName: 'Bruno', lastName: 'Bianchi',
          birthYear: 1980, sex: 'M', federationNumber: 'PI2'),
      'p3': const Athlete(id: 'p3', clubId: 'c', firstName: 'Carla', lastName: 'Rossi'),
    };
    final report = activityReport(activity, [q], [
      reg('r1', 'p1', 'registered', 'W14', answers: {'q1': true}),
      reg('r2', 'p2', 'registered', 'M45', si: '999'),
      reg('r3', 'p3', 'cancelled', 'W14'),
    ], people);
    final withDriver = activityReport(activity, [q], [
      reg('r4', 'p3', 'registered', null, along: true),
      reg('r1', 'p1', 'registered', 'W14'),
    ], people);
    expect(withDriver.rows.last[6], 'Just coming along'); // after the runners
    expect(withDriver.subtitle, contains('1 registered · 1 just coming along'));
    final dinner = activityReport(
        Activity(clubId: 'c', title: 'x', type: 'event', startsAt: DateTime(2027, 2, 21)),
        [q], [reg('r1', 'p1', 'registered', null, answers: {'q1': true})], people);
    expect(dinner.header, isNot(contains('Category')));
    expect(dinner.header, isNot(contains('SI card')));
    expect(dinner.rows.single.length, dinner.header.length);

    expect(report.header.last, 'Bus?');
    expect(report.rows.length, 2); // the cancelled one is left out
    // M45 before W14; the registration's SI card wins over the profile's.
    expect(report.rows[0].take(7).toList(),
        ['Bianchi', 'Bruno', '1980', 'M', 'PI2', '999', 'M45']);
    expect(report.rows[1].take(7).toList(),
        ['Verdi', 'Anna', '2012', 'W', 'PI1', '111', 'W14']);
    expect(report.rows[1].last, 'Yes');
    expect(report.subtitle, contains('2 registered'));
  });

  test('Balances report adds up the approved balances', () {
    final report = balancesReport(
      'Club',
      [
        const Family(id: 'f', name: 'Verdi', people: [
          Athlete(id: 'p1', clubId: 'c', firstName: 'Anna', lastName: 'Verdi'),
          Athlete(id: 'p2', clubId: 'c', firstName: 'Ugo', lastName: 'Verdi'),
        ]),
      ],
      {'p1': (20.0, -10.0)},
      now: DateTime(2027, 1, 1),
    );
    expect(report.rows, [
      ['Verdi', 'Verdi', 'Anna', 20.0, -10.0],
      ['Verdi', 'Verdi', 'Ugo', 0.0, null],
    ]);
    expect(report.subtitle, contains('total 20.00'));
  });
}
