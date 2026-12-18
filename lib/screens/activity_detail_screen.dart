import 'package:flutter/material.dart';

import '../data/activity_models.dart';
import '../data/activity_repository.dart';
import '../data/models.dart';
import '../data/repository.dart';
import '../ui/dates.dart';
import '../ui/helpers.dart';
import 'activity_editor_screen.dart';
import 'admin_registrations_screen.dart';
import 'registration_form_screen.dart';

class _DetailData {
  final Activity activity;
  final List<Question> questions;
  final List<Athlete> athletes;
  final Map<String, Registration> registrations; // athlete id → registration
  final List<Participant> participants;
  _DetailData(this.activity, this.questions, this.athletes, this.registrations,
      this.participants);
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
    final athletes = (await Repo.instance.myAthletes(widget.membership.clubId))
        .where((a) => a.canEdit && a.participates)
        .toList();
    final regs = await _repo.myRegistrations(
        widget.activityId, athletes.map((a) => a.id).toList());
    final participants = await _repo.participants(widget.activityId);
    return _DetailData(activity, questions, athletes,
        {for (final r in regs) r.athleteId: r}, participants);
  }

  Future<void> _reload() async {
    final f = _load();
    setState(() => _data = f);
    await f;
  }

  Future<void> _openForm(_DetailData d, Athlete athlete) async {
    final saved = await Navigator.of(context).push<bool>(MaterialPageRoute(
      builder: (_) => RegistrationFormScreen(
        activity: d.activity,
        athlete: athlete,
        questions: d.questions,
        existing: d.registrations[athlete.id],
      ),
    ));
    if (saved == true) _reload();
  }

  Future<void> _cancel(_DetailData d, Athlete athlete, Registration reg) async {
    final free = d.activity.freeCancellationNow;
    final charge = d.activity.lateFee ?? reg.expectedAmount;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Cancel ${athlete.firstName}?'),
        content: Text(free
            ? 'Free cancellation is still possible.'
            : 'The free cancellation deadline has passed. The costs the club '
                'has already paid will be charged'
                '${charge != null && d.activity.paymentMode != 'none' ? ' (${formatEuro(charge)})' : ''}.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false), child: const Text('Keep')),
          FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Cancel registration')),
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
              if (isAdmin)
                IconButton(
                    tooltip: 'Registrations',
                    icon: const Icon(Icons.list_alt),
                    onPressed: () => _openAdminList(d)),
              if (isAdmin)
                IconButton(
                    tooltip: 'Edit activity',
                    icon: const Icon(Icons.edit),
                    onPressed: () => _edit(a)),
            ],
          ),
          body: RefreshIndicator(
            onRefresh: _reload,
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                _InfoBlock(activity: a, registered: d.participants.length),
                const Divider(height: 32),
                Text('Registration', style: text.titleMedium),
                const SizedBox(height: 4),
                if (d.athletes.isEmpty)
                  const Text('Add yourself or your children in the Family tab first.'),
                for (final ath in d.athletes)
                  _AthleteRegistrationTile(
                    athlete: ath,
                    registration: d.registrations[ath.id],
                    activity: a,
                    isAdmin: isAdmin,
                    onRegister: () => _openForm(d, ath),
                    onCancel: (r) => _cancel(d, ath, r),
                  ),
                const Divider(height: 32),
                Text("Who's coming (${d.participants.length})", style: text.titleMedium),
                if (d.participants.isEmpty)
                  const Padding(
                    padding: EdgeInsets.only(top: 8),
                    child: Text('Nobody yet.'),
                  ),
                for (final p in d.participants)
                  ListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(Icons.person_outline),
                    title: Text(p.name),
                    trailing: Text(p.category ?? ''),
                  ),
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

    final fee = a.expectedCost;
    final feeLines = [
      if (fee != null) 'Expected cost ${formatEuro(fee)}',
      ...a.feeByCategory.entries.map((e) => '${e.key}: ${formatEuro(e.value)}'),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('${activityTypes[a.type] ?? a.type} · ${activityStatuses[a.status] ?? a.status}',
            style: Theme.of(context).textTheme.labelLarge),
        const SizedBox(height: 8),
        row(Icons.event,
            a.endsAt == null ? fmtDateTime(a.startsAt) : '${fmtDateTime(a.startsAt)} – ${fmtDateTime(a.endsAt!)}'),
        if (a.location != null && a.location!.isNotEmpty) row(Icons.place, a.location!),
        if (a.regCloses != null) row(Icons.how_to_reg, 'Registration closes ${fmtDateTime(a.regCloses!)}'),
        if (a.cancelDeadline != null)
          row(Icons.event_busy, 'Free cancellation until ${fmtDateTime(a.cancelDeadline!)}'),
        if (a.capacity != null) row(Icons.groups, '$registered / ${a.capacity} places taken'),
        if (a.paymentMode != 'none')
          row(Icons.euro,
              '${paymentModes[a.paymentMode]}${feeLines.isEmpty ? '' : '\n${feeLines.join('\n')}'}'),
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
      status = activity.registrationOpenNow ? 'Not registered' : 'Registration not open';
    } else {
      status = registrationStatuses[r.status] ?? r.status;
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
                ],
              ),
            ),
            if (active) ...[
              if (canChange)
                TextButton(onPressed: onRegister, child: const Text('Edit')),
              TextButton(onPressed: () => onCancel(r!), child: const Text('Cancel')),
            ] else if (canChange)
              FilledButton(onPressed: onRegister, child: const Text('Register')),
          ],
        ),
      ),
    );
  }
}
