import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../data/models.dart';
import '../data/repository.dart';
import '../ui/helpers.dart';
import 'family_detail_screen.dart';

/// Admin tab: families (all profiles in the club) and member roles.
class ManageScreen extends StatefulWidget {
  final String clubId;
  const ManageScreen({super.key, required this.clubId});

  @override
  State<ManageScreen> createState() => _ManageScreenState();
}

class _ManageScreenState extends State<ManageScreen> {
  final _repo = Repo.instance;
  late Future<(List<Family>, List<ClubMember>)> _data;

  @override
  void initState() {
    super.initState();
    _data = _load();
  }

  Future<(List<Family>, List<ClubMember>)> _load() async {
    final families = await _repo.families(widget.clubId);
    final members = await _repo.clubMembers(widget.clubId);
    return (families, members);
  }

  Future<void> _reload() async {
    final f = _load();
    setState(() => _data = f);
    await f;
  }

  Future<void> _newFamily() async {
    final name = await askText(context,
        title: 'New family', label: 'Family name', confirm: 'Create');
    if (name == null || name.isEmpty) return;
    try {
      final family = await _repo.createFamily(widget.clubId, name);
      if (mounted) await _openFamily(family);
    } catch (e) {
      if (mounted) showError(context, e);
    }
  }

  Future<void> _openFamily(Family f) async {
    await Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) =>
          FamilyDetailScreen(clubId: widget.clubId, familyId: f.id),
    ));
    if (mounted) await _reload();
  }

  Future<void> _toggleRole(ClubMember m) async {
    final newRole = m.role == 'admin' ? 'member' : 'admin';
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(newRole == 'admin'
            ? 'Make ${m.displayName} an admin?'
            : 'Remove admin rights from ${m.displayName}?'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel')),
          FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Confirm')),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await _repo.setMemberRole(widget.clubId, m.accountId, newRole);
      _reload();
    } catch (e) {
      if (mounted) showError(context, e);
    }
  }

  @override
  Widget build(BuildContext context) {
    final me = Supabase.instance.client.auth.currentUser?.id;
    return FutureBuilder<(List<Family>, List<ClubMember>)>(
      future: _data,
      builder: (context, snap) {
        if (snap.hasError) return Center(child: Text(errorText(snap.error!)));
        if (!snap.hasData) {
          return const Center(child: CircularProgressIndicator());
        }
        final (families, members) = snap.data!;
        final text = Theme.of(context).textTheme;

        return RefreshIndicator(
          onRefresh: _reload,
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Row(
                children: [
                  Expanded(
                      child: Text('Families (${families.length})',
                          style: text.titleMedium)),
                  FilledButton.icon(
                    icon: const Icon(Icons.group_add),
                    label: const Text('New family'),
                    onPressed: _newFamily,
                  ),
                ],
              ),
              if (families.isEmpty)
                const Padding(
                  padding: EdgeInsets.only(top: 8),
                  child: Text('Create a family, add its parents and children, '
                      'then send each person their login link.'),
                ),
              for (final f in families)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.family_restroom),
                  title: Text(f.name),
                  subtitle: Text(f.people.isEmpty
                      ? 'Nobody added yet'
                      : f.people.map((p) => p.firstName).join(', ')),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => _openFamily(f),
                ),
              const Divider(height: 32),
              Text('Connected logins (${members.length})', style: text.titleMedium),
              for (final m in members)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(m.role == 'admin'
                      ? Icons.admin_panel_settings
                      : Icons.person),
                  title: Text(m.displayName),
                  subtitle: Text(m.email ?? ''),
                  trailing: m.accountId == me
                      ? const Text('You')
                      : TextButton(
                          onPressed: () => _toggleRole(m),
                          child: Text(
                              m.role == 'admin' ? 'Remove admin' : 'Make admin'),
                        ),
                ),
            ],
          ),
        );
      },
    );
  }
}
