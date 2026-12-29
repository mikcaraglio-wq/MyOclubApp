import 'package:flutter/material.dart';

import '../data/activity_models.dart';
import '../data/activity_repository.dart';
import '../data/trip_models.dart';
import '../ui/dates.dart';
import '../ui/helpers.dart';
import '../ui/travel_questions.dart';
import 'activity_editor_screen.dart';

/// Admin: create or edit a trip and choose its races. Returns true when
/// saved, false when deleted.
///
/// Adding or removing a race is saved at once (a new trip is saved first);
/// the other fields are saved with Save.
class TripEditorScreen extends StatefulWidget {
  final String clubId;
  final Trip? trip;
  const TripEditorScreen({super.key, required this.clubId, this.trip});

  @override
  State<TripEditorScreen> createState() => _TripEditorScreenState();
}

class _TripEditorScreenState extends State<TripEditorScreen> {
  final _form = GlobalKey<FormState>();
  final _repo = ActivityRepo.instance;
  late Trip _t;
  late final TextEditingController _title;
  late final TextEditingController _location;
  late final TextEditingController _description;
  bool _busy = false;

  /// True once something was written, so the caller reloads even on Back.
  bool _changed = false;

  @override
  void initState() {
    super.initState();
    _t = widget.trip ?? Trip(clubId: widget.clubId);
    _title = TextEditingController(text: _t.title);
    _location = TextEditingController(text: _t.location ?? '');
    _description = TextEditingController(text: _t.description ?? '');
  }

  @override
  void dispose() {
    _title.dispose();
    _location.dispose();
    _description.dispose();
    super.dispose();
  }

  void _readFields() {
    _t
      ..title = _title.text.trim()
      ..location = _location.text.trim().isEmpty ? null : _location.text.trim()
      ..description = _description.text.trim().isEmpty ? null : _description.text.trim();
  }

  /// Saves the fields; returns false if the form is not valid or saving failed.
  Future<bool> _saveFields() async {
    if (!_form.currentState!.validate()) return false;
    _readFields();
    try {
      _t.id = await _repo.saveTrip(_t);
      _changed = true;
      return true;
    } catch (e) {
      if (mounted) showError(context, e);
      return false;
    }
  }

  Future<void> _reloadRaces() async {
    final fresh = await _repo.trip(_t.id!);
    if (mounted) setState(() => _t.races = fresh.races);
  }

  Future<void> _run(Future<void> Function() action) async {
    setState(() => _busy = true);
    try {
      await action();
    } catch (e) {
      if (mounted) showError(context, e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _addExisting() async {
    if (_t.id == null && !await _saveFields()) return;
    final races = await _repo.racesWithoutTrip(widget.clubId);
    if (!mounted) return;
    final chosen = await showDialog<List<String>>(
      context: context,
      builder: (_) => _RaceChooser(races: races),
    );
    if (chosen == null || chosen.isEmpty) return;
    await _run(() async {
      await _repo.setRacesTrip(chosen, _t.id);
      _changed = true;
      await _reloadRaces();
    });
  }

  Future<void> _newRace() async {
    if (_t.id == null && !await _saveFields()) return;
    if (!mounted) return;
    final saved = await Navigator.of(context).push<bool>(MaterialPageRoute(
      builder: (_) => ActivityEditorScreen(clubId: widget.clubId, tripId: _t.id),
    ));
    if (saved == true) {
      _changed = true;
      await _reloadRaces();
    }
  }

  Future<void> _editRace(Activity race) async {
    final saved = await Navigator.of(context).push<bool>(MaterialPageRoute(
      builder: (_) => ActivityEditorScreen(clubId: widget.clubId, activity: race),
    ));
    if (saved != null) {
      _changed = true;
      await _reloadRaces();
    }
  }

  Future<void> _removeRace(Activity race) => _run(() async {
        await _repo.setRacesTrip([race.id!], null);
        _changed = true;
        await _reloadRaces();
      });

  Future<void> _save() async {
    setState(() => _busy = true);
    final ok = await _saveFields();
    if (mounted) setState(() => _busy = false);
    if (ok && mounted) Navigator.pop(context, true);
  }

  Future<void> _delete() async {
    final ok = await confirmDelete(context,
        title: 'Delete trip?',
        message: 'The registrations for the trip are deleted. The races stay, '
            'as single competitions, with their registrations.');
    if (!ok) return;
    await _run(() async {
      await _repo.deleteTrip(_t.id!);
      if (mounted) Navigator.pop(context, false);
    });
  }

  Widget _dateTile(String label, String empty, DateTime? value, void Function(DateTime?) set) {
    return ListTile(
      contentPadding: EdgeInsets.zero,
      title: Text(label),
      subtitle: Text(value == null ? empty : fmtDateTime(value)),
      trailing: Row(mainAxisSize: MainAxisSize.min, children: [
        if (value != null)
          IconButton(
              tooltip: 'Back to the default',
              icon: const Icon(Icons.clear),
              onPressed: () => setState(() => set(null))),
        const Icon(Icons.edit_calendar),
      ]),
      onTap: () async {
        final d = await pickDateTime(context, value);
        if (d != null) setState(() => set(d));
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final auto = _t.automaticCloses;
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) Navigator.pop(context, _changed ? true : null);
      },
      child: Scaffold(
        appBar: AppBar(
          title: Text(widget.trip == null ? 'New trip' : 'Edit trip'),
          actions: [
            if (_t.id != null)
              IconButton(
                  tooltip: 'Delete trip',
                  icon: const Icon(Icons.delete_outline),
                  onPressed: _busy ? null : _delete),
            TextButton(onPressed: _busy ? null : _save, child: const Text('Save')),
          ],
        ),
        body: Form(
          key: _form,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 48),
            children: [
              const Text('A trip groups the races of one journey. People register once, '
                  'answer the questions below and choose the races they run.'),
              const SizedBox(height: 8),
              TextFormField(
                controller: _title,
                decoration: const InputDecoration(
                    labelText: 'Title *', hintText: 'e.g. Coppa Italia 1+2 – Abruzzo'),
                validator: (v) => (v == null || v.trim().isEmpty) ? 'Required' : null,
              ),
              TextFormField(
                controller: _location,
                decoration: const InputDecoration(labelText: 'Location'),
              ),
              TextFormField(
                controller: _description,
                decoration: const InputDecoration(
                    labelText: 'Description', hintText: 'Travel, accommodation, programme…'),
                maxLines: null,
              ),
              DropdownButtonFormField<String>(
                initialValue: _t.status,
                decoration: const InputDecoration(
                    labelText: 'Status', helperText: 'Also the status of its races'),
                items: [
                  for (final e in activityStatuses.entries)
                    DropdownMenuItem(value: e.key, child: Text(e.value)),
                ],
                onChanged: (v) => setState(() => _t.status = v ?? _t.status),
              ),
              const SizedBox(height: 16),
              Text('Registration', style: text.titleMedium),
              _dateTile('Registration opens', 'As soon as the trip is published', _t.regOpens,
                  (d) => _t.regOpens = d),
              _dateTile(
                  'Registration closes',
                  auto == null
                      ? 'Automatic: 9 days before the first race'
                      : 'Automatic: ${fmtDateTime(auto)} (from the first race)',
                  _t.regCloses,
                  (d) => _t.regCloses = d),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Remind before registration closes'),
                subtitle: const Text('The day before, to families that have not answered'),
                value: _t.remindRegistration,
                onChanged: (v) => setState(() => _t.remindRegistration = v),
              ),
              TravelQuestionSwitches(
                travel: _t.askTravel,
                accommodation: _t.askAccommodation,
                onTravel: (v) => setState(() => _t.askTravel = v),
                onAccommodation: (v) => setState(() => _t.askAccommodation = v),
              ),
              const SizedBox(height: 16),
              Row(children: [
                Expanded(child: Text('Races', style: text.titleMedium)),
                TextButton.icon(
                  icon: const Icon(Icons.playlist_add),
                  label: const Text('Add existing'),
                  onPressed: _busy ? null : _addExisting,
                ),
                TextButton.icon(
                  icon: const Icon(Icons.add),
                  label: const Text('New race'),
                  onPressed: _busy ? null : _newRace,
                ),
              ]),
              if (_t.races.isEmpty)
                const Text('No races yet. Add imported FISO races, or create a new one.'),
              for (final r in _t.races)
                Card(
                  child: ListTile(
                    title: Text(r.title),
                    subtitle: Text([
                      fmtDateTime(r.startsAt),
                      '${r.categories.length} categories',
                    ].join(' · ')),
                    onTap: _busy ? null : () => _editRace(r),
                    trailing: IconButton(
                      tooltip: 'Take out of the trip',
                      icon: const Icon(Icons.remove_circle_outline),
                      onPressed: _busy ? null : () => _removeRace(r),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _RaceChooser extends StatefulWidget {
  final List<Activity> races;
  const _RaceChooser({required this.races});

  @override
  State<_RaceChooser> createState() => _RaceChooserState();
}

class _RaceChooserState extends State<_RaceChooser> {
  final Set<String> _chosen = {};

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Add races'),
      content: SizedBox(
        width: 400,
        child: widget.races.isEmpty
            ? const Text('No upcoming competition outside a trip.')
            : ListView(shrinkWrap: true, children: [
                for (final r in widget.races)
                  CheckboxListTile(
                    dense: true,
                    value: _chosen.contains(r.id),
                    title: Text(r.title),
                    subtitle: Text(fmtDateTime(r.startsAt)),
                    onChanged: (v) => setState(() =>
                        v == true ? _chosen.add(r.id!) : _chosen.remove(r.id)),
                  ),
              ]),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
        FilledButton(
            onPressed: () => Navigator.pop(context, _chosen.toList()),
            child: const Text('Add')),
      ],
    );
  }
}
