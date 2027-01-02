import 'package:supabase_flutter/supabase_flutter.dart';

import '../l10n/l10n.dart';
import 'activity_models.dart' show newUuid;
import 'models.dart';

/// All database calls in one place. Security is enforced by the database
/// (row-level security), so these calls only return what the user may see.
class Repo {
  Repo._();
  static final Repo instance = Repo._();

  SupabaseClient get _db => Supabase.instance.client;
  String get _uid => _db.auth.currentUser!.id;

  // ---- Account -----------------------------------------------------------

  Future<bool> isPlatformAdmin() async {
    final rows =
        await _db.from('platform_admins').select('account_id').eq('account_id', _uid);
    return rows.isNotEmpty;
  }

  // ---- Member view (admins) ----------------------------------------------

  static const _memberViewHeader = 'x-member-view';

  /// From now on the database treats this admin as a normal member (see
  /// is_club_admin in 0017_member_view.sql). Asks the database whether it
  /// really does: otherwise the view would show things members can't see.
  Future<void> startMemberView(String clubId) async {
    _db.rest.headers[_memberViewHeader] = 'true';
    try {
      final admin = await _db.rpc('is_club_admin', params: {'p_club': clubId});
      if (admin != false) {
        throw Exception(tr('The member view needs the database update '
            '0017_member_view.sql.'));
      }
    } catch (_) {
      stopMemberView();
      rethrow;
    }
  }

  void stopMemberView() => _db.rest.headers.remove(_memberViewHeader);

  // ---- Clubs -------------------------------------------------------------

  Future<List<Membership>> myClubs() async {
    final rows = await _db
        .from('club_members')
        .select('role, clubs(id, name, language)')
        .eq('account_id', _uid);
    final list = rows.map(Membership.fromRow).toList();
    list.sort((a, b) => a.clubName.compareTo(b.clubName));
    return list;
  }

  Future<void> createClub(String name, String slug, String language) =>
      _db.rpc('create_club', params: {
        'p_name': name,
        'p_slug': slug,
        'p_language': language,
      });

  /// Renames the club. Only admins may (RLS policy clubs_update). Asking the
  /// row back makes a refused update fail loudly instead of doing nothing.
  Future<void> renameClub(String clubId, String name) => _db
      .from('clubs')
      .update({'name': name})
      .eq('id', clubId)
      .select('id')
      .single();

  /// Changes the language of the club (a key of `languages`). Same permission
  /// and same check as [renameClub].
  Future<void> setClubLanguage(String clubId, String language) => _db
      .from('clubs')
      .update({'language': language})
      .eq('id', clubId)
      .select('id')
      .single();

  // ---- Athletes ----------------------------------------------------------

  /// The account's own profile, the other parents of the family and the
  /// children.
  Future<List<Athlete>> myAthletes(String clubId) async {
    final rows = await _db
        .from('athlete_access')
        .select('relation, can_edit, athletes!inner(*, athlete_access(relation))')
        .eq('account_id', _uid)
        .eq('athletes.club_id', clubId);

    final ids = rows
        .map((r) => (r['athletes'] as Map<String, dynamic>)['id'] as String)
        .toList();
    final balances = ids.isEmpty
        ? <Map<String, dynamic>>[]
        : await _db.from('athlete_balances').select().inFilter('athlete_id', ids);
    final byId = {for (final b in balances) b['athlete_id'] as String: b};

    final list = rows.map((r) {
      final a = r['athletes'] as Map<String, dynamic>;
      return Athlete.fromRow(
        a,
        relation: r['relation'] as String,
        canEdit: r['can_edit'] as bool,
        balanceRow: byId[a['id']],
      );
    }).toList();
    // Own profile first, then the other parents, then children, by name.
    const order = ['self', 'partner', 'guardian'];
    list.sort((a, b) {
      final c = order.indexOf(a.relation!).compareTo(order.indexOf(b.relation!));
      if (c != 0) return c;
      return a.fullName.compareTo(b.fullName);
    });
    return list;
  }

  /// Admin only: everyone in the club, by surname.
  Future<List<Athlete>> clubPeople(String clubId) async {
    final rows = await _db
        .from('athletes')
        .select()
        .eq('club_id', clubId)
        .order('last_name')
        .order('first_name');
    return rows.map(Athlete.fromRow).toList();
  }

  /// Admin only: everyone in the club by id (for reports).
  Future<Map<String, Athlete>> clubPeopleById(String clubId) async =>
      {for (final a in await clubPeople(clubId)) a.id: a};

  /// Admin only: the right for the club waiver chosen by an admin. Null =
  /// default (juniors, see [isJunior]).
  Future<bool?> clubWaiver(String athleteId) async {
    final row = await _db
        .from('athlete_admin')
        .select('club_waiver')
        .eq('athlete_id', athleteId)
        .maybeSingle();
    return row?['club_waiver'] as bool?;
  }

  /// Admin only. Null = back to the default.
  Future<void> setClubWaiver(String athleteId, bool? value) => value == null
      ? _db.from('athlete_admin').delete().eq('athlete_id', athleteId)
      : _db
          .from('athlete_admin')
          .upsert({'athlete_id': athleteId, 'club_waiver': value});

  /// Admin only: adds a person to a family, or changes one when [id] is set.
  /// Returns the person's id.
  Future<String> saveAthlete({
    String? id,
    required String clubId,
    required String familyId,
    required String familyRole,
    required bool participates,
    required String firstName,
    required String lastName,
    int? birthYear,
    String? sex,
    String? federationNumber,
    required String membership,
    String? address,
    String? phone,
    String? email,
    String? siCard,
    DateTime? medicalCertExpiry,
    String? category,
  }) async {
    final values = {
      'family_id': familyId,
      'family_role': familyRole,
      'participates': participates,
      'first_name': firstName,
      'last_name': lastName,
      'birth_year': birthYear,
      'sex': sex,
      'federation_number': federationNumber,
      'membership': membership,
      'address': address,
      'phone': phone,
      'email': email,
      'si_card': siCard,
      'medical_cert_expiry': _date(medicalCertExpiry),
      'category': category,
    };
    if (id == null) {
      final row = await _db
          .from('athletes')
          .insert({...values, 'club_id': clubId, 'created_by': _uid})
          .select('id')
          .single();
      return row['id'] as String;
    }
    await _db.from('athletes').update(values).eq('id', id);
    return id;
  }

  /// The one profile field members may change (own or their children's).
  Future<void> updateSiCard(String athleteId, String siCard) =>
      _db.rpc('update_si_card',
          params: {'p_athlete': athleteId, 'p_si_card': siCard});

  // ---- Login links -------------------------------------------------------

  /// Returns the token for a one-time login link (see inviteLink()).
  Future<String> createProfileLink(String athleteId) async {
    final token = await _db
        .rpc('create_profile_link', params: {'p_athlete': athleteId});
    return token as String;
  }

  /// Null when the link is used, expired or replaced. Works before login.
  Future<ProfileInvite?> previewProfileLink(String token) async {
    final rows = await _db
        .rpc('preview_profile_link', params: {'p_token': token}) as List;
    return rows.isEmpty
        ? null
        : ProfileInvite.fromRow(token, rows.first as Map<String, dynamic>);
  }

  Future<void> acceptProfileLink(String token) =>
      _db.rpc('accept_profile_link', params: {'p_token': token});

  Future<void> disconnectLogin(String athleteId) =>
      _db.rpc('disconnect_profile_login', params: {'p_athlete': athleteId});

  // ---- Admin: families and members ---------------------------------------

  static const _familyColumns = 'id, name, athletes(*, '
      'athlete_access(relation), invites(revoked, uses, expires_at))';

  Future<List<Family>> families(String clubId) async {
    final rows = await _db
        .from('families')
        .select(_familyColumns)
        .eq('club_id', clubId)
        .order('name', ascending: true);
    return rows.map(Family.fromRow).toList();
  }

  Future<Family> family(String familyId) async => Family.fromRow(await _db
      .from('families')
      .select(_familyColumns)
      .eq('id', familyId)
      .single());

  Future<Family> createFamily(String clubId, String name) async =>
      Family.fromRow(await _db
          .from('families')
          .insert({'club_id': clubId, 'name': name})
          .select('id, name')
          .single());

  Future<void> renameFamily(String familyId, String name) =>
      _db.from('families').update({'name': name}).eq('id', familyId);

  /// Admin only: moves a person to another family. Parents' access to the
  /// children follows by itself (trigger athletes_family_update).
  Future<void> moveToFamily(String athleteId, String familyId) => _db
      .from('athletes')
      .update({'family_id': familyId})
      .eq('id', athleteId)
      .select('id')
      .single();

  Future<List<ClubMember>> clubMembers(String clubId) async {
    final rows = await _db
        .from('club_members')
        .select('account_id, role, accounts(display_name, email)')
        .eq('club_id', clubId);
    final list = rows.map(ClubMember.fromRow).toList();
    list.sort((a, b) => a.displayName.compareTo(b.displayName));
    return list;
  }

  Future<void> setMemberRole(String clubId, String accountId, String role) =>
      _db
          .from('club_members')
          .update({'role': role})
          .eq('club_id', clubId)
          .eq('account_id', accountId);

  // ---- Club balance --------------------------------------------------------

  /// Entries of the given people, newest first (pending and rejected too).
  Future<List<LedgerEntry>> ledger(List<String> athleteIds) async {
    if (athleteIds.isEmpty) return [];
    final rows = await _db
        .from('ledger_entries')
        .select()
        .inFilter('athlete_id', athleteIds)
        .order('created_at', ascending: false);
    return rows.map(LedgerEntry.fromRow).toList();
  }

  /// Budget amounts of a trip or activity for the given people.
  Future<List<LedgerEntry>> budgetEntries(
      {String? tripId, String? activityId, required List<String> athleteIds}) async {
    if (athleteIds.isEmpty) return [];
    var q = _db
        .from('ledger_entries')
        .select()
        .inFilter('athlete_id', athleteIds)
        .not('budget_id', 'is', null);
    q = tripId != null ? q.eq('trip_id', tripId) : q.eq('activity_id', activityId!);
    final rows = await q;
    return rows.map(LedgerEntry.fromRow).toList();
  }

  /// Admin only: every person's balance, athlete id → (approved, pending).
  Future<Map<String, (double, double)>> clubBalances(String clubId) async {
    final rows = await _db.from('athlete_balances').select().eq('club_id', clubId);
    double n(Object? v) => v is num ? v.toDouble() : double.tryParse('$v') ?? 0;
    return {
      for (final r in rows)
        r['athlete_id'] as String: (n(r['balance']), n(r['pending'])),
    };
  }

  /// Admin only: every entry of the club balance with the person's name, and
  /// the titles of the activities and trips they belong to (id → title).
  Future<(List<LedgerEntry>, Map<String, String>)> clubLedger(String clubId) async {
    final rows = await _db
        .from('ledger_entries')
        .select('*, athletes(first_name, last_name), '
            'activities!ledger_entries_activity_id_fkey(title), '
            'trips!ledger_entries_trip_id_fkey(title)')
        .eq('club_id', clubId)
        .order('created_at');
    final titles = <String, String>{};
    for (final r in rows) {
      final act = r['activities'] as Map<String, dynamic>?;
      final trip = r['trips'] as Map<String, dynamic>?;
      if (act != null) titles[r['activity_id'] as String] = act['title'] as String;
      if (trip != null) titles[r['trip_id'] as String] = trip['title'] as String;
    }
    return (rows.map(LedgerEntry.fromRow).toList(), titles);
  }

  /// "I've paid": a pending payment for each person (amount > 0 = paid),
  /// grouped, for an admin to approve.
  Future<void> reportPayment(String clubId, Map<String, double> amounts, String? note) async {
    final group = newUuid();
    await _db.from('ledger_entries').insert([
      for (final e in amounts.entries)
        if (e.value > 0)
          {
            'club_id': clubId,
            'athlete_id': e.key,
            'kind': 'payment',
            'amount': -e.value,
            'status': 'pending',
            'description': note,
            'payment_group': group,
            'created_by': _uid,
          },
    ]);
  }

  /// Admin: payments members reported, oldest first.
  Future<List<LedgerEntry>> pendingPayments(String clubId) async {
    final rows = await _db
        .from('ledger_entries')
        .select('*, athletes(first_name, last_name)')
        .eq('club_id', clubId)
        .eq('status', 'pending')
        .order('created_at');
    return rows.map(LedgerEntry.fromRow).toList();
  }

  /// Admin: approve or reject a pending entry.
  Future<void> decidePayment(String entryId, bool approve) =>
      _db.from('ledger_entries').update({
        'status': approve ? 'approved' : 'rejected',
        'approved_by': _uid,
        'approved_at': DateTime.now().toUtc().toIso8601String(),
      }).eq('id', entryId);

  /// Admin: a payment received (e.g. cash), approved at once.
  Future<void> recordPayment(String clubId, String athleteId, double amount, String? note) =>
      _db.from('ledger_entries').insert({
        'club_id': clubId,
        'athlete_id': athleteId,
        'kind': 'payment',
        'amount': -amount,
        'status': 'approved',
        'description': note,
        'created_by': _uid,
        'approved_by': _uid,
        'approved_at': DateTime.now().toUtc().toIso8601String(),
      });

  // ---- Admin: deleting -----------------------------------------------------

  /// Deletes a profile with its registrations. The database refuses it when
  /// the person has entries in the club balance.
  Future<void> deletePerson(String athleteId) =>
      _db.rpc('delete_person', params: {'p_athlete': athleteId});

  /// Only an empty family can be deleted.
  Future<void> deleteFamily(String familyId) =>
      _db.from('families').delete().eq('id', familyId);

  /// The login leaves the club and loses access to its profiles.
  Future<void> removeClubMember(String clubId, String accountId) => _db.rpc(
      'remove_club_member', params: {'p_club': clubId, 'p_account': accountId});

  static String? _date(DateTime? d) => d == null
      ? null
      : '${d.year.toString().padLeft(4, '0')}-'
          '${d.month.toString().padLeft(2, '0')}-'
          '${d.day.toString().padLeft(2, '0')}';
}
