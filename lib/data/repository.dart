import 'package:supabase_flutter/supabase_flutter.dart';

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

  // ---- Clubs -------------------------------------------------------------

  Future<List<Membership>> myClubs() async {
    final rows = await _db
        .from('club_members')
        .select('role, clubs(id, name)')
        .eq('account_id', _uid);
    final list = rows.map(Membership.fromRow).toList();
    list.sort((a, b) => a.clubName.compareTo(b.clubName));
    return list;
  }

  Future<void> createClub(String name, String slug) =>
      _db.rpc('create_club', params: {'p_name': name, 'p_slug': slug});

  Future<void> joinClub(String code) =>
      _db.rpc('join_club', params: {'p_code': code});

  // ---- Athletes ----------------------------------------------------------

  Future<List<Athlete>> myAthletes(String clubId) async {
    final rows = await _db
        .from('athlete_access')
        .select('relation, can_edit, athletes!inner(*)')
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
    // Own profile first, then children by name.
    list.sort((a, b) {
      if (a.relation != b.relation) return a.relation == 'self' ? -1 : 1;
      return a.fullName.compareTo(b.fullName);
    });
    return list;
  }

  Future<void> createAthlete({
    required String clubId,
    required String relation,
    required String firstName,
    required String lastName,
    int? birthYear,
    String? federationNumber,
    String? siCard,
    DateTime? medicalCertExpiry,
    String? category,
  }) =>
      _db.rpc('create_athlete', params: {
        'p_club': clubId,
        'p_first_name': firstName,
        'p_last_name': lastName,
        'p_relation': relation,
        'p_birth_year': birthYear,
        'p_federation_number': federationNumber,
        'p_si_card': siCard,
        'p_medical_cert_expiry': _date(medicalCertExpiry),
        'p_category': category,
      });

  Future<void> updateAthlete(
    String athleteId, {
    required String firstName,
    required String lastName,
    int? birthYear,
    String? federationNumber,
    String? siCard,
    DateTime? medicalCertExpiry,
    String? category,
  }) =>
      _db.from('athletes').update({
        'first_name': firstName,
        'last_name': lastName,
        'birth_year': birthYear,
        'federation_number': federationNumber,
        'si_card': siCard,
        'medical_cert_expiry': _date(medicalCertExpiry),
        'category': category,
      }).eq('id', athleteId);

  /// relation 'self' = code for the athlete's own login (e.g. a child),
  /// 'guardian' = code for another parent.
  Future<String> createAthleteLinkCode(String athleteId, String relation) async {
    final code = await _db.rpc('create_athlete_link_code',
        params: {'p_athlete': athleteId, 'p_relation': relation});
    return code as String;
  }

  Future<void> redeemAthleteLinkCode(String code) =>
      _db.rpc('redeem_athlete_link_code', params: {'p_code': code});

  // ---- Admin: invites and members ----------------------------------------

  Future<String> createClubInvite(String clubId, {String role = 'member'}) async {
    final code = await _db.rpc('create_club_invite',
        params: {'p_club': clubId, 'p_role': role});
    return code as String;
  }

  Future<List<Invite>> clubInvites(String clubId) async {
    final rows = await _db
        .from('invites')
        .select()
        .eq('club_id', clubId)
        .eq('kind', 'club')
        .order('created_at', ascending: false);
    return rows.map(Invite.fromRow).toList();
  }

  Future<void> revokeInvite(String inviteId) =>
      _db.from('invites').update({'revoked': true}).eq('id', inviteId);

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

  static String? _date(DateTime? d) => d == null
      ? null
      : '${d.year.toString().padLeft(4, '0')}-'
          '${d.month.toString().padLeft(2, '0')}-'
          '${d.day.toString().padLeft(2, '0')}';
}
