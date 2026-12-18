import 'dart:math';

double? _toDoubleOrNull(dynamic v) =>
    v == null ? null : (v is num ? v.toDouble() : double.tryParse(v.toString()));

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

const activityTypes = {
  'competition': 'Competition',
  'training': 'Training',
  'camp': 'Camp',
  'event': 'Event',
  'other': 'Other',
};

const activityStatuses = {
  'draft': 'Draft (only admins see it)',
  'open': 'Open for registration',
  'closed': 'Registration closed',
  'completed': 'Completed',
  'archived': 'Archived',
};

const paymentModes = {
  'none': 'No payment',
  'after': 'Pay after the activity',
  'advance': 'Pay in advance',
};

const raceKinds = {
  'campionato_italiano': 'Campionato Italiano',
  'coppa_italia': 'Coppa Italia',
  'other': 'Other race',
};

const raceFormats = {
  'sprint': 'Sprint',
  'middle': 'Middle',
  'long': 'Long',
  'relay': 'Relay',
  'sprint_relay': 'Sprint relay',
};

const _ages = ['10', '12', '14', '15', '16', '18', '20', 'E', 'A', 'B', 'C',
  '35', '40', '45', '50', '55', '60', '65', '70', '75', '81'];
const _individual = ['10', '12', '14', '16', '18', '20', 'E',
  '35', '40', '45', '50', '55', '60', '65', '70', '75', '81'];
const _openCourses = ['OPEN', 'BIANCO', 'GIALLO', 'VERDE', 'ROSSO', 'AZZURRO',
  'VIOLA', 'NERO'];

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
  String paymentMode;
  double? expectedCost;
  Map<String, double> feeByCategory;
  double? lateFee;
  DateTime? paymentDue;
  String status;
  String? raceKind;
  String? raceFormat;

  /// Categories to choose from; empty = any text.
  List<String> categories;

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
    this.paymentMode = 'after',
    this.expectedCost,
    Map<String, double>? feeByCategory,
    this.lateFee,
    this.paymentDue,
    this.status = 'draft',
    this.raceKind,
    this.raceFormat,
    List<String>? categories,
    this.externalRef,
  })  : feeByCategory = feeByCategory ?? {},
        categories = categories ?? [];

  /// Fills in the default registration dates; free cancellation ends when
  /// registration closes.
  void setDefaultDates(DateTime created) {
    final d = defaultRegistrationDates(startsAt, created);
    regOpens = d.opens;
    regCloses = d.closes;
    cancelDeadline = d.closes;
  }

  /// Moves the start. Registration dates that still have their default value
  /// move along; dates set by hand stay.
  void moveStart(DateTime start, DateTime created) {
    final before = defaultRegistrationDates(startsAt, created);
    final after = defaultRegistrationDates(start, created);
    startsAt = start;
    if (regOpens == before.opens) regOpens = after.opens;
    if (cancelDeadline == before.closes) cancelDeadline = after.closes;
    if (regCloses == before.closes) regCloses = after.closes;
  }

  /// Changes the closing date; the cancellation deadline follows if it was
  /// the same.
  void setRegCloses(DateTime? closes) {
    if (cancelDeadline == regCloses) cancelDeadline = closes;
    regCloses = closes;
  }

  factory Activity.fromRow(Map<String, dynamic> r) {
    final fees = <String, double>{};
    final raw = r['fee_by_category'];
    if (raw is Map) {
      raw.forEach((k, v) {
        final d = _toDoubleOrNull(v);
        if (d != null) fees[k.toString()] = d;
      });
    }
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
      paymentMode: r['payment_mode'] as String,
      expectedCost: _toDoubleOrNull(r['expected_cost']),
      feeByCategory: fees,
      lateFee: _toDoubleOrNull(r['late_fee']),
      paymentDue: _date(r['payment_due']),
      status: r['status'] as String,
      raceKind: r['race_kind'] as String?,
      raceFormat: r['race_format'] as String?,
      categories: ((r['categories'] as List?) ?? const []).cast<String>().toList(),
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
        'payment_mode': paymentMode,
        'expected_cost': expectedCost,
        'fee_by_category': feeByCategory,
        'late_fee': lateFee,
        'payment_due': _iso(paymentDue),
        'status': status,
        'race_kind': raceKind,
        'race_format': raceFormat,
        'categories': categories,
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

  /// Fee for a category, falling back to the default expected cost.
  double? feeFor(String? category) =>
      (category != null ? feeByCategory[category] : null) ?? expectedCost;
}

const questionTypes = {
  'yes_no': 'Yes / no',
  'single': 'Single choice',
  'multi': 'Multiple choice',
  'text': 'Free text',
  'number': 'Number',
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

const registrationStatuses = {
  'registered': 'Registered',
  'cancelled': 'Cancelled',
  'cancelled_late': 'Cancelled late',
  'attended': 'Took part',
  'no_show': 'Did not show up',
};

class Registration {
  final String id;
  final String activityId;
  final String athleteId;
  final String status;
  final String? category;
  final String? siCard;
  final String? notes;
  final double? expectedAmount;
  final DateTime? cancelledAt;
  final Map<String, dynamic> answers;

  /// Filled in the admin list only.
  final String? athleteName;

  const Registration({
    required this.id,
    required this.activityId,
    required this.athleteId,
    required this.status,
    this.category,
    this.siCard,
    this.notes,
    this.expectedAmount,
    this.cancelledAt,
    this.answers = const {},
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
      siCard: r['si_card'] as String?,
      notes: r['notes'] as String?,
      expectedAmount: _toDoubleOrNull(r['expected_amount']),
      cancelledAt: _date(r['cancelled_at']),
      answers: answers,
      athleteName: ath == null ? null : '${ath['last_name']} ${ath['first_name']}',
    );
  }
}

class Participant {
  final String athleteId;
  final String name;
  final String? category;

  const Participant(this.athleteId, this.name, this.category);

  factory Participant.fromRow(Map<String, dynamic> r) => Participant(
        r['athlete_id'] as String,
        '${r['first_name']} ${r['last_name']}',
        r['category'] as String?,
      );
}

/// Human-readable form of an answer value.
String answerText(Question q, dynamic v) {
  if (v == null) return '–';
  if (q.type == 'yes_no') return v == true ? 'Yes' : (v == false ? 'No' : '–');
  if (v is List) return v.join(', ');
  return v.toString();
}
