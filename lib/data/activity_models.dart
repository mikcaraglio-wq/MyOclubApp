import 'dart:math';

import '../l10n/l10n.dart';
import 'models.dart';
import 'travel_models.dart';

DateTime? _date(dynamic v) => v == null ? null : DateTime.parse(v as String).toLocal();

String? _iso(DateTime? d) => d?.toUtc().toIso8601String();

/// Random v4 UUID, so new questions have an id before they are saved
/// (needed for "show only if" conditions between new questions).
String newUuid() {
  final r = Random.secure();
  final b = List<int>.generate(16, (_) => r.nextInt(256));
  b[6] = (b[6] & 0x0f) | 0x40;
  b[8] = (b[8] & 0x3f) | 0x80;
  final h = b.map((x) => x.toRadixString(16).padLeft(2, '0')).join();
  return '${h.substring(0, 8)}-${h.substring(8, 12)}-${h.substring(12, 16)}-'
      '${h.substring(16, 20)}-${h.substring(20)}';
}

Map<String, String> get activityTypes => {
  'competition': tr('Competition'),
  'training': tr('Training'),
  'camp': tr('Camp'),
  'event': tr('Event'),
  'other': tr('Other'),
};

Map<String, String> get activityStatuses => {
  'draft': tr('Draft (only admins see it)'),
  'open': tr('Open for registration'),
  'closed': tr('Registration closed'),
  'completed': tr('Completed'),
  'archived': tr('Archived'),
};

Map<String, String> get raceKinds => {
  'campionato_italiano': 'Campionato Italiano',
  'coppa_italia': 'Coppa Italia',
  'other': tr('Other race'),
};

Map<String, String> get raceFormats => {
  'sprint': tr('Sprint'),
  'middle': tr('Middle'),
  'long': tr('Long'),
  'relay': tr('Relay'),
  'sprint_relay': tr('Sprint relay'),
};

const _ages = ['10', '12', '14', '15', '16', '18', '20', 'E', 'A', 'B', 'C',
  '35', '40', '45', '50', '55', '60', '65', '70', '75', '81'];
const _individual = ['10', '12', '14', '16', '18', '20', 'E',
  '35', '40', '45', '50', '55', '60', '65', '70', '75', '81'];
const _colours = ['NERO', 'VIOLA', 'AZZURRO', 'ROSSO', 'VERDE', 'GIALLO', 'BIANCO'];
const _openCourses = ['OPEN', ..._colours];

/// The category sets a training can offer (codes in category_rules,
/// 0008_training_categories.sql). Anyone may choose them.
Map<String, List<String>> get trainingCategorySets => {
  tr('Level'): ['ESPERTO', 'INTERMEDIO', 'PRINCIPIANTI'],
  tr('Course'): ['LUNGO DIFFICILE', 'LUNGO FACILE', 'CORTO DIFFICILE', 'CORTO FACILE'],
  tr('Colours of the national races'): _colours,
};

/// The set the [categories] of a training come from, or null.
String? trainingCategorySetOf(List<String> categories) {
  if (categories.isEmpty) return null;
  for (final e in trainingCategorySets.entries) {
    if (categories.every(e.value.contains)) return e.key;
  }
  return null;
}

/// How a category is shown: "Lungo difficile", "Nero", but "M21", "OPEN".
String categoryLabel(String code) =>
    trainingCategorySets.values.any((s) => s.contains(code))
        ? code[0] + code.substring(1).toLowerCase()
        : code;

List<String> _menAndWomen(List<String> ages) =>
    [for (final a in ages) 'M$a', for (final a in ages) 'W$a'];

/// Every category an admin can offer for a race format. The codes, and who may
/// run in each, are in the category_rules table (0004_categories.sql).
List<String> availableCategories(String? format) => format == 'sprint_relay'
    ? [for (final a in _ages) 'MW$a', 'MASTER195', ..._openCourses]
    : [..._menAndWomen(_ages), ..._openCourses];

/// The categories in the FISO Regolamento Gare CO 2026 for a kind of race.
/// Colour courses differ per race, so the admin adds them.
List<String> standardCategories(String? kind, String? format) {
  switch (format) {
    case null:
      return [];
    case 'relay':
      return [
        ..._menAndWomen([
          if (kind == 'campionato_italiano') '10',
          ...['12', '15', '18', 'E', '35', '45', '55', '65'],
        ]),
        'OPEN',
      ];
    case 'sprint_relay':
      return [
        for (final a in ['12', '15', '18', 'E', '35', '50']) 'MW$a',
        'MASTER195',
        'OPEN',
      ];
  }
  final extra = switch ((kind, format)) {
    ('campionato_italiano', 'sprint') => ['A'],
    ('campionato_italiano', _) => ['A', 'B'],
    ('coppa_italia', 'long') => ['A', 'B', 'C'],
    ('coppa_italia', _) => ['A', 'B'],
    _ => <String>[],
  };
  return _menAndWomen([
    for (final a in _ages)
      if (_individual.contains(a) || extra.contains(a)) a,
  ]);
}

/// A category an athlete may choose in a race.
class CategoryOption {
  final String code;

  /// The category that matches the athlete's age.
  final bool isDefault;

  const CategoryOption(this.code, {this.isDefault = false});
}

/// Default registration dates of a competition created at [created]:
/// opens one month before the race (or right away if that has passed) and
/// closes at the end of the day 9 days before, which leaves the club time to
/// send its entries to FISO. If the race is less than 10 days away,
/// registration closes at the end of the day before.
({DateTime opens, DateTime closes}) defaultRegistrationDates(
    DateTime start, DateTime created) {
  // Same day of the previous month, or its last day (31 March → 28 February).
  final lastDay = DateTime(start.year, start.month, 0).day;
  final month = DateTime(
      start.year, start.month - 1, start.day > lastDay ? lastDay : start.day);
  // In UTC, so that a change to summer time doesn't shorten a day.
  final daysAway = DateTime.utc(start.year, start.month, start.day)
      .difference(DateTime.utc(created.year, created.month, created.day))
      .inDays;
  return (
    opens: month.isBefore(created) ? created : month,
    closes: DateTime(start.year, start.month,
        start.day - (daysAway < 10 ? 1 : 9), 23, 59),
  );
}

/// Default dates of an activity of [type] created at [created]:
///   · competition: see [defaultRegistrationDates]; free cancellation until
///     registration closes
///   · training: open as soon as it is published, closes at the end of the day
///     before, no cancellation deadline
///   · other types: none
/// A training also ends 90 minutes after its start.
({DateTime? opens, DateTime? closes, DateTime? cancel, DateTime? end}) defaultDatesFor(
    String type, DateTime start, DateTime created) {
  switch (type) {
    case 'competition':
      final d = defaultRegistrationDates(start, created);
      return (opens: d.opens, closes: d.closes, cancel: d.closes, end: null);
    case 'training':
      return (
        opens: null,
        closes: DateTime(start.year, start.month, start.day - 1, 23, 59),
        cancel: null,
        end: start.add(const Duration(minutes: 90)),
      );
    default:
      return (opens: null, closes: null, cancel: null, end: null);
  }
}

/// The start time a new activity of [type] gets: 18:00 for trainings,
/// 9:00 otherwise.
({int hour, int minute}) defaultStartTime(String type) =>
    type == 'training' ? (hour: 18, minute: 0) : (hour: 9, minute: 0);

/// Trainings have no opening date and no cancellation deadline.
/// More elaborate trainings are scheduled as camps.
bool isSimpleType(String type) => type == 'training';

class Activity {
  String? id;
  String clubId;
  String title;
  String type;
  String? description;
  String? location;
  DateTime startsAt;
  DateTime? endsAt;
  DateTime? regOpens;
  DateTime? regCloses;
  DateTime? cancelDeadline;
  int? capacity;
  String status;

  /// The trip this race belongs to: its registration dates and status are
  /// the trip's.
  String? tripId;
  String? raceKind;
  String? raceFormat;

  /// FISO level 1–4 (from the calendar); decides the default entry fee.
  int? raceLevel;

  /// Categories to choose from; empty = any text.
  List<String> categories;

  /// Whether the registration asks about travel and accommodation. Not used
  /// in a race of a trip: the trip has its own.
  bool askTravel;
  bool askAccommodation;

  /// Remind families that haven't answered, the day before registration closes.
  bool remindRegistration;

  /// Where an imported race comes from, e.g. 'fiso:2027:3'.
  final String? externalRef;

  Activity({
    this.id,
    required this.clubId,
    required this.title,
    this.type = 'competition',
    this.description,
    this.location,
    required this.startsAt,
    this.endsAt,
    this.regOpens,
    this.regCloses,
    this.cancelDeadline,
    this.capacity,
    this.status = 'draft',
    this.tripId,
    this.raceKind,
    this.raceFormat,
    this.raceLevel,
    List<String>? categories,
    bool? askTravel,
    bool? askAccommodation,
    this.remindRegistration = true,
    this.externalRef,
  })  : categories = categories ?? [],
        askTravel = askTravel ?? asksTravelByDefault(type),
        askAccommodation = askAccommodation ?? asksAccommodationByDefault(type);

  /// A social event: people only answer whether they take part. No category,
  /// no SI card and nobody "just coming along".
  bool get isEvent => type == 'event';

  /// How the status of a registration is shown: in an event, the answer.
  String statusLabel(String status) => switch (status) {
        'registered' when isEvent => tr('Taking part'),
        'cancelled' when isEvent => tr('Not taking part'),
        'cancelled_late' when isEvent => tr('Not taking part (cancelled late)'),
        _ => registrationStatuses[status] ?? status,
      };

  /// Only club athletes have a category; membership 'other' registers
  /// without one. Also enforced by check_registration_category().
  bool hasCategoryFor(Athlete a) => !isEvent && a.membership != 'other';

  /// Fills in the default registration dates; free cancellation ends when
  /// registration closes.
  void setDefaultDates(DateTime created) {
    final d = defaultDatesFor(type, startsAt, created);
    regOpens = d.opens;
    regCloses = d.closes;
    cancelDeadline = d.cancel;
    endsAt = d.end;
  }

  /// Changes the type. Dates and travel questions that still have the old
  /// type's default value take the new type's default; the others stay.
  void changeType(String newType, DateTime created) {
    final before = defaultDatesFor(type, startsAt, created);
    // A start time still at the old type's default takes the new one.
    final oldTime = defaultStartTime(type);
    if (startsAt.hour == oldTime.hour && startsAt.minute == oldTime.minute) {
      final t = defaultStartTime(newType);
      startsAt = DateTime(startsAt.year, startsAt.month, startsAt.day, t.hour, t.minute);
    }
    final after = defaultDatesFor(newType, startsAt, created);
    if (askTravel == asksTravelByDefault(type)) askTravel = asksTravelByDefault(newType);
    if (askAccommodation == asksAccommodationByDefault(type)) {
      askAccommodation = asksAccommodationByDefault(newType);
    }
    type = newType;
    if (regOpens == before.opens) regOpens = after.opens;
    if (regCloses == before.closes) regCloses = after.closes;
    if (cancelDeadline == before.cancel) cancelDeadline = after.cancel;
    if (endsAt == before.end) endsAt = after.end;
    if (isSimpleType(newType)) clearSimpleTypeFields();
    useTypeCategories();
  }

  /// A training starts with the first category set; another type drops the
  /// training categories.
  void useTypeCategories() {
    final fromTraining = trainingCategorySetOf(categories) != null;
    if (type == 'training') {
      raceKind = null;
      raceFormat = null;
      if (!fromTraining) categories = [...trainingCategorySets.values.first];
    } else if (fromTraining) {
      categories = [];
    }
  }

  /// Empties what a training doesn't use.
  void clearSimpleTypeFields() {
    regOpens = null;
    cancelDeadline = null;
  }

  /// Moves the start. Registration dates that still have their default value
  /// move along; dates set by hand stay.
  void moveStart(DateTime start, DateTime created) {
    final before = defaultDatesFor(type, startsAt, created);
    final after = defaultDatesFor(type, start, created);
    startsAt = start;
    if (regOpens == before.opens) regOpens = after.opens;
    if (cancelDeadline == before.cancel) cancelDeadline = after.cancel;
    if (regCloses == before.closes) regCloses = after.closes;
    if (endsAt == before.end) endsAt = after.end;
  }

  /// Changes the closing date; the cancellation deadline follows if it was
  /// the same.
  void setRegCloses(DateTime? closes) {
    if (cancelDeadline == regCloses) cancelDeadline = closes;
    regCloses = closes;
  }

  factory Activity.fromRow(Map<String, dynamic> r) {
    return Activity(
      id: r['id'] as String,
      clubId: r['club_id'] as String,
      title: r['title'] as String,
      type: r['type'] as String,
      description: r['description'] as String?,
      location: r['location'] as String?,
      startsAt: _date(r['starts_at'])!,
      endsAt: _date(r['ends_at']),
      regOpens: _date(r['reg_opens']),
      regCloses: _date(r['reg_closes']),
      cancelDeadline: _date(r['cancel_deadline']),
      capacity: r['capacity'] as int?,
      status: r['status'] as String,
      tripId: r['trip_id'] as String?,
      raceKind: r['race_kind'] as String?,
      raceFormat: r['race_format'] as String?,
      raceLevel: r['race_level'] as int?,
      categories: ((r['categories'] as List?) ?? const []).cast<String>().toList(),
      askTravel: r['ask_travel'] as bool? ?? false,
      askAccommodation: r['ask_accommodation'] as bool? ?? false,
      remindRegistration: r['remind_registration'] as bool? ?? true,
      externalRef: r['external_ref'] as String?,
    );
  }

  Map<String, dynamic> toRow() => {
        if (id != null) 'id': id,
        'club_id': clubId,
        'title': title,
        'type': type,
        'description': description,
        'location': location,
        'starts_at': _iso(startsAt),
        'ends_at': _iso(endsAt),
        'reg_opens': _iso(regOpens),
        'reg_closes': _iso(regCloses),
        'cancel_deadline': _iso(cancelDeadline),
        'capacity': capacity,
        'status': status,
        'trip_id': tripId,
        'race_kind': raceKind,
        'race_format': raceFormat,
        'race_level': raceLevel,
        'categories': categories,
        'ask_travel': askTravel,
        'ask_accommodation': askAccommodation,
        'remind_registration': remindRegistration,
        'external_ref': externalRef,
      };

  bool get registrationOpenNow {
    final now = DateTime.now();
    if (status != 'open') return false;
    if (regOpens != null && now.isBefore(regOpens!)) return false;
    if (regCloses != null && now.isAfter(regCloses!)) return false;
    return true;
  }

  bool get freeCancellationNow =>
      cancelDeadline == null || !DateTime.now().isAfter(cancelDeadline!);
}

Map<String, String> get questionTypes => {
  'yes_no': tr('Yes / no'),
  'single': tr('Single choice'),
  'multi': tr('Multiple choice'),
  'text': tr('Free text'),
  'number': tr('Number'),
};

class Question {
  String id;
  String? activityId;
  int position;
  String type;
  String label;
  List<String> options;
  bool isRequired;
  bool isPoll;
  dynamic defaultValue;

  /// Show only if the answer to [showIfQuestionId] equals [showIfEquals].
  String? showIfQuestionId;
  dynamic showIfEquals;

  Question({
    String? id,
    this.activityId,
    this.position = 0,
    this.type = 'yes_no',
    this.label = '',
    List<String>? options,
    this.isRequired = false,
    this.isPoll = false,
    this.defaultValue,
    this.showIfQuestionId,
    this.showIfEquals,
  })  : id = id ?? newUuid(),
        options = options ?? [];

  factory Question.fromRow(Map<String, dynamic> r) {
    final showIf = r['show_if'];
    return Question(
      id: r['id'] as String,
      activityId: r['activity_id'] as String?,
      position: r['position'] as int,
      type: r['type'] as String,
      label: r['label'] as String,
      options: ((r['options'] as List?) ?? const []).map((e) => e.toString()).toList(),
      isRequired: r['required'] as bool,
      isPoll: r['is_poll'] as bool,
      defaultValue: r['default_value'],
      showIfQuestionId: showIf is Map ? showIf['question_id'] as String? : null,
      showIfEquals: showIf is Map ? showIf['equals'] : null,
    );
  }

  Map<String, dynamic> toRow(String activityId, int position) => {
        'id': id,
        'activity_id': activityId,
        'position': position,
        'type': type,
        'label': label,
        'options': (type == 'single' || type == 'multi') ? options : <String>[],
        'required': isRequired,
        'is_poll': isPoll,
        'default_value': defaultValue,
        'show_if': showIfQuestionId == null
            ? null
            : {'question_id': showIfQuestionId, 'equals': showIfEquals},
      };

  /// Is this question visible given the current answers?
  bool isVisible(Map<String, dynamic> answers) {
    if (showIfQuestionId == null) return true;
    final a = answers[showIfQuestionId];
    if (a is List) return a.contains(showIfEquals);
    return a == showIfEquals;
  }
}

Map<String, String> get registrationStatuses => {
  'registered': tr('Registered'),
  'cancelled': tr('Cancelled'),
  'cancelled_late': tr('Cancelled late'),
  'attended': tr('Took part'),
  'no_show': tr('Did not show up'),
};

/// How a registration without taking part is shown.
String get comingAlongLabel => tr('Just coming along');

class Registration {
  final String id;
  final String activityId;
  final String athleteId;
  final String status;
  final String? category;

  /// Registered without taking part (e.g. a parent who drives): no category.
  final bool comingAlong;
  final String? siCard;
  final String? notes;

  /// For the club's Direttivo only.
  final String? adminNote;
  final DateTime? cancelledAt;
  final Map<String, dynamic> answers;

  /// Empty for a race of a trip: see TripRegistration.
  final TravelAnswers travel;

  /// Filled in the admin list only.
  final String? athleteName;

  const Registration({
    required this.id,
    required this.activityId,
    required this.athleteId,
    required this.status,
    this.category,
    this.comingAlong = false,
    this.siCard,
    this.notes,
    this.adminNote,
    this.cancelledAt,
    this.answers = const {},
    this.travel = const TravelAnswers(),
    this.athleteName,
  });

  bool get isActive => status == 'registered' || status == 'attended';

  factory Registration.fromRow(Map<String, dynamic> r) {
    final answers = <String, dynamic>{};
    for (final a in (r['answers'] as List?) ?? const []) {
      final m = a as Map<String, dynamic>;
      answers[m['question_id'] as String] = m['value'];
    }
    final ath = r['athletes'] as Map<String, dynamic>?;
    return Registration(
      id: r['id'] as String,
      activityId: r['activity_id'] as String,
      athleteId: r['athlete_id'] as String,
      status: r['status'] as String,
      category: r['category'] as String?,
      comingAlong: r['coming_along'] as bool? ?? false,
      siCard: r['si_card'] as String?,
      notes: r['notes'] as String?,
      adminNote: r['admin_note'] as String?,
      cancelledAt: _date(r['cancelled_at']),
      answers: answers,
      travel: TravelAnswers.fromRow(r),
      athleteName: ath == null ? null : '${ath['last_name']} ${ath['first_name']}',
    );
  }
}

class Participant {
  final String athleteId;
  final String name;
  final String? category;
  final bool comingAlong;

  /// Visible to every club member.
  final String? notes;

  /// Filled by the server for admins only.
  final String? adminNote;

  const Participant(this.athleteId, this.name, this.category,
      {this.comingAlong = false, this.notes, this.adminNote});

  factory Participant.fromRow(Map<String, dynamic> r) => Participant(
        r['athlete_id'] as String,
        '${r['first_name']} ${r['last_name']}',
        r['category'] as String?,
        comingAlong: r['coming_along'] as bool? ?? false,
        notes: r['notes'] as String?,
        adminNote: r['admin_note'] as String?,
      );
}

/// Human-readable form of an answer value.
String answerText(Question q, dynamic v) {
  if (v == null) return '–';
  if (q.type == 'yes_no') return v == true ? tr('Yes') : (v == false ? tr('No') : '–');
  if (v is List) return v.join(', ');
  return v.toString();
}
