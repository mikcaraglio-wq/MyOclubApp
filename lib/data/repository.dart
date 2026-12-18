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

  // ---- Athletes ----------------------------------------------------------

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
    // Own profile first, then children by name.
    list.sort((a, b) {
      if (a.relation != b.relation) return a.relation == 'self' ? -1 : 1;
      return a.fullName.compareTo(b.fullName);
    });
    return list;
  }

  /// Admin only: adds a person to a family, or changes one when [id] is set.
  Future<void> saveAthlete({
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
      'si_card': siCard,
      'medical_cert_expiry': _date(medicalCertExpiry),
      'category': category,
    };
    if (id == null) {
      await _db
          .from('athletes')
          .insert({...values, 'club_id': clubId, 'created_by': _uid});
    } else {
      await _db.from('athletes').update(values).eq('id', id);
    }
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
