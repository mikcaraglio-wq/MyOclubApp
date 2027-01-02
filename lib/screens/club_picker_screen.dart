import 'package:flutter/material.dart';

import '../data/models.dart';
import '../data/repository.dart';
import '../l10n/l10n.dart';
import '../ui/helpers.dart';
import '../ui/push.dart';
import 'home_screen.dart';

/// Lists the clubs the user belongs to. Opens the club directly when there
/// is only one.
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
    // Not essential: a problem here must not disturb.
    Push.refresh().ignore();
    _data = _load();
  }

  Future<_PickerData> _load() async {
    final clubs = await _repo.myClubs();
    final owner = await _repo.isPlatformAdmin();
    return _PickerData(clubs, owner);
  }

  void _reload() => setState(() { _data = _load(); });

  /// Opens the club in its language. Reloads on return, e.g. after the club
  /// was renamed.
  Future<void> _open(Membership m) async {
    setLanguage(m.language);
    await Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => HomeScreen(membership: m)),
    );
    if (mounted) _reload();
  }

  Future<void> _createClub() async {
    final club = await showDialog<(String, String)>(
        context: context, builder: (_) => const _NewClubDialog());
    if (club == null || !mounted) return;
    final (name, language) = club;
    final slug = name
        .toLowerCase()
        .replaceAll(RegExp(r'[^a-z0-9]+'), '-')
        .replaceAll(RegExp(r'^-+|-+$'), '');
    try {
      await _repo.createClub(name, slug.length < 3 ? '$slug-club' : slug, language);
      _reload();
    } catch (e) {
      if (mounted) showError(context, e);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(tr('My clubs')),
        actions: [
          IconButton(
            tooltip: tr('Sign out'),
            icon: const Icon(Icons.logout),
            onPressed: () => signOut(context),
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
                Padding(
                  padding: const EdgeInsets.only(bottom: 16),
                  child: Text(
                    tr('Your login is not connected to a club yet. Ask your club '
                    'admin for your personal link and open it.'),
                  ),
                ),
              for (final m in data.clubs)
                Card(
                  child: ListTile(
                    leading: const Icon(Icons.groups),
                    title: Text(m.clubName),
                    subtitle: Text(m.isAdmin ? tr('Admin') : tr('Member')),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => _open(m),
                  ),
                ),
              const SizedBox(height: 16),
              if (data.isPlatformAdmin) ...[
                const SizedBox(height: 8),
                OutlinedButton.icon(
                  icon: const Icon(Icons.add_business),
                  label: Text(tr('Create a new club')),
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

/// Asks the name and the language of a new club: returns (name, language).
class _NewClubDialog extends StatefulWidget {
  const _NewClubDialog();

  @override
  State<_NewClubDialog> createState() => _NewClubDialogState();
}

class _NewClubDialogState extends State<_NewClubDialog> {
  final _name = TextEditingController();
  String _language = appLanguage.value;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  void _create() {
    final name = _name.text.trim();
    if (name.isNotEmpty) Navigator.pop(context, (name, _language));
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(tr('New club')),
      content: Column(mainAxisSize: MainAxisSize.min, children: [
        TextField(
          controller: _name,
          autofocus: true,
          textCapitalization: TextCapitalization.words,
          decoration: InputDecoration(labelText: tr('Club name')),
          onSubmitted: (_) => _create(),
        ),
        const SizedBox(height: 16),
        DropdownButtonFormField<String>(
          value: _language,
          isExpanded: true,
          decoration: InputDecoration(
            labelText: tr('Language'),
            helperText: tr('Everyone in the club sees the app and gets its '
                'messages in this language'),
            helperMaxLines: 3,
          ),
          items: [
            for (final l in languages.entries)
              DropdownMenuItem(value: l.key, child: Text(l.value)),
          ],
          onChanged: (v) => _language = v!,
        ),
      ]),
      actions: [
        TextButton(
            onPressed: () => Navigator.pop(context), child: Text(tr('Cancel'))),
        FilledButton(onPressed: _create, child: Text(tr('Create'))),
      ],
    );
  }
}

class _PickerData {
  final List<Membership> clubs;
  final bool isPlatformAdmin;
  _PickerData(this.clubs, this.isPlatformAdmin);
}
