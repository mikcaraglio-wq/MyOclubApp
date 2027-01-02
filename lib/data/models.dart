import '../l10n/l10n.dart';

double _toDouble(dynamic v) =>
    v == null ? 0 : (v is num ? v.toDouble() : double.parse(v.toString()));

class Membership {
  final String clubId;
  final String clubName;

  /// Language of the club: a key of [languages].
  final String language;
  final String role;

  const Membership({
    required this.clubId,
    required this.clubName,
    required this.language,
    required this.role,
  });

  bool get isAdmin => role == 'admin';

  /// The same membership with a new club name (after a rename).
  Membership withClubName(String name) =>
      Membership(clubId: clubId, clubName: name, language: language, role: role);

  /// The same membership after the club changed its language.
  Membership withLanguage(String code) =>
      Membership(clubId: clubId, clubName: clubName, language: code, role: role);

  /// The same membership without admin rights (for "View as a member").
  Membership asMember() =>
      Membership(clubId: clubId, clubName: clubName, language: language, role: 'member');

  factory Membership.fromRow(Map<String, dynamic> row) {
    final club = row['clubs'] as Map<String, dynamic>;
    return Membership(
      clubId: club['id'] as String,
      clubName: club['name'] as String,
      language: club['language'] as String,
      role: row['role'] as String,
    );
  }
}

/// Juniors run in M/W20 or younger: the age reached in [year] counts. They
/// have the right for the club waiver unless an admin chose otherwise.
bool isJunior(int? birthYear, int year) => birthYear != null && year - birthYear <= 20;

/// Whether a person has connected a login to their profile.
enum LoginStatus { none, linkSent, connected }

/// A person in the club. Parents who don't compete are also stored here,
/// with [participates] = false.
class Athlete {
  final String id;
  final String clubId;
  final String firstName;
  final String lastName;
  final int? birthYear;

  /// 'M' or 'W', as in the race categories; needed to propose a category.
  final String? sex;
  final String? federationNumber;

  /// How they belong to the club: a key of [membershipLabels]. Set by admins.
  final String? membership;

  /// Home address, free text. Admins and the family only.
  final String? address;

  /// Contact phone and email for the club (for a child, usually a parent's).
  /// Not the login email. Admins and the family only.
  final String? phone;
  final String? email;
  final String? siCard;
  final DateTime? medicalCertExpiry;
  final String? category;

  final String? familyId;

  /// 'parent' (any adult who manages themselves) or 'child'.
  final String familyRole;

  /// False for parents who don't take part in activities.
  final bool participates;

  /// Only filled in when the query includes access rows (and, for admins,
  /// invites).
  final LoginStatus login;

  /// How the current account relates to this athlete: 'self', 'guardian' (of
  /// a child) or 'partner' (another parent of the family).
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
    this.sex,
    this.federationNumber,
    this.membership,
    this.address,
    this.phone,
    this.email,
    this.siCard,
    this.medicalCertExpiry,
    this.category,
    this.familyId,
    this.familyRole = 'parent',
    this.participates = true,
    this.login = LoginStatus.none,
    this.relation,
    this.canEdit = false,
    this.balance = 0,
    this.pending = 0,
  });

  String get fullName => '$firstName $lastName'.trim();
  bool get isChild => familyRole == 'child';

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
      sex: a['sex'] as String?,
      federationNumber: a['federation_number'] as String?,
      membership: a['membership'] as String?,
      address: a['address'] as String?,
      phone: a['phone'] as String?,
      email: a['email'] as String?,
      siCard: a['si_card'] as String?,
      medicalCertExpiry: expiry == null ? null : DateTime.parse(expiry),
      category: a['category'] as String?,
      familyId: a['family_id'] as String?,
      familyRole: a['family_role'] as String? ?? 'parent',
      participates: a['participates'] as bool? ?? true,
      login: _loginStatus(a),
      relation: relation,
      canEdit: canEdit,
      balance: _toDouble(balanceRow?['balance']),
      pending: _toDouble(balanceRow?['pending']),
    );
  }
}

LoginStatus _loginStatus(Map<String, dynamic> a) {
  final access = (a['athlete_access'] as List?) ?? const [];
  if (access.any((r) => r['relation'] == 'self')) return LoginStatus.connected;
  final invites = (a['invites'] as List?) ?? const [];
  final open = invites.any((i) =>
      i['revoked'] == false &&
      (i['uses'] as int) == 0 &&
      DateTime.parse(i['expires_at'] as String).isAfter(DateTime.now()));
  return open ? LoginStatus.linkSent : LoginStatus.none;
}

class Family {
  final String id;
  final String name;

  /// Parents first, then children, each by name.
  final List<Athlete> people;

  const Family({required this.id, required this.name, this.people = const []});

  factory Family.fromRow(Map<String, dynamic> r) {
    final people = ((r['athletes'] as List?) ?? const [])
        .map((a) => Athlete.fromRow(a as Map<String, dynamic>))
        .toList()
      ..sort((a, b) => a.isChild != b.isChild
          ? (a.isChild ? 1 : -1)
          : a.fullName.compareTo(b.fullName));
    return Family(
        id: r['id'] as String, name: r['name'] as String, people: people);
  }
}

/// What an invited person sees before connecting their login.
class ProfileInvite {
  final String token;
  final String fullName;
  final String clubName;

  const ProfileInvite({
    required this.token,
    required this.fullName,
    required this.clubName,
  });

  factory ProfileInvite.fromRow(String token, Map<String, dynamic> r) =>
      ProfileInvite(
        token: token,
        fullName: '${r['first_name']} ${r['last_name']}'.trim(),
        clubName: r['club_name'] as String,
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

/// Values of athletes.membership, as shown in the app.
Map<String, String> get membershipLabels => {
  'competitive': tr('Club athlete, competitive'),
  'non_competitive': tr('Club athlete, non-competitive'),
  'other': tr('Other'),
};

Map<String, String> get ledgerKinds => {
  'fee': tr('To pay'),
  'late_fee': tr('Late cancellation'),
  'waiver': tr('Waiver'),
  'discount': tr('Discount'),
  'payment': tr('Payment'),
  'refund': tr('Refund'),
  'credit': tr('Credit'),
  'travel_expense': tr('Travel expense'),
  'adjustment': tr('Adjustment'),
};

/// One entry of the club balance. amount > 0 = the person owes the club,
/// amount < 0 = credit (payment received, money the club owes them).
class LedgerEntry {
  final String id;
  final String athleteId;
  final String kind;
  final double amount;
  final String status; // pending, approved, rejected
  final String? description;
  final Map<String, dynamic> details;
  final String? activityId;
  final String? tripId;
  final DateTime createdAt;

  /// Filled in the admin list only.
  final String? athleteName;

  const LedgerEntry({
    required this.id,
    required this.athleteId,
    required this.kind,
    required this.amount,
    required this.status,
    required this.createdAt,
    this.description,
    this.details = const {},
    this.activityId,
    this.tripId,
    this.athleteName,
  });

  factory LedgerEntry.fromRow(Map<String, dynamic> r) {
    final a = r['athletes'] as Map<String, dynamic>?;
    return LedgerEntry(
      id: r['id'] as String,
      athleteId: r['athlete_id'] as String,
      kind: r['kind'] as String,
      amount: _toDouble(r['amount']),
      status: r['status'] as String,
      description: r['description'] as String?,
      details: (r['details'] as Map<String, dynamic>?) ?? const {},
      activityId: r['activity_id'] as String?,
      tripId: r['trip_id'] as String?,
      createdAt: DateTime.parse(r['created_at'] as String).toLocal(),
      athleteName: a == null ? null : '${a['last_name']} ${a['first_name']}',
    );
  }
}
