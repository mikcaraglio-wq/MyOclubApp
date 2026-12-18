import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../data/models.dart';
import '../data/repository.dart';
import '../ui/helpers.dart';
import 'home_screen.dart';

/// Lists the clubs the user belongs to. Opens the club directly when there
/// is only one. Also lets the user join a club or redeem a family link code.
class ClubPickerScreen extends StatefulWidget {
  const ClubPickerScreen({super.key});

  @override
  State<ClubPickerScreen> createState() => _ClubPickerScreenState();
}

class _ClubPickerScreenState extends State<ClubPickerScreen> {
  final _repo = Repo.instance;
  late Future<_PickerData> _data;
  bool _autoOpened = false;

  @override
  void initState() {
    super.initState();
    _data = _load();
  }

  Future<_PickerData> _load() async {
    final clubs = await _repo.myClubs();
    final owner = await _repo.isPlatformAdmin();
    return _PickerData(clubs, owner);
  }

  void _reload() => setState(() => _data = _load());

  void _open(Membership m) {
    Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => HomeScreen(membership: m)),
    );
  }

  Future<void> _joinClub() async {
    final code = await askText(context,
        title: 'Join a club', label: 'Invite code', confirm: 'Join');
    if (code == null || code.isEmpty) return;
    try {
      await _repo.joinClub(code);
      _reload();
    } catch (e) {
      if (mounted) showError(context, e);
    }
  }

  Future<void> _redeemLink() async {
    final code = await askText(context,
        title: 'Family link code',
        label: 'Code from your parent or family',
        confirm: 'Link');
    if (code == null || code.isEmpty) return;
    try {
      await _repo.redeemAthleteLinkCode(code);
      _reload();
    } catch (e) {
      if (mounted) showError(context, e);
    }
  }

  Future<void> _createClub() async {
    final name = await askText(context,
        title: 'New club', label: 'Club name', confirm: 'Next');
    if (name == null || name.isEmpty || !mounted) return;
    final slug = name
        .toLowerCase()
        .replaceAll(RegExp(r'[^a-z0-9]+'), '-')
        .replaceAll(RegExp(r'^-+|-+$'), '');
    try {
      await _repo.createClub(name, slug.length < 3 ? '$slug-club' : slug);
      _reload();
    } catch (e) {
      if (mounted) showError(context, e);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('My clubs'),
        actions: [
          IconButton(
            tooltip: 'Sign out',
            icon: const Icon(Icons.logout),
            onPressed: () => Supabase.instance.client.auth.signOut(),
          ),
        ],
      ),
      body: FutureBuilder<_PickerData>(
        future: _data,
        builder: (context, snap) {
          if (snap.hasError) {
            return Center(child: Text(errorText(snap.error!)));
          }
          if (!snap.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          final data = snap.data!;

          if (data.clubs.length == 1 && !_autoOpened) {
            _autoOpened = true;
            WidgetsBinding.instance
                .addPostFrameCallback((_) => _open(data.clubs.first));
          }

          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              if (data.clubs.isEmpty)
                const Padding(
                  padding: EdgeInsets.only(bottom: 16),
                  child: Text(
                    'You are not in a club yet. Ask your club admin for an '
                    'invite code, or ask a parent for a family link code.',
                  ),
                ),
              for (final m in data.clubs)
                Card(
                  child: ListTile(
                    leading: const Icon(Icons.groups),
                    title: Text(m.clubName),
                    subtitle: Text(m.isAdmin ? 'Admin' : 'Member'),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => _open(m),
                  ),
                ),
              const SizedBox(height: 16),
              OutlinedButton.icon(
                icon: const Icon(Icons.vpn_key),
                label: const Text('Join a club with an invite code'),
                onPressed: _joinClub,
              ),
              const SizedBox(height: 8),
              OutlinedButton.icon(
                icon: const Icon(Icons.family_restroom),
                label: const Text('I have a family link code'),
                onPressed: _redeemLink,
              ),
              if (data.isPlatformAdmin) ...[
                const SizedBox(height: 8),
                OutlinedButton.icon(
                  icon: const Icon(Icons.add_business),
                  label: const Text('Create a new club'),
                  onPressed: _createClub,
                ),
              ],
            ],
          );
        },
      ),
    );
  }
}

class _PickerData {
  final List<Membership> clubs;
  final bool isPlatformAdmin;
  _PickerData(this.clubs, this.isPlatformAdmin);
}
