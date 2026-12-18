import 'package:flutter/material.dart';

import '../data/models.dart';
import 'family_screen.dart';
import 'manage_screen.dart';

/// Main screen inside one club. Step 1 has the Family tab for everyone and
/// the Manage tab for admins. Activities arrive in step 2.
class HomeScreen extends StatefulWidget {
  final Membership membership;
  const HomeScreen({super.key, required this.membership});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int _tab = 0;

  @override
  Widget build(BuildContext context) {
    final m = widget.membership;
    final pages = <Widget>[
      FamilyScreen(clubId: m.clubId),
      if (m.isAdmin) ManageScreen(clubId: m.clubId),
    ];
    final destinations = <NavigationDestination>[
      const NavigationDestination(
          icon: Icon(Icons.family_restroom), label: 'Family'),
      if (m.isAdmin)
        const NavigationDestination(
            icon: Icon(Icons.admin_panel_settings), label: 'Manage'),
    ];

    return Scaffold(
      appBar: AppBar(title: Text(m.clubName)),
      body: pages[_tab],
      bottomNavigationBar: destinations.length < 2
          ? null
          : NavigationBar(
              selectedIndex: _tab,
              onDestinationSelected: (i) => setState(() => _tab = i),
              destinations: destinations,
            ),
    );
  }
}
