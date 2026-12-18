double _toDouble(dynamic v) =>
    v == null ? 0 : (v is num ? v.toDouble() : double.parse(v.toString()));

class Membership {
  final String clubId;
  final String clubName;
  final String role;

  const Membership({
    required this.clubId,
    required this.clubName,
    required this.role,
  });

  bool get isAdmin => role == 'admin';

  factory Membership.fromRow(Map<String, dynamic> row) {
    final club = row['clubs'] as Map<String, dynamic>;
    return Membership(
      clubId: club['id'] as String,
      clubName: club['name'] as String,
      role: row['role'] as String,
    );
  }
}

class Athlete {
  final String id;
  final String clubId;
  final String firstName;
  final String lastName;
  final int? birthYear;
  final String? federationNumber;
  final String? siCard;
  final DateTime? medicalCertExpiry;
  final String? category;

  /// How the current account relates to this athlete: 'self' or 'guardian'.
  final String? relation;
  final bool canEdit;

  /// Approved balance: positive = owes the club, negative = credit.
  final double balance;
  final double pending;

  const Athlete({
    required this.id,
    required this.clubId,
    required this.firstName,
    required this.lastName,
    this.birthYear,
    this.federationNumber,
    this.siCard,
    this.medicalCertExpiry,
    this.category,
    this.relation,
    this.canEdit = false,
    this.balance = 0,
    this.pending = 0,
  });

  String get fullName => '$firstName $lastName';

  factory Athlete.fromRow(
    Map<String, dynamic> a, {
    String? relation,
    bool canEdit = false,
    Map<String, dynamic>? balanceRow,
  }) {
    final expiry = a['medical_cert_expiry'] as String?;
    return Athlete(
      id: a['id'] as String,
      clubId: a['club_id'] as String,
      firstName: a['first_name'] as String,
      lastName: a['last_name'] as String,
      birthYear: a['birth_year'] as int?,
      federationNumber: a['federation_number'] as String?,
      siCard: a['si_card'] as String?,
      medicalCertExpiry: expiry == null ? null : DateTime.parse(expiry),
      category: a['category'] as String?,
      relation: relation,
      canEdit: canEdit,
      balance: _toDouble(balanceRow?['balance']),
      pending: _toDouble(balanceRow?['pending']),
    );
  }
}

class Invite {
  final String id;
  final String code;
  final String role;
  final DateTime expiresAt;
  final bool revoked;
  final int uses;
  final int? maxUses;

  const Invite({
    required this.id,
    required this.code,
    required this.role,
    required this.expiresAt,
    required this.revoked,
    required this.uses,
    this.maxUses,
  });

  bool get isActive =>
      !revoked &&
      expiresAt.isAfter(DateTime.now()) &&
      (maxUses == null || uses < maxUses!);

  factory Invite.fromRow(Map<String, dynamic> r) => Invite(
        id: r['id'] as String,
        code: r['code'] as String,
        role: r['role'] as String,
        expiresAt: DateTime.parse(r['expires_at'] as String),
        revoked: r['revoked'] as bool,
        uses: r['uses'] as int,
        maxUses: r['max_uses'] as int?,
      );
}

class ClubMember {
  final String accountId;
  final String displayName;
  final String? email;
  final String role;

  const ClubMember({
    required this.accountId,
    required this.displayName,
    required this.role,
    this.email,
  });

  factory ClubMember.fromRow(Map<String, dynamic> r) {
    final acc = (r['accounts'] as Map<String, dynamic>?) ?? const {};
    final name = (acc['display_name'] as String?) ?? '';
    return ClubMember(
      accountId: r['account_id'] as String,
      displayName: name.isEmpty ? ((acc['email'] as String?) ?? '?') : name,
      email: acc['email'] as String?,
      role: r['role'] as String,
    );
  }
}
