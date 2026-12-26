import 'package:flutter/material.dart';

import '../data/activity_models.dart';
import '../data/activity_repository.dart';
import '../data/models.dart';
import '../data/reports.dart';
import '../data/repository.dart';
import '../data/trip_models.dart';
import '../ui/dates.dart';
import '../ui/budget_result.dart';
import '../ui/helpers.dart';
import '../ui/person_picker.dart';
import '../ui/report_export.dart';
import 'activity_detail_screen.dart';
import 'budget_screen.dart';
import 'trip_editor_screen.dart';
import 'trip_registration_screen.dart';

class _TripData {
  final Trip trip;
  final List<Athlete> family;
  final Map<String, TripRegistration> registrations; // athlete id →
  final Map<String, Map<String, Registration>> raceRegs; // athlete id → race id →
  final List<TripPerson> people;

  /// The family's amounts once the budget is closed.
  final List<LedgerEntry> budget;
  _TripData(this.trip, this.family, this.registrations, this.raceRegs, this.people,
      this.budget);
}

/// A trip: its races, registration for the family, and who's coming.
class TripDetailScreen extends StatefulWidget {
  final Membership membership;
  final String tripId;
  const TripDetailScreen({super.key, required this.membership, required this.tripId});

  @override
  State<TripDetailScreen> createState() => _TripDetailScreenState();
}

class _TripDetailScreenState extends State<TripDetailScreen> {
  final _repo = ActivityRepo.instance;
  late Future<_TripData> _data;

  @override
  void initState() {
    super.initState();
    _data = _load();
  }

  Future<_TripData> _load() async {
    final trip = await _repo.trip(widget.tripId);
    // Everyone the account manages, also those who don't run: they may come.
    final family = (await Repo.instance.myAthletes(widget.membership.clubId))
        .where((a) => a.canEdit)
        .toList();
    final ids = family.map((a) => a.id).toList();
    final regs = await _repo.tripRegistrations(trip.id!, ids);
    final raceRegs = await _repo.raceRegistrations(
        [for (final r in trip.races) r.id!], ids);
    final people = await _repo.tripPeople(trip.id!);
    final byAthlete = <String, Map<String, Registration>>{};
    for (final r in raceRegs) {
      (byAthlete[r.athleteId] ??= {})[r.activityId] = r;
    }
    final budget = await Repo.instance.budgetEntries(tripId: trip.id, athleteIds: ids);
    return _TripData(
        trip, family, {for (final r in regs) r.athleteId: r}, byAthlete, people, budget);
  }

  Future<void> _reload() async {
    final f = _load();
    setState(() {
      _data = f;
    });
    await f;
  }

  Future<void> _openForm(Trip trip, Athlete athlete, TripRegistration? existing,
      Map<String, Registration> raceRegs) async {
    final saved = await Navigator.of(context).push<bool>(MaterialPageRoute(
      builder: (_) => TripRegistrationScreen(
        trip: trip,
        athlete: athlete,
        existing: existing,
        raceRegistrations: raceRegs,
        clubName: widget.membership.clubName,
      ),
    ));
    if (saved == true) _reload();
  }

  /// Admin: register anyone in the club.
  Future<void> _registerSomeone(Trip trip) async {
    final person = await pickClubPerson(context, widget.membership.clubId);
    if (person == null || !mounted) return;
    try {
      final regs = await _repo.tripRegistrations(trip.id!, [person.id]);
      final races =
          await _repo.raceRegistrations([for (final r in trip.races) r.id!], [person.id]);
      if (!mounted) return;
      await _openForm(trip, person, regs.isEmpty ? null : regs.first,
          {for (final r in races) r.activityId: r});
    } catch (e) {
      if (mounted) showError(context, e);
    }
  }

  Future<void> _cancel(Trip trip, Athlete athlete) async {
    final late = trip.isClosedForChanges;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Cancel ${athlete.firstName}?'),
        content: Text(late
            ? 'Registration has closed. The costs the club has already paid '
                'will be charged.'
            : 'All races of the trip are cancelled too.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Keep')),
          FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Cancel registration')),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await _repo.cancelTrip(trip.id!, athlete.id);
      _reload();
    } catch (e) {
      if (mounted) showError(context, e);
    }
  }

  Future<void> _edit(Trip trip) async {
    final saved = await Navigator.of(context).push<bool>(MaterialPageRoute(
      builder: (_) => TripEditorScreen(clubId: widget.membership.clubId, trip: trip),
    ));
    if (saved == true) {
      _reload();
    } else if (saved == false && mounted) {
      Navigator.pop(context); // deleted
    }
  }

  Future<void> _openRace(Activity race) async {
    await Navigator.of(context).push(MaterialPageRoute(
      builder: (_) =>
          ActivityDetailScreen(membership: widget.membership, activityId: race.id!),
    ));
    _reload();
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<_TripData>(
      future: _data,
      builder: (context, snap) {
        if (snap.hasError) {
          return Scaffold(appBar: AppBar(), body: Center(child: Text(errorText(snap.error!))));
        }
        if (!snap.hasData) {
          return Scaffold(
              appBar: AppBar(), body: const Center(child: CircularProgressIndicator()));
        }
        final d = snap.data!;
        final t = d.trip;
        final isAdmin = widget.membership.isAdmin;
        final text = Theme.of(context).textTheme;
        final canChange = t.registrationOpenNow || isAdmin;

        return Scaffold(
          appBar: AppBar(
            title: Text(t.title),
            actions: [
              if (isAdmin)
                IconButton(
                    tooltip: 'Budget',
                    icon: const Icon(Icons.euro),
                    onPressed: () => Navigator.of(context).push(MaterialPageRoute(
                        builder: (_) =>
                            BudgetScreen(
                            clubId: widget.membership.clubId,
                            clubName: widget.membership.clubName, trip: t)))),
              if (isAdmin)
                ReportMenuButton(
                  tooltip: 'Export the people on the trip',
                  makeReport: () async => tripReport(
                    t,
                    await _repo.tripPeople(t.id!),
                    await Repo.instance.clubPeopleById(widget.membership.clubId),
                  ),
                ),
              if (isAdmin)
                IconButton(
                    tooltip: 'Edit trip',
                    icon: const Icon(Icons.edit),
                    onPressed: () => _edit(t)),
            ],
          ),
          body: RefreshIndicator(
            onRefresh: _reload,
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                _TripInfo(trip: t),
                const SizedBox(height: 8),
                Text('Races', style: text.titleMedium),
                if (t.races.isEmpty) const Text('No races yet.'),
                for (final r in t.races)
                  ListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(Icons.emoji_events_outlined),
                    title: Text(r.title),
                    subtitle: Text([
                      fmtDateTime(r.startsAt),
                      if (r.raceFormat != null) raceFormats[r.raceFormat] ?? r.raceFormat!,
                      '${d.people.where((p) => p.races.containsKey(r.id)).length} running',
                    ].join(' · ')),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => _openRace(r),
                  ),
                const Divider(height: 32),
                Text('Registration', style: text.titleMedium),
                const SizedBox(height: 4),
                if (d.family.isEmpty)
                  const Text('Add yourself or your children in the Family tab first.'),
                for (final a in d.family)
                  _PersonCard(
                    athlete: a,
                    trip: t,
                    registration: d.registrations[a.id],
                    raceRegs: d.raceRegs[a.id] ?? const {},
                    canChange: canChange,
                    onRegister: () =>
                        _openForm(t, a, d.registrations[a.id], d.raceRegs[a.id] ?? const {}),
                    onCancel: () => _cancel(t, a),
                  ),
                if (isAdmin)
                  Align(
                    alignment: Alignment.centerLeft,
                    child: TextButton.icon(
                      icon: const Icon(Icons.person_add_alt),
                      label: const Text('Register someone else'),
                      onPressed: () => _registerSomeone(t),
                    ),
                  ),
                if (d.budget.isNotEmpty)
                  BudgetResultCard(
                      entries: d.budget, names: {for (final a in d.family) a.id: a.fullName}),
                const Divider(height: 32),
                Text("Who's coming (${d.people.length})", style: text.titleMedium),
                if (isAdmin && d.people.isNotEmpty) _Summary(trip: t, people: d.people),
                if (d.people.isEmpty)
                  const Padding(padding: EdgeInsets.only(top: 8), child: Text('Nobody yet.')),
                for (final p in d.people) _PersonTile(person: p, trip: t),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _TripInfo extends StatelessWidget {
  final Trip trip;
  const _TripInfo({required this.trip});

  @override
  Widget build(BuildContext context) {
    final t = trip;
    Widget row(IconData icon, String label) => Padding(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Icon(icon, size: 20),
            const SizedBox(width: 12),
            Expanded(child: Text(label)),
          ]),
        );
    final first = t.firstDay;
    final last = t.lastDay;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Trip · ${activityStatuses[t.status] ?? t.status}',
            style: Theme.of(context).textTheme.labelLarge),
        const SizedBox(height: 8),
        if (first != null)
          row(Icons.event,
              last == null || fmtDate(last) == fmtDate(first)
                  ? fmtDate(first)
                  : '${fmtDate(first)} – ${fmtDate(last)}'),
        if (t.location != null && t.location!.isNotEmpty) row(Icons.place, t.location!),
        if (t.regOpens != null) row(Icons.lock_open, 'Registration opens ${fmtDateTime(t.regOpens!)}'),
        if (t.closes != null) row(Icons.how_to_reg, 'Registration closes ${fmtDateTime(t.closes!)}'),
        if (t.description != null && t.description!.isNotEmpty) ...[
          const SizedBox(height: 8),
          Text(t.description!),
        ],
      ],
    );
  }
}

/// One person of the family: status and what they chose.
class _PersonCard extends StatelessWidget {
  final Athlete athlete;
  final Trip trip;
  final TripRegistration? registration;
  final Map<String, Registration> raceRegs;
  final bool canChange;
  final VoidCallback onRegister;
  final VoidCallback onCancel;

  const _PersonCard({
    required this.athlete,
    required this.trip,
    required this.registration,
    required this.raceRegs,
    required this.canChange,
    required this.onRegister,
    required this.onCancel,
  });

  @override
  Widget build(BuildContext context) {
    final r = registration;
    final active = r != null && r.isActive;
    final lines = <String>[
      if (r == null)
        trip.registrationOpenNow ? 'Not registered' : 'Registration not open'
      else if (!active)
        registrationStatuses[r.status] ?? r.status
      else ...[
        _racesText(trip, {
          for (final e in raceRegs.entries)
            if (e.value.isActive) e.key: e.value.category,
        }),
        _travelText(r.travelsWithClub, r.accommodationWithClub),
      ],
    ];

    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 8, 8),
        child: Row(children: [
          Icon(active ? Icons.check_circle : Icons.radio_button_unchecked,
              color: active ? Colors.green : null),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(athlete.fullName, style: const TextStyle(fontWeight: FontWeight.w600)),
              for (final l in lines) Text(l),
            ]),
          ),
          if (active) ...[
            if (canChange) TextButton(onPressed: onRegister, child: const Text('Edit')),
            TextButton(onPressed: onCancel, child: const Text('Cancel')),
          ] else if (canChange)
            FilledButton(onPressed: onRegister, child: const Text('Register')),
        ]),
      ),
    );
  }
}

String _racesText(Trip trip, Map<String, String?> races) {
  if (races.isEmpty) return "Doesn't run";
  return [
    for (final r in trip.races)
      if (races.containsKey(r.id))
        races[r.id] == null ? r.title : '${r.title}: ${categoryLabel(races[r.id]!)}',
  ].join(' · ');
}

String _travelText(bool travels, bool accommodation) => [
      travels ? 'Travels with the club' : 'Own travel',
      accommodation ? 'club accommodation' : 'own accommodation',
    ].join(' · ');

class _PersonTile extends StatelessWidget {
  final TripPerson person;
  final Trip trip;
  const _PersonTile({required this.person, required this.trip});

  @override
  Widget build(BuildContext context) {
    final p = person;
    final note = p.notes?.trim() ?? '';
    final adminNote = p.adminNote?.trim() ?? '';
    final primary = Theme.of(context).colorScheme.primary;
    return ListTile(
      dense: true,
      contentPadding: EdgeInsets.zero,
      leading: const Icon(Icons.person_outline),
      title: Text(p.name),
      // Travel and accommodation: admins only (the server sends null otherwise).
      trailing: p.travelsWithClub == null
          ? null
          : Row(mainAxisSize: MainAxisSize.min, children: [
              Tooltip(
                message: p.travelsWithClub! ? 'Travels with the club' : 'Own travel',
                child: Icon(Icons.directions_bus,
                    size: 18, color: p.travelsWithClub! ? null : Colors.grey.shade300),
              ),
              const SizedBox(width: 4),
              Tooltip(
                message: p.accommodationWithClub! ? 'Club accommodation' : 'Own accommodation',
                child: Icon(Icons.hotel,
                    size: 18, color: p.accommodationWithClub! ? null : Colors.grey.shade300),
              ),
            ]),
      subtitle: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(_racesText(trip, p.races)),
        if (note.isNotEmpty) Text(note),
        if (adminNote.isNotEmpty)
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Icon(Icons.lock_outline, size: 14, color: primary),
            const SizedBox(width: 4),
            Expanded(child: Text('Direttivo: $adminNote', style: TextStyle(color: primary))),
          ]),
      ]),
    );
  }
}

/// Admin: totals for the organisation.
class _Summary extends StatelessWidget {
  final Trip trip;
  final List<TripPerson> people;
  const _Summary({required this.trip, required this.people});

  @override
  Widget build(BuildContext context) {
    final travel = people.where((p) => p.travelsWithClub == true).length;
    final stay = people.where((p) => p.accommodationWithClub == true).length;
    final nonRunners = people.where((p) => p.races.isEmpty).length;
    return Card(
      margin: const EdgeInsets.symmetric(vertical: 8),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('$travel travel with the club · $stay in club accommodation · '
              "$nonRunners don't run"),
          for (final r in trip.races) ...[
            const SizedBox(height: 6),
            Text(r.title, style: const TextStyle(fontWeight: FontWeight.w600)),
            Text(_byCategory(r.id!)),
          ],
        ]),
      ),
    );
  }

  String _byCategory(String raceId) {
    final counts = <String, int>{};
    for (final p in people) {
      if (!p.races.containsKey(raceId)) continue;
      final c = p.races[raceId] == null ? 'No category' : categoryLabel(p.races[raceId]!);
      counts[c] = (counts[c] ?? 0) + 1;
    }
    if (counts.isEmpty) return 'Nobody';
    final total = counts.values.reduce((a, b) => a + b);
    final keys = counts.keys.toList()..sort();
    return '$total running · ${keys.map((k) => '$k: ${counts[k]}').join(' · ')}';
  }
}
