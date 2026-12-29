import 'package:supabase_flutter/supabase_flutter.dart';

/// One message of the inbox (written by the database, see
/// 0022_notifications.sql).
class AppNotification {
  final String title;
  final String? body;
  final bool isRead;
  final DateTime createdAt;

  /// What a tap opens: an activity, a trip or the 'family' tab.
  final String? activityId;
  final String? tripId;
  final String? tab;

  const AppNotification({
    required this.title,
    this.body,
    this.isRead = false,
    required this.createdAt,
    this.activityId,
    this.tripId,
    this.tab,
  });

  bool get opensSomething => activityId != null || tripId != null || tab != null;

  factory AppNotification.fromRow(Map<String, dynamic> r) {
    final data = r['data'] as Map<String, dynamic>? ?? const {};
    return AppNotification(
      title: r['title'] as String,
      body: r['body'] as String?,
      isRead: r['read_at'] != null,
      createdAt: DateTime.parse(r['created_at'] as String).toLocal(),
      activityId: data['activity_id'] as String?,
      tripId: data['trip_id'] as String?,
      tab: data['tab'] as String?,
    );
  }
}

/// Database calls for the inbox, the notification settings and the devices
/// that receive push notifications.
class NotificationRepo {
  NotificationRepo._();
  static final NotificationRepo instance = NotificationRepo._();

  SupabaseClient get _db => Supabase.instance.client;
  String get _uid => _db.auth.currentUser!.id;

  // ---- Inbox ---------------------------------------------------------------

  /// The latest 100, newest first.
  Future<List<AppNotification>> inbox(String clubId) async {
    final rows = await _db
        .from('notifications')
        .select()
        .eq('club_id', clubId)
        .order('created_at', ascending: false)
        .limit(100);
    return rows.map(AppNotification.fromRow).toList();
  }

  Future<int> unreadCount(String clubId) => _db
      .from('notifications')
      .count(CountOption.exact)
      .eq('club_id', clubId)
      .isFilter('read_at', null);

  Future<void> markAllRead(String clubId) => _db
      .from('notifications')
      .update({'read_at': DateTime.now().toUtc().toIso8601String()})
      .eq('club_id', clubId)
      .isFilter('read_at', null);

  // ---- Settings ------------------------------------------------------------

  /// Whether this person wants to hear about registrations that open or
  /// are about to close.
  Future<bool> notifyActivities() async {
    final row = await _db
        .from('accounts')
        .select('notify_activities')
        .eq('id', _uid)
        .single();
    return row['notify_activities'] as bool;
  }

  Future<void> setNotifyActivities(bool on) =>
      _db.from('accounts').update({'notify_activities': on}).eq('id', _uid);

  // ---- This device ---------------------------------------------------------

  /// The push address of this device, once it is linked to the person signed in.
  String? _device;

  Future<void> saveDevice(String token, String p256dh, String auth) async {
    await _db.rpc('save_push_token',
        params: {'p_token': token, 'p_p256dh': p256dh, 'p_auth': auth});
    _device = token;
  }

  /// This device gets no more notifications for the person signed in. Called
  /// before signing out.
  Future<void> forgetDevice() async {
    final token = _device;
    if (token == null) return;
    await _db.from('push_tokens').delete().eq('token', token);
    _device = null;
  }
}
