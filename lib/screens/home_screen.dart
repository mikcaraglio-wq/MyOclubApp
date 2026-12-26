import 'package:flutter/material.dart';

import '../data/models.dart';
import '../data/repository.dart';
import '../ui/helpers.dart';
import 'activities_screen.dart';
import 'family_screen.dart';
import 'manage_screen.dart';

/// Main screen inside one club: Activities, Family and (for admins) Manage.
class HomeScreen extends StatefulWidget {
  final Membership membership;
  const HomeScreen({super.key, required this.membership});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int _tab = 0;

  /// Kept in state so a rename from the Manage tab shows up everywhere.
  late Membership _m = widget.membership;

  /// An admin is looking at the app as a normal member. Never saved: opening
  /// the club again starts with the admin view.
  bool _memberView = false;
  bool _switching = false;

  Future<void> _startMemberView() async {
    setState(() => _switching = true);
    try {
      await Repo.instance.startMemberView(_m.clubId);
      if (!mounted) {
        Repo.instance.stopMemberView();
        return;
      }
      setState(() {
        _memberView = true;
        _tab = 0;
      });
    } catch (e) {
      if (mounted) showError(context, e);
    } finally {
      if (mounted) setState(() => _switching = false);
    }
  }

  void _stopMemberView() {
    Repo.instance.stopMemberView();
    setState(() => _memberView = false);
  }

  @override
  void dispose() {
    // Leaving the club or signing out ends the member view.
    if (_memberView) Repo.instance.stopMemberView();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final m = _memberView ? _m.asMember() : _m;
    final pages = <Widget>[
      // The keys make both pages load again when the view changes.
      ActivitiesScreen(key: ValueKey('activities $_memberView'), membership: m),
      FamilyScreen(
          key: ValueKey('family $_memberView'),
          clubId: m.clubId,
          isAdmin: m.isAdmin),
      if (m.isAdmin)
        ManageScreen(
          clubId: m.clubId,
          clubName: m.clubName,
          onRenamed: (name) => setState(() => _m = m.withClubName(name)),
        ),
    ];
    return Scaffold(
      appBar: AppBar(
        title: Text(m.clubName),
        actions: [
          if (m.isAdmin)
            IconButton(
              tooltip: 'View as a member',
              icon: const Icon(Icons.visibility_outlined),
              onPressed: _switching ? null : _startMemberView,
            ),
          IconButton(
            tooltip: 'Sign out',
            icon: const Icon(Icons.logout),
            onPressed: () => signOut(context),
          ),
        ],
      ),
      body: Column(children: [
        if (_memberView)
          MaterialBanner(
            leading: const Icon(Icons.visibility_outlined),
            content: const Text('You see the app as a member. '
                'What you register or change is real.'),
            actions: [
              TextButton(
                  onPressed: _stopMemberView, child: const Text('Back to admin')),
            ],
          ),
        Expanded(child: pages[_tab]),
      ]),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tab,
        onDestinationSelected: (i) => setState(() => _tab = i),
        destinations: [
          const NavigationDestination(icon: Icon(Icons.event), label: 'Activities'),
          const NavigationDestination(icon: Icon(Icons.family_restroom), label: 'Family'),
          if (m.isAdmin)
            const NavigationDestination(
                icon: Icon(Icons.admin_panel_settings), label: 'Manage'),
        ],
      ),
    );
  }
}
