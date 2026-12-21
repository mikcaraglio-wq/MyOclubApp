import 'package:flutter/material.dart';

import '../data/models.dart';
import '../data/repository.dart';
import 'helpers.dart';

/// Admin: choose anyone in the club, e.g. to register a member without the
/// app. People from outside the club are first added under Manage (for
/// example in a family called "Ospiti").
Future<Athlete?> pickClubPerson(BuildContext context, String clubId,
    {bool onlyParticipants = false}) {
  return showDialog<Athlete>(
    context: context,
    builder: (_) => _PersonPicker(clubId: clubId, onlyParticipants: onlyParticipants),
  );
}

class _PersonPicker extends StatefulWidget {
  final String clubId;
  final bool onlyParticipants;
  const _PersonPicker({required this.clubId, required this.onlyParticipants});

  @override
  State<_PersonPicker> createState() => _PersonPickerState();
}

class _PersonPickerState extends State<_PersonPicker> {
  late final Future<List<Athlete>> _people = Repo.instance.clubPeople(widget.clubId);
  String _query = '';

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Register someone'),
      content: SizedBox(
        width: 400,
        height: 480,
        child: Column(children: [
          TextField(
            autofocus: true,
            decoration: const InputDecoration(
                prefixIcon: Icon(Icons.search), hintText: 'Name or surname'),
            onChanged: (v) => setState(() => _query = v.trim().toLowerCase()),
          ),
          const SizedBox(height: 8),
          Expanded(
            child: FutureBuilder<List<Athlete>>(
              future: _people,
              builder: (context, snap) {
                if (snap.hasError) return Text(errorText(snap.error!));
                if (!snap.hasData) return const Center(child: CircularProgressIndicator());
                final list = snap.data!
                    .where((a) => !widget.onlyParticipants || a.participates)
                    .where((a) => _query.isEmpty ||
                        '${a.firstName} ${a.lastName} ${a.lastName} ${a.firstName}'
                            .toLowerCase()
                            .contains(_query))
                    .toList();
                if (list.isEmpty) {
                  return const Text('Nobody found. People from outside the club are '
                      'added first under Manage.');
                }
                return ListView(children: [
                  for (final a in list)
                    ListTile(
                      dense: true,
                      title: Text('${a.lastName} ${a.firstName}'),
                      subtitle: a.participates ? null : const Text("Doesn't run"),
                      onTap: () => Navigator.pop(context, a),
                    ),
                ]);
              },
            ),
          ),
        ]),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
      ],
    );
  }
}
