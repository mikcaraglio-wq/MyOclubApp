import 'package:flutter/material.dart';

import '../data/activity_models.dart';
import '../data/activity_repository.dart';
import '../data/models.dart';
import '../ui/dates.dart';
import '../ui/helpers.dart';
import 'activity_detail_screen.dart';
import 'activity_editor_screen.dart';
import 'fiso_import_screen.dart';

/// Upcoming (and last month's) activities of the club.
class ActivitiesScreen extends StatefulWidget {
  final Membership membership;
  const ActivitiesScreen({super.key, required this.membership});

  @override
  State<ActivitiesScreen> createState() => _ActivitiesScreenState();
}

class _ActivitiesScreenState extends State<ActivitiesScreen> {
  final _repo = ActivityRepo.instance;
  late Future<(List<Activity>, Map<String, int>)> _data;

  String get _clubId => widget.membership.clubId;

  @override
  void initState() {
    super.initState();
    _data = _load();
  }

  Future<(List<Activity>, Map<String, int>)> _load() async {
    final list = await _repo.activities(_clubId);
    final counts = await _repo.counts(_clubId);
    return (list, counts);
  }

  Future<void> _reload() async {
    final f = _load();
    setState(() => _data = f);
    await f;
  }

  Future<void> _open(Activity a) async {
    await Navigator.of(context).push(MaterialPageRoute(
      builder: (_) =>
          ActivityDetailScreen(membership: widget.membership, activityId: a.id!),
    ));
    _reload();
  }

  Future<void> _create() async {
    final saved = await Navigator.of(context).push<bool>(MaterialPageRoute(
      builder: (_) => ActivityEditorScreen(clubId: _clubId),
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
              label: const Text('New activity'),
              onPressed: _create,
            )
          : null,
      body: FutureBuilder<(List<Activity>, Map<String, int>)>(
        future: _data,
        builder: (context, snap) {
          if (snap.hasError) return Center(child: Text(errorText(snap.error!)));
          if (!snap.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          final (list, counts) = snap.data!;
          final today = DateTime.now();
          final upcoming = list
              .where((a) => !(a.endsAt ?? a.startsAt)
                  .isBefore(DateTime(today.year, today.month, today.day)))
              .toList();
          final past = list.where((a) => !upcoming.contains(a)).toList().reversed;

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
                      label: const Text('Import FISO calendar'),
                      onPressed: _import,
                    ),
                  ),
                if (upcoming.isEmpty)
                  const Padding(
                    padding: EdgeInsets.all(16),
                    child: Text('No upcoming activities.'),
                  ),
                for (final a in upcoming)
                  _ActivityCard(activity: a, count: counts[a.id] ?? 0, onTap: () => _open(a)),
                if (past.isNotEmpty) ...[
                  const SizedBox(height: 16),
                  Text('Recent', style: Theme.of(context).textTheme.titleSmall),
                  for (final a in past)
                    _ActivityCard(
                        activity: a, count: counts[a.id] ?? 0, onTap: () => _open(a)),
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
        'Registration closes ${fmtDateTime(a.regCloses!)}',
      a.capacity != null ? '$count / ${a.capacity} registered' : '$count registered',
    ];
    final chip = switch (a.status) {
      'draft' => 'Draft',
      'closed' => 'Closed',
      'completed' => 'Completed',
      _ => a.registrationOpenNow ? null : 'Not open',
    };

    return Card(
      child: ListTile(
        leading: CircleAvatar(
          backgroundColor: scheme.primaryContainer,
          child: Icon(switch (a.type) {
            'competition' => Icons.emoji_events,
            'training' => Icons.directions_run,
            'camp' => Icons.cabin,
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
