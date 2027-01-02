import 'package:flutter/material.dart';

import '../data/models.dart';
import '../data/repository.dart';
import '../l10n/l10n.dart';
import '../ui/family_picker.dart';
import '../ui/helpers.dart';
import 'athlete_form_screen.dart';

/// Admin view of one family: its people, their logins and login links.
class FamilyDetailScreen extends StatefulWidget {
  final String clubId;
  final String familyId;
  const FamilyDetailScreen(
      {super.key, required this.clubId, required this.familyId});

  @override
  State<FamilyDetailScreen> createState() => _FamilyDetailScreenState();
}

class _FamilyDetailScreenState extends State<FamilyDetailScreen> {
  final _repo = Repo.instance;
  late Future<Family> _family;

  @override
  void initState() {
    super.initState();
    _family = _repo.family(widget.familyId);
  }

  Future<void> _reload() async {
    final f = _repo.family(widget.familyId);
    setState(() { _family = f; });
    await f;
  }

  /// Runs a change, then refreshes; shows the message if it fails.
  Future<void> _run(Future<void> Function() action) async {
    try {
      await action();
      if (mounted) await _reload();
    } catch (e) {
      if (mounted) showError(context, e);
    }
  }

  Future<void> _rename(Family f) async {
    final name = await askText(context,
        title: tr('Rename family'),
        label: tr('Family name'),
        confirm: tr('Save'),
        initial: f.name);
    if (name == null || name.isEmpty || name == f.name) return;
    await _run(() => _repo.renameFamily(f.id, name));
  }

  Future<void> _deleteFamily(Family f) async {
    final ok = await confirmDelete(context,
        title: tr('Delete the family {0}?', [f.name]), message: tr('The family is empty.'));
    if (!ok) return;
    try {
      await _repo.deleteFamily(f.id);
      if (mounted) Navigator.pop(context);
    } catch (e) {
      if (mounted) showError(context, e);
    }
  }

  Future<void> _openForm({Athlete? person, String role = 'child'}) async {
    final saved = await Navigator.of(context).push<bool>(MaterialPageRoute(
      builder: (_) => AthleteFormScreen(
        clubId: widget.clubId,
        familyId: widget.familyId,
        athlete: person,
        role: role,
      ),
    ));
    if (saved == true && mounted) await _run(() async {});
  }

  /// Moves [p] to another (or a new) family. If this family is left empty,
  /// offers to delete it.
  Future<void> _move(Family from, Athlete p) async {
    final to = await pickFamily(context, widget.clubId, p);
    if (to == null || !mounted) return;
    try {
      await _repo.moveToFamily(p.id, to);
    } catch (e) {
      if (mounted) showError(context, e);
      return;
    }
    if (!mounted) return;
    if (from.people.length > 1) {
      await _reload();
      return;
    }
    final delete = await confirmDelete(context,
        title: tr('Delete the family {0}?', [from.name]),
        message: tr('{0} was the last person in it.', [p.fullName]));
    try {
      if (delete) await _repo.deleteFamily(from.id);
      if (mounted) Navigator.pop(context);
    } catch (e) {
      if (mounted) showError(context, e);
    }
  }

  Future<void> _createLink(Athlete p) => _run(() async {
        final token = await _repo.createProfileLink(p.id);
        if (mounted) await showLoginLink(context, p.fullName, token);
      });

  Future<void> _disconnect(Athlete p) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(tr('Disconnect the login of {0}?', [p.fullName])),
        content: Text(
            tr('That account loses access to this profile and to its children. '
            'The profile, registrations and balance stay. You can then send '
            'a new link.')),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: Text(tr('Cancel'))),
          FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: Text(tr('Disconnect'))),
        ],
      ),
    );
    if (ok == true) await _run(() => _repo.disconnectLogin(p.id));
  }

  Widget _personTile(Family family, Athlete p) {
    final connected = p.login == LoginStatus.connected;
    final status = switch (p.login) {
      LoginStatus.connected => tr('Login connected'),
      LoginStatus.linkSent => tr('Link created, not used yet'),
      LoginStatus.none => tr('No login'),
    };
    return Card(
      child: ListTile(
        leading: Icon(p.isChild ? Icons.child_care : Icons.person),
        title: Text(p.fullName),
        subtitle: Text([
          p.isChild ? tr('Child') : tr('Parent / adult'),
          if (!p.participates) tr("doesn't take part in activities"),
          if (p.membership != null)
            membershipLabels[p.membership] ?? p.membership!,
          status,
          if (p.participates && (p.sex == null || p.birthYear == null))
            tr('sex or birth year missing'),
        ].join(' · ')),
        onTap: () => _openForm(person: p),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            IconButton(
              tooltip: tr('Move to another family'),
              icon: const Icon(Icons.drive_file_move_outline),
              onPressed: () => _move(family, p),
            ),
            connected
                ? IconButton(
                    tooltip: tr('Disconnect login'),
                    icon: const Icon(Icons.link_off),
                    onPressed: () => _disconnect(p),
                  )
                : IconButton(
                    tooltip: p.login == LoginStatus.linkSent
                        ? tr('Create a new login link')
                        : tr('Create login link'),
                    icon: const Icon(Icons.add_link),
                    onPressed: () => _createLink(p),
                  ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<Family>(
      future: _family,
      builder: (context, snap) {
        final family = snap.data;
        return Scaffold(
          appBar: AppBar(
            title: Text(family?.name ?? tr('Family')),
            actions: [
              if (family != null)
                IconButton(
                  tooltip: tr('Rename family'),
                  icon: const Icon(Icons.edit),
                  onPressed: () => _rename(family),
                ),
              // Only an empty family: delete its people first.
              if (family != null && family.people.isEmpty)
                IconButton(
                  tooltip: tr('Delete family'),
                  icon: const Icon(Icons.delete_outline),
                  onPressed: () => _deleteFamily(family),
                ),
            ],
          ),
          body: snap.hasError
              ? Center(child: Text(errorText(snap.error!)))
              : family == null
                  ? const Center(child: CircularProgressIndicator())
                  : RefreshIndicator(
                      onRefresh: _reload,
                      child: ListView(
                        padding: const EdgeInsets.all(16),
                        children: [
                          Text(
                              tr('Parents can see and register every child in '
                              'this family once their login is connected.')),
                          const SizedBox(height: 8),
                          for (final p in family.people) _personTile(family, p),
                          const SizedBox(height: 8),
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: [
                              FilledButton.icon(
                                icon: const Icon(Icons.person_add),
                                label: Text(tr('Add parent')),
                                onPressed: () => _openForm(role: 'parent'),
                              ),
                              OutlinedButton.icon(
                                icon: const Icon(Icons.child_care),
                                label: Text(tr('Add child')),
                                onPressed: () => _openForm(),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
        );
      },
    );
  }
}
