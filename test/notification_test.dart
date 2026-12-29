import 'package:flutter_test/flutter_test.dart';
import 'package:myoclub_app/data/activity_models.dart';
import 'package:myoclub_app/data/notification_repository.dart';
import 'package:myoclub_app/data/trip_models.dart';

void main() {
  test('A notification knows what it opens and whether it was read', () {
    AppNotification read(Map<String, dynamic> data, {String? readAt}) =>
        AppNotification.fromRow({
          'title': 'x',
          'body': null,
          'data': data,
          'read_at': readAt,
          'created_at': '2027-03-15T08:00:00+00:00',
        });
    expect(read({'activity_id': 'a'}).activityId, 'a');
    expect(read({'trip_id': 't'}).tripId, 't');
    expect(read({'tab': 'family'}).tab, 'family');
    expect(read({}).opensSomething, isFalse);
    expect(read({}).isRead, isFalse);
    expect(read({}, readAt: '2027-03-15T09:00:00+00:00').isRead, isTrue);
  });

  test('The registration reminder is on by default and is saved', () {
    final a = Activity(clubId: 'c', title: 'x', startsAt: DateTime(2027, 3, 1));
    expect(a.toRow()['remind_registration'], isTrue);
    final t = Trip(clubId: 'c', title: 'x')..remindRegistration = false;
    expect(t.toRow()['remind_registration'], isFalse);
  });
}
