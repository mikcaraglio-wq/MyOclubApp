/// Whether the registration of a new activity of [type] asks about travel.
/// Trips ask about both (see Trip).
bool asksTravelByDefault(String type) => type == 'competition' || type == 'camp';

/// Whether the registration of a new activity of [type] asks about
/// accommodation.
bool asksAccommodationByDefault(String type) => type == 'camp';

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

  const TravelAnswers(
      {this.withClub, this.accommodation, this.drivesCar = false, this.carSeats});

  factory TravelAnswers.fromRow(Map<String, dynamic> r) => TravelAnswers(
        withClub: r['travels_with_club'] as bool?,
        accommodation: r['accommodation_with_club'] as bool?,
        drivesCar: r['drives_car'] as bool? ?? false,
        carSeats: r['car_seats'] as int?,
      );

  /// Parameters of register_trip and register_athlete.
  Map<String, dynamic> toParams() => {
        'p_travels': withClub,
        'p_accommodation': accommodation,
        'p_drives': drivesCar,
        'p_car_seats': carSeats,
      };

  String get carText =>
      carSeats == null ? 'Puts their car' : 'Puts their car (${_places(carSeats!)})';

  /// Readable text; empty when nothing was asked.
  String describe() => [
        if (withClub != null) withClub! ? 'Travels with the club' : 'Own travel',
        if (drivesCar) carText,
        if (accommodation != null)
          accommodation! ? 'Club accommodation' : 'Own accommodation',
      ].join(' · ');
}

String _places(int n) => n == 1 ? '1 place' : '$n places';

/// Totals for the organisation, e.g. "12 travel with the club · 3 cars, 13
/// places · 10 in club accommodation". Empty when nobody was asked.
String travelTotals(Iterable<TravelAnswers> answers) {
  final cars = answers.where((a) => a.drivesCar);
  final places = cars.fold(0, (s, a) => s + (a.carSeats ?? 0));
  return [
    if (answers.any((a) => a.withClub != null))
      '${answers.where((a) => a.withClub == true).length} travel with the club',
    if (cars.isNotEmpty)
      '${cars.length} ${cars.length == 1 ? 'car' : 'cars'}'
          '${places == 0 ? '' : ', ${_places(places)}'}',
    if (answers.any((a) => a.accommodation != null))
      '${answers.where((a) => a.accommodation == true).length} in club accommodation',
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

  bool travels;
  bool accommodation;
  bool drives;
  int? carSeats;

  /// [previous]: the answers of a registration that is being changed.
  TravelForm({
    required this.asksTravel,
    required this.asksAccommodation,
    required this.isParent,
    TravelAnswers? previous,
  })  : travels = previous?.withClub ?? true,
        accommodation = previous?.accommodation ?? true,
        drives = previous?.drivesCar ?? false,
        carSeats = previous?.carSeats;

  bool get asksCar => asksTravel && travels && isParent;
  bool get asksCarSeats => asksCar && drives;
  bool get isComplete => !asksCarSeats || carSeats != null;

  /// Only the answers to the questions that are shown.
  TravelAnswers get answers => TravelAnswers(
        withClub: asksTravel ? travels : null,
        accommodation: asksAccommodation ? accommodation : null,
        drivesCar: asksCarSeats,
        carSeats: asksCarSeats ? carSeats : null,
      );
}
