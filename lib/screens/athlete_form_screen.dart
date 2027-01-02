import 'package:flutter/material.dart';

import '../data/models.dart';
import '../data/repository.dart';
import '../l10n/l10n.dart';
import '../ui/helpers.dart';

/// Admin only: add a person to a family (when [athlete] is null) or edit one.
class AthleteFormScreen extends StatefulWidget {
  final String clubId;
  final String familyId;
  final Athlete? athlete;

  /// Only used when creating: 'parent' or 'child'.
  final String role;

  const AthleteFormScreen({
    super.key,
    required this.clubId,
    required this.familyId,
    this.athlete,
    this.role = 'child',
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
  late final TextEditingController _address;
  late final TextEditingController _phone;
  late final TextEditingController _email;
  late final TextEditingController _siCard;
  late final TextEditingController _category;
  DateTime? _medicalExpiry;
  late String _role;
  String? _sex;
  late String _familyId;
  late bool _participates;
  String? _membership;
  late final Future<List<Family>> _families;
  bool _busy = false;

  /// Right for the club waiver chosen by an admin, null = default (juniors).
  bool? _waiver;
  bool _waiverLoaded = false;

  /// Saved only when changed here.
  bool _waiverChanged = false;

  /// The id given to a new person, if saving stopped after creating them.
  String? _savedId;

  bool get _isJunior =>
      isJunior(int.tryParse(_birthYear.text.trim()), DateTime.now().year);

  bool get _isNew => widget.athlete == null;

  @override
  void initState() {
    super.initState();
    final a = widget.athlete;
    _first = TextEditingController(text: a?.firstName ?? '');
    _last = TextEditingController(text: a?.lastName ?? '');
    _birthYear = TextEditingController(text: a?.birthYear?.toString() ?? '');
    _federation = TextEditingController(text: a?.federationNumber ?? '');
    _address = TextEditingController(text: a?.address ?? '');
    _phone = TextEditingController(text: a?.phone ?? '');
    _email = TextEditingController(text: a?.email ?? '');
    _siCard = TextEditingController(text: a?.siCard ?? '');
    _category = TextEditingController(text: a?.category ?? '');
    _medicalExpiry = a?.medicalCertExpiry;
    _role = a?.familyRole ?? widget.role;
    _sex = a?.sex;
    _familyId = a?.familyId ?? widget.familyId;
    _participates = a?.participates ?? true;
    _membership = a?.membership;
    _families = Repo.instance.families(widget.clubId);
    _loadWaiver();
  }

  Future<void> _loadWaiver() async {
    try {
      final id = widget.athlete?.id;
      final value = id == null ? null : await Repo.instance.clubWaiver(id);
      if (!mounted) return;
      setState(() {
        _waiver = value;
        _waiverLoaded = true;
      });
    } catch (e) {
      if (mounted) showError(context, e); // the switch stays disabled
    }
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
      _savedId = await repo.saveAthlete(
        id: widget.athlete?.id ?? _savedId,
        clubId: widget.clubId,
        familyId: _familyId,
        familyRole: _role,
        participates: _participates,
        firstName: _first.text.trim(),
        lastName: _last.text.trim(),
        birthYear: birthYear,
        sex: _sex,
        federationNumber: _opt(_federation),
        membership: _membership!, // checked by the form
        address: _opt(_address),
        phone: _opt(_phone),
        email: _opt(_email)?.toLowerCase(),
        siCard: _opt(_siCard),
        medicalCertExpiry: _medicalExpiry,
        category: _opt(_category),
      );
      if (_waiverChanged) await repo.setClubWaiver(_savedId!, _waiver);
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (mounted) showError(context, e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _delete() async {
    final a = widget.athlete!;
    final ok = await confirmDelete(context,
        title: tr('Delete {0}?', [a.fullName]),
        message: tr('The profile and all their registrations are deleted. A connected '
            'login loses access. This cannot be undone.'));
    if (!ok) return;
    setState(() => _busy = true);
    try {
      await Repo.instance.deletePerson(a.id);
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
        ? tr('Not set')
        : '${expiry.day.toString().padLeft(2, '0')}/'
            '${expiry.month.toString().padLeft(2, '0')}/${expiry.year}';
    final expired = expiry != null && expiry.isBefore(DateTime.now());

    String? requiredField(String? v) =>
        (v == null || v.trim().isEmpty) ? tr('Required') : null;

    return Scaffold(
      appBar: AppBar(
        title: Text(_isNew
            ? (widget.role == 'parent' ? tr('Add parent') : tr('Add child'))
            : widget.athlete!.fullName),
        actions: [
          if (!_isNew)
            IconButton(
              tooltip: tr('Delete person'),
              icon: const Icon(Icons.delete_outline),
              onPressed: _busy ? null : _delete,
            ),
        ],
      ),
      body: Form(
        key: _form,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            SegmentedButton<String>(
              segments: [
                ButtonSegment(value: 'parent', label: Text(tr('Parent / adult'))),
                ButtonSegment(value: 'child', label: Text(tr('Child'))),
              ],
              selected: {_role},
              onSelectionChanged: (s) => setState(() => _role = s.first),
            ),
            const SizedBox(height: 8),
            FutureBuilder<List<Family>>(
              future: _families,
              builder: (context, snap) {
                if (snap.hasError) return Text(errorText(snap.error!));
                if (!snap.hasData) return const LinearProgressIndicator();
                return DropdownButtonFormField<String>(
                  initialValue: _familyId,
                  isExpanded: true,
                  decoration: InputDecoration(labelText: tr('Family')),
                  items: [
                    for (final f in snap.data!)
                      DropdownMenuItem(
                        value: f.id,
                        child: Text(
                          f.people.isEmpty
                              ? f.name
                              : '${f.name} '
                                  '(${f.people.map((p) => p.firstName).join(', ')})',
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                  ],
                  onChanged: (v) => setState(() => _familyId = v!),
                );
              },
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(tr('Takes part in activities')),
              value: _participates,
              onChanged: (v) => setState(() => _participates = v),
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(tr('Right for club waiver at competitions')),
              subtitle: Text(tr('Only admins see this. Yes for juniors (M/W20 or '
                  'younger) unless you change it')),
              value: _waiver ?? _isJunior,
              onChanged: !_waiverLoaded
                  ? null
                  : (v) => setState(() {
                        _waiver = v == _isJunior ? null : v;
                        _waiverChanged = true;
                      }),
            ),
            DropdownButtonFormField<String>(
              initialValue: _membership,
              isExpanded: true,
              decoration: InputDecoration(labelText: tr('Membership')),
              items: [
                for (final m in membershipLabels.entries)
                  DropdownMenuItem(value: m.key, child: Text(m.value)),
              ],
              onChanged: (v) => setState(() => _membership = v),
              validator: (v) => v == null ? tr('Required') : null,
            ),
            TextFormField(
              controller: _first,
              decoration: InputDecoration(labelText: tr('First name')),
              textCapitalization: TextCapitalization.words,
              validator: requiredField,
            ),
            TextFormField(
              controller: _last,
              decoration: InputDecoration(labelText: tr('Surname')),
              textCapitalization: TextCapitalization.words,
              validator: requiredField,
            ),
            DropdownButtonFormField<String>(
              initialValue: _sex,
              decoration: InputDecoration(
                  labelText: tr('Sex'), helperText: tr('Decides the race categories')),
              items: const [
                DropdownMenuItem(value: 'M', child: Text('M')),
                DropdownMenuItem(value: 'W', child: Text('W')),
              ],
              onChanged: (v) => setState(() => _sex = v),
              validator: (v) => v == null && _participates ? tr('Required') : null,
            ),
            TextFormField(
              controller: _birthYear,
              decoration: InputDecoration(labelText: tr('Birth year')),
              keyboardType: TextInputType.number,
              onChanged: (_) => setState(() {}), // may change the club waiver
              validator: (v) {
                final t = (v ?? '').trim();
                if (t.isEmpty && !_participates) return null;
                final y = int.tryParse(t);
                if (y == null) return tr('Required');
                if (y < 1900 || y > DateTime.now().year) return tr('Check the year');
                return null;
              },
            ),
            TextFormField(
              controller: _federation,
              decoration:
                  InputDecoration(labelText: tr('Federation number (FISO)')),
            ),
            TextFormField(
              controller: _address,
              decoration: InputDecoration(labelText: tr('Address')),
              textCapitalization: TextCapitalization.words,
            ),
            TextFormField(
              controller: _phone,
              decoration: InputDecoration(labelText: tr('Phone')),
              keyboardType: TextInputType.phone,
            ),
            TextFormField(
              controller: _email,
              decoration: InputDecoration(
                  labelText: tr('Email'),
                  helperText: tr('For the club to write to; not the login email')),
              keyboardType: TextInputType.emailAddress,
              validator: (v) {
                final t = (v ?? '').trim();
                if (t.isEmpty || RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(t)) {
                  return null;
                }
                return tr('Check the email');
              },
            ),
            TextFormField(
              controller: _siCard,
              decoration: InputDecoration(labelText: tr('SI card number')),
              keyboardType: TextInputType.number,
            ),
            TextFormField(
              controller: _category,
              decoration: InputDecoration(
                  labelText: tr('Usual category'),
                  hintText: tr('e.g. {0}', ['M14, W21']),
                  helperText:
                      tr('Only used for activities without a category list')),
              textCapitalization: TextCapitalization.characters,
            ),
            const SizedBox(height: 8),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: Icon(Icons.medical_services,
                  color: expired ? Theme.of(context).colorScheme.error : null),
              title: Text(tr('Medical certificate expiry')),
              subtitle: Text(expired ? tr('{0} (expired)', [expiryText]) : expiryText),
              trailing: const Icon(Icons.edit_calendar),
              onTap: _pickExpiry,
            ),
            const SizedBox(height: 24),
            FilledButton(
              onPressed: _busy ? null : _save,
              child: Text(tr('Save')),
            ),
          ],
        ),
      ),
    );
  }
}
