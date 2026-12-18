import 'package:supabase_flutter/supabase_flutter.dart';

import 'activity_models.dart';

/// Database calls for activities, questions and registrations.
class ActivityRepo {
  ActivityRepo._();
  static final ActivityRepo instance = ActivityRepo._();

  SupabaseClient get _db => Supabase.instance.client;

  // ---- Activities ----------------------------------------------------------

  /// Activities from 30 days ago onwards. Members don't receive drafts
  /// (the database filters them).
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

  /// activity id → number of active registrations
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
    String? category,
    String? siCard,
    String? notes,
    required Map<String, dynamic> answers,
  }) =>
      _db.rpc('register_athlete', params: {
        'p_activity': activityId,
        'p_athlete': athleteId,
        'p_category': category,
        'p_si_card': siCard,
        'p_notes': notes,
        'p_answers': answers,
      });

  /// Returns the new status: 'cancelled' or 'cancelled_late'.
  Future<String> cancel(String registrationId) async {
    final status = await _db
        .rpc('cancel_registration', params: {'p_registration': registrationId});
    return status as String;
  }
}
