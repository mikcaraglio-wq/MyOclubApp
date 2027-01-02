import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:myoclub_app/data/activity_models.dart';
import 'package:myoclub_app/data/travel_models.dart';
import 'package:myoclub_app/data/trip_models.dart';
import 'package:myoclub_app/data/budget_models.dart';
import 'package:myoclub_app/data/fiso_calendar.dart';
import 'package:myoclub_app/data/models.dart';
import 'package:myoclub_app/screens/registration_form_screen.dart';
import 'package:myoclub_app/ui/helpers.dart';
import 'package:myoclub_app/ui/travel_questions.dart';

void main() {
  test('Only club athletes have a category', () {
    Athlete who(String? m) =>
        Athlete(id: 'p', clubId: 'c', firstName: 'A', lastName: 'B', membership: m);
    Activity act(String type) =>
        Activity(clubId: 'c', title: 'x', type: type, startsAt: DateTime(2027, 3, 1));
    expect(act('competition').hasCategoryFor(who('competitive')), isTrue);
    expect(act('competition').hasCategoryFor(who('non_competitive')), isTrue);
    expect(act('competition').hasCategoryFor(who('other')), isFalse);
    expect(act('training').hasCategoryFor(who('other')), isFalse);
    expect(act('training').hasCategoryFor(who('competitive')), isTrue);
  });

  test('Athlete balance parses numbers and strings', () {
    final a = Athlete.fromRow(
      {
        'id': '1',
        'club_id': 'c',
        'first_name': 'Luca',
        'last_name': 'Rossi',
        'birth_year': 2014,
      },
      relation: 'guardian',
      canEdit: true,
      balanceRow: {'balance': '12.50', 'pending': -3},
    );
    expect(a.fullName, 'Luca Rossi');
    expect(a.balance, 12.5);
    expect(a.pending, -3.0);
  });

  test('Invite link keeps the app address and round-trips the token', () {
    final link = inviteLink('abc123',
        base: Uri.parse('https://club.example/app/?code=old#/x'));
    expect(link, 'https://club.example/app/?invite=abc123');
    expect(inviteTokenFrom(Uri.parse(link)), 'abc123');
    expect(inviteTokenFrom(Uri.parse('https://club.example/')), isNull);
    expect(inviteTokenFrom(Uri.parse('https://club.example/?invite=')), isNull);
  });

  test('Family sorts parents first and reads login status', () {
    Map<String, dynamic> person(String name, String role,
            {List access = const [], List invites = const []}) =>
        {
          'id': name,
          'club_id': 'c',
          'family_id': 'f',
          'family_role': role,
          'participates': role == 'child',
          'first_name': name,
          'last_name': 'Rossi',
          'athlete_access': access,
          'invites': invites,
        };
    Map<String, dynamic> invite(Duration left, {bool revoked = false}) => {
          'revoked': revoked,
          'uses': 0,
          'expires_at': DateTime.now().toUtc().add(left).toIso8601String(),
        };
    final f = Family.fromRow({
      'id': 'f',
      'name': 'Rossi',
      'athletes': [
        person('Ada', 'child', access: [
          {'relation': 'guardian'}
        ], invites: [
          invite(const Duration(days: -1)),
          invite(const Duration(days: 1), revoked: true),
        ]),
        person('Bea', 'child', invites: [invite(const Duration(days: 1))]),
        person('Zoe', 'parent', access: [
          {'relation': 'self'}
        ]),
      ],
    });
    expect(f.people.map((p) => p.firstName), ['Zoe', 'Ada', 'Bea']);
    expect(f.people.map((p) => p.login),
        [LoginStatus.connected, LoginStatus.none, LoginStatus.linkSent]);
    expect(f.people.first.participates, isFalse);
  });

  group('FISO calendar', () {
    const header = 'DATA;STATO;DISCIPLINA;INTERESSE;NOME;LUOGO;'
        'SOCIETÀ ORGANIZZATRICE;ORGANO DI APPARTENENZA;NOTE;ANNO;NUMERO';
    const rows = [
      '24/10/2027;DA SVOLGERE;CO;3^ LIV;CAMPIONATI ITALIANI STAFFETTA;Schia (PR);X;EM;-2;2027;',
      '25/04/2027;DA SVOLGERE;CO;3^ LIV;CAMPIONATI ITALIANI LONG  4 ^ prova COPPA ITALIA - WRE;Passo Coe (TN);X;TN;;2027;2',
      '20/03/2027;DA SVOLGERE;CO;3^ LIV;1 ^ prova COPPA ITALIA - MIDDLE;Comerio  (VA);X;LB;;2027;3',
      '12/09/2027;DA SVOLGERE;CO;3^ LIV;CAMPIONATI ITALIANI - SPRINT - RELAY;Matera (MT);X;BA;;2027;11',
    ];

    test('reads the Windows-1252 file, sorted by date', () {
      final bytes = latin1.encode([header, ...rows].join('\r\n'));
      final races = parseFisoCalendar(decodeFisoFile(bytes));
      expect(races.map((r) => r.ref),
          ['fiso:2027:3', 'fiso:2027:2', 'fiso:2027:11', null]);
      expect(races.map((r) => r.format),
          ['middle', 'long', 'sprint_relay', 'relay']);
      expect(races.map((r) => r.kind), [
        'coppa_italia',
        'campionato_italiano',
        'campionato_italiano',
        'campionato_italiano'
      ]);
      expect(races.last.canImport, isFalse);
      expect(races.first.location, 'Comerio (VA)');
      expect(races.first.level, 3);

      final draft = races.first.toDraft('c', created: DateTime(2026, 12, 19));
      expect(draft.regOpens, DateTime(2027, 2, 20));
      expect(draft.regCloses, DateTime(2027, 3, 11, 23, 59));
      expect(draft.cancelDeadline, draft.regCloses);
      expect(draft.status, 'draft');
      expect(draft.categories, containsAll(['M12', 'WE', 'MB', 'W75']));
      expect(draft.categories, isNot(contains('MC')));
    });

    test('rejects other files', () {
      expect(() => parseFisoCalendar('a;b\n1;2'), throwsFormatException);
      expect(() => parseFisoCalendar('$header\nbroken'), throwsFormatException);
    });
  });

  test('Standard categories are all selectable', () {
    for (final kind in [null, ...raceKinds.keys]) {
      for (final format in raceFormats.keys) {
        final list = standardCategories(kind, format);
        expect(list, isNotEmpty);
        expect(availableCategories(format), containsAll(list));
      }
    }
    expect(standardCategories('campionato_italiano', 'sprint'),
        isNot(contains('MB')));
    expect(standardCategories('coppa_italia', 'long'), contains('WC'));
  });

  group('Default registration dates', () {
    final created = DateTime(2027, 3, 1, 15, 30);

    test('cover near races, month ends and year ends', () {
      final near = defaultRegistrationDates(DateTime(2027, 3, 20, 9), created);
      expect(near.opens, created);
      expect(near.closes, DateTime(2027, 3, 11, 23, 59));

      DateTime closes(int day) =>
          defaultRegistrationDates(DateTime(2027, 3, day, 9), created).closes;
      expect(closes(11), DateTime(2027, 3, 2, 23, 59)); // 10 days away
      expect(closes(10), DateTime(2027, 3, 9, 23, 59)); // 9 days away
      expect(closes(2), DateTime(2027, 3, 1, 23, 59)); // tomorrow

      // The clocks change on 28 March 2027.
      expect(
          defaultRegistrationDates(
                  DateTime(2027, 4, 1, 9), DateTime(2027, 3, 22, 15))
              .closes,
          DateTime(2027, 3, 23, 23, 59));

      final veryNear = defaultRegistrationDates(DateTime(2027, 3, 5, 9), created);
      expect(veryNear.opens, created);
      expect(veryNear.closes, DateTime(2027, 3, 4, 23, 59));

      final early = DateTime(2026, 1, 1);
      expect(defaultRegistrationDates(DateTime(2027, 3, 31, 9), early).opens,
          DateTime(2027, 2, 28));
      expect(defaultRegistrationDates(DateTime(2027, 1, 10, 9), early).opens,
          DateTime(2026, 12, 10));
    });

    test('follow the start unless changed by hand', () {
      final a = Activity(
          clubId: 'c', title: 't', startsAt: DateTime(2027, 5, 15, 9))
        ..setDefaultDates(created);
      a.regOpens = DateTime(2027, 4, 1);
      a.moveStart(DateTime(2027, 5, 22, 10), created);
      expect(a.regOpens, DateTime(2027, 4, 1));
      expect(a.regCloses, DateTime(2027, 5, 13, 23, 59));
      expect(a.cancelDeadline, a.regCloses);

      a.setRegCloses(DateTime(2027, 5, 10));
      expect(a.cancelDeadline, DateTime(2027, 5, 10));
      a.cancelDeadline = DateTime(2027, 5, 5);
      a.setRegCloses(DateTime(2027, 5, 12));
      expect(a.cancelDeadline, DateTime(2027, 5, 5));
    });
  
    test('trainings close the day before, with no costs', () {
      final a = Activity(
          clubId: 'c', title: 't', startsAt: DateTime(2027, 3, 10, 18))
        ..setDefaultDates(created);
      a.changeType('training', created);
      expect(a.regOpens, isNull);
      expect(a.regCloses, DateTime(2027, 3, 9, 23, 59));
      expect(a.cancelDeadline, isNull);

      a.moveStart(DateTime(2027, 3, 12, 18), created);
      expect(a.regCloses, DateTime(2027, 3, 11, 23, 59));

      a.changeType('competition', created);
      expect(a.regOpens, created);
      expect(a.regCloses, DateTime(2027, 3, 3, 23, 59)); // 11 days away
      expect(a.cancelDeadline, a.regCloses);
    });

  test('Trainings offer one category set', () {
    final created = DateTime(2027, 3, 1, 15, 30);
    final a = Activity(clubId: 'c', title: 't', startsAt: DateTime(2027, 3, 10, 18))
      ..categories = standardCategories('coppa_italia', 'long');
    a.changeType('training', created);
    expect(a.categories, ['ESPERTO', 'INTERMEDIO', 'PRINCIPIANTI']);
    expect(trainingCategorySetOf(['LUNGO FACILE', 'CORTO FACILE']), 'Course');
    expect(trainingCategorySetOf(['NERO', 'BIANCO']), 'Colours of the national races');
    expect(trainingCategorySetOf(['M21']), isNull);
    expect(categoryLabel('LUNGO DIFFICILE'), 'Lungo difficile');
    expect(categoryLabel('NERO'), 'Nero');
    expect(categoryLabel('M21'), 'M21');
    a.changeType('camp', created);
    expect(a.categories, isEmpty);
  });

  test('Trainings start at 18:00 and last 90 minutes', () {
    final created = DateTime(2027, 3, 1, 15, 30);
    final a = Activity(clubId: 'c', title: 't', startsAt: DateTime(2027, 3, 15, 9))
      ..setDefaultDates(created);
    a.changeType('training', created);
    expect(a.startsAt, DateTime(2027, 3, 15, 18));
    expect(a.endsAt, DateTime(2027, 3, 15, 19, 30));
    expect(a.regCloses, DateTime(2027, 3, 14, 23, 59));

    a.moveStart(DateTime(2027, 3, 16, 17, 30), created);
    expect(a.endsAt, DateTime(2027, 3, 16, 19));

    a.endsAt = DateTime(2027, 3, 16, 20);
    a.moveStart(DateTime(2027, 3, 17, 17, 30), created);
    expect(a.endsAt, DateTime(2027, 3, 16, 20)); // set by hand: stays

    final b = Activity(clubId: 'c', title: 't', startsAt: DateTime(2027, 3, 15, 9))
      ..setDefaultDates(created);
    b.changeType('training', created);
    b.changeType('camp', created);
    expect(b.startsAt, DateTime(2027, 3, 15, 9));
    expect(b.endsAt, isNull);
  });

  test('Trips close by the rule of their first race', () {
    final created = DateTime(2027, 3, 1, 15, 30);
    final t = Trip(clubId: 'c', createdAt: created, races: [
      Activity(clubId: 'c', title: 'CI1', startsAt: DateTime(2027, 4, 10, 10)),
      Activity(clubId: 'c', title: 'CI2', startsAt: DateTime(2027, 4, 11, 9),
          endsAt: DateTime(2027, 4, 11, 13)),
    ]);
    expect(t.automaticCloses, DateTime(2027, 4, 1, 23, 59));
    expect(t.closes, t.automaticCloses);
    expect(t.lastDay, DateTime(2027, 4, 11, 13));
    t.regCloses = DateTime(2027, 4, 5, 20);
    expect(t.closes, DateTime(2027, 4, 5, 20));
    expect(Trip(clubId: 'c').closes, isNull);
  });

  test('Default entry fees follow the FISO 2026 rules', () {
    expect(defaultEntryFee(3, 'M14'), 7);
    expect(defaultEntryFee(3, 'W16'), 7);
    expect(defaultEntryFee(3, 'BIANCO'), 7);
    expect(defaultEntryFee(3, 'M18'), 15);
    expect(defaultEntryFee(3, 'ME'), 15);
    expect(defaultEntryFee(3, 'M45'), 15);
    expect(defaultEntryFee(3, 'VERDE'), 15);
    expect(defaultEntryFee(4, 'M21'), 0); // agreed per race
    expect(defaultEntryFee(2, 'M21'), 0);
    expect(defaultEntryFee(null, 'M21'), 0);
  });

  test('Travel questions: default per type, unless changed by hand', () {
    Activity activity(String type) =>
        Activity(clubId: 'c', title: 'x', type: type, startsAt: DateTime(2027, 3, 1));
    bool travel(String t) => activity(t).askTravel;
    bool stay(String t) => activity(t).askAccommodation;
    expect(activityTypes.keys.where(travel), ['competition', 'camp']);
    expect(activityTypes.keys.where(stay), ['camp']);
    final trip = Trip(clubId: 'c');
    expect((trip.askTravel, trip.askAccommodation), (true, true));

    final created = DateTime(2027, 1, 1);
    final a = activity('competition')..changeType('training', created);
    expect((a.askTravel, a.askAccommodation), (false, false));
    a.changeType('camp', created);
    expect((a.askTravel, a.askAccommodation), (true, true));
    a.askTravel = false;
    a.changeType('competition', created);
    expect((a.askTravel, a.askAccommodation), (false, false));
  });

  test('Travel form: defaults, and only the answers to what is shown', () {
    TravelForm form({bool travel = true, bool stay = true, bool parent = true,
            TravelAnswers? previous}) =>
        TravelForm(asksTravel: travel, asksAccommodation: stay, isParent: parent,
            previous: previous);
    final f = form();
    expect((f.answers.withClub, f.answers.accommodation, f.answers.drivesCar),
        (true, true, false));
    f.drives = true;
    expect(f.isComplete, isFalse); // the places are missing
    f.carSeats = 5;
    expect(f.isComplete, isTrue);
    expect(f.answers.carSeats, 5);
    f.travels = false; // no car without travelling with the club
    expect((f.asksCar, f.answers.drivesCar, f.answers.carSeats), (false, false, null));

    expect(form(parent: false).asksCar, isFalse);
    final none = form(travel: false, stay: false).answers;
    expect((none.withClub, none.accommodation), (null, null));
    expect(none.describe(), '');

    final again = form(previous: const TravelAnswers(
        withClub: true, accommodation: false, drivesCar: true, carSeats: 4));
    expect(again.answers.accommodation, isFalse);
    expect(travelTotals([again.answers, none]),
        '1 travel with the club · 1 car, 4 places · 0 in club accommodation');
  });

  testWidgets('Someone just coming along has no category or SI card', (tester) async {
    await tester.pumpWidget(MaterialApp(
        home: RegistrationFormScreen(
      clubName: 'Club',
      activity: Activity(clubId: 'c', title: 'x', startsAt: DateTime(2027, 3, 1)),
      athlete: const Athlete(
          id: 'p', clubId: 'c', firstName: 'A', lastName: 'B', participates: false),
      questions: const [],
    )));
    expect(find.text('Category *'), findsNothing); // preselected
    expect(find.text('SI card'), findsNothing);
    expect(find.text('Can you put your car?'), findsOneWidget);
    await tester.tap(find.text('Taking part'));
    await tester.pumpAndSettle();
    expect(find.text('Category *'), findsOneWidget);
    expect(find.text('SI card'), findsOneWidget);
  });

  testWidgets('An event asks only yes or no', (tester) async {
    await tester.pumpWidget(MaterialApp(
        home: RegistrationFormScreen(
      clubName: 'Club',
      activity: Activity(
          clubId: 'c', title: 'Dinner', type: 'event', startsAt: DateTime(2027, 3, 1)),
      athlete: const Athlete(
          id: 'p', clubId: 'c', firstName: 'A', lastName: 'B', participates: false),
      questions: [Question(label: 'Vegetarian?')],
    )));
    for (final t in ['Category *', 'SI card', 'Just coming along']) {
      expect(find.text(t), findsNothing);
    }
    expect(find.text('Taking part?'), findsOneWidget);
    expect(find.text('Vegetarian?'), findsOneWidget);
    await tester.tap(find.text('No').first);
    await tester.pumpAndSettle();
    expect(find.text('Vegetarian?'), findsNothing); // nothing else to ask
    expect(find.text('Note'), findsNothing);
    expect(find.text('Save'), findsOneWidget);
  });

  testWidgets('Car questions appear only when they apply', (tester) async {
    final f = TravelForm(asksTravel: true, asksAccommodation: false, isParent: true);
    await tester.pumpWidget(MaterialApp(
        home: Scaffold(
            body: StatefulBuilder(
                builder: (_, setState) =>
                    TravelQuestions(form: f, onChanged: () => setState(() {}))))));
    expect(find.text('Accommodation with the club?'), findsNothing);
    expect(find.textContaining('How many places'), findsNothing);
    await tester.tap(find.text('Yes').last); // the car
    await tester.pumpAndSettle();
    expect(find.textContaining('How many places'), findsOneWidget);
    await tester.tap(find.text('No').first); // not with the club
    await tester.pumpAndSettle();
    expect(find.text('Can you put your car?'), findsNothing);
    expect(find.textContaining('How many places'), findsNothing);
  });

  test('Budget shares travel and accommodation by the 0–1 shares', () {
    final mario = BudgetLine(
        athleteId: 'm', name: 'Mario', defaultTravel: 1, defaultAccommodation: 1,
        defaultDrives: true, defaultEntryFee: 30);
    final anna = BudgetLine(
        athleteId: 'a', name: 'Anna', defaultTravel: 1, defaultAccommodation: 1,
        defaultEntryFee: 14);
    final baby = BudgetLine(athleteId: 'b', name: 'Baby', defaultTravel: 1)
      ..accommodation = 0.5;
    final b = Budget(lines: [mario, anna, baby], accommodations: [
      BudgetAccommodation(name: 'Hotel', total: 250),
    ]);
    b.drivers.single.$2
      ..km = 300 // 300 × 0.04 = 12
      ..fuel = 51
      ..highway = 27; // car = 90
    expect(b.carsTotal, closeTo(90, 1e-9));
    expect(b.travelCost(anna), closeTo(30, 1e-9)); // 90 / 3
    expect(b.accommodationCost(anna), closeTo(100, 1e-9)); // 250 × 1 / 2.5
    expect(b.accommodationCost(baby), closeTo(50, 1e-9));
    // Mario: 30 + 30 + 100 − 90 (his car)
    expect(b.total(mario), closeTo(70, 1e-9));
    anna.waiver = 14;
    expect(b.total(anna), closeTo(130, 1e-9));
    anna.otherDue = 8; // e.g. a dinner
    expect(b.total(anna), closeTo(138, 1e-9));
    anna.otherDue = 0;
    // All totals together = fees − waivers + accommodation (cars cancel out).
    final sum = b.lines.fold(0.0, (s, l) => s + b.total(l));
    expect(sum, closeTo(30 + 14 - 14 + 250, 1e-9));
    // A car that no longer drives costs nothing.
    mario.drives = false;
    expect(b.carsTotal, 0);
    expect(b.carRefund(mario), 0);
  });

  test('The place to leave from comes from the postcode', () {
    expect(departureFromAddress('Via Roma 1, 12011 Borgo San Dalmazzo (CN)'), 'cuneo');
    for (final (cap, place) in [
      ('12009', 'other'), ('12010', 'cuneo'), ('12100', 'cuneo'), ('12101', 'other'),
      ('10009', 'other'), ('10010', 'torino'), ('10156', 'torino'), ('10157', 'other'),
      ('06380', 'other'),
    ]) {
      expect(departureFromAddress('Via Roma 1 - $cap X'), place, reason: cap);
    }
    expect(departureFromAddress(null), 'other');
    expect(departureFromAddress('Via Roma 120101'), 'other');
    expect([for (final t in activityTypes.keys) if (hasDeparture(t)) t],
        ['competition', 'camp', 'other']);

    TravelForm form({TravelAnswers? previous, bool place = true}) => TravelForm(
        asksTravel: true, asksAccommodation: false, isParent: true, asksPlace: place,
        address: '10126 Torino', previous: previous);
    expect(form().answers.departure, 'torino');
    expect(form(previous: const TravelAnswers(departure: 'cuneo')).answers.departure, 'cuneo');
    expect(form(place: false).answers.departure, isNull);
    expect((form()..travels = false).answers.departure, isNull);
  });

  test('Cars are shared among people leaving from the same place', () {
    BudgetLine line(String id, String place, {bool drives = false}) => BudgetLine(
        athleteId: id, name: id, defaultTravel: 1, defaultDeparture: place,
        defaultDrives: drives);
    List<BudgetLine> lines() => [
          line('A', 'torino', drives: true), line('B', 'cuneo'), line('C', 'torino'),
          line('D', 'cuneo', drives: true), line('E', 'other'),
        ];
    final cars = {'A': BudgetCar('A', highway: 100), 'D': BudgetCar('D', highway: 60)};
    final b = Budget(lines: lines(), cars: cars, hasDepartures: true);
    List<String> order() => [for (final l in b.lines) l.name];
    BudgetLine who(String n) => b.lines.firstWhere((l) => l.name == n);
    expect(order(), ['B', 'D', 'A', 'C', 'E']);
    expect([for (final l in b.lines) b.travelCost(l)], [30, 30, 50, 50, 0]);
    who('E').departure = 'cuneo'; // changed by the admin
    b.sortLines();
    expect(order(), ['B', 'D', 'E', 'A', 'C']);
    expect(b.travelCost(who('E')), 20);
    b.fixDefaults();
    expect(who('A').toRow('b')['departure'], 'torino');

    // Not travelling with the club: last, whatever the place. Someone whose
    // car drives athletes stays in the group.
    who('B').travel = 0;
    who('D').travel = 0;
    b.sortLines();
    expect(order(), ['D', 'E', 'A', 'C', 'B']);
    expect((who('B').isTravelling, who('D').isTravelling), (false, true));
    expect(b.travelCost(who('E')), 60);

    // Without places (trainings, events): all cars among everyone, by name.
    final t = Budget(lines: lines(), cars: cars);
    expect([for (final l in t.lines) l.name], ['A', 'B', 'C', 'D', 'E']);
    expect(t.travelCost(t.lines.first), 32);
  });

  test('The waiver from the club goes to those with the right', () {
    expect([for (final y in [2006, 2007, 2015, null]) isJunior(y, 2027)],
        [false, true, true, false]);
    List<BudgetLine> lines() => [
          BudgetLine(athleteId: 'a', name: 'A', hasWaiverRight: true, defaultEntryFee: 15),
          BudgetLine(athleteId: 'b', name: 'B', defaultEntryFee: 15, typedWaiver: 9),
        ];
    final b = Budget(lines: lines(), juniorWaiver: 5);
    expect([for (final l in b.lines) l.waiver], [5, 9]); // B's was typed
    b.juniorWaiver = 7; // starts the column again
    expect([for (final l in b.lines) b.total(l)], [8, 15]);
    b.lines.first.typedWaiver = 0; // 0 is an amount, not "use the default"
    b.applyWaivers();
    expect(b.total(b.lines.first), 15);
    // Only typed amounts are saved, and all of them when closing.
    expect([for (final l in b.lines) l.toRow('b')['waiver']], [0, null]);
    b.fixDefaults();
    expect([for (final l in b.lines) l.toRow('b')['waiver']], [0, 0]);
  });

  test('Blocks, who paid, and the cost for the club', () {
    BudgetLine line(String id, {bool waiver = false, bool late = false}) => BudgetLine(
        athleteId: id, name: id, defaultEntryFee: 10, defaultAccommodation: late ? 0 : 1,
        hasWaiverRight: waiver, cancelledLate: late);
    final hut = BudgetAccommodation(name: 'Hut', total: 90);
    final hotel = BudgetAccommodation(name: 'Hotel', total: 30);
    final dinner = BudgetBlock(name: 'Dinner', clubAmount: 20);
    final b = Budget(
        lines: [line('A'), line('B', waiver: true), line('C', late: true)],
        accommodations: [hut, hotel], blocks: [dinner], juniorWaiver: 5);
    BudgetLine who(String id) => b.lines.firstWhere((l) => l.athleteId == id);

    b.setPayer(hut, 'A');
    b.setPayer(hotel, 'Z', name: 'Z'); // not registered: gets a line
    who('B').blockOwed[dinner.id] = 10;
    expect(b.blockTotal(dinner), 30);
    // C cancelled and Z is not registered: their weight is 0.
    expect([for (final l in b.lines) b.blockCost(dinner, l)], [15, 15, 0, 0]);
    expect(b.total(who('A')), 10 + 60 + 15 - 90);
    expect(b.total(who('B')), 10 + 60 + 15 - 5 - 10);
    expect(b.total(who('Z')), -30);

    // The club: 30 fees + 20 dinner, the waiver is what it doesn't get back.
    expect((b.clubPaid, b.clubCost, b.notShared), (50, 5, 0));
    expect(b.expenses, 30 + 120 + 30);
    for (final l in b.lines) {
      l.blockWeights[dinner.id] = 0;
    }
    expect((b.clubCost, b.notShared), (35, 30));
    who('A').blockWeights[dinner.id] = 1;

    final d = BudgetDetails.fromJson(
        b.balanceLines()[1]['details'] as Map<String, dynamic>);
    expect(d.describe((v) => v.toStringAsFixed(0)),
        ['Entry fee 10', 'Accommodation 60', 'Waiver − 5', 'Dinner you paid − 10']);

    b.setPayer(hotel, null);
    expect([for (final l in b.lines) l.name], ['A', 'B', 'C']);
    b.removeBlock(dinner);
    expect(who('B').toRow('x')['blocks'], isEmpty);
  });

  test('A trip budget has one entry fee per race', () {
    // Entered in r1 and r2, not in r3.
    final a = BudgetLine(athleteId: 'a', name: 'A', defaultRaceFees: {'r1': 15, 'r2': 7});
    expect(a.fee, 22);
    a.raceFees['r1'] = 10; // typed by the admin
    a.raceFees['r3'] = 5; // entered on the spot
    expect(a.raceFee('r1'), 10);
    expect(a.raceFee('r2'), 7);
    expect(a.fee, 22);
    expect(a.toRow('b')['race_fees'], {'r1': 10, 'r3': 5});
    a.raceFees['r2'] = 0; // 0 is a fee too, not "use the default"
    expect(a.fee, 15);
    a.raceFees.clear();
    expect(a.fee, 22);
    expect(Budget(lines: [a]).balanceLines().first['amount'], 22);
  });

  test('Closing a budget writes rounded totals with their details', () {
    final a = BudgetLine(athleteId: 'a', name: 'A', defaultAccommodation: 1, defaultEntryFee: 15);
    final b = BudgetLine(athleteId: 'b', name: 'B', defaultAccommodation: 1, defaultEntryFee: 15);
    final c = BudgetLine(athleteId: 'c', name: 'C', defaultAccommodation: 1, defaultEntryFee: 15);
    final budget = Budget(lines: [a, b, c], accommodations: [
      BudgetAccommodation(name: 'Hut', total: 100), // 33.333… each
    ]);
    final lines = budget.balanceLines();
    expect(lines.map((l) => l['athlete']), ['a', 'b', 'c']);
    expect(lines.first['amount'], 48.33);
    final d = BudgetDetails.fromJson(lines.first['details'] as Map<String, dynamic>);
    expect(d.entryFee, 15);
    expect(d.accommodation, 33.33);
    String euro(double v) => v.toStringAsFixed(0);
    expect(d.describe(euro), ['Entry fee 15', 'Accommodation 33']);
    // Old or missing details read as zeros.
    expect(BudgetDetails.fromJson(null).describe(euro), isEmpty);
  });
});
}
