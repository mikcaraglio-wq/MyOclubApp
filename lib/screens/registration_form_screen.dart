import 'package:flutter/material.dart';

import '../data/activity_models.dart';
import '../data/activity_repository.dart';
import '../data/models.dart';
import '../data/travel_models.dart';
import '../l10n/l10n.dart';
import '../ui/helpers.dart';
import '../ui/travel_questions.dart';

/// Registers one athlete for one activity (or edits the registration):
/// taking part or just coming along (in an event: taking part, yes or no),
/// category, SI card, travel and accommodation (if asked), the two notes and the activity's own questions.
class RegistrationFormScreen extends StatefulWidget {
  final Activity activity;
  final Athlete athlete;
  final List<Question> questions;
  final Registration? existing;

  /// Used in the label of the Direttivo-only note.
  final String clubName;

  const RegistrationFormScreen({
    super.key,
    required this.clubName,
    required this.activity,
    required this.athlete,
    required this.questions,
    this.existing,
  });

  @override
  State<RegistrationFormScreen> createState() => _RegistrationFormScreenState();
}

class _RegistrationFormScreenState extends State<RegistrationFormScreen> {
  final _form = GlobalKey<FormState>();
  late final TextEditingController _category;
  late final TextEditingController _siCard;
  late final TextEditingController _notes;
  late final TextEditingController _adminNote;
  final Map<String, TextEditingController> _textControllers = {};
  late final Map<String, dynamic> _answers;
  late final TravelForm _travel;
  bool _busy = false;

  /// Registers without taking part: no category and no SI card.
  late bool _comingAlong;

  /// Events only: the answer to "Taking part?".
  late bool _yes;

  bool get _hasCategory =>
      !_comingAlong && widget.activity.hasCategoryFor(widget.athlete);

  /// Null when the activity has no category list (any text is accepted).
  Future<List<CategoryOption>>? _options;

  @override
  void initState() {
    super.initState();
    final r = widget.existing;
    final a = widget.athlete;
    final active = r != null && r.status == 'registered';
    _comingAlong = !widget.activity.isEvent && (active ? r.comingAlong : !a.participates);
    _yes = r == null || active;
    // Loaded also for someone coming along, who may still switch.
    if (widget.activity.hasCategoryFor(a) && widget.activity.categories.isNotEmpty) {
      _options = _loadOptions(active ? r.category : null);
    }
    _category = TextEditingController(
        text: _options != null ? '' : (active ? r.category : null) ?? a.category ?? '');
    _siCard = TextEditingController(text: (active ? r.siCard : null) ?? a.siCard ?? '');
    _notes = TextEditingController(text: active ? (r.notes ?? '') : '');
    _adminNote = TextEditingController(text: active ? (r.adminNote ?? '') : '');

    _travel = TravelForm(
      asksTravel: widget.activity.askTravel,
      asksAccommodation: widget.activity.askAccommodation,
      isParent: !a.isChild,
      asksPlace: hasDeparture(widget.activity.type),
      address: a.address,
      previous: active ? r.travel : null,
    );

    // Previous answers if any, otherwise the question's default.
    _answers = {
      for (final q in widget.questions)
        q.id: (r != null && r.answers.containsKey(q.id)) ? r.answers[q.id] : q.defaultValue,
    };
    for (final q in widget.questions) {
      if (q.type == 'text' || q.type == 'number') {
        final v = _answers[q.id];
        _textControllers[q.id] = TextEditingController(text: v == null ? '' : v.toString());
      }
    }
  }

  /// Keeps the current choice if it is still allowed, otherwise proposes the
  /// category for the athlete's age.
  Future<List<CategoryOption>> _loadOptions(String? current) async {
    final options = await ActivityRepo.instance
        .allowedCategories(widget.activity.id!, widget.athlete.id);
    var choice = '';
    for (final o in options) {
      if (o.code == current) {
        choice = o.code;
        break;
      }
      if (o.isDefault) choice = o.code;
    }
    if (mounted) setState(() => _category.text = choice);
    return options;
  }

  Widget _categoryField() {
    if (_options == null) {
      return TextFormField(
        controller: _category,
        decoration: InputDecoration(labelText: tr('Category *'), hintText: tr('e.g. {0}', ['M14'])),
        textCapitalization: TextCapitalization.characters,
        onChanged: (_) => setState(() {}),
        validator: (v) => (v == null || v.trim().isEmpty) ? tr('Required') : null,
      );
    }
    return FutureBuilder<List<CategoryOption>>(
      future: _options,
      builder: (context, snap) {
        if (snap.hasError) return Text(errorText(snap.error!));
        if (!snap.hasData) return const LinearProgressIndicator();
        final ath = widget.athlete;
        final incomplete = ath.sex == null || ath.birthYear == null;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (incomplete)
              Text(
                tr('Sex or birth year is missing in the profile of {0}, '
                'so the age categories are not available. Ask your club admin to add it.', [ath.firstName]),
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              )
            else if (snap.data!.isEmpty)
              Text(tr('This activity has no category for {0}.', [ath.firstName])),
            if (snap.data!.isNotEmpty)
              DropdownButtonFormField<String>(
                initialValue: _category.text.isEmpty ? null : _category.text,
                decoration: InputDecoration(labelText: tr('Category *')),
                items: [
                  for (final o in snap.data!)
                    DropdownMenuItem(
                        value: o.code,
                        child: Text(o.isDefault
                            ? tr('{0} (age category)', [categoryLabel(o.code)])
                            : categoryLabel(o.code))),
                ],
                onChanged: (v) => setState(() => _category.text = v ?? ''),
                validator: (v) => v == null ? tr('Required') : null,
              ),
          ],
        );
      },
    );
  }

  @override
  void dispose() {
    _category.dispose();
    _siCard.dispose();
    _notes.dispose();
    _adminNote.dispose();
    for (final c in _textControllers.values) {
      c.dispose();
    }
    super.dispose();
  }

  String? _opt(TextEditingController c) => c.text.trim().isEmpty ? null : c.text.trim();

  Future<void> _decline() async {
    setState(() => _busy = true);
    try {
      await ActivityRepo.instance.declineEvent(widget.activity.id!, widget.athlete.id);
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (mounted) showError(context, e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _submit() async {
    if (!_yes) return _decline();
    if (!_form.currentState!.validate()) return;
    if (_hasCategory && _opt(_category) == null) {
      showInfo(context, tr('Choose a category first.'));
      return;
    }

    if (!_travel.isComplete) {
      showInfo(context, carSeatsMissing);
      return;
    }

    // Required questions that are visible must have an answer.
    for (final q in widget.questions) {
      if (!q.isRequired || !q.isVisible(_answers)) continue;
      final v = _answers[q.id];
      final empty = v == null || (v is String && v.trim().isEmpty) || (v is List && v.isEmpty);
      if (empty) {
        showInfo(context, tr('Please answer: {0}', [q.label]));
        return;
      }
    }

    // Send only the answers of visible questions.
    final answers = <String, dynamic>{
      for (final q in widget.questions)
        if (q.isVisible(_answers)) q.id: _answers[q.id],
    };

    setState(() => _busy = true);
    try {
      await ActivityRepo.instance.register(
        activityId: widget.activity.id!,
        athleteId: widget.athlete.id,
        category: _hasCategory ? _opt(_category)?.toUpperCase() : null,
        comingAlong: _comingAlong,
        siCard: _comingAlong || widget.activity.isEvent ? null : _opt(_siCard),
        notes: _opt(_notes),
        adminNote: _opt(_adminNote),
        answers: answers,
        travel: _travel.answers,
      );
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (mounted) showError(context, e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Widget _questionField(Question q) {
    final label = q.isRequired ? '${q.label} *' : q.label;
    switch (q.type) {
      case 'yes_no':
        return Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label),
              const SizedBox(height: 4),
              SegmentedButton<bool>(
                segments: [
                  ButtonSegment(value: true, label: Text(tr('Yes'))),
                  ButtonSegment(value: false, label: Text(tr('No'))),
                ],
                selected: _answers[q.id] is bool ? {_answers[q.id] as bool} : <bool>{},
                emptySelectionAllowed: true,
                onSelectionChanged: (s) =>
                    setState(() => _answers[q.id] = s.isEmpty ? null : s.first),
              ),
            ],
          ),
        );
      case 'single':
        final current = _answers[q.id];
        return Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: DropdownButtonFormField<String>(
            initialValue: q.options.contains(current) ? current as String : null,
            decoration: InputDecoration(labelText: label),
            items: [
              for (final o in q.options) DropdownMenuItem(value: o, child: Text(o)),
            ],
            onChanged: (v) => setState(() => _answers[q.id] = v),
          ),
        );
      case 'multi':
        final selected = ((_answers[q.id] as List?) ?? const []).map((e) => e.toString()).toSet();
        return Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label),
              Wrap(
                spacing: 8,
                children: [
                  for (final o in q.options)
                    FilterChip(
                      label: Text(o),
                      selected: selected.contains(o),
                      onSelected: (on) => setState(() {
                        final next = {...selected};
                        on ? next.add(o) : next.remove(o);
                        _answers[q.id] = q.options.where(next.contains).toList();
                      }),
                    ),
                ],
              ),
            ],
          ),
        );
      case 'number':
        return TextFormField(
          controller: _textControllers[q.id],
          decoration: InputDecoration(labelText: label),
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          onChanged: (v) => _answers[q.id] = num.tryParse(v.replaceAll(',', '.')),
        );
      default: // text
        return TextFormField(
          controller: _textControllers[q.id],
          decoration: InputDecoration(labelText: label),
          maxLines: null,
          onChanged: (v) => _answers[q.id] = v,
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    final a = widget.activity;
    final registered = widget.existing?.status == 'registered';
    final visible = widget.questions.where((q) => q.isVisible(_answers)).toList();

    return Scaffold(
      appBar: AppBar(title: Text(widget.athlete.fullName)),
      body: Form(
        key: _form,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Text(a.title, style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 8),
            if (a.isEvent) ...[
              Text(tr('Taking part?')),
              const SizedBox(height: 4),
              SegmentedButton<bool>(
                segments: [
                  ButtonSegment(value: true, label: Text(tr('Yes'))),
                  ButtonSegment(value: false, label: Text(tr('No'))),
                ],
                selected: {_yes},
                onSelectionChanged: (s) => setState(() => _yes = s.first),
              ),
            ] else
              SegmentedButton<bool>(
                segments: [
                  ButtonSegment(value: false, label: Text(tr('Taking part'))),
                  ButtonSegment(value: true, label: Text(comingAlongLabel)),
                ],
                selected: {_comingAlong},
                onSelectionChanged: (s) => setState(() => _comingAlong = s.first),
              ),
            const SizedBox(height: 8),
            // Nothing else to ask after a "no".
            if (_yes) ..._details(visible),
            if (!_yes && registered && !a.freeCancellationNow)
              Text(tr('The free cancellation deadline has passed. The costs the club '
                  'has already paid will be charged.')),
            const SizedBox(height: 24),
            FilledButton(
              onPressed: _busy ? null : _submit,
              child: Text(a.isEvent
                  ? tr('Save')
                  : registered
                      ? tr('Save changes')
                      : tr('Register')),
            ),
          ],
        ),
      ),
    );
  }

  List<Widget> _details(List<Question> visible) => [
        if (_hasCategory) _categoryField(),
        if (!_comingAlong && !widget.activity.isEvent)
          TextFormField(
            controller: _siCard,
            decoration: InputDecoration(labelText: tr('SI card')),
            keyboardType: TextInputType.number,
          ),
        TravelQuestions(form: _travel, onChanged: () => setState(() {})),
        for (final q in visible) _questionField(q),
        TextFormField(
          controller: _notes,
          decoration: InputDecoration(
            labelText: tr('Note'),
            helperText: tr("Visible to everyone under \"Who's coming\""),
          ),
          maxLines: null,
        ),
        TextFormField(
          controller: _adminNote,
          decoration: InputDecoration(
            labelText: tr('Note for the {0} Direttivo only', [widget.clubName]),
            helperText: tr('Only the club admins can read it'),
          ),
          maxLines: null,
        ),
      ];
}
