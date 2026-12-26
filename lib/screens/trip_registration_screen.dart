import 'package:flutter/material.dart';

import '../data/activity_models.dart';
import '../data/activity_repository.dart';
import '../data/models.dart';
import '../data/trip_models.dart';
import '../ui/dates.dart';
import '../ui/helpers.dart';

/// Registers one person for a trip, or changes the registration: travel and
/// accommodation with the club, the races they run (club athletes choose a
/// category for each), the notes. Someone who doesn't run registers with no races.
class TripRegistrationScreen extends StatefulWidget {
  final Trip trip;
  final Athlete athlete;
  final TripRegistration? existing;

  /// race id → registration of this person, if any
  final Map<String, Registration> raceRegistrations;

  /// Used in the label of the Direttivo-only note.
  final String clubName;

  const TripRegistrationScreen({
    super.key,
    required this.trip,
    required this.athlete,
    required this.clubName,
    this.existing,
    this.raceRegistrations = const {},
  });

  @override
  State<TripRegistrationScreen> createState() => _TripRegistrationScreenState();
}

class _RaceState {
  bool runs;
  final TextEditingController category;

  /// Null when the race has no category list (any text is accepted).
  Future<List<CategoryOption>>? options;
  _RaceState(this.runs, String category) : category = TextEditingController(text: category);
}

class _TripRegistrationScreenState extends State<TripRegistrationScreen> {
  final _form = GlobalKey<FormState>();
  bool? _travels;
  bool? _accommodation;
  bool? _drives;
  late final TextEditingController _siCard;
  late final TextEditingController _notes;
  late final TextEditingController _adminNote;
  final Map<String, _RaceState> _races = {};
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    final active = e != null && e.isActive;
    final a = widget.athlete;
    _travels = active ? e.travelsWithClub : null;
    _accommodation = active ? e.accommodationWithClub : null;
    _drives = active ? e.drivesCar : null;
    _notes = TextEditingController(text: active ? (e.notes ?? '') : '');
    _adminNote = TextEditingController(text: active ? (e.adminNote ?? '') : '');

    String? si;
    for (final race in widget.trip.races) {
      final r = widget.raceRegistrations[race.id];
      final runs = active ? (r != null && r.isActive) : a.participates;
      if (r != null && r.isActive) si ??= r.siCard;
      final state = _RaceState(runs, race.categories.isEmpty ? (r?.category ?? a.category ?? '') : '');
      if (race.hasCategoryFor(a) && race.categories.isNotEmpty) {
        state.options = _loadOptions(race, state, r != null && r.isActive ? r.category : null);
      }
      _races[race.id!] = state;
    }
    _siCard = TextEditingController(text: si ?? a.siCard ?? '');
  }

  /// Keeps the current choice if it is still allowed, otherwise proposes the
  /// age category.
  Future<List<CategoryOption>> _loadOptions(
      Activity race, _RaceState state, String? current) async {
    final options =
        await ActivityRepo.instance.allowedCategories(race.id!, widget.athlete.id);
    var choice = '';
    for (final o in options) {
      if (o.code == current) {
        choice = o.code;
        break;
      }
      if (o.isDefault) choice = o.code;
    }
    if (mounted) setState(() => state.category.text = choice);
    return options;
  }

  @override
  void dispose() {
    _siCard.dispose();
    _notes.dispose();
    _adminNote.dispose();
    for (final r in _races.values) {
      r.category.dispose();
    }
    super.dispose();
  }

  String? _opt(TextEditingController c) => c.text.trim().isEmpty ? null : c.text.trim();

  Future<void> _submit() async {
    if (!_form.currentState!.validate()) return;
    if (_travels == null || _accommodation == null || _drives == null) {
      showInfo(context, 'Answer the questions about travel, accommodation and car.');
      return;
    }
    final choices = <RaceChoice>[];
    for (final race in widget.trip.races) {
      final s = _races[race.id]!;
      if (!s.runs) continue;
      if (!race.hasCategoryFor(widget.athlete)) {
        choices.add(RaceChoice(race.id!, null));
        continue;
      }
      final cat = _opt(s.category)?.toUpperCase();
      if (cat == null) {
        showInfo(context, 'Choose a category for ${race.title}.');
        return;
      }
      choices.add(RaceChoice(race.id!, cat));
    }

    setState(() => _busy = true);
    try {
      await ActivityRepo.instance.registerTrip(
        tripId: widget.trip.id!,
        athleteId: widget.athlete.id,
        travelsWithClub: _travels!,
        accommodationWithClub: _accommodation!,
        drivesCar: _drives!,
        races: choices,
        siCard: _opt(_siCard),
        notes: _opt(_notes),
        adminNote: _opt(_adminNote),
      );
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (mounted) showError(context, e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Widget _yesNo(String label, bool? value, void Function(bool) set) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('$label *'),
          const SizedBox(height: 4),
          SegmentedButton<bool>(
            segments: const [
              ButtonSegment(value: true, label: Text('Yes')),
              ButtonSegment(value: false, label: Text('No')),
            ],
            selected: value == null ? <bool>{} : {value},
            emptySelectionAllowed: true,
            onSelectionChanged: (s) {
              if (s.isNotEmpty) setState(() => set(s.first));
            },
          ),
        ]),
      );

  Widget _categoryField(Activity race, _RaceState s) {
    if (s.options == null) {
      return TextFormField(
        controller: s.category,
        decoration: const InputDecoration(labelText: 'Category *', hintText: 'e.g. M14'),
        textCapitalization: TextCapitalization.characters,
      );
    }
    return FutureBuilder<List<CategoryOption>>(
      future: s.options,
      builder: (context, snap) {
        if (snap.hasError) return Text(errorText(snap.error!));
        if (!snap.hasData) return const LinearProgressIndicator();
        final ath = widget.athlete;
        if (snap.data!.isEmpty) {
          return Text(ath.sex == null || ath.birthYear == null
              ? 'Sex or birth year is missing in the profile of ${ath.firstName}: '
                  'ask your club admin to add it.'
              : 'This race has no category for ${ath.firstName}.');
        }
        return DropdownButtonFormField<String>(
          initialValue: s.category.text.isEmpty ? null : s.category.text,
          decoration: const InputDecoration(labelText: 'Category *'),
          items: [
            for (final o in snap.data!)
              DropdownMenuItem(
                  value: o.code,
                  child: Text(o.isDefault
                      ? '${categoryLabel(o.code)} (age category)'
                      : categoryLabel(o.code))),
          ],
          onChanged: (v) => setState(() => s.category.text = v ?? ''),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = widget.trip;
    final text = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AppBar(title: Text(widget.athlete.fullName)),
      body: Form(
        key: _form,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Text(t.title, style: text.titleMedium),
            _yesNo('Do you travel with the club?', _travels, (v) => _travels = v),
            _yesNo('Do you stay in the club accommodation?', _accommodation,
                (v) => _accommodation = v),
            _yesNo('Can your car drive athletes?', _drives, (v) => _drives = v),
            const SizedBox(height: 8),
            Text('Races', style: text.titleMedium),
            if (t.races.isEmpty) const Text('No races yet.'),
            for (final race in t.races) ...[
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(race.title),
                subtitle: Text(fmtDateTime(race.startsAt)),
                value: _races[race.id]!.runs,
                onChanged: (v) => setState(() => _races[race.id]!.runs = v),
              ),
              if (_races[race.id]!.runs && race.hasCategoryFor(widget.athlete))
                Padding(
                  padding: const EdgeInsets.only(left: 16, bottom: 8),
                  child: _categoryField(race, _races[race.id]!),
                ),
            ],
            if (_races.values.any((r) => r.runs))
              TextFormField(
                controller: _siCard,
                decoration: const InputDecoration(labelText: 'SI card'),
                keyboardType: TextInputType.number,
              ),
            TextFormField(
              controller: _notes,
              decoration: const InputDecoration(
                labelText: 'Note',
                helperText: "Visible to everyone under \"Who's coming\"",
              ),
              maxLines: null,
            ),
            TextFormField(
              controller: _adminNote,
              decoration: InputDecoration(
                labelText: 'Note for the ${widget.clubName} Direttivo only',
                helperText: 'Only the club admins can read it',
              ),
              maxLines: null,
            ),
            const SizedBox(height: 24),
            FilledButton(
              onPressed: _busy ? null : _submit,
              child: Text(widget.existing?.isActive == true ? 'Save changes' : 'Register'),
            ),
          ],
        ),
      ),
    );
  }
}
