import 'package:flutter/material.dart';

import '../data/models.dart';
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

  @override
  Widget build(BuildContext context) {
    final m = _m;
    final pages = <Widget>[
      ActivitiesScreen(membership: m),
      FamilyScreen(clubId: m.clubId, isAdmin: m.isAdmin),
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
          IconButton(
            tooltip: 'Sign out',
            icon: const Icon(Icons.logout),
            onPressed: () => signOut(context),
          ),
        ],
      ),
      body: pages[_tab],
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
