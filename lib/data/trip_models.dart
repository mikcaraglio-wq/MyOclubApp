import 'activity_models.dart';
import 'travel_models.dart';

DateTime? _date(dynamic v) => v == null ? null : DateTime.parse(v as String).toLocal();

String? _iso(DateTime? d) => d?.toUtc().toIso8601String();

/// A journey with one or more races (e.g. Coppa Italia 1 and 2). Registration
/// dates and status are the trip's and apply to all its races.
class Trip {
  String? id;
  String clubId;
  String title;
  String? description;
  String? location;

  /// Null = open as soon as the trip is published.
  DateTime? regOpens;

  /// Null = automatic: see [closes].
  DateTime? regCloses;
  String status;

  /// Whether the registration asks about travel and accommodation.
  bool askTravel;
  bool askAccommodation;

  /// Remind families that haven't answered, the day before registration closes.
  bool remindRegistration;
  DateTime createdAt;

  /// The races, by date.
  List<Activity> races;

  Trip({
    this.id,
    required this.clubId,
    this.title = '',
    this.description,
    this.location,
    this.regOpens,
    this.regCloses,
    this.status = 'draft',
    this.askTravel = true,
    this.askAccommodation = true,
    this.remindRegistration = true,
    DateTime? createdAt,
    List<Activity>? races,
  })  : createdAt = createdAt ?? DateTime.now(),
        races = races ?? [];

  DateTime? get firstDay => races.isEmpty ? null : races.first.startsAt;
  DateTime? get lastDay =>
      races.isEmpty ? null : races.map((r) => r.endsAt ?? r.startsAt).reduce((a, b) => a.isAfter(b) ? a : b);

  /// When registration closes by default: the competition rule applied to the
  /// first race (9 days before, or the day before if it was less than 10 days
  /// away when the trip was created). The database uses the same rule.
  DateTime? get automaticCloses => firstDay == null
      ? null
      : defaultRegistrationDates(firstDay!, createdAt).closes;

  DateTime? get closes => regCloses ?? automaticCloses;

  bool get registrationOpenNow {
    final now = DateTime.now();
    if (status != 'open') return false;
    if (regOpens != null && now.isBefore(regOpens!)) return false;
    final c = closes;
    if (c != null && now.isAfter(c)) return false;
    return true;
  }

  bool get isClosedForChanges => closes != null && DateTime.now().isAfter(closes!);

  factory Trip.fromRow(Map<String, dynamic> r) {
    final races = ((r['activities'] as List?) ?? const [])
        .map((a) => Activity.fromRow(a as Map<String, dynamic>))
        .toList()
      ..sort((a, b) => a.startsAt.compareTo(b.startsAt));
    return Trip(
      id: r['id'] as String,
      clubId: r['club_id'] as String,
      title: r['title'] as String,
      description: r['description'] as String?,
      location: r['location'] as String?,
      regOpens: _date(r['reg_opens']),
      regCloses: _date(r['reg_closes']),
      status: r['status'] as String,
      askTravel: r['ask_travel'] as bool? ?? true,
      askAccommodation: r['ask_accommodation'] as bool? ?? true,
      remindRegistration: r['remind_registration'] as bool? ?? true,
      createdAt: _date(r['created_at']) ?? DateTime.now(),
      races: races,
    );
  }

  Map<String, dynamic> toRow() => {
        if (id != null) 'id': id,
        'club_id': clubId,
        'title': title,
        'description': description,
        'location': location,
        'reg_opens': _iso(regOpens),
        'reg_closes': _iso(regCloses),
        'status': status,
        'ask_travel': askTravel,
        'ask_accommodation': askAccommodation,
        'remind_registration': remindRegistration,
      };
}

/// One person's registration for a trip (their own family's rows).
class TripRegistration {
  final String tripId;
  final String athleteId;
  final String status;
  final TravelAnswers travel;
  final String? notes;
  final String? adminNote;

  const TripRegistration({
    required this.tripId,
    required this.athleteId,
    required this.status,
    this.travel = const TravelAnswers(),
    this.notes,
    this.adminNote,
  });

  bool get isActive => status == 'registered';

  factory TripRegistration.fromRow(Map<String, dynamic> r) => TripRegistration(
        tripId: r['trip_id'] as String,
        athleteId: r['athlete_id'] as String,
        status: r['status'] as String,
        travel: TravelAnswers.fromRow(r),
        notes: r['notes'] as String?,
        adminNote: r['admin_note'] as String?,
      );
}

/// A person in "Who's coming" of a trip.
class TripPerson {
  final String athleteId;
  final String name;

  /// Travel, accommodation and the Direttivo note: filled by the server for
  /// admins only.
  final TravelAnswers travel;
  final String? notes;
  final String? adminNote;

  /// race id → category
  final Map<String, String?> races;

  const TripPerson({
    required this.athleteId,
    required this.name,
    this.travel = const TravelAnswers(),
    this.notes,
    this.adminNote,
    this.races = const {},
  });

  factory TripPerson.fromRow(Map<String, dynamic> r) => TripPerson(
        athleteId: r['athlete_id'] as String,
        name: '${r['first_name']} ${r['last_name']}',
        travel: TravelAnswers.fromRow(r),
        notes: r['notes'] as String?,
        adminNote: r['admin_note'] as String?,
        races: {
          for (final x in (r['races'] as List? ?? const []).cast<Map<String, dynamic>>())
            x['activity'] as String: x['category'] as String?,
        },
      );
}

/// What a person runs in one race of a trip, as sent to register_trip.
class RaceChoice {
  final String activityId;
  final String? category;
  const RaceChoice(this.activityId, this.category);

  Map<String, dynamic> toJson() => {'activity': activityId, 'category': category};
}
