import 'package:flutter/material.dart';

import '../data/activity_models.dart';
import '../data/budget_models.dart';
import '../data/budget_repository.dart';
import '../data/trip_models.dart';
import '../ui/budget_print.dart';
import '../ui/dates.dart';
import '../ui/helpers.dart';

/// Admin: the budget of a trip, or of an activity that is not in a trip.
///
/// Three tables: the people (what each owes the club or the club owes them),
/// the cars that drove athletes, and the accommodations. An empty field means
/// "use the default" (shown in grey); only what the admin types is saved.
///
/// A budget is a draft until it is closed: closing writes each total into the
/// club balance, where the families see it. A closed budget can only be
/// reopened (its amounts leave the balance again) or printed.
class BudgetScreen extends StatefulWidget {
  final String clubId;
  final String clubName;
  final Trip? trip;
  final Activity? activity;
  const BudgetScreen(
      {super.key, required this.clubId, required this.clubName, this.trip, this.activity})
      : assert((trip == null) != (activity == null));

  String get title => trip?.title ?? activity!.title;

  @override
  State<BudgetScreen> createState() => _BudgetScreenState();
}

class _BudgetScreenState extends State<BudgetScreen> {
  final _form = GlobalKey<FormState>();
  late Future<Budget> _data;
  bool _busy = false;
  bool _dirty = false;

  @override
  void initState() {
    super.initState();
    _data = widget.trip != null
        ? BudgetRepo.instance.forTrip(widget.trip!)
        : BudgetRepo.instance.forActivity(widget.activity!);
  }

  void _changed(VoidCallback f) => setState(() {
        f();
        _dirty = true;
      });

  Future<void> _save(Budget b) async {
    if (!_form.currentState!.validate()) {
      showInfo(context, 'Some values are not valid: check the fields in red.');
      return;
    }
    setState(() => _busy = true);
    try {
      await BudgetRepo.instance.save(b,
          clubId: widget.clubId, tripId: widget.trip?.id, activityId: widget.activity?.id);
      if (mounted) {
        setState(() => _dirty = false);
        showInfo(context, 'Budget saved.');
      }
    } catch (e) {
      if (mounted) showError(context, e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _close(Budget b) async {
    if (!_form.currentState!.validate()) {
      showInfo(context, 'Some values are not valid: check the fields in red.');
      return;
    }
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Close the budget?'),
        content: const Text('Each total is written into the club balance: the families '
            'see what they owe or what the club owes them, and can pay. The budget '
            'can no longer be changed unless you reopen it.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Close')),
        ],
      ),
    );
    if (ok != true) return;
    setState(() => _busy = true);
    try {
      await BudgetRepo.instance.finalize(b,
          clubId: widget.clubId, tripId: widget.trip?.id, activityId: widget.activity?.id);
      if (mounted) setState(() => _dirty = false);
    } catch (e) {
      if (mounted) showError(context, e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _reopen(Budget b) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Reopen the budget?'),
        content: const Text('Its amounts are taken out of the club balance until you '
            'close it again. Payments already made stay.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Reopen')),
        ],
      ),
    );
    if (ok != true) return;
    setState(() => _busy = true);
    try {
      await BudgetRepo.instance.reopen(b);
    } catch (e) {
      if (mounted) showError(context, e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /// Opens the budget in a new tab with the print dialog, where
  /// "Save as PDF" makes the PDF.
  void _pdf(Budget b) {
    final opened = printBudget(b, title: widget.title, clubName: widget.clubName);
    if (!opened) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('The browser blocked the new tab: allow pop-ups for this site.')));
    }
  }

  Future<bool> _confirmLeave() async {
    if (!_dirty) return true;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Leave without saving?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Stay')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Leave')),
        ],
      ),
    );
    return ok == true;
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<Budget>(
      future: _data,
      builder: (context, snap) {
        final b = snap.data;
        return PopScope(
          canPop: !_dirty,
          onPopInvokedWithResult: (didPop, _) async {
            if (!didPop && await _confirmLeave() && context.mounted) {
              setState(() => _dirty = false);
              Navigator.pop(context);
            }
          },
          child: Scaffold(
            appBar: AppBar(
              title: Text('Budget · ${widget.title}'),
              actions: [
                if (b != null)
                  IconButton(
                      tooltip: 'PDF',
                      icon: const Icon(Icons.picture_as_pdf_outlined),
                      onPressed: _busy ? null : () => _pdf(b)),
                if (b != null && !b.isFinal)
                  TextButton(
                      onPressed: _busy ? null : () => _save(b), child: const Text('Save')),
              ],
            ),
            body: snap.hasError
                ? Center(child: Text(errorText(snap.error!)))
                : b == null
                    ? const Center(child: CircularProgressIndicator())
                    : Form(key: _form, child: _body(b)),
          ),
        );
      },
    );
  }

  Widget _body(Budget b) {
    final text = Theme.of(context).textTheme;
    final drivers = b.drivers;
    final totals = b.lines.fold(0.0, (s, l) => s + b.total(l));
    final edit = !b.isFinal;
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Card(
          color: b.isFinal
              ? Theme.of(context).colorScheme.secondaryContainer
              : Theme.of(context).colorScheme.surfaceContainerHighest,
          child: ListTile(
            leading: Icon(b.isFinal ? Icons.lock : Icons.edit_note),
            title: Text(b.isFinal
                ? 'Closed${b.finalizedAt == null ? '' : ' on ${fmtDate(b.finalizedAt!)}'}'
                : 'Draft'),
            subtitle: Text(b.isFinal
                ? 'The totals are in the club balance: the families see them.'
                : 'Only admins see it. Close it when the costs are final.'),
            trailing: b.isFinal
                ? OutlinedButton(
                    onPressed: _busy ? null : () => _reopen(b), child: const Text('Reopen'))
                : FilledButton(
                    onPressed: _busy || b.lines.isEmpty ? null : () => _close(b),
                    child: const Text('Close budget')),
          ),
        ),
        const SizedBox(height: 8),
        const Text('Empty fields use the default shown in grey: the registration, '
            'or the FISO entry fee. Travel and accommodation (0–1): 1 = all with the '
            'club, 0 = not with the club, e.g. 0.5 for half the trip.'),
        const SizedBox(height: 8),
        Wrap(spacing: 24, runSpacing: 4, children: [
          Text('Cars: ${formatEuro(b.carsTotal)}'),
          Text('Accommodation: ${formatEuro(b.accommodationTotal)}'),
          Text('Entry fees: ${formatEuro(b.lines.fold(0.0, (s, l) => s + l.fee))}'),
          Text('Balance of all totals: ${totals >= 0 ? '' : '− '}${formatEuro(totals)}',
              style: const TextStyle(fontWeight: FontWeight.w600)),
        ]),
        const SizedBox(height: 16),
        Text('People', style: text.titleMedium),
        if (b.lines.isEmpty) const Text('Nobody registered yet.'),
        if (b.lines.isNotEmpty) _scroll(_peopleTable(b, edit)),
        const SizedBox(height: 24),
        Text('Cars', style: text.titleMedium),
        const Text('Every person whose car drove athletes. The car\'s cost is paid back '
            'to its owner and shared among everyone by their travel share.'),
        if (drivers.isEmpty) const Text('No car yet: tick "Car" in the table above.'),
        if (drivers.isNotEmpty) _scroll(_carsTable(b, drivers, edit)),
        const SizedBox(height: 24),
        Row(children: [
          Expanded(child: Text('Accommodation', style: text.titleMedium)),
          if (edit)
            TextButton.icon(
              icon: const Icon(Icons.add),
              label: const Text('Add accommodation'),
              onPressed: () => _changed(() => b.accommodations.add(BudgetAccommodation())),
            ),
        ]),
        const Text('Shared among everyone by their accommodation share.'),
        if (b.accommodations.isNotEmpty) _scroll(_accommodationTable(b, edit)),
      ],
    );
  }

  Widget _scroll(Widget table) =>
      SingleChildScrollView(scrollDirection: Axis.horizontal, child: table);

  DataTable _peopleTable(Budget b, bool edit) {
    DataColumn col(String label, {bool numeric = true}) =>
        DataColumn(label: Text(label, textAlign: TextAlign.center), numeric: numeric);
    return DataTable(
      columnSpacing: 16,
      headingRowHeight: 64,
      dataRowMinHeight: 56,
      dataRowMaxHeight: 64,
      columns: [
        col('Name', numeric: false),
        if (b.hasClasses) col('Class', numeric: false),
        col('Travel\n0–1'),
        col('Accom.\n0–1'),
        col('Car', numeric: false),
        col('Due:\nentry fee'),
        col('Due:\ntravel'),
        col('Due:\naccom.'),
        col('Due:\nother'),
        col('Owed:\nwaiver'),
        col('Owed:\ncar'),
        col('Owed:\nother'),
        col('Total'),
      ],
      rows: [
        for (final l in b.lines)
          DataRow(cells: [
            DataCell(Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(l.name),
                if (l.cancelledLate)
                  Text('cancelled late',
                      style: TextStyle(
                          fontSize: 12, color: Theme.of(context).colorScheme.error)),
              ],
            )),
            if (b.hasClasses) DataCell(Text(l.className ?? '–')),
            DataCell(_NumField(
              enabled: edit,
              key: ValueKey('${l.athleteId}-travel'),
              value: l.travel,
              hint: _fmt(l.defaultTravel),
              max: 1,
              onChanged: (v) => _changed(() => l.travel = v),
            )),
            DataCell(_NumField(
              enabled: edit,
              key: ValueKey('${l.athleteId}-accommodation'),
              value: l.accommodation,
              hint: _fmt(l.defaultAccommodation),
              max: 1,
              onChanged: (v) => _changed(() => l.accommodation = v),
            )),
            DataCell(Checkbox(
              value: l.drivesCar,
              onChanged: edit ? (v) => _changed(() => l.drives = v ?? false) : null,
            )),
            DataCell(_NumField(
              enabled: edit,
              key: ValueKey('${l.athleteId}-fee'),
              value: l.entryFee,
              hint: _fmt(l.defaultEntryFee),
              onChanged: (v) => _changed(() => l.entryFee = v),
            )),
            DataCell(Text(formatEuro(b.travelCost(l)))),
            DataCell(Text(formatEuro(b.accommodationCost(l)))),
            DataCell(_NumField(
              enabled: edit,
              key: ValueKey('${l.athleteId}-otherDue'),
              value: l.otherDue == 0 ? null : l.otherDue,
              hint: '0',
              allowNegative: true,
              onChanged: (v) => _changed(() => l.otherDue = v ?? 0),
            )),
            DataCell(_NumField(
              enabled: edit,
              key: ValueKey('${l.athleteId}-waiver'),
              value: l.waiver == 0 ? null : l.waiver,
              hint: '0',
              onChanged: (v) => _changed(() => l.waiver = v ?? 0),
            )),
            DataCell(Text(formatEuro(b.carRefund(l)))),
            DataCell(_NumField(
              enabled: edit,
              key: ValueKey('${l.athleteId}-other'),
              value: l.other == 0 ? null : l.other,
              hint: '0',
              allowNegative: true,
              onChanged: (v) => _changed(() => l.other = v ?? 0),
            )),
            DataCell(_TotalCell(b.total(l))),
          ]),
      ],
    );
  }

  DataTable _carsTable(Budget b, List<(BudgetLine, BudgetCar)> drivers, bool edit) =>
      DataTable(
        columnSpacing: 16,
        columns: const [
          DataColumn(label: Text('Car of')),
          DataColumn(label: Text('Km'), numeric: true),
          DataColumn(label: Text('€ per km'), numeric: true),
          DataColumn(label: Text('Highway €'), numeric: true),
          DataColumn(label: Text('Other €'), numeric: true),
          DataColumn(label: Text('Car total'), numeric: true),
        ],
        rows: [
          for (final (line, car) in drivers)
            DataRow(cells: [
              DataCell(Text(line.name)),
              DataCell(_NumField(
                enabled: edit,
                key: ValueKey('${car.athleteId}-km'),
                value: car.km == 0 ? null : car.km,
                hint: '0',
                onChanged: (v) => _changed(() => car.km = v ?? 0),
              )),
              DataCell(_NumField(
                enabled: edit,
                key: ValueKey('${car.athleteId}-rate'),
                value: car.euroPerKm == 0.21 ? null : car.euroPerKm,
                hint: '0.21',
                onChanged: (v) => _changed(() => car.euroPerKm = v ?? 0.21),
              )),
              DataCell(_NumField(
                enabled: edit,
                key: ValueKey('${car.athleteId}-highway'),
                value: car.highway == 0 ? null : car.highway,
                hint: '0',
                onChanged: (v) => _changed(() => car.highway = v ?? 0),
              )),
              DataCell(_NumField(
                enabled: edit,
                key: ValueKey('${car.athleteId}-other'),
                value: car.other == 0 ? null : car.other,
                hint: '0',
                onChanged: (v) => _changed(() => car.other = v ?? 0),
              )),
              DataCell(Text(formatEuro(car.cost))),
            ]),
        ],
      );

  DataTable _accommodationTable(Budget b, bool edit) => DataTable(
        columnSpacing: 16,
        columns: const [
          DataColumn(label: Text('Accommodation')),
          DataColumn(label: Text('Total cost €'), numeric: true),
          DataColumn(label: Text('')),
        ],
        rows: [
          for (final a in b.accommodations)
            DataRow(cells: [
              DataCell(SizedBox(
                width: 220,
                child: TextFormField(
                  key: ValueKey('${a.id}-name'),
                  enabled: edit,
                  initialValue: a.name,
                  decoration: const InputDecoration(
                      isDense: true, hintText: 'e.g. Hotel Roma, 2 nights'),
                  onChanged: (v) => _changed(() => a.name = v.trim()),
                ),
              )),
              DataCell(_NumField(
                enabled: edit,
                key: ValueKey('${a.id}-total'),
                value: a.total == 0 ? null : a.total,
                hint: '0',
                width: 100,
                onChanged: (v) => _changed(() => a.total = v ?? 0),
              )),
              DataCell(edit
                  ? IconButton(
                      tooltip: 'Remove',
                      icon: const Icon(Icons.delete_outline),
                      onPressed: () => _changed(() => b.accommodations.remove(a)),
                    )
                  : const SizedBox()),
            ]),
        ],
      );

  static String _fmt(double v) =>
      v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toStringAsFixed(2);
}

/// A small number field. Empty = null (the default, shown as [hint]).
class _NumField extends StatelessWidget {
  final double? value;
  final String hint;
  final double? max;
  final bool allowNegative;
  final bool enabled;
  final double width;
  final ValueChanged<double?> onChanged;

  const _NumField({
    super.key,
    required this.value,
    required this.hint,
    required this.onChanged,
    this.max,
    this.allowNegative = false,
    this.enabled = true,
    this.width = 72,
  });

  static double? parse(String s) {
    final t = s.trim().replaceAll(',', '.');
    return t.isEmpty ? null : double.tryParse(t);
  }

  String? _error(String? s) {
    if (s == null || s.trim().isEmpty) return null;
    final v = parse(s);
    if (v == null) return 'Number';
    if (!allowNegative && v < 0) return '≥ 0';
    if (max != null && v > max!) return '≤ ${max!.toStringAsFixed(0)}';
    return null;
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: width,
      child: TextFormField(
        enabled: enabled,
        initialValue: value == null ? '' : _BudgetScreenState._fmt(value!),
        textAlign: TextAlign.end,
        keyboardType: TextInputType.numberWithOptions(decimal: true, signed: allowNegative),
        decoration: InputDecoration(isDense: true, hintText: hint, errorMaxLines: 1),
        autovalidateMode: AutovalidateMode.onUserInteraction,
        validator: _error,
        onChanged: (s) {
          if (_error(s) == null) onChanged(parse(s));
        },
      ),
    );
  }
}

/// Red when the person owes the club, green otherwise.
class _TotalCell extends StatelessWidget {
  final double total;
  const _TotalCell(this.total);

  @override
  Widget build(BuildContext context) {
    final owes = total > 0.005;
    return Tooltip(
      message: owes ? 'Owes the club' : 'The club owes them',
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        decoration: BoxDecoration(
          color: owes ? Colors.red.shade100 : Colors.green.shade100,
          borderRadius: BorderRadius.circular(4),
        ),
        child: Text(formatEuro(total), style: const TextStyle(fontWeight: FontWeight.w600)),
      ),
    );
  }
}
