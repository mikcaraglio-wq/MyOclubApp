import 'package:flutter/material.dart';

import '../data/models.dart';
import '../data/repository.dart';
import '../ui/helpers.dart';

/// Create a new athlete (when [athlete] is null) or edit an existing one.
class AthleteFormScreen extends StatefulWidget {
  final String clubId;
  final Athlete? athlete;

  /// Only used when creating: 'self' or 'guardian'.
  final String relation;

  const AthleteFormScreen({
    super.key,
    required this.clubId,
    this.athlete,
    this.relation = 'guardian',
  });

  @override
  State<AthleteFormScreen> createState() => _AthleteFormScreenState();
}

class _AthleteFormScreenState extends State<AthleteFormScreen> {
  final _form = GlobalKey<FormState>();
  late final TextEditingController _first;
  late final TextEditingController _last;
  late final TextEditingController _birthYear;
  late final TextEditingController _federation;
  late final TextEditingController _siCard;
  late final TextEditingController _category;
  DateTime? _medicalExpiry;
  bool _busy = false;

  bool get _isNew => widget.athlete == null;

  @override
  void initState() {
    super.initState();
    final a = widget.athlete;
    _first = TextEditingController(text: a?.firstName ?? '');
    _last = TextEditingController(text: a?.lastName ?? '');
    _birthYear = TextEditingController(text: a?.birthYear?.toString() ?? '');
    _federation = TextEditingController(text: a?.federationNumber ?? '');
    _siCard = TextEditingController(text: a?.siCard ?? '');
    _category = TextEditingController(text: a?.category ?? '');
    _medicalExpiry = a?.medicalCertExpiry;
  }

  String? _opt(TextEditingController c) =>
      c.text.trim().isEmpty ? null : c.text.trim();

  Future<void> _pickExpiry() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _medicalExpiry ?? now,
      firstDate: DateTime(now.year - 2),
      lastDate: DateTime(now.year + 3),
    );
    if (picked != null) setState(() => _medicalExpiry = picked);
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    setState(() => _busy = true);
    final repo = Repo.instance;
    final birthYear = int.tryParse(_birthYear.text.trim());
    try {
      if (_isNew) {
        await repo.createAthlete(
          clubId: widget.clubId,
          relation: widget.relation,
          firstName: _first.text.trim(),
          lastName: _last.text.trim(),
          birthYear: birthYear,
          federationNumber: _opt(_federation),
          siCard: _opt(_siCard),
          medicalCertExpiry: _medicalExpiry,
          category: _opt(_category),
        );
      } else {
        await repo.updateAthlete(
          widget.athlete!.id,
          firstName: _first.text.trim(),
          lastName: _last.text.trim(),
          birthYear: birthYear,
          federationNumber: _opt(_federation),
          siCard: _opt(_siCard),
          medicalCertExpiry: _medicalExpiry,
          category: _opt(_category),
        );
      }
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (mounted) showError(context, e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final expiry = _medicalExpiry;
    final expiryText = expiry == null
        ? 'Not set'
        : '${expiry.day.toString().padLeft(2, '0')}/'
            '${expiry.month.toString().padLeft(2, '0')}/${expiry.year}';
    final expired = expiry != null && expiry.isBefore(DateTime.now());

    String? requiredField(String? v) =>
        (v == null || v.trim().isEmpty) ? 'Required' : null;

    return Scaffold(
      appBar: AppBar(
        title: Text(_isNew
            ? (widget.relation == 'self' ? 'My profile' : 'Add child')
            : widget.athlete!.fullName),
      ),
      body: Form(
        key: _form,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            TextFormField(
              controller: _first,
              decoration: const InputDecoration(labelText: 'First name'),
              textCapitalization: TextCapitalization.words,
              validator: requiredField,
            ),
            TextFormField(
              controller: _last,
              decoration: const InputDecoration(labelText: 'Surname'),
              textCapitalization: TextCapitalization.words,
              validator: requiredField,
            ),
            TextFormField(
              controller: _birthYear,
              decoration: const InputDecoration(labelText: 'Birth year'),
              keyboardType: TextInputType.number,
              validator: (v) {
                final y = int.tryParse((v ?? '').trim());
                if (y == null) return 'Required';
                if (y < 1900 || y > DateTime.now().year) return 'Check the year';
                return null;
              },
            ),
            TextFormField(
              controller: _federation,
              decoration:
                  const InputDecoration(labelText: 'Federation number (FISO)'),
            ),
            TextFormField(
              controller: _siCard,
              decoration: const InputDecoration(labelText: 'SI card number'),
              keyboardType: TextInputType.number,
            ),
            TextFormField(
              controller: _category,
              decoration: const InputDecoration(
                  labelText: 'Category', hintText: 'e.g. M14, W21'),
              textCapitalization: TextCapitalization.characters,
            ),
            const SizedBox(height: 8),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: Icon(Icons.medical_services,
                  color: expired ? Theme.of(context).colorScheme.error : null),
              title: const Text('Medical certificate expiry'),
              subtitle: Text(expired ? '$expiryText (expired)' : expiryText),
              trailing: const Icon(Icons.edit_calendar),
              onTap: _pickExpiry,
            ),
            const SizedBox(height: 24),
            FilledButton(
              onPressed: _busy ? null : _save,
              child: const Text('Save'),
            ),
          ],
        ),
      ),
    );
  }
}
