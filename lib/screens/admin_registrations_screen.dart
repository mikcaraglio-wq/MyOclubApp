import 'package:flutter/material.dart';

import '../data/activity_models.dart';
import '../data/activity_repository.dart';
import '../data/reports.dart';
import '../data/repository.dart';
import '../data/travel_models.dart';
import '../l10n/l10n.dart';
import '../ui/dates.dart';
import '../ui/helpers.dart';
import '../ui/report_export.dart';

/// Admin: everyone registered for an activity, with answers and a summary.
class AdminRegistrationsScreen extends StatefulWidget {
  final Activity activity;
  final List<Question> questions;
  const AdminRegistrationsScreen(
      {super.key, required this.activity, required this.questions});

  @override
  State<AdminRegistrationsScreen> createState() => _AdminRegistrationsScreenState();
}

class _AdminRegistrationsScreenState extends State<AdminRegistrationsScreen> {
  late Future<List<Registration>> _data;
  bool _showCancelled = false;

  @override
  void initState() {
    super.initState();
    _data = ActivityRepo.instance.allRegistrations(widget.activity.id!);
  }

  Future<void> _reload() async {
    final f = ActivityRepo.instance.allRegistrations(widget.activity.id!);
    setState(() { _data = f; });
    await f;
  }

  /// Counts per answer for questions marked "count in summary".
  Map<Question, Map<String, int>> _tally(List<Registration> active) {
    final out = <Question, Map<String, int>>{};
    for (final q in widget.questions.where((q) => q.isPoll)) {
      final counts = <String, int>{};
      for (final r in active) {
        if (!r.answers.containsKey(q.id)) continue;
        final v = r.answers[q.id];
        if (q.type == 'number') {
          counts[tr('Total')] = (counts[tr('Total')] ?? 0) + ((v as num?)?.round() ?? 0);
          continue;
        }
        final keys = v is List ? v.map((e) => e.toString()) : [answerText(q, v)];
        for (final k in keys) {
          counts[k] = (counts[k] ?? 0) + 1;
        }
      }
      out[q] = counts;
    }
    return out;
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AppBar(
        title: Text(tr('Registrations · {0}', [widget.activity.title])),
        actions: [
          // Fresh data at the moment of the export, with card numbers.
          ReportMenuButton(
            tooltip: tr('Export the registrations'),
            makeReport: () async => activityReport(
              widget.activity,
              widget.questions,
              await ActivityRepo.instance.allRegistrations(widget.activity.id!),
              await Repo.instance.clubPeopleById(widget.activity.clubId),
            ),
          ),
        ],
      ),
      body: FutureBuilder<List<Registration>>(
        future: _data,
        builder: (context, snap) {
          if (snap.hasError) return Center(child: Text(errorText(snap.error!)));
          if (!snap.hasData) return const Center(child: CircularProgressIndicator());

          final all = snap.data!;
          final active = all.where((r) => r.isActive).toList();
          final cancelled = all.where((r) => !r.isActive).toList();
          final lateCount = cancelled.where((r) => r.status == 'cancelled_late').length;
          final byCategory = <String, int>{};
          final along = active.where((r) => r.comingAlong).length;
          for (final r in active.where((r) => !r.comingAlong)) {
            final c = r.category == null ? tr('No category') : categoryLabel(r.category!);
            byCategory[c] = (byCategory[c] ?? 0) + 1;
          }
          final travel = travelTotals(active.map((r) => r.travel));
          final tally = _tally(active);
          final shown = _showCancelled ? all : active;

          return RefreshIndicator(
            onRefresh: _reload,
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Text(tr('Summary'), style: text.titleMedium),
                const SizedBox(height: 4),
                if (widget.activity.isEvent)
                  Text([
                    tr('{0} taking part', [active.length]),
                    tr('{0} not taking part', [cancelled.length]),
                    if (lateCount > 0) tr('{0} cancelled late', [lateCount]),
                  ].join(' · '))
                else
                  Text([
                    tr('{0} registered', [active.length - along]),
                    if (along > 0) tr('{0} just coming along', [along]),
                    tr('{0} cancelled in time', [cancelled.length - lateCount]),
                    tr('{0} cancelled late', [lateCount]),
                  ].join(' · ')),
                if (byCategory.isNotEmpty && !widget.activity.isEvent)
                  Text(byCategory.entries.map((e) => '${e.key}: ${e.value}').join(' · ')),
                if (travel.isNotEmpty) Text(travel),
                for (final e in tally.entries) ...[
                  const SizedBox(height: 8),
                  Text(e.key.label, style: const TextStyle(fontWeight: FontWeight.w600)),
                  Text(e.value.isEmpty
                      ? tr('No answers')
                      : e.value.entries.map((c) => '${c.key}: ${c.value}').join(' · ')),
                ],
                const Divider(height: 32),
                Row(children: [
                  Expanded(child: Text(widget.activity.isEvent ? tr('People') : tr('Athletes'), style: text.titleMedium)),
                  FilterChip(
                    label: Text(widget.activity.isEvent
                        ? tr('Show not taking part ({0})', [cancelled.length])
                        : tr('Show cancelled ({0})', [cancelled.length])),
                    selected: _showCancelled,
                    onSelected: (v) => setState(() => _showCancelled = v),
                  ),
                ]),
                for (final r in shown)
                  _RegistrationCard(
                      activity: widget.activity,
                      registration: r,
                      questions: widget.questions),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _RegistrationCard extends StatelessWidget {
  final Activity activity;
  final Registration registration;
  final List<Question> questions;
  const _RegistrationCard(
      {required this.activity, required this.registration, required this.questions});

  @override
  Widget build(BuildContext context) {
    final r = registration;
    final lines = <String>[
      [
        if (r.comingAlong) comingAlongLabel,
        if (r.category != null) categoryLabel(r.category!),
        if (r.siCard != null) 'SI ${r.siCard}',
      ].join(' · '),
      r.travel.describe(),
      for (final q in questions)
        if (r.answers.containsKey(q.id)) '${q.label}: ${answerText(q, r.answers[q.id])}',
      if (r.notes != null && r.notes!.isNotEmpty) tr('Note: {0}', [r.notes]),
      if (r.adminNote != null && r.adminNote!.isNotEmpty) tr('Direttivo note: {0}', [r.adminNote]),
      if (!r.isActive)
        r.cancelledAt == null
            ? activity.statusLabel(r.status)
            : tr('{0} on {1}', [activity.statusLabel(r.status), fmtDateTime(r.cancelledAt!)]),
    ].where((l) => l.isNotEmpty).toList();

    return Card(
      child: ListTile(
        title: Text(r.athleteName ?? '?',
            style: TextStyle(
                decoration: r.isActive ? null : TextDecoration.lineThrough)),
        subtitle: Text(lines.join('\n')),
        isThreeLine: lines.length > 1,
      ),
    );
  }
}
