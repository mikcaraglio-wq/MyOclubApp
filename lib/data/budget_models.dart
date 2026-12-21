import 'activity_models.dart';

/// Default entry fee of one race, from the FISO "Regolamento Gare 2026 CO"
/// (Classificazione delle gare federali):
///   · level 3: € 7 for M/W10–16 and the white and yellow courses, € 15 for
///     every other category
///   · levels 1–2 (at most € 10, set by the region) and level 4 (agreed with
///     FISO for each race) have no fixed fee: 0, the admin enters it
/// Check again when the 2027 rules are published.
double defaultEntryFee(int? raceLevel, String? category) {
  if (raceLevel != 3 || category == null) return 0;
  final c = category.toUpperCase();
  final age = RegExp(r'^(?:M|W|MW)(\d+)$').firstMatch(c);
  if (age != null) return int.parse(age[1]!) <= 16 ? 7 : 15;
  if (c == 'BIANCO' || c == 'GIALLO') return 7;
  return 15;
}

/// What the class column shows: the category, "Mixed classes" when the
/// person runs different ones on different days, null when none.
String? classLabel(Iterable<String?> categories) {
  final set = categories.whereType<String>().toSet();
  if (set.isEmpty) return null;
  if (set.length > 1) return 'Mixed classes';
  return categoryLabel(set.first);
}

/// One person in the budget. The `default…` values come from the
/// registrations; the nullable fields are what the admin entered (null = use
/// the default).
class BudgetLine {
  final String athleteId;
  final String name;
  final String? className;
  final bool cancelledLate;

  final double defaultTravel;
  final double defaultAccommodation;
  final bool defaultDrives;
  final double defaultEntryFee;

  double? travel;
  double? accommodation;
  bool? drives;
  double? entryFee;

  /// Other amounts due to the club (e.g. a meal) and owed by the club.
  double otherDue;
  double waiver;
  double other;

  BudgetLine({
    required this.athleteId,
    required this.name,
    this.className,
    this.cancelledLate = false,
    this.defaultTravel = 0,
    this.defaultAccommodation = 0,
    this.defaultDrives = false,
    this.defaultEntryFee = 0,
    this.travel,
    this.accommodation,
    this.drives,
    this.entryFee,
    this.otherDue = 0,
    this.waiver = 0,
    this.other = 0,
  });

  double get travelShare => travel ?? defaultTravel;
  double get accommodationShare => accommodation ?? defaultAccommodation;
  bool get drivesCar => drives ?? defaultDrives;
  double get fee => entryFee ?? defaultEntryFee;

  Map<String, dynamic> toRow(String budgetId) => {
        'budget_id': budgetId,
        'athlete_id': athleteId,
        'travel_share': travel,
        'accommodation_share': accommodation,
        'drives_car': drives,
        'entry_fee': entryFee,
        'other_debit': otherDue,
        'waiver': waiver,
        'other_credit': other,
      };
}

/// The car of one person whose car drove athletes.
class BudgetCar {
  final String athleteId;
  double km;
  double euroPerKm;
  double highway;
  double other;

  BudgetCar(this.athleteId, {this.km = 0, this.euroPerKm = 0.21, this.highway = 0, this.other = 0});

  double get cost => km * euroPerKm + highway + other;

  Map<String, dynamic> toRow(String budgetId) => {
        'budget_id': budgetId,
        'athlete_id': athleteId,
        'km': km,
        'euro_per_km': euroPerKm,
        'highway': highway,
        'other': other,
      };
}

class BudgetAccommodation {
  final String id;
  String name;
  double total;

  BudgetAccommodation({String? id, this.name = '', this.total = 0}) : id = id ?? newUuid();

  Map<String, dynamic> toRow(String budgetId, int position) => {
        'id': id,
        'budget_id': budgetId,
        'position': position,
        'name': name,
        'total': total,
      };
}

/// The budget of a trip or of a single activity, and its calculations:
///   · travel cost of a person = cost of all cars × their travel share ÷ the
///     sum of all travel shares
///   · accommodation cost = total of all accommodations × their share ÷ the
///     sum of all accommodation shares
///   · total = (entry fee + travel cost + accommodation cost + other due)
///             − (waiver + their car's cost + other owed)
///     positive = the person owes the club, negative = the club owes them
class Budget {
  String? id;

  /// 'draft' or 'final' (closed: the totals are in the club balance).
  String status;
  DateTime? finalizedAt;
  final List<BudgetLine> lines;

  /// athlete id → car (also cars of people who no longer drive: kept, not
  /// counted)
  final Map<String, BudgetCar> cars;
  final List<BudgetAccommodation> accommodations;

  /// Whether the class column applies (competitions, trainings, camps).
  final bool hasClasses;

  Budget({
    this.id,
    this.status = 'draft',
    this.finalizedAt,
    required this.lines,
    Map<String, BudgetCar>? cars,
    List<BudgetAccommodation>? accommodations,
    this.hasClasses = true,
  })  : cars = cars ?? {},
        accommodations = accommodations ?? [];

  /// People whose car drove athletes, with their car (created when missing).
  List<(BudgetLine, BudgetCar)> get drivers => [
        for (final l in lines)
          if (l.drivesCar) (l, cars[l.athleteId] ??= BudgetCar(l.athleteId)),
      ];

  double get carsTotal => drivers.fold(0, (s, d) => s + d.$2.cost);
  double get accommodationTotal => accommodations.fold(0, (s, a) => s + a.total);
  double get travelShares => lines.fold(0, (s, l) => s + l.travelShare);
  double get accommodationShares => lines.fold(0, (s, l) => s + l.accommodationShare);

  double travelCost(BudgetLine l) =>
      travelShares == 0 ? 0 : carsTotal * l.travelShare / travelShares;
  double accommodationCost(BudgetLine l) => accommodationShares == 0
      ? 0
      : accommodationTotal * l.accommodationShare / accommodationShares;
  double carRefund(BudgetLine l) => l.drivesCar ? (cars[l.athleteId]?.cost ?? 0) : 0;

  double dueToClub(BudgetLine l) =>
      l.fee + travelCost(l) + accommodationCost(l) + l.otherDue;
  double owedByClub(BudgetLine l) => l.waiver + carRefund(l) + l.other;
  double total(BudgetLine l) => dueToClub(l) - owedByClub(l);

  bool get isFinal => status == 'final';

  /// What closing writes to the balance: each person's total with the
  /// details of the calculation, shown to the family.
  List<Map<String, dynamic>> balanceLines() => [
        for (final l in lines)
          {
            'athlete': l.athleteId,
            'amount': double.parse(total(l).toStringAsFixed(2)),
            'details': BudgetDetails(
              entryFee: l.fee,
              travel: travelCost(l),
              accommodation: accommodationCost(l),
              otherDue: l.otherDue,
              waiver: l.waiver,
              car: carRefund(l),
              otherOwed: l.other,
            ).toJson(),
          },
      ];
}

/// How a person's budget total was made up (stored with the balance entry).
class BudgetDetails {
  final double entryFee, travel, accommodation, otherDue, waiver, car, otherOwed;
  const BudgetDetails({
    this.entryFee = 0,
    this.travel = 0,
    this.accommodation = 0,
    this.otherDue = 0,
    this.waiver = 0,
    this.car = 0,
    this.otherOwed = 0,
  });

  static double _r(double v) => double.parse(v.toStringAsFixed(2));

  Map<String, dynamic> toJson() => {
        'entry_fee': _r(entryFee),
        'travel': _r(travel),
        'accommodation': _r(accommodation),
        'other_due': _r(otherDue),
        'waiver': _r(waiver),
        'car': _r(car),
        'other_owed': _r(otherOwed),
      };

  factory BudgetDetails.fromJson(Map<String, dynamic>? j) {
    double v(String k) => (j?[k] as num?)?.toDouble() ?? 0;
    return BudgetDetails(
      entryFee: v('entry_fee'),
      travel: v('travel'),
      accommodation: v('accommodation'),
      otherDue: v('other_due'),
      waiver: v('waiver'),
      car: v('car'),
      otherOwed: v('other_owed'),
    );
  }

  /// Readable lines, only the amounts that are not 0.
  List<String> describe(String Function(double) euro) => [
        if (entryFee != 0) 'Entry fee ${euro(entryFee)}',
        if (travel != 0) 'Travel ${euro(travel)}',
        if (accommodation != 0) 'Accommodation ${euro(accommodation)}',
        if (otherDue != 0) 'Other ${euro(otherDue)}',
        if (waiver != 0) 'Waiver − ${euro(waiver)}',
        if (car != 0) 'Your car − ${euro(car)}',
        if (otherOwed != 0) 'Other − ${euro(otherOwed)}',
      ];
}
