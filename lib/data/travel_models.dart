import '../l10n/l10n.dart';

/// Whether the registration of a new activity of [type] asks about travel.
/// Trips ask about both (see Trip).
bool asksTravelByDefault(String type) => type == 'competition' || type == 'camp';

/// Whether the registration of a new activity of [type] asks about
/// accommodation.
bool asksAccommodationByDefault(String type) => type == 'camp';

/// Where people leave from (code in the database → label), in the order used
/// by the budget.
Map<String, String> get departures =>
    {'cuneo': tr('Cuneo/Borgo'), 'torino': tr('Torino'), 'other': tr('Other')};

/// Whether an activity of [type] has a place to leave from. Trips always do.
bool hasDeparture(String type) => type != 'training' && type != 'event';

/// The place proposed for a person, from the postcode (CAP) in their address:
/// province of Cuneo 12010–12100, province of Torino 10010–10156, otherwise
/// (also without an address) "other".
String departureFromAddress(String? address) {
  // The last number of five digits: the CAP comes after the street.
  final found = RegExp(r'(?<!\d)\d{5}(?!\d)').allMatches(address ?? '');
  if (found.isEmpty) return 'other';
  final cap = int.parse(found.last[0]!);
  if (cap >= 12010 && cap <= 12100) return 'cuneo';
  if (cap >= 10010 && cap <= 10156) return 'torino';
  return 'other';
}

/// What a person answered about travel and accommodation when registering for
/// a trip or an activity. The budget takes its default values from here.
class TravelAnswers {
  /// Null = not asked (or, in "Who's coming", only admins may see it).
  final bool? withClub;
  final bool? accommodation;

  /// They can put their car.
  final bool drivesCar;

  /// Places in their car, driver included. Null also for registrations made
  /// before this was asked.
  final int? carSeats;

  /// A key of [departures]. Null = not asked, or registered before this was
  /// asked.
  final String? departure;

  const TravelAnswers(
      {this.withClub,
      this.accommodation,
      this.drivesCar = false,
      this.carSeats,
      this.departure});

  factory TravelAnswers.fromRow(Map<String, dynamic> r) => TravelAnswers(
        withClub: r['travels_with_club'] as bool?,
        accommodation: r['accommodation_with_club'] as bool?,
        drivesCar: r['drives_car'] as bool? ?? false,
        carSeats: r['car_seats'] as int?,
        departure: r['departure'] as String?,
      );

  /// Parameters of register_trip and register_athlete.
  Map<String, dynamic> toParams() => {
        'p_travels': withClub,
        'p_accommodation': accommodation,
        'p_drives': drivesCar,
        'p_car_seats': carSeats,
        'p_departure': departure,
      };

  String get carText =>
      carSeats == null ? tr('Puts their car') : tr('Puts their car ({0})', [_places(carSeats!)]);

  /// Readable text; empty when nothing was asked.
  String describe() => [
        if (withClub != null) withClub! ? tr('Travels with the club') : tr('Own travel'),
        if (departure != null) tr('Leaves from: {0}', [departures[departure]]),
        if (drivesCar) carText,
        if (accommodation != null)
          accommodation! ? tr('Club accommodation') : tr('Own accommodation'),
      ].join(' · ');
}

String _places(int n) => n == 1 ? tr('1 place') : tr('{0} places', [n]);

/// Totals for the organisation, e.g. "12 travel with the club · 3 cars, 13
/// places · 10 in club accommodation". Empty when nobody was asked.
String travelTotals(Iterable<TravelAnswers> answers) {
  final cars = answers.where((a) => a.drivesCar);
  final places = cars.fold(0, (s, a) => s + (a.carSeats ?? 0));
  return [
    if (answers.any((a) => a.withClub != null))
      tr('{0} travel with the club', [answers.where((a) => a.withClub == true).length]),
    if (cars.isNotEmpty)
      [
        cars.length == 1 ? tr('1 car') : tr('{0} cars', [cars.length]),
        if (places > 0) _places(places),
      ].join(', '),
    if (answers.any((a) => a.accommodation != null))
      tr('{0} in club accommodation', [answers.where((a) => a.accommodation == true).length]),
  ].join(' · ');
}

/// The travel and accommodation part of a registration form: which questions
/// are shown, their default answers and the result. The database applies the
/// same rules.
class TravelForm {
  final bool asksTravel;
  final bool asksAccommodation;

  /// Only parents are asked for their car.
  final bool isParent;

  /// The place to leave from is asked (see [hasDeparture]).
  final bool asksPlace;

  bool travels;
  bool accommodation;
  bool drives;
  int? carSeats;

  /// A key of [departures].
  String departure;

  /// [previous]: the answers of a registration that is being changed.
  /// [address]: the person's address, for the place proposed.
  TravelForm({
    required this.asksTravel,
    required this.asksAccommodation,
    required this.isParent,
    this.asksPlace = false,
    String? address,
    TravelAnswers? previous,
  })  : travels = previous?.withClub ?? true,
        accommodation = previous?.accommodation ?? true,
        drives = previous?.drivesCar ?? false,
        carSeats = previous?.carSeats,
        departure = previous?.departure ?? departureFromAddress(address);

  bool get asksDeparture => asksPlace && asksTravel && travels;
  bool get asksCar => asksTravel && travels && isParent;
  bool get asksCarSeats => asksCar && drives;
  bool get isComplete => !asksCarSeats || carSeats != null;

  /// Only the answers to the questions that are shown.
  TravelAnswers get answers => TravelAnswers(
        withClub: asksTravel ? travels : null,
        accommodation: asksAccommodation ? accommodation : null,
        drivesCar: asksCarSeats,
        carSeats: asksCarSeats ? carSeats : null,
        departure: asksDeparture ? departure : null,
      );
}
