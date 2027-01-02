import 'package:supabase_flutter/supabase_flutter.dart';

import 'activity_models.dart';
import 'budget_models.dart';
import 'models.dart';
import 'travel_models.dart';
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
      'id, status, finalized_at, junior_waiver, '
      'budget_people(*), budget_cars(*), budget_accommodations(*), '
      'budget_blocks(*)';
  static const _personColumns =
      'athletes(first_name, last_name, address, birth_year, athlete_admin(club_waiver))';

  /// Everyone registered for the trip (also late cancellations, who still owe
  /// their entry fees), with the saved budget values.
  Future<Budget> forTrip(Trip trip) async {
    final people = await _db
        .from('trip_participants')
        .select('*, $_personColumns')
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
        hasWaiverRight: _waiverRight(p, (trip.firstDay ?? DateTime.now()).year),
        raceClasses: {
          for (final r in mine)
            if (_activeStatuses.contains(r['status']) && r['category'] != null)
              r['activity_id'] as String: categoryLabel(r['category'] as String),
        },
        defaultDeparture: _departure(p),
        defaultTravel: !late && p['travels_with_club'] == true ? 1 : 0,
        defaultAccommodation: !late && p['accommodation_with_club'] == true ? 1 : 0,
        defaultDrives: !late && p['drives_car'] == true,
        defaultRaceFees: {
          for (final r in mine)
            r['activity_id'] as String:
                defaultEntryFee(level[r['activity_id']], r['category'] as String?),
        },
      ));
    }
    return _withSaved(lines, saved, hasClasses: false, hasPlaces: true, races: [
      for (final r in trip.races) BudgetRace(id: r.id!, title: r.title, date: r.startsAt),
    ]);
  }

  /// Everyone registered for a single activity. Travel, accommodation and
  /// car start at 0 / no when the registration didn't ask about them.
  Future<Budget> forActivity(Activity a) async {
    final regs = await _db
        .from('registrations')
        .select('*, $_personColumns')
        .eq('activity_id', a.id!)
        .inFilter('status', _feeStatuses);
    final saved =
        await _db.from('budgets').select(_budgetColumns).eq('activity_id', a.id!).maybeSingle();
    final hasClasses = ['competition', 'training', 'camp'].contains(a.type);
    final lines = [
      for (final r in regs)
        _activityLine(a, r, hasClasses: hasClasses),
    ];
    return _withSaved(lines, saved,
        hasClasses: hasClasses, hasPlaces: hasDeparture(a.type));
  }

  static BudgetLine _activityLine(Activity a, Map<String, dynamic> r,
      {required bool hasClasses}) {
    final late = r['status'] == 'cancelled_late';
    return BudgetLine(
      athleteId: r['athlete_id'] as String,
      name: _name(r),
      cancelledLate: late,
      hasWaiverRight: _waiverRight(r, a.startsAt.year),
      className: !hasClasses
          ? null
          : r['coming_along'] == true
              ? comingAlongLabel
              : r['category'] == null
                  ? null
                  : categoryLabel(r['category'] as String),
      defaultDeparture: _departure(r),
      defaultTravel: !late && r['travels_with_club'] == true ? 1 : 0,
      defaultAccommodation: !late && r['accommodation_with_club'] == true ? 1 : 0,
      defaultDrives: !late && r['drives_car'] == true,
      defaultEntryFee: a.type == 'competition'
          ? defaultEntryFee(a.raceLevel, r['category'] as String?)
          : 0,
    );
  }

  /// The admin's choice in the profile, otherwise yes for juniors in the year
  /// of the trip or activity.
  static bool _waiverRight(Map<String, dynamic> row, int year) {
    final a = row['athletes'] as Map<String, dynamic>;
    final admin = a['athlete_admin'] as Map<String, dynamic>?;
    return admin?['club_waiver'] as bool? ?? isJunior(a['birth_year'] as int?, year);
  }

  /// The place given at registration, otherwise the one of the address.
  static String _departure(Map<String, dynamic> row) =>
      row['departure'] as String? ??
      departureFromAddress((row['athletes'] as Map<String, dynamic>)['address'] as String?);

  static String _name(Map<String, dynamic> row) {
    final a = row['athletes'] as Map<String, dynamic>;
    return '${a['last_name']} ${a['first_name']}';
  }

  Future<Budget> _withSaved(List<BudgetLine> lines, Map<String, dynamic>? saved,
      {required bool hasClasses,
      required bool hasPlaces,
      List<BudgetRace> races = const []}) async {
    if (saved == null) {
      return Budget(
          lines: lines, races: races, hasClasses: hasClasses, hasDepartures: hasPlaces);
    }

    final rooms = _sorted(saved['budget_accommodations']);
    final blocks = _sorted(saved['budget_blocks']);
    final people = (saved['budget_people'] as List).cast<Map<String, dynamic>>();
    double? inBlock(Map<String, dynamic> person, Map<String, dynamic> block, String what) =>
        _numOrNull(((person['blocks'] as Map?)?[block['id']] as Map?)?[what]);

    // People who are not registered but paid for something get a line too.
    final registered = {for (final l in lines) l.athleteId};
    final others = <String>{
      for (final r in rooms)
        if (r['paid_by'] != null) r['paid_by'] as String,
      for (final p in people)
        if (blocks.any((k) => (inBlock(p, k, 'owed') ?? 0) != 0)) p['athlete_id'] as String,
    }.difference(registered);
    if (others.isNotEmpty) {
      final rows = await _db
          .from('athletes')
          .select('id, first_name, last_name')
          .inFilter('id', others.toList());
      for (final a in rows) {
        lines.add(BudgetLine(
            athleteId: a['id'] as String,
            name: '${a['last_name']} ${a['first_name']}',
            isRegistered: false));
      }
    }

    final byId = {for (final l in lines) l.athleteId: l};
    for (final p in people) {
      final l = byId[p['athlete_id']];
      if (l == null) continue; // no longer registered
      l
        ..departure = p['departure'] as String?
        ..travel = _numOrNull(p['travel_share'])
        ..accommodation = _numOrNull(p['accommodation_share'])
        ..drives = p['drives_car'] as bool?
        // One fee per race, or a single one when there are no races.
        ..entryFee = races.isEmpty ? _numOrNull(p['entry_fee']) : null
        ..otherDue = _num(p['other_debit'])
        ..typedWaiver = _numOrNull(p['waiver'])
        ..other = _num(p['other_credit']);
      final fees = p['race_fees'] as Map<String, dynamic>? ?? const {};
      for (final r in races) {
        if (fees[r.id] != null) l.raceFees[r.id] = _num(fees[r.id]);
      }
      for (final k in blocks) {
        final id = k['id'] as String;
        final owed = inBlock(p, k, 'owed');
        final weight = inBlock(p, k, 'weight');
        if (owed != null) l.blockOwed[id] = owed;
        if (weight != null) l.blockWeights[id] = weight;
      }
    }
    final cars = {
      for (final c in (saved['budget_cars'] as List).cast<Map<String, dynamic>>())
        c['athlete_id'] as String: BudgetCar(c['athlete_id'] as String,
            km: _num(c['km']),
            euroPerKm: _num(c['euro_per_km']),
            fuel: _num(c['fuel']),
            highway: _num(c['highway']),
            other: _num(c['other'])),
    };
    final fin = saved['finalized_at'] as String?;
    final status = saved['status'] as String? ?? 'draft';
    // Closing saves the places. A closed budget without them is from before
    // they existed: its cars were shared among everyone.
    final closedWithoutPlaces =
        status == 'final' && lines.every((l) => l.departure == null);
    return Budget(
      id: saved['id'] as String,
      status: status,
      finalizedAt: fin == null ? null : DateTime.parse(fin).toLocal(),
      lines: lines,
      races: races,
      cars: cars,
      accommodations: [
        for (final r in rooms)
          BudgetAccommodation(
              id: r['id'] as String,
              name: r['name'] as String,
              total: _num(r['total']),
              paidBy: r['paid_by'] as String?),
      ],
      blocks: [
        for (final k in blocks)
          BudgetBlock(
              id: k['id'] as String,
              name: k['name'] as String,
              clubAmount: _num(k['club_amount'])),
      ],
      juniorWaiver: _num(saved['junior_waiver']),
      hasClasses: hasClasses,
      hasDepartures: hasPlaces && !closedWithoutPlaces,
    );
  }

  static List<Map<String, dynamic>> _sorted(dynamic rows) =>
      (rows as List).cast<Map<String, dynamic>>()
        ..sort((a, b) => (a['position'] as int).compareTo(b['position'] as int));

  /// Saves the rows of a list (each with its id) and deletes the others.
  Future<void> _replaceRows(
      String table, String budgetId, List<Map<String, dynamic>> rows) async {
    var del = _db.from(table).delete().eq('budget_id', budgetId);
    if (rows.isNotEmpty) del = del.not('id', 'in', '(${rows.map((r) => r['id']).join(',')})');
    await del;
    if (rows.isNotEmpty) await _db.from(table).upsert(rows);
  }

  /// Saves everything the admin entered. Exactly one of [tripId] and
  /// [activityId] is set.
  Future<void> save(Budget b,
      {required String clubId, String? tripId, String? activityId}) async {
    if (b.id == null) {
      final row = await _db
          .from('budgets')
          .insert({
            'club_id': clubId,
            'trip_id': tripId,
            'activity_id': activityId,
            'junior_waiver': b.juniorWaiver,
          })
          .select('id')
          .single();
      b.id = row['id'] as String;
    } else {
      await _db
          .from('budgets')
          .update({
            'updated_by': _db.auth.currentUser?.id,
            'junior_waiver': b.juniorWaiver,
          }).eq('id', b.id!);
    }
    final id = b.id!;
    if (b.lines.isNotEmpty) {
      await _db.from('budget_people').upsert([for (final l in b.lines) l.toRow(id)]);
    }
    final drivers = b.drivers;
    if (drivers.isNotEmpty) {
      await _db.from('budget_cars').upsert([for (final d in drivers) d.$2.toRow(id)]);
    }
    await _replaceRows('budget_accommodations', id,
        [for (final (i, a) in b.accommodations.indexed) a.toRow(id, i)]);
    await _replaceRows(
        'budget_blocks', id, [for (final (i, k) in b.blocks.indexed) k.toRow(id, i)]);
  }

  /// Saves, then closes the budget: the totals go into the club balance.
  Future<void> finalize(Budget b,
      {required String clubId, String? tripId, String? activityId}) async {
    b.fixDefaults();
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
