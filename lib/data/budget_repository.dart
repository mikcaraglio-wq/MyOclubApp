import 'package:supabase_flutter/supabase_flutter.dart';

import 'activity_models.dart';
import 'budget_models.dart';
import 'trip_models.dart';

double _num(dynamic v) => v == null ? 0 : (v is num ? v.toDouble() : double.parse(v.toString()));
double? _numOrNull(dynamic v) => v == null ? null : _num(v);

/// Registrations that still count for the entry fee: the club pays it also
/// for late cancellations and no-shows (FISO rules).
const _feeStatuses = ['registered', 'attended', 'no_show', 'cancelled_late'];
const _activeStatuses = ['registered', 'attended'];

/// Budgets of trips and single activities (club admins only).
class BudgetRepo {
  BudgetRepo._();
  static final BudgetRepo instance = BudgetRepo._();

  SupabaseClient get _db => Supabase.instance.client;

  static const _budgetColumns =
      'id, status, finalized_at, budget_people(*), budget_cars(*), budget_accommodations(*)';

  /// Everyone registered for the trip (also late cancellations, who still owe
  /// their entry fees), with the saved budget values.
  Future<Budget> forTrip(Trip trip) async {
    final people = await _db
        .from('trip_participants')
        .select('*, athletes(first_name, last_name)')
        .eq('trip_id', trip.id!)
        .inFilter('status', ['registered', 'cancelled_late']);
    final raceIds = [for (final r in trip.races) r.id!];
    final regs = raceIds.isEmpty
        ? <Map<String, dynamic>>[]
        : await _db
            .from('registrations')
            .select('athlete_id, activity_id, category, status')
            .inFilter('activity_id', raceIds)
            .inFilter('status', _feeStatuses);
    final level = {for (final r in trip.races) r.id!: r.raceLevel};
    final saved =
        await _db.from('budgets').select(_budgetColumns).eq('trip_id', trip.id!).maybeSingle();

    final lines = <BudgetLine>[];
    for (final p in people) {
      final id = p['athlete_id'] as String;
      final mine = regs.where((r) => r['athlete_id'] == id).toList();
      final late = p['status'] == 'cancelled_late';
      lines.add(BudgetLine(
        athleteId: id,
        name: _name(p),
        cancelledLate: late,
        className: classLabel([
          for (final r in mine)
            if (_activeStatuses.contains(r['status'])) r['category'] as String?,
        ]),
        defaultTravel: !late && p['travels_with_club'] == true ? 1 : 0,
        defaultAccommodation: !late && p['accommodation_with_club'] == true ? 1 : 0,
        defaultDrives: !late && p['drives_car'] == true,
        defaultEntryFee: mine.fold(
            0.0,
            (s, r) =>
                s + defaultEntryFee(level[r['activity_id']], r['category'] as String?)),
      ));
    }
    return _withSaved(lines, saved, hasClasses: true);
  }

  /// Everyone registered for a single activity. Travel, accommodation and
  /// car start at 0 / no when the registration didn't ask about them.
  Future<Budget> forActivity(Activity a) async {
    final regs = await _db
        .from('registrations')
        .select('*, athletes(first_name, last_name)')
        .eq('activity_id', a.id!)
        .inFilter('status', _feeStatuses);
    final saved =
        await _db.from('budgets').select(_budgetColumns).eq('activity_id', a.id!).maybeSingle();
    final hasClasses = ['competition', 'training', 'camp'].contains(a.type);
    final lines = [
      for (final r in regs)
        _activityLine(a, r, hasClasses: hasClasses),
    ];
    return _withSaved(lines, saved, hasClasses: hasClasses);
  }

  static BudgetLine _activityLine(Activity a, Map<String, dynamic> r,
      {required bool hasClasses}) {
    final late = r['status'] == 'cancelled_late';
    return BudgetLine(
      athleteId: r['athlete_id'] as String,
      name: _name(r),
      cancelledLate: late,
      className: !hasClasses
          ? null
          : r['coming_along'] == true
              ? comingAlongLabel
              : classLabel([r['category'] as String?]),
      defaultTravel: !late && r['travels_with_club'] == true ? 1 : 0,
      defaultAccommodation: !late && r['accommodation_with_club'] == true ? 1 : 0,
      defaultDrives: !late && r['drives_car'] == true,
      defaultEntryFee: a.type == 'competition'
          ? defaultEntryFee(a.raceLevel, r['category'] as String?)
          : 0,
    );
  }

  static String _name(Map<String, dynamic> row) {
    final a = row['athletes'] as Map<String, dynamic>;
    return '${a['last_name']} ${a['first_name']}';
  }

  Budget _withSaved(List<BudgetLine> lines, Map<String, dynamic>? saved,
      {required bool hasClasses}) {
    lines.sort((a, b) => a.name.compareTo(b.name));
    if (saved == null) return Budget(lines: lines, hasClasses: hasClasses);

    final byId = {for (final l in lines) l.athleteId: l};
    for (final p in (saved['budget_people'] as List).cast<Map<String, dynamic>>()) {
      final l = byId[p['athlete_id']];
      if (l == null) continue; // no longer registered
      l
        ..travel = _numOrNull(p['travel_share'])
        ..accommodation = _numOrNull(p['accommodation_share'])
        ..drives = p['drives_car'] as bool?
        ..entryFee = _numOrNull(p['entry_fee'])
        ..otherDue = _num(p['other_debit'])
        ..waiver = _num(p['waiver'])
        ..other = _num(p['other_credit']);
    }
    final cars = {
      for (final c in (saved['budget_cars'] as List).cast<Map<String, dynamic>>())
        c['athlete_id'] as String: BudgetCar(c['athlete_id'] as String,
            km: _num(c['km']),
            euroPerKm: _num(c['euro_per_km']),
            highway: _num(c['highway']),
            other: _num(c['other'])),
    };
    final rooms = (saved['budget_accommodations'] as List).cast<Map<String, dynamic>>()
      ..sort((a, b) => (a['position'] as int).compareTo(b['position'] as int));
    final fin = saved['finalized_at'] as String?;
    return Budget(
      id: saved['id'] as String,
      status: saved['status'] as String? ?? 'draft',
      finalizedAt: fin == null ? null : DateTime.parse(fin).toLocal(),
      lines: lines,
      cars: cars,
      accommodations: [
        for (final r in rooms)
          BudgetAccommodation(
              id: r['id'] as String, name: r['name'] as String, total: _num(r['total'])),
      ],
      hasClasses: hasClasses,
    );
  }

  /// Saves everything the admin entered. Exactly one of [tripId] and
  /// [activityId] is set.
  Future<void> save(Budget b,
      {required String clubId, String? tripId, String? activityId}) async {
    if (b.id == null) {
      final row = await _db
          .from('budgets')
          .insert({'club_id': clubId, 'trip_id': tripId, 'activity_id': activityId})
          .select('id')
          .single();
      b.id = row['id'] as String;
    } else {
      await _db
          .from('budgets')
          .update({'updated_by': _db.auth.currentUser?.id}).eq('id', b.id!);
    }
    final id = b.id!;
    if (b.lines.isNotEmpty) {
      await _db.from('budget_people').upsert([for (final l in b.lines) l.toRow(id)]);
    }
    final drivers = b.drivers;
    if (drivers.isNotEmpty) {
      await _db.from('budget_cars').upsert([for (final d in drivers) d.$2.toRow(id)]);
    }
    final keep = [for (final a in b.accommodations) a.id];
    var del = _db.from('budget_accommodations').delete().eq('budget_id', id);
    if (keep.isNotEmpty) del = del.not('id', 'in', '(${keep.join(',')})');
    await del;
    if (b.accommodations.isNotEmpty) {
      await _db.from('budget_accommodations').upsert([
        for (var i = 0; i < b.accommodations.length; i++) b.accommodations[i].toRow(id, i)
      ]);
    }
  }

  /// Saves, then closes the budget: the totals go into the club balance.
  Future<void> finalize(Budget b,
      {required String clubId, String? tripId, String? activityId}) async {
    await save(b, clubId: clubId, tripId: tripId, activityId: activityId);
    await _db.rpc('finalize_budget', params: {'p_budget': b.id, 'p_lines': b.balanceLines()});
    b.status = 'final';
    b.finalizedAt = DateTime.now();
  }

  /// Back to draft: the budget's amounts leave the club balance.
  Future<void> reopen(Budget b) async {
    await _db.rpc('reopen_budget', params: {'p_budget': b.id});
    b.status = 'draft';
    b.finalizedAt = null;
  }
}
