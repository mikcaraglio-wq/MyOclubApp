import 'package:flutter/material.dart';

import '../data/models.dart';
import '../data/notification_repository.dart';
import '../data/repository.dart';
import '../l10n/l10n.dart';
import '../ui/helpers.dart';
import 'activities_screen.dart';
import 'family_screen.dart';
import 'manage_screen.dart';
import 'notifications_screen.dart';

/// Main screen inside one club: Activities, Family and (for admins) Manage.
class HomeScreen extends StatefulWidget {
  final Membership membership;
  const HomeScreen({super.key, required this.membership});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int _tab = 0;

  /// Messages not read yet, shown on the bell. Counted when the club opens,
  /// when changing tab and when coming back to the app.
  int _unread = 0;
  late final AppLifecycleListener _lifecycle;

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(onResume: _countUnread);
    _countUnread();
  }

  Future<void> _countUnread() async {
    try {
      final n = await NotificationRepo.instance.unreadCount(_m.clubId);
      if (mounted) setState(() => _unread = n);
    } catch (_) {
      // Only a number on the bell: try again next time.
    }
  }

  Future<void> _openNotifications(Membership m) async {
    final tab = await Navigator.of(context).push<String>(MaterialPageRoute(
      builder: (_) => NotificationsScreen(membership: m),
    ));
    if (!mounted) return;
    if (tab == 'family') setState(() => _tab = 1);
    _countUnread();
  }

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
    _lifecycle.dispose();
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
          language: m.language,
          onRenamed: (name) => setState(() => _m = m.withClubName(name)),
          onLanguageChanged: (code) {
            setState(() => _m = m.withLanguage(code));
            setLanguage(code);
          },
        ),
    ];
    return Scaffold(
      appBar: AppBar(
        title: Text(m.clubName),
        actions: [
          IconButton(
            tooltip: tr('Notifications'),
            icon: Badge.count(
              count: _unread,
              isLabelVisible: _unread > 0,
              child: const Icon(Icons.notifications_outlined),
            ),
            onPressed: () => _openNotifications(m),
          ),
          if (m.isAdmin)
            IconButton(
              tooltip: tr('View as a member'),
              icon: const Icon(Icons.visibility_outlined),
              onPressed: _switching ? null : _startMemberView,
            ),
          IconButton(
            tooltip: tr('Sign out'),
            icon: const Icon(Icons.logout),
            onPressed: () => signOut(context),
          ),
        ],
      ),
      body: Column(children: [
        if (_memberView)
          MaterialBanner(
            leading: const Icon(Icons.visibility_outlined),
            content: Text(tr('You see the app as a member. '
                'What you register or change is real.')),
            actions: [
              TextButton(
                  onPressed: _stopMemberView, child: Text(tr('Back to admin'))),
            ],
          ),
        Expanded(child: pages[_tab]),
      ]),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tab,
        onDestinationSelected: (i) {
          setState(() => _tab = i);
          _countUnread();
        },
        destinations: [
          NavigationDestination(icon: const Icon(Icons.event), label: tr('Activities')),
          NavigationDestination(icon: const Icon(Icons.family_restroom), label: tr('Family')),
          if (m.isAdmin)
            NavigationDestination(
                icon: const Icon(Icons.admin_panel_settings), label: tr('Manage')),
        ],
      ),
    );
  }
}
