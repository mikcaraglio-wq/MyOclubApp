import 'package:flutter/material.dart';

import '../data/activity_models.dart';
import '../data/activity_repository.dart';
import '../data/models.dart';
import '../data/repository.dart';
import '../l10n/l10n.dart';
import '../ui/dates.dart';
import '../ui/budget_result.dart';
import '../ui/helpers.dart';
import '../ui/person_picker.dart';
import 'activity_editor_screen.dart';
import 'admin_registrations_screen.dart';
import 'budget_screen.dart';
import 'registration_form_screen.dart';
import 'trip_detail_screen.dart';

class _DetailData {
  final Activity activity;
  final List<Question> questions;
  final List<Athlete> athletes;
  final Map<String, Registration> registrations; // athlete id → registration
  final List<Participant> participants;

  /// The family's amounts once the budget is closed.
  final List<LedgerEntry> budget;
  _DetailData(this.activity, this.questions, this.athletes, this.registrations,
      this.participants, this.budget);
}

/// Activity information, registration for the family, and who's coming.
class ActivityDetailScreen extends StatefulWidget {
  final Membership membership;
  final String activityId;
  const ActivityDetailScreen(
      {super.key, required this.membership, required this.activityId});

  @override
  State<ActivityDetailScreen> createState() => _ActivityDetailScreenState();
}

class _ActivityDetailScreenState extends State<ActivityDetailScreen> {
  final _repo = ActivityRepo.instance;
  late Future<_DetailData> _data;

  @override
  void initState() {
    super.initState();
    _data = _load();
  }

  Future<_DetailData> _load() async {
    final activity = await _repo.activity(widget.activityId);
    final questions = await _repo.questions(widget.activityId);
    // Everyone the account manages, also those who don't take part: they may
    // come along.
    final athletes = (await Repo.instance.myAthletes(widget.membership.clubId))
        .where((a) => a.canEdit)
        .toList();
    final regs = await _repo.myRegistrations(
        widget.activityId, athletes.map((a) => a.id).toList());
    final participants = await _repo.participants(widget.activityId);
    final budget = activity.tripId != null
        ? <LedgerEntry>[]
        : await Repo.instance.budgetEntries(
            activityId: activity.id, athleteIds: athletes.map((a) => a.id).toList());
    return _DetailData(activity, questions, athletes,
        {for (final r in regs) r.athleteId: r}, participants, budget);
  }

  Future<void> _reload() async {
    final f = _load();
    setState(() { _data = f; });
    await f;
  }

  Future<void> _openForm(_DetailData d, Athlete athlete, {Registration? existing}) async {
    final saved = await Navigator.of(context).push<bool>(MaterialPageRoute(
      builder: (_) => RegistrationFormScreen(
        activity: d.activity,
        athlete: athlete,
        questions: d.questions,
        existing: existing ?? d.registrations[athlete.id],
        clubName: widget.membership.clubName,
      ),
    ));
    if (saved == true) _reload();
  }

  /// Admin: register anyone in the club, e.g. a member without the app.
  Future<void> _registerSomeone(_DetailData d) async {
    final person = await pickClubPerson(context, widget.membership.clubId);
    if (person == null || !mounted) return;
    try {
      final regs = await _repo.myRegistrations(d.activity.id!, [person.id]);
      if (!mounted) return;
      await _openForm(d, person, existing: regs.isEmpty ? null : regs.first);
    } catch (e) {
      if (mounted) showError(context, e);
    }
  }

  Future<void> _openTrip(String tripId) => Navigator.of(context).pushReplacement(
      MaterialPageRoute(
          builder: (_) => TripDetailScreen(membership: widget.membership, tripId: tripId)));

  Future<void> _cancel(_DetailData d, Athlete athlete, Registration reg) async {
    final free = d.activity.freeCancellationNow;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(tr('Cancel {0}?', [athlete.firstName])),
        content: Text(free
            ? tr('Free cancellation is still possible.')
            : tr('The free cancellation deadline has passed. The costs the club '
                'has already paid will be charged.')),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false), child: Text(tr('Keep'))),
          FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: Text(tr('Cancel registration'))),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await _repo.cancel(reg.id);
      _reload();
    } catch (e) {
      if (mounted) showError(context, e);
    }
  }

  Future<void> _edit(Activity a) async {
    final saved = await Navigator.of(context).push<bool>(MaterialPageRoute(
      builder: (_) =>
          ActivityEditorScreen(clubId: widget.membership.clubId, activity: a),
    ));
    if (saved == true) _reload();
    if (saved == false && mounted) Navigator.pop(context); // deleted
  }

  void _openAdminList(_DetailData d) {
    Navigator.of(context).push(MaterialPageRoute(
      builder: (_) =>
          AdminRegistrationsScreen(activity: d.activity, questions: d.questions),
    ));
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<_DetailData>(
      future: _data,
      builder: (context, snap) {
        if (snap.hasError) {
          return Scaffold(
              appBar: AppBar(), body: Center(child: Text(errorText(snap.error!))));
        }
        if (!snap.hasData) {
          return Scaffold(
              appBar: AppBar(), body: const Center(child: CircularProgressIndicator()));
        }
        final d = snap.data!;
        final a = d.activity;
        final isAdmin = widget.membership.isAdmin;
        final text = Theme.of(context).textTheme;

        return Scaffold(
          appBar: AppBar(
            title: Text(a.title),
            actions: [
              // A race of a trip has its budget in the trip.
              if (isAdmin && a.tripId == null)
                IconButton(
                    tooltip: tr('Budget'),
                    icon: const Icon(Icons.euro),
                    onPressed: () => Navigator.of(context).push(MaterialPageRoute(
                        builder: (_) =>
                            BudgetScreen(
                            clubId: widget.membership.clubId,
                            clubName: widget.membership.clubName, activity: a)))),
              if (isAdmin && a.tripId == null)
                IconButton(
                    tooltip: tr('Registrations'),
                    icon: const Icon(Icons.list_alt),
                    onPressed: () => _openAdminList(d)),
              if (isAdmin)
                IconButton(
                    tooltip: tr('Edit activity'),
                    icon: const Icon(Icons.edit),
                    onPressed: () => _edit(a)),
            ],
          ),
          body: RefreshIndicator(
            onRefresh: _reload,
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                _InfoBlock(
                    activity: a,
                    registered: d.participants.where((p) => !p.comingAlong).length),
                const Divider(height: 32),
                Text(tr('Registration'), style: text.titleMedium),
                const SizedBox(height: 4),
                if (a.tripId != null) ...[
                  Text(tr('This race is part of a trip: register for the trip, '
                      'and choose there the races you run.')),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: TextButton.icon(
                      icon: const Icon(Icons.luggage),
                      label: Text(tr('Go to the trip')),
                      onPressed: () => _openTrip(a.tripId!),
                    ),
                  ),
                ] else ...[
                if (d.athletes.isEmpty)
                  Text(tr('Add yourself or your children in the Family tab first.')),
                for (final ath in d.athletes)
                  _AthleteRegistrationTile(
                    athlete: ath,
                    registration: d.registrations[ath.id],
                    activity: a,
                    isAdmin: isAdmin,
                    onRegister: () => _openForm(d, ath),
                    onCancel: (r) => _cancel(d, ath, r),
                  ),
                if (isAdmin)
                  Align(
                    alignment: Alignment.centerLeft,
                    child: TextButton.icon(
                      icon: const Icon(Icons.person_add_alt),
                      label: Text(tr('Register someone else')),
                      onPressed: () => _registerSomeone(d),
                    ),
                  ),
                ],
                if (d.budget.isNotEmpty)
                  BudgetResultCard(
                      entries: d.budget,
                      names: {for (final a in d.athletes) a.id: a.fullName}),
                const Divider(height: 32),
                Text(tr("Who's coming ({0})", [d.participants.length]), style: text.titleMedium),
                if (d.participants.isEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Text(tr('Nobody yet.')),
                  ),
                for (final p in d.participants) _ParticipantTile(participant: p),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _InfoBlock extends StatelessWidget {
  final Activity activity;
  final int registered;
  const _InfoBlock({required this.activity, required this.registered});

  @override
  Widget build(BuildContext context) {
    final a = activity;
    Widget row(IconData icon, String label) => Padding(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Icon(icon, size: 20),
            const SizedBox(width: 12),
            Expanded(child: Text(label)),
          ]),
        );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('${activityTypes[a.type] ?? a.type} · ${activityStatuses[a.status] ?? a.status}',
            style: Theme.of(context).textTheme.labelLarge),
        const SizedBox(height: 8),
        row(Icons.event,
            a.endsAt == null ? fmtDateTime(a.startsAt) : '${fmtDateTime(a.startsAt)} – ${fmtDateTime(a.endsAt!)}'),
        if (a.location != null && a.location!.isNotEmpty) row(Icons.place, a.location!),
        if (a.tripId == null) ...[
          if (a.regCloses != null)
            row(Icons.how_to_reg, tr('Registration closes {0}', [fmtDateTime(a.regCloses!)])),
          if (a.cancelDeadline != null)
            row(Icons.event_busy, tr('Free cancellation until {0}', [fmtDateTime(a.cancelDeadline!)])),
          if (a.capacity != null) row(Icons.groups, tr('{0} / {1} places taken', [registered, a.capacity])),
        ],
        if (a.description != null && a.description!.isNotEmpty) ...[
          const SizedBox(height: 8),
          Text(a.description!),
        ],
      ],
    );
  }
}

class _AthleteRegistrationTile extends StatelessWidget {
  final Athlete athlete;
  final Registration? registration;
  final Activity activity;
  final bool isAdmin;
  final VoidCallback onRegister;
  final void Function(Registration) onCancel;

  const _AthleteRegistrationTile({
    required this.athlete,
    required this.registration,
    required this.activity,
    required this.isAdmin,
    required this.onRegister,
    required this.onCancel,
  });

  @override
  Widget build(BuildContext context) {
    final r = registration;
    final canChange = activity.registrationOpenNow || isAdmin;
    final active = r != null && r.status == 'registered';

    final String status;
    if (r == null) {
      status = !activity.registrationOpenNow
          ? tr('Registration not open')
          : activity.isEvent
              ? tr('No answer yet')
              : tr('Not registered');
    } else {
      status = [
        activity.statusLabel(r.status),
        if (active && r.comingAlong) comingAlongLabel.toLowerCase(),
      ].join(' · ');
    }

    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 8, 8),
        child: Row(
          children: [
            Icon(active ? Icons.check_circle : Icons.radio_button_unchecked,
                color: active ? Colors.green : null),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(athlete.fullName,
                      style: const TextStyle(fontWeight: FontWeight.w600)),
                  Text(status),
                  if (active && r.travel.describe().isNotEmpty) Text(r.travel.describe()),
                ],
              ),
            ),
            if (active) ...[
              if (canChange)
                TextButton(onPressed: onRegister, child: Text(tr('Edit'))),
              TextButton(onPressed: () => onCancel(r), child: Text(tr('Cancel#registration'))),
            ] else if (canChange)
              FilledButton(onPressed: onRegister, child: Text(!activity.isEvent
                      ? tr('Register')
                      : r == null
                          ? tr('Answer')
                          : tr('Change'))),
          ],
        ),
      ),
    );
  }
}

class _ParticipantTile extends StatelessWidget {
  final Participant participant;
  const _ParticipantTile({required this.participant});

  @override
  Widget build(BuildContext context) {
    final p = participant;
    final note = p.notes?.trim() ?? '';
    final adminNote = p.adminNote?.trim() ?? '';
    return ListTile(
      dense: true,
      contentPadding: EdgeInsets.zero,
      leading: const Icon(Icons.person_outline),
      title: Text(p.name),
      trailing: Text(p.comingAlong
          ? comingAlongLabel
          : p.category == null ? '' : categoryLabel(p.category!)),
      subtitle: note.isEmpty && adminNote.isEmpty
          ? null
          : Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (note.isNotEmpty) Text(note),
                if (adminNote.isNotEmpty)
                  Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Icon(Icons.lock_outline,
                        size: 14, color: Theme.of(context).colorScheme.primary),
                    const SizedBox(width: 4),
                    Expanded(
                      child: Text(tr('Direttivo: {0}', [adminNote]),
                          style: TextStyle(color: Theme.of(context).colorScheme.primary)),
                    ),
                  ]),
              ],
            ),
    );
  }
}
