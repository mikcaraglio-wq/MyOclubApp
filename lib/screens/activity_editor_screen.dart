import 'package:flutter/material.dart';

import '../data/activity_models.dart';
import '../data/activity_repository.dart';
import '../ui/dates.dart';
import '../ui/helpers.dart';

/// Admin: create or edit an activity and its registration form.
class ActivityEditorScreen extends StatefulWidget {
  final String clubId;
  final Activity? activity;
  const ActivityEditorScreen({super.key, required this.clubId, this.activity});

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
  late final TextEditingController _expectedCost;
  late final TextEditingController _lateFee;
  late final TextEditingController _fees;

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
        )..setDefaultDates(_created));
    _title = TextEditingController(text: _a.title);
    _location = TextEditingController(text: _a.location ?? '');
    _description = TextEditingController(text: _a.description ?? '');
    _capacity = TextEditingController(text: _a.capacity?.toString() ?? '');
    _expectedCost = TextEditingController(text: _money(_a.expectedCost));
    _lateFee = TextEditingController(text: _money(_a.lateFee));
    _fees = TextEditingController(
        text: _a.feeByCategory.entries.map((e) => '${e.key}=${_money(e.value)}').join(', '));
    _loadQuestions();
  }

  static String _money(double? v) => v == null ? '' : v.toStringAsFixed(2);

  static double? _parseMoney(String s) =>
      s.trim().isEmpty ? null : double.tryParse(s.trim().replaceAll(',', '.'));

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

  /// "M14=6, W14=6.50" → {"M14": 6.0, "W14": 6.5}
  Map<String, double>? _parseFees(String s) {
    final out = <String, double>{};
    for (final part in s.split(RegExp(r'[;\n]|,(?=\s*[A-Za-z])'))) {
      if (part.trim().isEmpty) continue;
      final kv = part.split('=');
      if (kv.length != 2) return null;
      final v = _parseMoney(kv[1]);
      if (v == null || kv[0].trim().isEmpty) return null;
      out[kv[0].trim().toUpperCase()] = v;
    }
    return out;
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    for (final q in _questions) {
      if (q.label.trim().isEmpty) {
        showInfo(context, 'Every question needs a text.');
        return;
      }
      if ((q.type == 'single' || q.type == 'multi') && q.options.length < 2) {
        showInfo(context, '"${q.label}" needs at least two options.');
        return;
      }
    }

    _a
      ..title = _title.text.trim()
      ..location = _location.text.trim().isEmpty ? null : _location.text.trim()
      ..description = _description.text.trim().isEmpty ? null : _description.text.trim()
      ..capacity = int.tryParse(_capacity.text.trim())
      ..expectedCost = _parseMoney(_expectedCost.text)
      ..lateFee = _parseMoney(_lateFee.text)
      ..feeByCategory = _parseFees(_fees.text) ?? {};

    if (_a.type != 'competition') {
      _a
        ..raceKind = null
        ..raceFormat = null
        ..categories = [];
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
      Text('Race categories', style: text.titleMedium),
      DropdownButtonFormField<String?>(
        initialValue: _a.raceKind,
        decoration: const InputDecoration(labelText: 'Kind of race'),
        items: [
          const DropdownMenuItem(value: null, child: Text('Not set')),
          for (final e in raceKinds.entries)
            DropdownMenuItem(value: e.key, child: Text(e.value)),
        ],
        onChanged: (v) => setRace(kind: v, format: _a.raceFormat),
      ),
      DropdownButtonFormField<String?>(
        initialValue: _a.raceFormat,
        decoration: const InputDecoration(
            labelText: 'Format',
            helperText: 'Choosing kind and format fills in the FISO categories'),
        items: [
          const DropdownMenuItem(value: null, child: Text('Not set')),
          for (final e in raceFormats.entries)
            DropdownMenuItem(value: e.key, child: Text(e.value)),
        ],
        onChanged: (v) => setRace(kind: _a.raceKind, format: v),
      ),
      ExpansionTile(
        tilePadding: EdgeInsets.zero,
        title: Text(_a.categories.isEmpty
            ? 'No category list: members type any category'
            : '${_a.categories.length} categories'),
        subtitle: _a.categories.isEmpty ? null : Text(_a.categories.join(', ')),
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 4,
            children: [
              for (final c in codes)
                FilterChip(
                  label: Text(c),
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

  Future<void> _removeQuestion(Question q) async {
    if (_savedQuestionIds.contains(q.id)) {
      final ok = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Remove question?'),
          content: const Text('Answers already given to this question will be deleted '
              'when you save.'),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Keep')),
            FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Remove')),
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

  /// Only competitions get default registration dates.
  void _setType(String type) {
    final was = _a.type;
    _a.type = type;
    if (!_isNew || was == type) return;
    if (type == 'competition') {
      if (_a.regOpens == null && _a.regCloses == null && _a.cancelDeadline == null) {
        _a.setDefaultDates(_created);
      }
    } else if (was == 'competition') {
      final d = defaultRegistrationDates(_a.startsAt, _created);
      if (_a.regOpens == d.opens) _a.regOpens = null;
      if (_a.regCloses == d.closes) _a.regCloses = null;
      if (_a.cancelDeadline == d.closes) _a.cancelDeadline = null;
    }
  }

  /// In a draft competition, default registration dates follow the start.
  void _setStart(DateTime start) {
    if (_a.type == 'competition' && _a.status == 'draft') {
      _a.moveStart(start, _created);
    } else {
      _a.startsAt = start;
    }
  }

  Widget _dateTile(String label, DateTime? value, void Function(DateTime?) set,
      {bool mandatory = false}) {
    return ListTile(
      contentPadding: EdgeInsets.zero,
      title: Text(mandatory ? '$label *' : label),
      subtitle: Text(value == null ? 'Not set' : fmtDateTime(value)),
      trailing: Row(mainAxisSize: MainAxisSize.min, children: [
        if (value != null && !mandatory)
          IconButton(
              tooltip: 'Clear',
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
    return Scaffold(
      appBar: AppBar(
        title: Text(_isNew ? 'New activity' : 'Edit activity'),
        actions: [
          TextButton(onPressed: _busy || _loading ? null : _save, child: const Text('Save')),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : Form(
              key: _form,
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 48),
                children: [
                  Text('Details', style: text.titleMedium),
                  TextFormField(
                    controller: _title,
                    decoration: const InputDecoration(labelText: 'Title *'),
                    validator: (v) => (v == null || v.trim().isEmpty) ? 'Required' : null,
                  ),
                  DropdownButtonFormField<String>(
                    initialValue: _a.type,
                    decoration: const InputDecoration(labelText: 'Type'),
                    items: [
                      for (final e in activityTypes.entries)
                        DropdownMenuItem(value: e.key, child: Text(e.value)),
                    ],
                    onChanged: (v) => setState(() => _setType(v ?? _a.type)),
                  ),
                  TextFormField(
                    controller: _location,
                    decoration: const InputDecoration(labelText: 'Location'),
                  ),
                  TextFormField(
                    controller: _description,
                    decoration: const InputDecoration(labelText: 'Description'),
                    maxLines: null,
                  ),
                  DropdownButtonFormField<String>(
                    initialValue: _a.status,
                    decoration: const InputDecoration(labelText: 'Status'),
                    items: [
                      for (final e in activityStatuses.entries)
                        DropdownMenuItem(value: e.key, child: Text(e.value)),
                    ],
                    onChanged: (v) => setState(() => _a.status = v ?? _a.status),
                  ),
                  if (_a.type == 'competition') ..._categorySection(text),
                  const SizedBox(height: 16),
                  Text('Dates', style: text.titleMedium),
                  _dateTile('Start', _a.startsAt, (d) => _setStart(d ?? _a.startsAt),
                      mandatory: true),
                  _dateTile('End', _a.endsAt, (d) => _a.endsAt = d),
                  _dateTile('Registration opens', _a.regOpens, (d) => _a.regOpens = d),
                  _dateTile('Registration closes', _a.regCloses, _a.setRegCloses),
                  _dateTile('Free cancellation until', _a.cancelDeadline,
                      (d) => _a.cancelDeadline = d),
                  TextFormField(
                    controller: _capacity,
                    decoration: const InputDecoration(
                        labelText: 'Maximum participants', hintText: 'Empty = no limit'),
                    keyboardType: TextInputType.number,
                    validator: (v) => (v != null && v.trim().isNotEmpty &&
                            (int.tryParse(v.trim()) ?? 0) <= 0)
                        ? 'Whole number above 0'
                        : null,
                  ),
                  const SizedBox(height: 16),
                  Text('Costs', style: text.titleMedium),
                  DropdownButtonFormField<String>(
                    initialValue: _a.paymentMode,
                    decoration: const InputDecoration(labelText: 'Payment'),
                    items: [
                      for (final e in paymentModes.entries)
                        DropdownMenuItem(value: e.key, child: Text(e.value)),
                    ],
                    onChanged: (v) => setState(() => _a.paymentMode = v ?? _a.paymentMode),
                  ),
                  if (_a.paymentMode != 'none') ...[
                    TextFormField(
                      controller: _expectedCost,
                      decoration: const InputDecoration(
                          labelText: 'Expected cost per athlete (€)',
                          helperText: 'Used when no category fee matches'),
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      validator: (v) => (v != null && v.trim().isNotEmpty && _parseMoney(v) == null)
                          ? 'Enter an amount, e.g. 12.50'
                          : null,
                    ),
                    TextFormField(
                      controller: _fees,
                      decoration: const InputDecoration(
                          labelText: 'Cost by category (optional)',
                          hintText: 'M14=6, W14=6, M21=12'),
                      validator: (v) => _parseFees(v ?? '') == null
                          ? 'Use the form CATEGORY=amount, separated by commas'
                          : null,
                    ),
                    TextFormField(
                      controller: _lateFee,
                      decoration: const InputDecoration(
                          labelText: 'Late-cancellation charge (€)',
                          helperText: 'Empty = the athlete\'s expected cost'),
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      validator: (v) => (v != null && v.trim().isNotEmpty && _parseMoney(v) == null)
                          ? 'Enter an amount, e.g. 12.50'
                          : null,
                    ),
                    if (_a.paymentMode == 'advance')
                      _dateTile('Pay by', _a.paymentDue, (d) => _a.paymentDue = d),
                  ],
                  const SizedBox(height: 24),
                  Row(children: [
                    Expanded(child: Text('Registration form', style: text.titleMedium)),
                    TextButton.icon(
                      icon: const Icon(Icons.add),
                      label: const Text('Add question'),
                      onPressed: () => setState(() => _questions.add(Question())),
                    ),
                  ]),
                  const Text('Category, SI card and notes are always asked.'),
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
              decoration: const InputDecoration(labelText: 'Question'),
              onChanged: (v) {
                q.label = v;
                onChanged();
              },
            ),
            if (hasOptions)
              TextFormField(
                initialValue: q.options.join(', '),
                decoration: const InputDecoration(
                    labelText: 'Options', hintText: 'Separated by commas: A, B, C'),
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
                  title: const Text('Required'),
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
                  title: const Text('Count in summary'),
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
                const Text('Show '),
                Expanded(
                  child: DropdownButton<String?>(
                    value: source?.id,
                    isExpanded: true,
                    items: [
                      const DropdownMenuItem<String?>(value: null, child: Text('always')),
                      for (final s in conditionSources)
                        DropdownMenuItem<String?>(
                          value: s.id,
                          child: Text('only if "${s.label.isEmpty ? '…' : s.label}" is',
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
                        ? const [
                            DropdownMenuItem<Object?>(value: true, child: Text('Yes')),
                            DropdownMenuItem<Object?>(value: false, child: Text('No')),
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
          const Text('Default: '),
          DropdownButton<Object?>(
            value: q.defaultValue is bool ? q.defaultValue : null,
            items: const [
              DropdownMenuItem<Object?>(value: null, child: Text('none')),
              DropdownMenuItem<Object?>(value: true, child: Text('Yes')),
              DropdownMenuItem<Object?>(value: false, child: Text('No')),
            ],
            onChanged: (v) {
              q.defaultValue = v;
              onChanged();
            },
          ),
        ]);
      case 'single':
        return Row(children: [
          const Text('Default: '),
          Expanded(
            child: DropdownButton<String?>(
              isExpanded: true,
              value: q.options.contains(q.defaultValue) ? q.defaultValue as String : null,
              items: [
                const DropdownMenuItem<String?>(value: null, child: Text('none')),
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
          decoration: const InputDecoration(
              labelText: 'Default (optional)', hintText: 'Options ticked by default, separated by commas'),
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
          decoration: const InputDecoration(labelText: 'Default (optional)'),
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          onChanged: (v) => q.defaultValue = num.tryParse(v.trim().replaceAll(',', '.')),
        );
      default:
        return TextFormField(
          initialValue: q.defaultValue?.toString() ?? '',
          decoration: const InputDecoration(labelText: 'Default (optional)'),
          onChanged: (v) => q.defaultValue = v.trim().isEmpty ? null : v,
        );
    }
  }
}
