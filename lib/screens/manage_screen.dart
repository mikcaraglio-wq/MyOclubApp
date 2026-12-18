import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../data/models.dart';
import '../data/repository.dart';
import '../ui/helpers.dart';

/// Admin tab: invite codes and member roles.
class ManageScreen extends StatefulWidget {
  final String clubId;
  const ManageScreen({super.key, required this.clubId});

  @override
  State<ManageScreen> createState() => _ManageScreenState();
}

class _ManageScreenState extends State<ManageScreen> {
  final _repo = Repo.instance;
  late Future<(List<Invite>, List<ClubMember>)> _data;

  @override
  void initState() {
    super.initState();
    _data = _load();
  }

  Future<(List<Invite>, List<ClubMember>)> _load() async {
    final invites = await _repo.clubInvites(widget.clubId);
    final members = await _repo.clubMembers(widget.clubId);
    return (invites, members);
  }

  Future<void> _reload() async {
    final f = _load();
    setState(() => _data = f);
    await f;
  }

  Future<void> _newInvite(String role) async {
    try {
      final code = await _repo.createClubInvite(widget.clubId, role: role);
      if (!mounted) return;
      await showCodeDialog(
        context,
        title: role == 'admin' ? 'Admin invite code' : 'Member invite code',
        code: code,
        explanation: 'New members create an account, then tap '
            '"Join a club with an invite code". Valid for 14 days.',
      );
      _reload();
    } catch (e) {
      if (mounted) showError(context, e);
    }
  }

  Future<void> _revoke(Invite i) async {
    try {
      await _repo.revokeInvite(i.id);
      _reload();
    } catch (e) {
      if (mounted) showError(context, e);
    }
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
    return FutureBuilder<(List<Invite>, List<ClubMember>)>(
      future: _data,
      builder: (context, snap) {
        if (snap.hasError) return Center(child: Text(errorText(snap.error!)));
        if (!snap.hasData) {
          return const Center(child: CircularProgressIndicator());
        }
        final (invites, members) = snap.data!;
        final active = invites.where((i) => i.isActive).toList();
        final text = Theme.of(context).textTheme;

        return RefreshIndicator(
          onRefresh: _reload,
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Text('Invite codes', style: text.titleMedium),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                children: [
                  FilledButton.icon(
                    icon: const Icon(Icons.person_add),
                    label: const Text('Member code'),
                    onPressed: () => _newInvite('member'),
                  ),
                  OutlinedButton.icon(
                    icon: const Icon(Icons.admin_panel_settings),
                    label: const Text('Admin code'),
                    onPressed: () => _newInvite('admin'),
                  ),
                ],
              ),
              for (final i in active)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: SelectableText(i.code,
                      style: const TextStyle(
                          fontWeight: FontWeight.bold, letterSpacing: 2)),
                  subtitle: Text(
                      '${i.role} · used ${i.uses}× · expires '
                      '${i.expiresAt.day}/${i.expiresAt.month}'),
                  trailing: IconButton(
                    tooltip: 'Revoke',
                    icon: const Icon(Icons.block),
                    onPressed: () => _revoke(i),
                  ),
                ),
              const Divider(height: 32),
              Text('Members (${members.length})', style: text.titleMedium),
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
