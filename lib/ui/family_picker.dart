import 'package:flutter/material.dart';

import '../data/models.dart';
import '../data/repository.dart';
import '../l10n/l10n.dart';
import 'helpers.dart';

/// Admin: choose the family to move [person] into, or create a new one.
/// Returns the chosen family's id, or null if cancelled.
Future<String?> pickFamily(BuildContext context, String clubId, Athlete person) {
  return showDialog<String>(
    context: context,
    builder: (_) => _FamilyPicker(clubId: clubId, person: person),
  );
}

class _FamilyPicker extends StatefulWidget {
  final String clubId;
  final Athlete person;
  const _FamilyPicker({required this.clubId, required this.person});

  @override
  State<_FamilyPicker> createState() => _FamilyPickerState();
}

class _FamilyPickerState extends State<_FamilyPicker> {
  late final Future<List<Family>> _families = Repo.instance.families(widget.clubId);
  String _query = '';

  /// Asks for a name (the person's surname by default) and creates the family.
  Future<void> _newFamily() async {
    final name = await askText(context,
        title: tr('New family'),
        label: tr('Family name'),
        initial: widget.person.lastName,
        confirm: tr('Create'));
    if (name == null || name.isEmpty || !mounted) return;
    try {
      final family = await Repo.instance.createFamily(widget.clubId, name);
      if (mounted) Navigator.pop(context, family.id);
    } catch (e) {
      if (mounted) showError(context, e);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(tr('Move {0} to', [widget.person.fullName])),
      content: SizedBox(
        width: 400,
        height: 480,
        child: Column(children: [
          TextField(
            autofocus: true,
            decoration: InputDecoration(
                prefixIcon: const Icon(Icons.search),
                hintText: tr('Family, or the name of someone in it')),
            onChanged: (v) => setState(() => _query = v.trim().toLowerCase()),
          ),
          ListTile(
            dense: true,
            leading: const Icon(Icons.group_add),
            title: Text(tr('A new family')),
            onTap: _newFamily,
          ),
          const Divider(height: 1),
          Expanded(
            child: FutureBuilder<List<Family>>(
              future: _families,
              builder: (context, snap) {
                if (snap.hasError) return Text(errorText(snap.error!));
                if (!snap.hasData) {
                  return const Center(child: CircularProgressIndicator());
                }
                // Every family except the person's own, matched on the family
                // name and on the names of the people in it.
                final list = snap.data!
                    .where((f) => f.id != widget.person.familyId)
                    .where((f) => _query.isEmpty ||
                        [f.name, for (final p in f.people) p.fullName]
                            .join(' ')
                            .toLowerCase()
                            .contains(_query))
                    .toList();
                if (list.isEmpty) return Text(tr('No family found.'));
                return ListView(children: [
                  for (final f in list)
                    ListTile(
                      dense: true,
                      title: Text(f.name),
                      subtitle: Text(f.people.isEmpty
                          ? tr('Nobody yet')
                          : f.people.map((p) => p.firstName).join(', ')),
                      onTap: () => Navigator.pop(context, f.id),
                    ),
                ]);
              },
            ),
          ),
        ]),
      ),
      actions: [
        TextButton(
            onPressed: () => Navigator.pop(context), child: Text(tr('Cancel'))),
      ],
    );
  }
}
