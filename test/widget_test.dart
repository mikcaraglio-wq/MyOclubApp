import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:myoclub_app/data/activity_models.dart';
import 'package:myoclub_app/data/fiso_calendar.dart';
import 'package:myoclub_app/data/models.dart';
import 'package:myoclub_app/ui/helpers.dart';

void main() {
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
  });
}
