import 'package:flutter_test/flutter_test.dart';
import 'package:myoclub_app/data/models.dart';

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
}
