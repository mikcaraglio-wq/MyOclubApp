import 'package:flutter/material.dart';

import '../data/activity_models.dart';
import '../data/activity_repository.dart';
import '../l10n/l10n.dart';
import '../ui/dates.dart';
import '../ui/helpers.dart';
import '../ui/travel_questions.dart';

/// Admin: create or edit an activity and its registration form.
class ActivityEditorScreen extends StatefulWidget {
  final String clubId;
  final Activity? activity;

  /// Set to create a race of this trip.
  final String? tripId;
  const ActivityEditorScreen(
      {super.key, required this.clubId, this.activity, this.tripId});

  @override
  State<ActivityEditorScreen> createState() => _ActivityEditorScreenState();
}

class _ActivityEditorScreenState extends State<ActivityEditorScreen> {
  final _form = GlobalKey<FormState>();
  final _repo = ActivityRepo.instance;

  late Activity _a;
  List<Question> _questions = [];
  final Set<String> _savedQuestionIds = {};
  final List<String> _removed = [];
  bool _loading = true;

  /// When this form was opened; no default date lies before it.
  late final DateTime _created;
  bool _busy = false;

  late final TextEditingController _title;
  late final TextEditingController _location;
  late final TextEditingController _description;
  late final TextEditingController _capacity;

  bool get _isNew => widget.activity?.id == null;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _created = DateTime(now.year, now.month, now.day, now.hour, now.minute);
    _a = widget.activity ??
        (Activity(
          clubId: widget.clubId,
          title: '',
          startsAt: DateTime(now.year, now.month, now.day + 14, 9),
          tripId: widget.tripId,
        )..setDefaultDates(_created));
    _title = TextEditingController(text: _a.title);
    _location = TextEditingController(text: _a.location ?? '');
    _description = TextEditingController(text: _a.description ?? '');
    _capacity = TextEditingController(text: _a.capacity?.toString() ?? '');
    _loadQuestions();
  }

  Future<void> _loadQuestions() async {
    if (_isNew) {
      setState(() => _loading = false);
      return;
    }
    try {
      final qs = await _repo.questions(_a.id!);
      setState(() {
        _questions = qs;
        _savedQuestionIds.addAll(qs.map((q) => q.id));
        _loading = false;
      });
    } catch (e) {
      if (mounted) showError(context, e);
    }
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    for (final q in _questions) {
      if (q.label.trim().isEmpty) {
        showInfo(context, tr('Every question needs a text.'));
        return;
      }
      if ((q.type == 'single' || q.type == 'multi') && q.options.length < 2) {
        showInfo(context, tr('"{0}" needs at least two options.', [q.label]));
        return;
      }
    }

    _a
      ..title = _title.text.trim()
      ..location = _location.text.trim().isEmpty ? null : _location.text.trim()
      ..description = _description.text.trim().isEmpty ? null : _description.text.trim()
      ..capacity = int.tryParse(_capacity.text.trim());
    if (isSimpleType(_a.type)) _a.clearSimpleTypeFields();

    if (_a.type != 'competition') {
      _a
        ..raceKind = null
        ..raceFormat = null
        ..raceLevel = null;
      if (_a.type != 'training') _a.categories = [];
    }

    setState(() => _busy = true);
    try {
      final saved = await _repo.saveActivity(_a);
      await _repo.saveQuestions(saved.id!, _questions, _removed);
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (mounted) showError(context, e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /// Returns false to the caller, which then closes the activity too.
  Future<void> _delete() async {
    final ok = await confirmDelete(context,
        title: tr('Delete {0}?', [_a.title]),
        message: tr('The activity is deleted with all its registrations and answers. '
            'This cannot be undone.'));
    if (!ok) return;
    setState(() => _busy = true);
    try {
      await _repo.deleteActivity(_a.id!);
      if (mounted) Navigator.pop(context, false);
    } catch (e) {
      if (mounted) showError(context, e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /// Kind and format of the race propose the FISO categories; the admin can
  /// then add or remove single ones.
  List<Widget> _categorySection(TextTheme text) {
    void setRace({String? kind, String? format}) => setState(() {
          _a
            ..raceKind = kind
            ..raceFormat = format
            ..categories = standardCategories(kind, format);
        });
    final codes = availableCategories(_a.raceFormat);

    return [
      const SizedBox(height: 16),
      Text(tr('Race categories'), style: text.titleMedium),
      DropdownButtonFormField<String?>(
        initialValue: _a.raceKind,
        decoration: InputDecoration(labelText: tr('Kind of race')),
        items: [
          DropdownMenuItem(value: null, child: Text(tr('Not set'))),
          for (final e in raceKinds.entries)
            DropdownMenuItem(value: e.key, child: Text(e.value)),
        ],
        onChanged: (v) => setRace(kind: v, format: _a.raceFormat),
      ),
      DropdownButtonFormField<String?>(
        initialValue: _a.raceFormat,
        decoration: InputDecoration(
            labelText: tr('Format'),
            helperText: tr('Choosing kind and format fills in the FISO categories')),
        items: [
          DropdownMenuItem(value: null, child: Text(tr('Not set'))),
          for (final e in raceFormats.entries)
            DropdownMenuItem(value: e.key, child: Text(e.value)),
        ],
        onChanged: (v) => setRace(kind: _a.raceKind, format: v),
      ),
      DropdownButtonFormField<int?>(
        initialValue: _a.raceLevel,
        decoration: InputDecoration(
            labelText: tr('FISO level'),
            helperText: tr('Decides the default entry fee in the budget')),
        items: [
          DropdownMenuItem(value: null, child: Text(tr('Not set'))),
          const DropdownMenuItem(value: 4, child: Text('4° livello')),
          const DropdownMenuItem(value: 3, child: Text('3° livello')),
          const DropdownMenuItem(value: 2, child: Text('2° livello')),
          const DropdownMenuItem(value: 1, child: Text('1° livello')),
        ],
        onChanged: (v) => setState(() => _a.raceLevel = v),
      ),
      ExpansionTile(
        tilePadding: EdgeInsets.zero,
        title: Text(_a.categories.isEmpty
            ? tr('No category list: members type any category')
            : tr('{0} categories', [_a.categories.length])),
        subtitle:
            _a.categories.isEmpty ? null : Text(_a.categories.map(categoryLabel).join(', ')),
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 4,
            children: [
              for (final c in codes)
                FilterChip(
                  label: Text(categoryLabel(c)),
                  selected: _a.categories.contains(c),
                  onSelected: (on) => setState(() {
                    final next = {..._a.categories};
                    on ? next.add(c) : next.remove(c);
                    _a.categories = codes.where(next.contains).toList();
                  }),
                ),
            ],
          ),
        ],
      ),
    ];
  }

  /// A training offers one category set; single categories can be left out.
  List<Widget> _trainingCategorySection(TextTheme text) {
    final set = trainingCategorySetOf(_a.categories);
    final codes = set == null ? const <String>[] : trainingCategorySets[set]!;
    return [
      const SizedBox(height: 16),
      Text(tr('Categories'), style: text.titleMedium),
      DropdownButtonFormField<String?>(
        initialValue: set,
        isExpanded: true,
        decoration: InputDecoration(labelText: tr('Members choose among')),
        items: [
          DropdownMenuItem(value: null, child: Text(tr('No list: members type any category'))),
          for (final e in trainingCategorySets.entries)
            DropdownMenuItem(
                value: e.key,
                child: Text('${e.key}: ${e.value.map(categoryLabel).join(', ')}',
                    overflow: TextOverflow.ellipsis)),
        ],
        onChanged: (v) => setState(
            () => _a.categories = v == null ? [] : [...trainingCategorySets[v]!]),
      ),
      if (codes.isNotEmpty)
        Padding(
          padding: const EdgeInsets.only(top: 8),
          child: Wrap(
            spacing: 8,
            runSpacing: 4,
            children: [
              for (final c in codes)
                FilterChip(
                  label: Text(categoryLabel(c)),
                  selected: _a.categories.contains(c),
                  // At least one stays, so the set is still recognised.
                  onSelected: (on) {
                    final next = {..._a.categories};
                    on ? next.add(c) : next.remove(c);
                    if (next.isEmpty) return;
                    setState(() => _a.categories = codes.where(next.contains).toList());
                  },
                ),
            ],
          ),
        ),
    ];
  }

  Future<void> _removeQuestion(Question q) async {
    if (_savedQuestionIds.contains(q.id)) {
      final ok = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text(tr('Remove question?')),
          content: Text(tr('Answers already given to this question will be deleted '
              'when you save.')),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(tr('Keep'))),
            FilledButton(onPressed: () => Navigator.pop(ctx, true), child: Text(tr('Remove'))),
          ],
        ),
      );
      if (ok != true) return;
      _removed.add(q.id);
    }
    setState(() {
      _questions.remove(q);
      for (final other in _questions) {
        if (other.showIfQuestionId == q.id) {
          other.showIfQuestionId = null;
          other.showIfEquals = null;
        }
      }
    });
  }

  void _move(int index, int delta) {
    final to = index + delta;
    if (to < 0 || to >= _questions.length) return;
    setState(() {
      final q = _questions.removeAt(index);
      _questions.insert(to, q);
    });
  }

  /// A new activity takes the default dates of its type (see
  /// defaultDatesFor).
  void _setType(String type) {
    if (type == _a.type) return;
    if (_isNew) {
      _a.changeType(type, _created);
    } else {
      _a.type = type;
      if (isSimpleType(type)) _a.clearSimpleTypeFields();
      _a.useTypeCategories();
    }
  }

  /// In a draft, default dates follow the start. Later only a default end
  /// does (a training's 90 minutes).
  void _setStart(DateTime start) {
    if (_a.status == 'draft') {
      _a.moveStart(start, _created);
    } else {
      final end = defaultDatesFor(_a.type, _a.startsAt, _created).end;
      if (end != null && _a.endsAt == end) {
        _a.endsAt = defaultDatesFor(_a.type, start, _created).end;
      }
      _a.startsAt = start;
    }
  }

  Widget _dateTile(String label, DateTime? value, void Function(DateTime?) set,
      {bool mandatory = false}) {
    return ListTile(
      contentPadding: EdgeInsets.zero,
      title: Text(mandatory ? '$label *' : label),
      subtitle: Text(value == null ? tr('Not set') : fmtDateTime(value)),
      trailing: Row(mainAxisSize: MainAxisSize.min, children: [
        if (value != null && !mandatory)
          IconButton(
              tooltip: tr('Clear'),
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
    final simple = isSimpleType(_a.type);
    final inTrip = _a.tripId != null;
    return Scaffold(
      appBar: AppBar(
        title: Text(_isNew ? tr('New activity') : tr('Edit activity')),
        actions: [
          if (!_isNew)
            IconButton(
              tooltip: tr('Delete activity'),
              icon: const Icon(Icons.delete_outline),
              onPressed: _busy || _loading ? null : _delete,
            ),
          TextButton(onPressed: _busy || _loading ? null : _save, child: Text(tr('Save'))),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : Form(
              key: _form,
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 48),
                children: [
                  Text(tr('Details'), style: text.titleMedium),
                  TextFormField(
                    controller: _title,
                    decoration: InputDecoration(labelText: tr('Title *')),
                    validator: (v) => (v == null || v.trim().isEmpty) ? tr('Required') : null,
                  ),
                  if (inTrip)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      child: Text(tr('This race is part of a trip: status, registration dates '
                          'and the registration form are the trip\'s.')),
                    ),
                  if (!inTrip)
                  DropdownButtonFormField<String>(
                    initialValue: _a.type,
                    decoration: InputDecoration(labelText: tr('Type')),
                    items: [
                      for (final e in activityTypes.entries)
                        DropdownMenuItem(value: e.key, child: Text(e.value)),
                    ],
                    onChanged: (v) => setState(() => _setType(v ?? _a.type)),
                  ),
                  TextFormField(
                    controller: _location,
                    decoration: InputDecoration(labelText: tr('Location')),
                  ),
                  TextFormField(
                    controller: _description,
                    decoration: InputDecoration(labelText: tr('Description')),
                    maxLines: null,
                  ),
                  if (!inTrip)
                  DropdownButtonFormField<String>(
                    initialValue: _a.status,
                    decoration: InputDecoration(labelText: tr('Status')),
                    items: [
                      for (final e in activityStatuses.entries)
                        DropdownMenuItem(value: e.key, child: Text(e.value)),
                    ],
                    onChanged: (v) => setState(() => _a.status = v ?? _a.status),
                  ),
                  if (_a.type == 'competition') ..._categorySection(text),
                  if (_a.type == 'training') ..._trainingCategorySection(text),
                  const SizedBox(height: 16),
                  Text(tr('Dates'), style: text.titleMedium),
                  _dateTile(tr('Start'), _a.startsAt, (d) => _setStart(d ?? _a.startsAt),
                      mandatory: true),
                  _dateTile(tr('End'), _a.endsAt, (d) => _a.endsAt = d),
                  if (!simple && !inTrip)
                    _dateTile(tr('Registration opens'), _a.regOpens, (d) => _a.regOpens = d),
                  if (!inTrip)
                    _dateTile(tr('Registration closes'), _a.regCloses, _a.setRegCloses),
                  if (!inTrip && _a.regCloses != null)
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text(tr('Remind before registration closes')),
                      subtitle: Text(tr('The day before, to families that have not answered')),
                      value: _a.remindRegistration,
                      onChanged: (v) => setState(() => _a.remindRegistration = v),
                    ),
                  if (!simple && !inTrip)
                    _dateTile(tr('Free cancellation until'), _a.cancelDeadline,
                        (d) => _a.cancelDeadline = d),
                  if (simple)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Text(tr('Registration is open as soon as the training is '
                          'published, and can be cancelled for free until it closes. '
                          'For a more elaborate training, create a camp.')),
                    ),
                  if (!inTrip)
                  TextFormField(
                    controller: _capacity,
                    decoration: InputDecoration(
                        labelText: tr('Maximum participants'), hintText: tr('Empty = no limit'),
                        helperText:
                            _a.isEvent ? null : tr("People just coming along don't count")),
                    keyboardType: TextInputType.number,
                    validator: (v) => (v != null && v.trim().isNotEmpty &&
                            (int.tryParse(v.trim()) ?? 0) <= 0)
                        ? tr('Whole number above 0')
                        : null,
                  ),
                  if (!inTrip) ...[
                  const SizedBox(height: 24),
                  Row(children: [
                    Expanded(child: Text(tr('Registration form'), style: text.titleMedium)),
                    TextButton.icon(
                      icon: const Icon(Icons.add),
                      label: Text(tr('Add question')),
                      onPressed: () => setState(() => _questions.add(Question())),
                    ),
                  ]),
                  Text(_a.isEvent
                      ? tr('Taking part (yes or no) and notes are always asked.')
                      : tr('Category, SI card and notes are always asked.')),
                  TravelQuestionSwitches(
                    travel: _a.askTravel,
                    accommodation: _a.askAccommodation,
                    onTravel: (v) => setState(() => _a.askTravel = v),
                    onAccommodation: (v) => setState(() => _a.askAccommodation = v),
                  ),
                  for (var i = 0; i < _questions.length; i++)
                    _QuestionEditor(
                      key: ValueKey(_questions[i].id),
                      question: _questions[i],
                      earlier: _questions.sublist(0, i),
                      onChanged: () => setState(() {}),
                      onRemove: () => _removeQuestion(_questions[i]),
                      onUp: i > 0 ? () => _move(i, -1) : null,
                      onDown: i < _questions.length - 1 ? () => _move(i, 1) : null,
                    ),
                  ],
                ],
              ),
            ),
    );
  }
}

/// Editing card for one question.
class _QuestionEditor extends StatelessWidget {
  final Question question;
  final List<Question> earlier;
  final VoidCallback onChanged;
  final VoidCallback onRemove;
  final VoidCallback? onUp;
  final VoidCallback? onDown;

  const _QuestionEditor({
    super.key,
    required this.question,
    required this.earlier,
    required this.onChanged,
    required this.onRemove,
    this.onUp,
    this.onDown,
  });

  @override
  Widget build(BuildContext context) {
    final q = question;
    final hasOptions = q.type == 'single' || q.type == 'multi';
    // Conditions can depend on earlier yes/no or single-choice questions.
    final conditionSources =
        earlier.where((e) => e.type == 'yes_no' || e.type == 'single').toList();
    Question? source;
    for (final e in conditionSources) {
      if (e.id == q.showIfQuestionId) source = e;
    }

    return Card(
      margin: const EdgeInsets.symmetric(vertical: 8),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 8, 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(children: [
              Expanded(
                child: DropdownButton<String>(
                  value: q.type,
                  isExpanded: true,
                  items: [
                    for (final e in questionTypes.entries)
                      DropdownMenuItem(value: e.key, child: Text(e.value)),
                  ],
                  onChanged: (v) {
                    if (v == null || v == q.type) return;
                    q.type = v;
                    q.defaultValue = null;
                    onChanged();
                  },
                ),
              ),
              IconButton(icon: const Icon(Icons.arrow_upward), onPressed: onUp),
              IconButton(icon: const Icon(Icons.arrow_downward), onPressed: onDown),
              IconButton(icon: const Icon(Icons.delete_outline), onPressed: onRemove),
            ]),
            TextFormField(
              initialValue: q.label,
              decoration: InputDecoration(labelText: tr('Question')),
              onChanged: (v) {
                q.label = v;
                onChanged();
              },
            ),
            if (hasOptions)
              TextFormField(
                initialValue: q.options.join(', '),
                decoration: InputDecoration(
                    labelText: tr('Options'), hintText: tr('Separated by commas: A, B, C')),
                onChanged: (v) {
                  q.options = v
                      .split(',')
                      .map((s) => s.trim())
                      .where((s) => s.isNotEmpty)
                      .toList();
                  if (q.defaultValue is String && !q.options.contains(q.defaultValue)) {
                    q.defaultValue = null;
                  }
                  onChanged();
                },
              ),
            _DefaultField(question: q, onChanged: onChanged),
            Row(children: [
              Expanded(
                child: SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(tr('Required')),
                  value: q.isRequired,
                  onChanged: (v) {
                    q.isRequired = v;
                    onChanged();
                  },
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(tr('Count in summary')),
                  value: q.isPoll,
                  onChanged: (v) {
                    q.isPoll = v;
                    onChanged();
                  },
                ),
              ),
            ]),
            if (conditionSources.isNotEmpty)
              Row(children: [
                Text(tr('Show ')),
                Expanded(
                  child: DropdownButton<String?>(
                    value: source?.id,
                    isExpanded: true,
                    items: [
                      DropdownMenuItem<String?>(value: null, child: Text(tr('always'))),
                      for (final s in conditionSources)
                        DropdownMenuItem<String?>(
                          value: s.id,
                          child: Text(tr('only if "{0}" is', [s.label.isEmpty ? '…' : s.label]),
                              overflow: TextOverflow.ellipsis),
                        ),
                    ],
                    onChanged: (v) {
                      q.showIfQuestionId = v;
                      Question? src;
                      for (final s in conditionSources) {
                        if (s.id == v) src = s;
                      }
                      q.showIfEquals = src == null
                          ? null
                          : (src.type == 'yes_no'
                              ? true
                              : (src.options.isEmpty ? null : src.options.first));
                      onChanged();
                    },
                  ),
                ),
                if (source != null) ...[
                  const SizedBox(width: 8),
                  DropdownButton<Object?>(
                    value: source.type == 'yes_no'
                        ? q.showIfEquals
                        : (source.options.contains(q.showIfEquals) ? q.showIfEquals : null),
                    items: source.type == 'yes_no'
                        ? [
                            DropdownMenuItem<Object?>(value: true, child: Text(tr('Yes'))),
                            DropdownMenuItem<Object?>(value: false, child: Text(tr('No'))),
                          ]
                        : [
                            for (final o in source.options)
                              DropdownMenuItem<Object?>(value: o, child: Text(o)),
                          ],
                    onChanged: (v) {
                      q.showIfEquals = v;
                      onChanged();
                    },
                  ),
                ],
              ]),
          ],
        ),
      ),
    );
  }
}

/// Default answer, shaped by the question type.
class _DefaultField extends StatelessWidget {
  final Question question;
  final VoidCallback onChanged;
  const _DefaultField({required this.question, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    final q = question;
    switch (q.type) {
      case 'yes_no':
        return Row(children: [
          Text(tr('Default: ')),
          DropdownButton<Object?>(
            value: q.defaultValue is bool ? q.defaultValue : null,
            items: [
              DropdownMenuItem<Object?>(value: null, child: Text(tr('none'))),
              DropdownMenuItem<Object?>(value: true, child: Text(tr('Yes'))),
              DropdownMenuItem<Object?>(value: false, child: Text(tr('No'))),
            ],
            onChanged: (v) {
              q.defaultValue = v;
              onChanged();
            },
          ),
        ]);
      case 'single':
        return Row(children: [
          Text(tr('Default: ')),
          Expanded(
            child: DropdownButton<String?>(
              isExpanded: true,
              value: q.options.contains(q.defaultValue) ? q.defaultValue as String : null,
              items: [
                DropdownMenuItem<String?>(value: null, child: Text(tr('none'))),
                for (final o in q.options) DropdownMenuItem<String?>(value: o, child: Text(o)),
              ],
              onChanged: (v) {
                q.defaultValue = v;
                onChanged();
              },
            ),
          ),
        ]);
      case 'multi':
        return TextFormField(
          initialValue: q.defaultValue is List ? (q.defaultValue as List).join(', ') : '',
          decoration: InputDecoration(
              labelText: tr('Default (optional)'), hintText: tr('Options ticked by default, separated by commas')),
          onChanged: (v) {
            final list = v
                .split(',')
                .map((s) => s.trim())
                .where((s) => s.isNotEmpty && q.options.contains(s))
                .toList();
            q.defaultValue = list.isEmpty ? null : list;
          },
        );
      case 'number':
        return TextFormField(
          initialValue: q.defaultValue?.toString() ?? '',
          decoration: InputDecoration(labelText: tr('Default (optional)')),
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          onChanged: (v) => q.defaultValue = num.tryParse(v.trim().replaceAll(',', '.')),
        );
      default:
        return TextFormField(
          initialValue: q.defaultValue?.toString() ?? '',
          decoration: InputDecoration(labelText: tr('Default (optional)')),
          onChanged: (v) => q.defaultValue = v.trim().isEmpty ? null : v,
        );
    }
  }
}
