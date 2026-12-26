import 'package:supabase_flutter/supabase_flutter.dart';

import 'activity_models.dart';
import 'travel_models.dart';
import 'trip_models.dart';

/// Database calls for activities, questions and registrations.
class ActivityRepo {
  ActivityRepo._();
  static final ActivityRepo instance = ActivityRepo._();

  SupabaseClient get _db => Supabase.instance.client;

  // ---- Activities ----------------------------------------------------------

  /// Activities from 30 days ago onwards, races of trips included. Members
  /// don't receive drafts (the database filters them).
  Future<List<Activity>> activities(String clubId) async {
    final from = DateTime.now().subtract(const Duration(days: 30)).toUtc();
    final rows = await _db
        .from('activities')
        .select()
        .eq('club_id', clubId)
        .neq('status', 'archived')
        .gte('starts_at', from.toIso8601String())
        .order('starts_at');
    return rows.map(Activity.fromRow).toList();
  }

  Future<Activity> activity(String id) async {
    final row = await _db.from('activities').select().eq('id', id).single();
    return Activity.fromRow(row);
  }

  /// activity id → number of people taking part (not those coming along)
  Future<Map<String, int>> counts(String clubId) async {
    final rows = await _db.rpc('activity_counts', params: {'p_club': clubId}) as List;
    return {
      for (final r in rows)
        (r as Map<String, dynamic>)['activity_id'] as String: r['registered'] as int
    };
  }

  /// Insert or update. Returns the saved activity (with its id).
  Future<Activity> saveActivity(Activity a) async {
    final row = a.id == null
        ? await _db.from('activities').insert(a.toRow()).select().single()
        : await _db.from('activities').update(a.toRow()).eq('id', a.id!).select().single();
    return Activity.fromRow(row);
  }

  /// Deletes the activity with its registrations, answers and questions.
  Future<void> deleteActivity(String id) => _db.from('activities').delete().eq('id', id);

  /// Categories the athlete may choose in this race, in race order. The
  /// database applies the rules and checks them again on registration.
  Future<List<CategoryOption>> allowedCategories(
      String activityId, String athleteId) async {
    final rows = await _db.rpc('allowed_categories',
        params: {'p_activity': activityId, 'p_athlete': athleteId}) as List;
    return [
      for (final r in rows.cast<Map<String, dynamic>>())
        CategoryOption(r['code'] as String, isDefault: r['is_default'] as bool)
    ];
  }

  /// Already imported races: external reference → start.
  Future<Map<String, DateTime>> importedRaces(String clubId) async {
    final rows = await _db
        .from('activities')
        .select('external_ref, starts_at')
        .eq('club_id', clubId)
        .not('external_ref', 'is', null);
    return {
      for (final r in rows)
        r['external_ref'] as String:
            DateTime.parse(r['starts_at'] as String).toLocal()
    };
  }

  /// Creates all races, or none if one fails.
  Future<void> importRaces(List<Activity> races) =>
      _db.from('activities').insert([for (final a in races) a.toRow()]);

  // ---- Questions -----------------------------------------------------------

  Future<List<Question>> questions(String activityId) async {
    final rows = await _db
        .from('questions')
        .select()
        .eq('activity_id', activityId)
        .order('position');
    return rows.map(Question.fromRow).toList();
  }

  /// Saves the whole form: updates/creates [questions] in order and deletes
  /// [removedIds] (their answers are deleted too).
  Future<void> saveQuestions(
      String activityId, List<Question> questions, List<String> removedIds) async {
    if (removedIds.isNotEmpty) {
      await _db.from('questions').delete().inFilter('id', removedIds);
    }
    if (questions.isEmpty) return;
    final rows = [
      for (var i = 0; i < questions.length; i++) questions[i].toRow(activityId, i)
    ];
    await _db.from('questions').upsert(rows);
  }

  // ---- Registrations -------------------------------------------------------

  /// Registrations of the given athletes (the family) for one activity.
  Future<List<Registration>> myRegistrations(
      String activityId, List<String> athleteIds) async {
    if (athleteIds.isEmpty) return [];
    final rows = await _db
        .from('registrations')
        .select('*, answers(question_id, value)')
        .eq('activity_id', activityId)
        .inFilter('athlete_id', athleteIds);
    return rows.map(Registration.fromRow).toList();
  }

  /// All registrations of an activity, with names and answers (admins).
  Future<List<Registration>> allRegistrations(String activityId) async {
    final rows = await _db
        .from('registrations')
        .select('*, athletes(first_name, last_name), answers(question_id, value)')
        .eq('activity_id', activityId);
    final list = rows.map(Registration.fromRow).toList();
    list.sort((a, b) {
      final c = (a.category ?? '~').compareTo(b.category ?? '~');
      return c != 0 ? c : (a.athleteName ?? '').compareTo(b.athleteName ?? '');
    });
    return list;
  }

  Future<List<Participant>> participants(String activityId) async {
    final rows = await _db.rpc('activity_participants',
        params: {'p_activity': activityId}) as List;
    return rows.map((r) => Participant.fromRow(r as Map<String, dynamic>)).toList();
  }

  Future<void> register({
    required String activityId,
    required String athleteId,
    required bool comingAlong,
    String? category,
    String? siCard,
    String? notes,
    String? adminNote,
    required Map<String, dynamic> answers,
    required TravelAnswers travel,
  }) =>
      _db.rpc('register_athlete', params: {
        'p_activity': activityId,
        'p_athlete': athleteId,
        'p_category': category,
        'p_coming_along': comingAlong,
        'p_si_card': siCard,
        'p_notes': notes,
        'p_answers': answers,
        'p_admin_note': adminNote,
        ...travel.toParams(),
      });

  /// "No" to an event, also after a "yes" (then it is a cancellation).
  Future<void> declineEvent(String activityId, String athleteId) =>
      _db.rpc('decline_event',
          params: {'p_activity': activityId, 'p_athlete': athleteId});

  /// Returns the new status: 'cancelled' or 'cancelled_late'.
  Future<String> cancel(String registrationId) async {
    final status = await _db
        .rpc('cancel_registration', params: {'p_registration': registrationId});
    return status as String;
  }

  // ---- Trips ---------------------------------------------------------------

  static const _tripColumns = '*, activities(*)';

  /// Trips that are not archived. The caller filters by date.
  Future<List<Trip>> trips(String clubId) async {
    final rows = await _db
        .from('trips')
        .select(_tripColumns)
        .eq('club_id', clubId)
        .neq('status', 'archived');
    return rows.map(Trip.fromRow).toList();
  }

  Future<Trip> trip(String id) async =>
      Trip.fromRow(await _db.from('trips').select(_tripColumns).eq('id', id).single());

  /// trip id → number of people registered
  Future<Map<String, int>> tripCounts(String clubId) async {
    final rows = await _db.rpc('trip_counts', params: {'p_club': clubId}) as List;
    return {
      for (final r in rows)
        (r as Map<String, dynamic>)['trip_id'] as String: r['registered'] as int
    };
  }

  /// Insert or update the trip's own fields. Returns the trip id.
  Future<String> saveTrip(Trip t) async {
    final row = t.id == null
        ? await _db.from('trips').insert(t.toRow()).select('id').single()
        : await _db.from('trips').update(t.toRow()).eq('id', t.id!).select('id').single();
    return row['id'] as String;
  }

  /// Puts races into a trip, or takes them out with [tripId] null.
  Future<void> setRacesTrip(List<String> raceIds, String? tripId) => raceIds.isEmpty
      ? Future.value()
      : _db.from('activities').update({'trip_id': tripId}).inFilter('id', raceIds);

  Future<void> deleteTrip(String id) => _db.from('trips').delete().eq('id', id);

  /// Competitions from yesterday on that are not in a trip yet.
  Future<List<Activity>> racesWithoutTrip(String clubId) async {
    final from = DateTime.now().subtract(const Duration(days: 1)).toUtc();
    final rows = await _db
        .from('activities')
        .select()
        .eq('club_id', clubId)
        .eq('type', 'competition')
        .isFilter('trip_id', null)
        .gte('starts_at', from.toIso8601String())
        .order('starts_at');
    return rows.map(Activity.fromRow).toList();
  }

  /// Trip registrations of the given people (the family, or one person for
  /// an admin).
  Future<List<TripRegistration>> tripRegistrations(
      String tripId, List<String> athleteIds) async {
    if (athleteIds.isEmpty) return [];
    final rows = await _db
        .from('trip_participants')
        .select()
        .eq('trip_id', tripId)
        .inFilter('athlete_id', athleteIds);
    return rows.map(TripRegistration.fromRow).toList();
  }

  /// Race registrations of the given people in the given races.
  Future<List<Registration>> raceRegistrations(
      List<String> raceIds, List<String> athleteIds) async {
    if (raceIds.isEmpty || athleteIds.isEmpty) return [];
    final rows = await _db
        .from('registrations')
        .select()
        .inFilter('activity_id', raceIds)
        .inFilter('athlete_id', athleteIds);
    return rows.map(Registration.fromRow).toList();
  }

  Future<List<TripPerson>> tripPeople(String tripId) async {
    final rows = await _db.rpc('trip_people', params: {'p_trip': tripId}) as List;
    return rows.map((r) => TripPerson.fromRow(r as Map<String, dynamic>)).toList();
  }

  Future<void> registerTrip({
    required String tripId,
    required String athleteId,
    required TravelAnswers travel,
    required List<RaceChoice> races,
    String? siCard,
    String? notes,
    String? adminNote,
  }) =>
      _db.rpc('register_trip', params: {
        'p_trip': tripId,
        'p_athlete': athleteId,
        'p_races': [for (final r in races) r.toJson()],
        'p_si_card': siCard,
        'p_notes': notes,
        'p_admin_note': adminNote,
        ...travel.toParams(),
      });

  /// Returns the new status: 'cancelled' or 'cancelled_late'.
  Future<String> cancelTrip(String tripId, String athleteId) async {
    final status = await _db.rpc('cancel_trip_registration',
        params: {'p_trip': tripId, 'p_athlete': athleteId});
    return status as String;
  }
}
