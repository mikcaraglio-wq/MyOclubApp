import 'package:flutter/material.dart';

import '../data/models.dart';
import '../data/notification_repository.dart';
import '../l10n/l10n.dart';
import '../ui/dates.dart';
import '../ui/helpers.dart';
import '../ui/push.dart';
import 'activity_detail_screen.dart';
import 'trip_detail_screen.dart';

/// The inbox, with the notification settings on top. Opening it marks
/// everything as read. Returns 'family' when a message about
/// money was tapped, to show that tab.
class NotificationsScreen extends StatefulWidget {
  final Membership membership;
  const NotificationsScreen({super.key, required this.membership});

  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> {
  final _repo = NotificationRepo.instance;
  late Future<(List<AppNotification>, bool)> _data = _load();
  PushState? _push;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _loadPush();
  }

  /// The messages (those new now stay highlighted) and the activity setting.
  Future<(List<AppNotification>, bool)> _load() async {
    final list = await _repo.inbox(widget.membership.clubId);
    final activities = await _repo.notifyActivities();
    if (list.any((n) => !n.isRead)) {
      await _repo.markAllRead(widget.membership.clubId);
    }
    return (list, activities);
  }

  Future<void> _loadPush() async {
    final state = await Push.state();
    if (mounted) setState(() => _push = state);
  }

  Future<void> _togglePush(bool on) async {
    // First of all: the browser wants the question right after the tap.
    final Future<PushState> change = on ? Push.enable() : Push.disable();
    setState(() => _busy = true);
    try {
      final result = await change;
      // The question was closed, or the phone never showed it.
      if (on && result == PushState.off && mounted) {
        showInfo(context, tr('Permission was not given. Allow notifications for '
            'the browser in the phone settings, then try again.'));
      }
    } catch (e) {
      if (mounted) showError(context, e);
    }
    await _loadPush();
    if (mounted) setState(() => _busy = false);
  }

  Future<void> _toggleActivities(bool on) async {
    try {
      await _repo.setNotifyActivities(on);
      final (list, _) = await _data;
      if (mounted) setState(() { _data = Future.value((list, on)); });
    } catch (e) {
      if (mounted) showError(context, e);
    }
  }

  void _open(AppNotification n) {
    if (n.tab != null) {
      Navigator.pop(context, n.tab);
      return;
    }
    Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => n.tripId != null
          ? TripDetailScreen(membership: widget.membership, tripId: n.tripId!)
          : ActivityDetailScreen(
              membership: widget.membership, activityId: n.activityId!),
    ));
  }

  Widget _pushTile() => switch (_push) {
        null => const SizedBox.shrink(),
        PushState.on || PushState.off => SwitchListTile(
            title: Text(tr('Notifications on this device')),
            subtitle: Text(_busy
                ? tr('One moment… the first time this can take a minute')
                : tr('Also when the app is closed')),
            value: _push == PushState.on,
            onChanged: _busy ? null : _togglePush,
          ),
        PushState.blocked => ListTile(
            leading: const Icon(Icons.notifications_off_outlined),
            title: Text(tr('Notifications are blocked')),
            subtitle: Text(tr('Allow them for this site in the settings of the '
                'browser or phone, then open the app again.')),
          ),
        PushState.needsInstall => ListTile(
            leading: const Icon(Icons.ios_share),
            title: Text(tr('Get notifications on this iPhone or iPad')),
            subtitle: Text(tr('In Safari tap Share → Add to Home Screen, open '
                'MyOclub from there and come back to this page.')),
          ),
        PushState.unsupported => ListTile(
            leading: const Icon(Icons.notifications_off_outlined),
            title: Text(tr('No notifications on this device')),
            subtitle: Text(tr('You find the messages here when you open the app.')),
          ),
      };

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(tr('Notifications'))),
      body: FutureBuilder<(List<AppNotification>, bool)>(
        future: _data,
        builder: (context, snap) {
          if (snap.hasError) return Center(child: Text(errorText(snap.error!)));
          if (!snap.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          final (list, activities) = snap.data!;
          return ListView(children: [
            _pushTile(),
            SwitchListTile(
              title: Text(tr('Activities')),
              subtitle: Text(tr('When registration opens, and the day before it closes')),
              value: activities,
              onChanged: _toggleActivities,
            ),
            const Divider(),
            if (list.isEmpty)
              Padding(
                padding: const EdgeInsets.all(16),
                child: Text(tr('No messages yet.')),
              ),
            for (final n in list)
              ListTile(
                leading: Icon(
                  n.isRead ? Icons.notifications_none : Icons.notifications_active,
                  color: n.isRead ? null : Theme.of(context).colorScheme.primary,
                ),
                title: Text(n.title,
                    style: n.isRead
                        ? null
                        : const TextStyle(fontWeight: FontWeight.bold)),
                subtitle: Text([
                  if (n.body?.isNotEmpty ?? false) n.body!,
                  fmtDateTime(n.createdAt),
                ].join('\n')),
                trailing: n.opensSomething ? const Icon(Icons.chevron_right) : null,
                onTap: n.opensSomething ? () => _open(n) : null,
              ),
          ]);
        },
      ),
    );
  }
}
