import '../l10n/l10n.dart';
import 'activity_models.dart';
import 'travel_models.dart';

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

/// One person in the budget. The `default…` values come from the
/// registrations; the nullable fields are what the admin entered (null = use
/// the default).
class BudgetLine {
  final String athleteId;
  final String name;

  /// The class in a single activity. Trips use [raceClasses] instead.
  final String? className;

  /// Trips: the class in each race (race id → class). Races they cancelled
  /// or entered without a class are missing.
  final Map<String, String> raceClasses;
  final bool cancelledLate;

  /// False for someone who only paid for something (see [Budget.setPayer]).
  final bool isRegistered;

  /// Right for the club waiver (from the profile).
  final bool hasWaiverRight;

  /// Where they leave from (a key of [departures]): the default, and the
  /// place chosen by the admin.
  final String defaultDeparture;
  String? departure;

  final double defaultTravel;
  final double defaultAccommodation;
  final bool defaultDrives;
  final double defaultEntryFee;

  double? travel;
  double? accommodation;
  bool? drives;

  /// The entry fee of a single activity. Trips use [raceFees] instead.
  double? entryFee;

  /// Trips: the default fee of each race the person entered, and the fees
  /// typed by the admin (race id → fee).
  final Map<String, double> defaultRaceFees;
  final Map<String, double> raceFees;

  /// Blocks of other costs (block id → value): what the person paid, and the
  /// weight typed by the admin (missing = [defaultWeight]).
  final Map<String, double> blockOwed;
  final Map<String, double> blockWeights;

  /// Other amounts due to the club and owed by the club. Only in budgets made
  /// before the blocks, see [Budget.hasOldOther].
  double otherDue;

  /// Typed by the admin, null = default: the waiver from the club if they have
  /// the right, else 0.
  double? typedWaiver;

  /// The amount that counts, set by [Budget.applyWaivers].
  double waiver = 0;
  double other;

  BudgetLine({
    required this.athleteId,
    required this.name,
    this.className,
    this.raceClasses = const {},
    this.cancelledLate = false,
    this.isRegistered = true,
    this.hasWaiverRight = false,
    this.defaultDeparture = 'other',
    this.departure,
    this.defaultTravel = 0,
    this.defaultAccommodation = 0,
    this.defaultDrives = false,
    this.defaultEntryFee = 0,
    this.travel,
    this.accommodation,
    this.drives,
    this.entryFee,
    this.defaultRaceFees = const {},
    Map<String, double>? raceFees,
    Map<String, double>? blockOwed,
    Map<String, double>? blockWeights,
    this.otherDue = 0,
    this.typedWaiver,
    this.other = 0,
  })  : raceFees = raceFees ?? {},
        blockOwed = blockOwed ?? {},
        blockWeights = blockWeights ?? {};

  String get leavesFrom => departure ?? defaultDeparture;
  double get travelShare => travel ?? defaultTravel;

  /// Travels with the club, at least for a part, or drives athletes. The
  /// others belong to no place.
  bool get isTravelling => travelShare > 0 || drivesCar;
  double get accommodationShare => accommodation ?? defaultAccommodation;
  double get defaultWeight => isRegistered && !cancelledLate ? 1 : 0;
  double weightIn(BudgetBlock k) => blockWeights[k.id] ?? defaultWeight;
  double owedIn(BudgetBlock k) => blockOwed[k.id] ?? 0;
  bool get drivesCar => drives ?? defaultDrives;

  /// The fee of one race of a trip.
  double raceFee(String raceId) => raceFees[raceId] ?? defaultRaceFees[raceId] ?? 0;

  /// All entry fees of the person. Only one of the two parts is used.
  double get fee =>
      (entryFee ?? defaultEntryFee) +
      {...defaultRaceFees.keys, ...raceFees.keys}.fold(0.0, (s, id) => s + raceFee(id));

  Map<String, dynamic> toRow(String budgetId) => {
        'budget_id': budgetId,
        'athlete_id': athleteId,
        'departure': departure,
        'travel_share': travel,
        'accommodation_share': accommodation,
        'drives_car': drives,
        'entry_fee': entryFee,
        'race_fees': raceFees,
        'blocks': {
          for (final id in {...blockOwed.keys, ...blockWeights.keys})
            id: {
              if (blockOwed[id] != null) 'owed': blockOwed[id],
              if (blockWeights[id] != null) 'weight': blockWeights[id],
            },
        },
        'other_debit': otherDue,
        'waiver': typedWaiver,
        'other_credit': other,
      };
}

/// The car of one person whose car drove athletes.
class BudgetCar {
  /// Without the fuel, which is entered apart.
  static const defaultEuroPerKm = 0.04;

  final String athleteId;
  double km;
  double euroPerKm;
  double fuel;
  double highway;
  double other;

  BudgetCar(this.athleteId,
      {this.km = 0,
      this.euroPerKm = defaultEuroPerKm,
      this.fuel = 0,
      this.highway = 0,
      this.other = 0});

  double get cost => km * euroPerKm + fuel + highway + other;

  Map<String, dynamic> toRow(String budgetId) => {
        'budget_id': budgetId,
        'athlete_id': athleteId,
        'km': km,
        'euro_per_km': euroPerKm,
        'fuel': fuel,
        'highway': highway,
        'other': other,
      };
}

class BudgetAccommodation {
  final String id;
  String name;
  double total;

  /// The person (athlete id) who paid, null = the club. Change it with
  /// [Budget.setPayer].
  String? paidBy;

  BudgetAccommodation({String? id, this.name = '', this.total = 0, this.paidBy})
      : id = id ?? newUuid();

  Map<String, dynamic> toRow(String budgetId, int position) => {
        'id': id,
        'budget_id': budgetId,
        'position': position,
        'name': name,
        'total': total,
        'paid_by': paidBy,
      };
}

/// Another cost (a dinner, a shirt, …): three columns of the people table.
/// Its cost is what the club and the people paid, shared by weight.
class BudgetBlock {
  /// As in the database (budget_blocks.position).
  static const maxPerBudget = 10;

  final String id;
  String name;

  /// What the club paid.
  double clubAmount;

  BudgetBlock({String? id, required this.name, this.clubAmount = 0}) : id = id ?? newUuid();

  Map<String, dynamic> toRow(String budgetId, int position) => {
        'id': id,
        'budget_id': budgetId,
        'position': position,
        'name': name,
        'club_amount': clubAmount,
      };
}

/// A race of a trip: one class and one entry fee column.
class BudgetRace {
  final String id;
  final String title;
  final DateTime date;
  const BudgetRace({required this.id, required this.title, required this.date});
}

/// The budget of a trip or of a single activity, and its calculations:
///   · travel cost of a person = cost of the cars leaving from the same place
///     × their travel share ÷ the sum of the travel shares of that place
///     (trainings and events have no places: all cars, all shares)
///   · accommodation cost = total of all accommodations × their share ÷ the
///     sum of all accommodation shares
///   · cost of a block = what the club and the people paid for it × their
///     weight ÷ the sum of all weights
///   · total = (entry fee + travel + accommodation + blocks)
///             − (waiver + what they paid: car, accommodations, blocks)
///     positive = the person owes the club, negative = the club owes them
///   · the club pays the entry fees and its part of the rest, and gets back
///     the totals of the people. What is left is its cost: the waivers.
///     All expenses = cost of the people + cost of the club.
class Budget {
  String? id;

  /// 'draft' or 'final' (closed: the totals are in the club balance).
  String status;
  DateTime? finalizedAt;
  final List<BudgetLine> lines;

  /// The races of a trip, by date. Empty for a single activity (and a trip
  /// without races): then there is only one entry fee per person.
  final List<BudgetRace> races;

  /// athlete id → car (also cars of people who no longer drive: kept, not
  /// counted)
  final Map<String, BudgetCar> cars;
  final List<BudgetAccommodation> accommodations;
  final List<BudgetBlock> blocks;

  /// Made before the blocks, with amounts under "Due: other" or "Owed:
  /// other": those two columns are still shown.
  late final bool hasOldOther;

  /// What the club gives to each person with the right for the waiver.
  double _juniorWaiver;
  double get juniorWaiver => _juniorWaiver;

  /// A new amount starts the waiver column again: typed waivers are dropped.
  set juniorWaiver(double v) {
    _juniorWaiver = v;
    for (final l in lines) {
      l.typedWaiver = null;
    }
    applyWaivers();
  }

  /// Whether people are grouped by the place they leave from. Not in
  /// trainings and events, nor in budgets closed before this was added.
  final bool hasDepartures;

  /// Whether the single class column applies (competitions, trainings, camps).
  /// Not in trips: they have one class column per race.
  final bool hasClasses;

  Budget({
    this.id,
    this.status = 'draft',
    this.finalizedAt,
    required this.lines,
    this.races = const [],
    Map<String, BudgetCar>? cars,
    List<BudgetAccommodation>? accommodations,
    List<BudgetBlock>? blocks,
    double juniorWaiver = 0,
    this.hasClasses = true,
    this.hasDepartures = false,
  })  : _juniorWaiver = juniorWaiver,
        cars = cars ?? {},
        accommodations = accommodations ?? [],
        blocks = blocks ?? [] {
    hasOldOther = lines.any((l) => l.otherDue != 0 || l.other != 0);
    sortLines();
    applyWaivers();
  }

  double defaultWaiver(BudgetLine l) => l.hasWaiverRight ? _juniorWaiver : 0;

  void applyWaivers() {
    for (final l in lines) {
      l.waiver = l.typedWaiver ?? defaultWaiver(l);
    }
  }

  /// By place (people leaving together are next to each other), then by name.
  /// People not travelling with the club come last.
  void sortLines() {
    final order = departures.keys.toList();
    int group(BudgetLine l) =>
        l.isTravelling ? order.indexOf(l.leavesFrom) : order.length;
    lines.sort((a, b) {
      final c = hasDepartures ? group(a).compareTo(group(b)) : 0;
      return c != 0 ? c : a.name.compareTo(b.name);
    });
  }

  /// Who paid for an accommodation: null = the club. Someone who is not
  /// registered gets a line, to be credited.
  void setPayer(BudgetAccommodation a, String? athleteId, {String name = ''}) {
    a.paidBy = athleteId;
    if (athleteId != null && !lines.any((l) => l.athleteId == athleteId)) {
      lines.add(BudgetLine(athleteId: athleteId, name: name, isRegistered: false));
    }
    removeUnusedLines();
    sortLines();
  }

  void removeAccommodation(BudgetAccommodation a) {
    accommodations.remove(a);
    removeUnusedLines();
  }

  /// Takes out the people not registered who no longer paid for anything.
  void removeUnusedLines() => lines.removeWhere((l) =>
      !l.isRegistered &&
      !accommodations.any((a) => a.paidBy == l.athleteId) &&
      l.blockOwed.values.every((v) => v == 0));

  void removeBlock(BudgetBlock k) {
    blocks.remove(k);
    for (final l in lines) {
      l.blockOwed.remove(k.id);
      l.blockWeights.remove(k.id);
    }
    removeUnusedLines();
  }

  /// Before closing: saves everyone's waiver and place, so that a change in
  /// the profile does not change a closed budget.
  void fixDefaults() {
    for (final l in lines) {
      l.typedWaiver = l.waiver;
      if (hasDepartures) l.departure = l.leavesFrom;
    }
  }

  /// People whose car drove athletes, with their car (created when missing).
  List<(BudgetLine, BudgetCar)> get drivers => [
        for (final l in lines)
          if (l.drivesCar) (l, cars[l.athleteId] ??= BudgetCar(l.athleteId)),
      ];

  double get carsTotal => drivers.fold(0, (s, d) => s + d.$2.cost);
  double get accommodationTotal => accommodations.fold(0, (s, a) => s + a.total);
  double get travelShares => lines.fold(0, (s, l) => s + l.travelShare);
  double get accommodationShares => lines.fold(0, (s, l) => s + l.accommodationShare);

  /// The cost of the cars leaving from [place], and the travel shares of the
  /// people who pay for them.
  double carsFrom(String place) => drivers
      .where((d) => d.$1.leavesFrom == place)
      .fold(0, (s, d) => s + d.$2.cost);
  double travelSharesFrom(String place) =>
      lines.where((l) => l.leavesFrom == place).fold(0, (s, l) => s + l.travelShare);

  double travelCost(BudgetLine l) {
    final cost = hasDepartures ? carsFrom(l.leavesFrom) : carsTotal;
    final shares = hasDepartures ? travelSharesFrom(l.leavesFrom) : travelShares;
    return shares == 0 ? 0 : cost * l.travelShare / shares;
  }

  double accommodationCost(BudgetLine l) => accommodationShares == 0
      ? 0
      : accommodationTotal * l.accommodationShare / accommodationShares;
  double carRefund(BudgetLine l) => l.drivesCar ? (cars[l.athleteId]?.cost ?? 0) : 0;


  /// What the person paid for accommodations.
  double accommodationPaid(BudgetLine l) => _accommodationPaidBy(l.athleteId);
  double _accommodationPaidBy(String? id) => accommodations
      .where((a) => a.paidBy == id)
      .fold(0, (s, a) => s + a.total);

  double blockTotal(BudgetBlock k) => k.clubAmount + _sum((l) => l.owedIn(k));
  double blockWeights(BudgetBlock k) => _sum((l) => l.weightIn(k));
  double blockCost(BudgetBlock k, BudgetLine l) {
    final weights = blockWeights(k);
    return weights == 0 ? 0 : blockTotal(k) * l.weightIn(k) / weights;
  }

  double dueToClub(BudgetLine l) =>
      l.fee +
      travelCost(l) +
      accommodationCost(l) +
      blocks.fold(0.0, (s, k) => s + blockCost(k, l)) +
      l.otherDue;
  double owedByClub(BudgetLine l) =>
      l.waiver +
      carRefund(l) +
      accommodationPaid(l) +
      blocks.fold(0.0, (s, k) => s + l.owedIn(k)) +
      l.other;
  double total(BudgetLine l) => dueToClub(l) - owedByClub(l);

  // ---- The club ------------------------------------------------------------

  double _sum(double Function(BudgetLine) f) => lines.fold(0, (s, l) => s + f(l));

  double get feesTotal => _sum((l) => l.fee);
  double get waiversTotal => _sum((l) => l.waiver);
  double get peopleTotal => _sum(total);
  double get clubAccommodation => _accommodationPaidBy(null);

  /// What the club paid for "other" in a budget made before the blocks.
  double get clubOldOther => _sum((l) => l.otherDue - l.other);

  /// Everything the club paid.
  double get clubPaid =>
      feesTotal +
      clubAccommodation +
      blocks.fold(0.0, (s, k) => s + k.clubAmount) +
      clubOldOther;

  /// What the club doesn't get back: the waivers, and [notShared].
  double get clubCost => clubPaid - peopleTotal;

  /// Costs nobody pays, because all their shares or weights are 0.
  double get notShared => clubCost - waiversTotal;

  /// All the expenses, whoever paid them.
  double get expenses =>
      feesTotal +
      carsTotal +
      accommodationTotal +
      blocks.fold(0.0, (s, k) => s + blockTotal(k)) +
      _sum((l) => l.otherDue);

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
              accommodationPaid: accommodationPaid(l),
              blocks: [
                for (final k in blocks)
                  (name: k.name, due: blockCost(k, l), owed: l.owedIn(k)),
              ],
            ).toJson(),
          },
      ];
}

/// How a person's budget total was made up (stored with the balance entry).
class BudgetDetails {
  final double entryFee, travel, accommodation, otherDue, waiver, car, otherOwed;
  final double accommodationPaid;
  final List<({String name, double due, double owed})> blocks;
  const BudgetDetails({
    this.entryFee = 0,
    this.travel = 0,
    this.accommodation = 0,
    this.otherDue = 0,
    this.waiver = 0,
    this.car = 0,
    this.otherOwed = 0,
    this.accommodationPaid = 0,
    this.blocks = const [],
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
        'accommodation_paid': _r(accommodationPaid),
        'blocks': [
          for (final k in blocks) {'name': k.name, 'due': _r(k.due), 'owed': _r(k.owed)},
        ],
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
      accommodationPaid: v('accommodation_paid'),
      blocks: [
        for (final k in (j?['blocks'] as List? ?? const []).cast<Map<String, dynamic>>())
          (
            name: k['name'] as String,
            due: (k['due'] as num).toDouble(),
            owed: (k['owed'] as num).toDouble(),
          ),
      ],
    );
  }

  /// Readable lines, only the amounts that are not 0.
  List<String> describe(String Function(double) euro) => [
        if (entryFee != 0) tr('Entry fee {0}', [euro(entryFee)]),
        if (travel != 0) tr('Travel {0}', [euro(travel)]),
        if (accommodation != 0) tr('Accommodation {0}', [euro(accommodation)]),
        for (final k in blocks)
          if (k.due != 0) '${k.name} ${euro(k.due)}',
        if (otherDue != 0) tr('Other {0}', [euro(otherDue)]),
        if (waiver != 0) tr('Waiver − {0}', [euro(waiver)]),
        if (car != 0) tr('Your car − {0}', [euro(car)]),
        if (accommodationPaid != 0)
          tr('Accommodation you paid − {0}', [euro(accommodationPaid)]),
        for (final k in blocks)
          if (k.owed != 0) tr('{0} you paid − {1}', [k.name, euro(k.owed)]),
        if (otherOwed != 0) tr('Other − {0}', [euro(otherOwed)]),
      ];
}
