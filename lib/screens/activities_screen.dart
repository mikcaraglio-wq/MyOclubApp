import 'package:flutter/material.dart';

import '../data/activity_models.dart';
import '../data/activity_repository.dart';
import '../data/models.dart';
import '../data/trip_models.dart';
import '../l10n/l10n.dart';
import '../ui/dates.dart';
import '../ui/helpers.dart';
import 'activity_detail_screen.dart';
import 'activity_editor_screen.dart';
import 'fiso_import_screen.dart';
import 'trip_detail_screen.dart';
import 'trip_editor_screen.dart';

/// What the list shows: a single activity or a trip with its races.
class _Item {
  final Activity? activity;
  final Trip? trip;
  _Item.activity(Activity a)
      : activity = a,
        trip = null;
  _Item.trip(Trip t)
      : trip = t,
        activity = null;

  /// Trips without races yet (drafts) come first.
  DateTime get start => activity?.startsAt ?? trip!.firstDay ?? DateTime(2000);
  DateTime get end =>
      activity != null ? (activity!.endsAt ?? activity!.startsAt) : (trip!.lastDay ?? DateTime(9999));
}

class _ListData {
  final List<_Item> items;
  final Map<String, int> counts;
  final Map<String, int> tripCounts;
  _ListData(this.items, this.counts, this.tripCounts);
}

/// Upcoming (and last month's) activities of the club.
class ActivitiesScreen extends StatefulWidget {
  final Membership membership;
  const ActivitiesScreen({super.key, required this.membership});

  @override
  State<ActivitiesScreen> createState() => _ActivitiesScreenState();
}

class _ActivitiesScreenState extends State<ActivitiesScreen> {
  final _repo = ActivityRepo.instance;
  late Future<_ListData> _data;

  String get _clubId => widget.membership.clubId;

  @override
  void initState() {
    super.initState();
    _data = _load();
  }

  Future<_ListData> _load() async {
    final list = await _repo.activities(_clubId);
    final trips = await _repo.trips(_clubId);
    final counts = await _repo.counts(_clubId);
    final tripCounts = await _repo.tripCounts(_clubId);
    final from = DateTime.now().subtract(const Duration(days: 30));
    final items = [
      // Races of a trip are shown inside the trip.
      for (final a in list)
        if (a.tripId == null) _Item.activity(a),
      for (final t in trips)
        if (t.lastDay == null || t.lastDay!.isAfter(from)) _Item.trip(t),
    ]..sort((a, b) => a.start.compareTo(b.start));
    return _ListData(items, counts, tripCounts);
  }

  Future<void> _reload() async {
    final f = _load();
    setState(() { _data = f; });
    await f;
  }

  Future<void> _open(Activity a) async {
    await Navigator.of(context).push(MaterialPageRoute(
      builder: (_) =>
          ActivityDetailScreen(membership: widget.membership, activityId: a.id!),
    ));
    _reload();
  }

  Future<void> _openTrip(Trip t) async {
    await Navigator.of(context).push(MaterialPageRoute(
      builder: (_) => TripDetailScreen(membership: widget.membership, tripId: t.id!),
    ));
    _reload();
  }

  Future<void> _create() async {
    final kind = await showModalBottomSheet<String>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          ListTile(
            leading: const Icon(Icons.event),
            title: Text(tr('Activity')),
            subtitle: Text(tr('A competition, training, camp, event…')),
            onTap: () => Navigator.pop(ctx, 'activity'),
          ),
          ListTile(
            leading: const Icon(Icons.luggage),
            title: Text(tr('Trip')),
            subtitle: Text(tr('Several races on one journey, e.g. Coppa Italia 1+2')),
            onTap: () => Navigator.pop(ctx, 'trip'),
          ),
        ]),
      ),
    );
    if (kind == null || !mounted) return;
    final saved = await Navigator.of(context).push<bool>(MaterialPageRoute(
      builder: (_) => kind == 'trip'
          ? TripEditorScreen(clubId: _clubId)
          : ActivityEditorScreen(clubId: _clubId),
    ));
    if (saved == true) _reload();
  }

  Future<void> _import() async {
    final saved = await Navigator.of(context).push<bool>(MaterialPageRoute(
      builder: (_) => FisoImportScreen(clubId: _clubId),
    ));
    if (saved == true) _reload();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      floatingActionButton: widget.membership.isAdmin
          ? FloatingActionButton.extended(
              icon: const Icon(Icons.add),
              label: Text(tr('New activity')),
              onPressed: _create,
            )
          : null,
      body: FutureBuilder<_ListData>(
        future: _data,
        builder: (context, snap) {
          if (snap.hasError) return Center(child: Text(errorText(snap.error!)));
          if (!snap.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          final d = snap.data!;
          final today = DateTime.now();
          final upcoming = d.items
              .where((i) => !i.end.isBefore(DateTime(today.year, today.month, today.day)))
              .toList();
          final past = d.items.where((i) => !upcoming.contains(i)).toList().reversed;
          Widget card(_Item i) => i.trip != null
              ? _TripCard(
                  trip: i.trip!, count: d.tripCounts[i.trip!.id] ?? 0, onTap: () => _openTrip(i.trip!))
              : _ActivityCard(
                  activity: i.activity!,
                  count: d.counts[i.activity!.id] ?? 0,
                  onTap: () => _open(i.activity!));

          return RefreshIndicator(
            onRefresh: _reload,
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
              children: [
                if (widget.membership.isAdmin)
                  Align(
                    alignment: Alignment.centerRight,
                    child: TextButton.icon(
                      icon: const Icon(Icons.upload_file),
                      label: Text(tr('Import FISO calendar')),
                      onPressed: _import,
                    ),
                  ),
                if (upcoming.isEmpty)
                  Padding(
                    padding: const EdgeInsets.all(16),
                    child: Text(tr('No upcoming activities.')),
                  ),
                for (final i in upcoming) card(i),
                if (past.isNotEmpty) ...[
                  const SizedBox(height: 16),
                  Text(tr('Recent'), style: Theme.of(context).textTheme.titleSmall),
                  for (final i in past) card(i),
                ],
              ],
            ),
          );
        },
      ),
    );
  }
}

class _ActivityCard extends StatelessWidget {
  final Activity activity;
  final int count;
  final VoidCallback onTap;
  const _ActivityCard({required this.activity, required this.count, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final a = activity;
    final scheme = Theme.of(context).colorScheme;
    final lines = <String>[
      [fmtDate(a.startsAt), if (a.location != null && a.location!.isNotEmpty) a.location!]
          .join(' · '),
      if (a.status == 'open' && a.regCloses != null)
        tr('Registration closes {0}', [fmtDateTime(a.regCloses!)]),
      a.capacity != null ? tr('{0} / {1} registered', [count, a.capacity]) : tr('{0} registered', [count]),
    ];
    final chip = switch (a.status) {
      'draft' => tr('Draft'),
      'closed' => tr('Closed'),
      'completed' => tr('Completed'),
      _ => a.registrationOpenNow ? null : tr('Not open'),
    };

    return Card(
      child: ListTile(
        leading: CircleAvatar(
          backgroundColor: scheme.primaryContainer,
          child: Icon(switch (a.type) {
            'competition' => Icons.emoji_events,
            'training' => Icons.directions_run,
            'camp' => Icons.park,
            'event' => Icons.celebration,
            _ => Icons.event,
          }),
        ),
        title: Text(a.title),
        subtitle: Text(lines.join('\n')),
        isThreeLine: true,
        trailing: chip == null ? const Icon(Icons.chevron_right) : Chip(label: Text(chip)),
        onTap: onTap,
      ),
    );
  }
}

class _TripCard extends StatelessWidget {
  final Trip trip;
  final int count;
  final VoidCallback onTap;
  const _TripCard({required this.trip, required this.count, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final t = trip;
    final scheme = Theme.of(context).colorScheme;
    final first = t.firstDay;
    final last = t.lastDay;
    final dates = first == null
        ? tr('No races yet')
        : (last == null || fmtDate(first) == fmtDate(last)
            ? fmtDate(first)
            : '${fmtDate(first)} – ${fmtDate(last)}');
    final lines = <String>[
      [dates, if (t.location != null && t.location!.isNotEmpty) t.location!].join(' · '),
      if (t.races.isNotEmpty) t.races.map((r) => r.title).join(' · '),
      if (t.status == 'open' && t.closes != null) tr('Registration closes {0}', [fmtDateTime(t.closes!)]),
      tr('{0} registered', [count]),
    ];
    final chip = switch (t.status) {
      'draft' => tr('Draft'),
      'closed' => tr('Closed'),
      'completed' => tr('Completed'),
      _ => t.registrationOpenNow ? null : tr('Not open'),
    };
    return Card(
      child: ListTile(
        // Same icon as a competition when the trip has only competitions.
        leading: CircleAvatar(
          backgroundColor: scheme.tertiaryContainer,
          child: Icon(t.races.isNotEmpty && t.races.every((r) => r.type == 'competition')
              ? Icons.emoji_events
              : Icons.luggage),
        ),
        title: Text(t.title),
        subtitle: Text(lines.join('\n')),
        isThreeLine: true,
        trailing: chip == null ? const Icon(Icons.chevron_right) : Chip(label: Text(chip)),
        onTap: onTap,
      ),
    );
  }
}
