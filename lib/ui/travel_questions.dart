import 'package:flutter/material.dart';

import '../data/travel_models.dart';
import '../l10n/l10n.dart';

/// Shown when the form is sent without the number of places in the car.
String get carSeatsMissing =>
    tr('Say how many places there are in your car.');

/// The travel and accommodation questions of a registration form (trips and
/// single activities).
class TravelQuestions extends StatelessWidget {
  final TravelForm form;

  /// Called after an answer has changed in [form].
  final VoidCallback onChanged;
  const TravelQuestions({super.key, required this.form, required this.onChanged});

  Widget _yesNo(String label, bool value, void Function(bool) set) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(label),
          const SizedBox(height: 4),
          SegmentedButton<bool>(
            segments: [
              ButtonSegment(value: true, label: Text(tr('Yes'))),
              ButtonSegment(value: false, label: Text(tr('No'))),
            ],
            selected: {value},
            onSelectionChanged: (s) {
              set(s.first);
              onChanged();
            },
          ),
        ]),
      );

  @override
  Widget build(BuildContext context) {
    final f = form;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      if (f.asksTravel)
        _yesNo(tr('Travelling with the club?'), f.travels, (v) => f.travels = v),
      if (f.asksDeparture)
        DropdownButtonFormField<String>(
          initialValue: f.departure,
          decoration: InputDecoration(
              labelText: tr('Where do you leave from?'),
              helperText: tr('Proposed from the address in the profile')),
          items: [
            for (final d in departures.entries)
              DropdownMenuItem(value: d.key, child: Text(d.value)),
          ],
          onChanged: (v) {
            f.departure = v!;
            onChanged();
          },
        ),
      if (f.asksCar) _yesNo(tr('Can you put your car?'), f.drives, (v) => f.drives = v),
      if (f.asksCarSeats)
        DropdownButtonFormField<int>(
          initialValue: f.carSeats,
          decoration: InputDecoration(
              labelText: tr('How many places on your car (including you)? *')),
          items: [
            for (var n = 1; n <= 9; n++) DropdownMenuItem(value: n, child: Text('$n')),
          ],
          onChanged: (v) {
            f.carSeats = v;
            onChanged();
          },
        ),
      if (f.asksAccommodation)
        _yesNo(tr('Accommodation with the club?'), f.accommodation,
            (v) => f.accommodation = v),
    ]);
  }
}

/// Admin: the two switches that add these questions to a registration.
class TravelQuestionSwitches extends StatelessWidget {
  final bool travel;
  final bool accommodation;
  final void Function(bool) onTravel;
  final void Function(bool) onAccommodation;
  const TravelQuestionSwitches({
    super.key,
    required this.travel,
    required this.accommodation,
    required this.onTravel,
    required this.onAccommodation,
  });

  @override
  Widget build(BuildContext context) {
    return Column(children: [
      SwitchListTile(
        contentPadding: EdgeInsets.zero,
        title: Text(tr('Add questions about travel?')),
        subtitle: Text(tr('Travelling with the club and where from (not in trainings '
            'and events); for parents also their car and its places')),
        value: travel,
        onChanged: onTravel,
      ),
      SwitchListTile(
        contentPadding: EdgeInsets.zero,
        title: Text(tr('Add questions about accommodation?')),
        subtitle: Text(tr('Accommodation with the club')),
        value: accommodation,
        onChanged: onAccommodation,
      ),
    ]);
  }
}
