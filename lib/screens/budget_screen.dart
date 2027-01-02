import 'package:flutter/material.dart';

import '../data/activity_models.dart';
import '../data/budget_models.dart';
import '../data/budget_repository.dart';
import '../data/reports.dart';
import '../data/travel_models.dart';
import '../data/trip_models.dart';
import '../l10n/l10n.dart';
import '../ui/budget_pdf.dart';
import '../ui/dates.dart';
import '../ui/departure_colors.dart';
import '../ui/helpers.dart';
import '../ui/person_picker.dart';
import '../ui/report_export.dart';

/// Admin: the budget of a trip, or of an activity that is not in a trip.
///
/// Three tables: the people (what each owes the club or the club owes them),
/// the cars that drove athletes, and the accommodations. An empty field means
/// "use the default" (shown in grey); only what the admin types is saved.
///
/// A budget is a draft until it is closed: closing writes each total into the
/// club balance, where the families see it. A closed budget can only be
/// reopened (its amounts leave the balance again) or downloaded.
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

/// A column of a table and how to make its cells.
typedef _Column<T> = ({DataColumn column, Widget Function(T) cell});

class _BudgetScreenState extends State<BudgetScreen> {
  final _form = GlobalKey<FormState>();
  late Future<Budget> _data;
  bool _busy = false;
  bool _dirty = false;

  @override
  void initState() {
    super.initState();
    _data = _load();
  }

  Future<Budget> _load() => widget.trip != null
      ? BudgetRepo.instance.forTrip(widget.trip!)
      : BudgetRepo.instance.forActivity(widget.activity!);

  void _changed(VoidCallback f) => setState(() {
        f();
        _dirty = true;
      });

  Future<void> _save(Budget b) async {
    if (!_form.currentState!.validate()) {
      showInfo(context, tr('Some values are not valid: check the fields in red.'));
      return;
    }
    setState(() => _busy = true);
    try {
      await BudgetRepo.instance.save(b,
          clubId: widget.clubId, tripId: widget.trip?.id, activityId: widget.activity?.id);
      if (mounted) {
        setState(() => _dirty = false);
        showInfo(context, tr('Budget saved.'));
      }
    } catch (e) {
      if (mounted) showError(context, e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _close(Budget b) async {
    if (!_form.currentState!.validate()) {
      showInfo(context, tr('Some values are not valid: check the fields in red.'));
      return;
    }
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(tr('Close the budget?')),
        content: Text(tr('Each total is written into the club balance: the families '
            'see what they owe or what the club owes them, and can pay. The budget '
            'can no longer be changed unless you reopen it.')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(tr('Cancel'))),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: Text(tr('Close'))),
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
        title: Text(tr('Reopen the budget?')),
        content: Text(tr('Its amounts are taken out of the club balance until you '
            'close it again. Payments already made stay.')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(tr('Cancel'))),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: Text(tr('Reopen'))),
        ],
      ),
    );
    if (ok != true) return;
    setState(() => _busy = true);
    try {
      await BudgetRepo.instance.reopen(b);
      // Loaded again: a budget closed before places were added has them now.
      if (mounted) setState(() => _data = _load());
    } catch (e) {
      if (mounted) showError(context, e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /// Downloads the budget as a PDF file.
  void _pdf(Budget b) {
    try {
      downloadPdfFile(budgetPdf(b, title: widget.title, clubName: widget.clubName),
          fileNameFrom(tr('budget {0}', [widget.title]), 'pdf'));
    } catch (e) {
      showError(context, e);
    }
  }

  Future<bool> _confirmLeave() async {
    if (!_dirty) return true;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(tr('Leave without saving?')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(tr('Stay'))),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: Text(tr('Leave'))),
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
              title: Text(tr('Budget · {0}', [widget.title])),
              actions: [
                if (b != null)
                  IconButton(
                      tooltip: tr('Download PDF'),
                      icon: const Icon(Icons.picture_as_pdf_outlined),
                      onPressed: _busy ? null : () => _pdf(b)),
              ],
            ),
            bottomNavigationBar: b == null || b.isFinal ? null : _saveBar(b),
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

  /// Always visible below a draft: whether there are unsaved changes, and the
  /// button to save them.
  Widget _saveBar(Budget b) {
    final scheme = Theme.of(context).colorScheme;
    return Material(
      color: _dirty ? scheme.errorContainer : scheme.surfaceContainerHigh,
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          child: Row(children: [
            Expanded(
              child: Text(
                _dirty
                    ? tr('Changes not saved: they are lost if you reload the page.')
                    : tr('No changes to save.'),
                style: TextStyle(color: _dirty ? scheme.onErrorContainer : null),
              ),
            ),
            const SizedBox(width: 12),
            FilledButton.icon(
              icon: const Icon(Icons.save_outlined),
              label: Text(tr('Save changes')),
              onPressed: _busy || !_dirty ? null : () => _save(b),
            ),
          ]),
        ),
      ),
    );
  }

  Widget _body(Budget b) {
    final text = Theme.of(context).textTheme;
    final drivers = b.drivers;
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
                ? (b.finalizedAt == null
                    ? tr('Closed#budget')
                    : tr('Closed on {0}', [fmtDate(b.finalizedAt!)]))
                : tr('Draft')),
            subtitle: Text(b.isFinal
                ? tr('The totals are in the club balance: the families see them.')
                : tr('Only admins see it. Close it when the costs are final.')),
            trailing: b.isFinal
                ? OutlinedButton(
                    onPressed: _busy ? null : () => _reopen(b), child: Text(tr('Reopen')))
                : FilledButton(
                    onPressed: _busy || b.lines.isEmpty ? null : () => _close(b),
                    child: Text(tr('Close budget'))),
          ),
        ),
        const SizedBox(height: 8),
        Text(tr('Empty fields use the default shown in grey: the registration, '
            'or the FISO entry fee (– = not entered in that race). Travel and accommodation (0–1): 1 = all with the '
            'club, 0 = not with the club, e.g. 0.5 for half the trip.')),
        if (b.hasDepartures)
          Text(tr('People are grouped and coloured by the place they leave from: '
              'the registration, or the postcode of their address. People not '
              'travelling with the club are at the end, without colour.')),
        const SizedBox(height: 8),
        Wrap(spacing: 24, runSpacing: 4, children: [
          Text(tr('Cars: {0}', [formatEuro(b.carsTotal)])),
          Text(tr('Accommodation: {0}', [formatEuro(b.accommodationTotal)])),
          Text(tr('Entry fees: {0}', [formatEuro(b.feesTotal)])),
        ]),
        const SizedBox(height: 16),
        Row(children: [
          Expanded(child: Text(tr('People'), style: text.titleMedium)),
          if (edit && b.lines.isNotEmpty)
            TextButton.icon(
              icon: const Icon(Icons.add),
              label: Text(tr('Add block')),
              onPressed: b.blocks.length >= BudgetBlock.maxPerBudget
                  ? null
                  : () => _addBlock(b),
            ),
        ]),
        Text(tr('A block is another cost, e.g. a dinner: what the club and the '
            'people paid for it is shared by weight.')),
        if (b.lines.isEmpty) Text(tr('Nobody registered yet.')),
        if (b.lines.isNotEmpty) ...[
          _peopleTable(b, edit),
          const SizedBox(height: 16),
          _scroll(_clubTable(b, edit)),
          const SizedBox(height: 8),
          _expenses(b),
        ],
        const SizedBox(height: 24),
        Text(tr('Waiver from the club'), style: text.titleMedium),
        Text(tr('Given to each person with the right for the club waiver: juniors, '
            'unless changed in the profile. A new amount here replaces all the waivers '
            'typed in the table.')),
        Row(children: [
          const Text('€ '),
          _NumField(
            enabled: edit,
            key: const ValueKey('junior-waiver'),
            value: b.juniorWaiver == 0 ? null : b.juniorWaiver,
            hint: '0',
            width: 100,
            onChanged: (v) => _changed(() => b.juniorWaiver = v ?? 0),
          ),
          const SizedBox(width: 12),
          Text(tr('× {0} with the right', [b.lines.where((l) => l.hasWaiverRight).length])),
        ]),
        const SizedBox(height: 24),
        Text(tr('Cars'), style: text.titleMedium),
        Text(b.hasDepartures
            ? tr('Every person whose car drove athletes. The car\'s cost is paid back '
                'to its owner and shared among the people leaving from the same '
                'place by their travel share.')
            : tr('Every person whose car drove athletes. The car\'s cost is paid back '
                'to its owner and shared among everyone by their travel share.')),
        if (b.hasDepartures)
          for (final place in departures.keys)
            if (b.lines.any((l) => l.isTravelling && l.leavesFrom == place)) _placeSummary(b, place),
        if (drivers.isEmpty) Text(tr('No car yet: tick "Car" in the table above.')),
        if (drivers.isNotEmpty) _scroll(_carsTable(b, drivers, edit)),
        const SizedBox(height: 24),
        Row(children: [
          Expanded(child: Text(tr('Accommodation'), style: text.titleMedium)),
          if (edit)
            TextButton.icon(
              icon: const Icon(Icons.add),
              label: Text(tr('Add accommodation')),
              onPressed: () => _changed(() => b.accommodations.add(BudgetAccommodation())),
            ),
        ]),
        Text(tr('Shared among everyone by their accommodation share. If a person paid, '
            'the amount goes under "Owed: accom." in their row.')),
        if (b.accommodations.isNotEmpty) _scroll(_accommodationTable(b, edit)),
      ],
    );
  }

  /// How the cars of one place are shared, e.g. "Torino: cars € 90.00 ÷ 3
  /// travel shares = € 30.00".
  Widget _placeSummary(Budget b, String place) {
    final cost = b.carsFrom(place);
    final shares = b.travelSharesFrom(place);
    final unpaid = cost > 0 && shares == 0;
    return Container(
      margin: const EdgeInsets.only(top: 4),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      color: _placeColor(place),
      child: Text(
        [
          tr('{0}: cars {1}', [departures[place], formatEuro(cost)]),
          if (unpaid)
            tr(' – nobody to share them: all travel shares are 0')
          else if (shares > 0)
            tr(' ÷ {0} travel shares = {1}', [_fmt(shares), formatEuro(cost / shares)]),
        ].join(),
        style: unpaid ? TextStyle(color: Theme.of(context).colorScheme.error) : null,
      ),
    );
  }

  static Color _placeColor(String place) => Color(0xFF000000 | departureColors[place]!);

  /// The row background: the colour of the person's place, none for people
  /// not travelling with the club.
  static WidgetStateProperty<Color?>? _rowColor(Budget b, BudgetLine l) =>
      b.hasDepartures && l.isTravelling
          ? WidgetStatePropertyAll(_placeColor(l.leavesFrom))
          : null;

  Widget _scroll(Widget table) => _HorizontalScroll(child: table);

  /// A table made of blocks of columns, with a vertical line between them.
  /// Each column comes with the function that makes its cell.
  static DataTable _blockTable<T>(List<List<_Column<T>>> blocks, List<T> items,
      {required LocalKey Function(T) rowKey,
      required WidgetStateProperty<Color?>? Function(T) color}) {
    const height = 64.0;
    const line = SizedBox(height: height, child: VerticalDivider(width: 1, thickness: 2));
    final all = [
      for (final (i, block) in blocks.where((k) => k.isNotEmpty).indexed) ...[
        if (i > 0) (column: const DataColumn(label: line), cell: (T _) => line),
        ...block,
      ],
    ];
    return DataTable(
      columnSpacing: 14,
      headingRowHeight: height,
      dataRowMinHeight: height,
      dataRowMaxHeight: height,
      columns: [for (final c in all) c.column],
      rows: [
        for (final item in items)
          DataRow(
              key: rowKey(item),
              color: color(item),
              cells: [for (final c in all) DataCell(c.cell(item))]),
      ],
    );
  }

  static DataColumn _col(String label, {bool numeric = true}) =>
      DataColumn(label: Text(label, textAlign: TextAlign.center), numeric: numeric);

  /// The names stay in place, the other columns scroll next to them. The rows
  /// of the two tables line up because every row has the same height.
  Widget _peopleTable(Budget b, bool edit) {
    Widget money(double v) => Text(formatEuro(v));
    final List<_Column<BudgetLine>> name = [
      (
        column: _col(tr('Name'), numeric: false),
        cell: (l) => Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(l.name),
                if (l.cancelledLate)
                  Text(tr('cancelled late'),
                      style: TextStyle(
                          fontSize: 12, color: Theme.of(context).colorScheme.error)),
                if (!l.isRegistered)
                  Text(tr('not registered'), style: const TextStyle(fontSize: 12)),
              ],
            ),
      ),
    ];

    final List<_Column<BudgetLine>> entry = [
      if (b.hasClasses)
        (column: _col(tr('Class'), numeric: false), cell: (l) => Text(l.className ?? '–')),
      for (final r in b.races)
        (
          column: _raceColumn(tr('Class'), r, numeric: false),
          cell: (l) => Text(l.raceClasses[r.id] ?? '–'),
        ),
      if (b.races.isEmpty)
        (
          column: _col(tr('Due:\nentry fee')),
          cell: (l) => _NumField(
                enabled: edit,
                key: ValueKey('${l.athleteId}-fee'),
                value: l.entryFee,
                hint: _fmt(l.defaultEntryFee),
                onChanged: (v) => _changed(() => l.entryFee = v),
              ),
        ),
      for (final r in b.races)
        (
          column: _raceColumn(tr('Due: entry fee'), r),
          cell: (l) => _NumField(
                enabled: edit,
                key: ValueKey('${l.athleteId}-fee-${r.id}'),
                value: l.raceFees[r.id],
                // "–" = not entered in this race (counts as 0)
                hint: l.defaultRaceFees.containsKey(r.id)
                    ? _fmt(l.defaultRaceFees[r.id]!)
                    : '–',
                onChanged: (v) => _changed(() =>
                    v == null ? l.raceFees.remove(r.id) : l.raceFees[r.id] = v),
              ),
        ),
      (
        column: _col(tr('Owed:\nwaiver')),
        cell: (l) => _NumField(
              enabled: edit,
              // A new waiver from the club empties these fields: new keys.
              key: ValueKey('${l.athleteId}-waiver-${b.juniorWaiver}'),
              value: l.typedWaiver,
              hint: _fmt(b.defaultWaiver(l)),
              onChanged: (v) => _changed(() {
                l.typedWaiver = v;
                b.applyWaivers();
              }),
            ),
      ),
    ];

    final List<_Column<BudgetLine>> travel = [
      if (b.hasDepartures)
        (
          column: _col(tr('Leaves\nfrom'), numeric: false),
          cell: (l) => !edit || !l.isTravelling
              ? Text(l.isTravelling ? departures[l.leavesFrom]! : '–')
              : DropdownButton<String>(
                  value: l.leavesFrom,
                  underline: const SizedBox(),
                  items: [
                    for (final d in departures.entries)
                      DropdownMenuItem(value: d.key, child: Text(d.value)),
                  ],
                  onChanged: (v) => _changed(() {
                    l.departure = v == l.defaultDeparture ? null : v;
                    b.sortLines(); // the person moves to the new group
                  }),
                ),
        ),
      (
        column: _col(tr('Travel\n0–1')),
        // Sorted only when leaving the field: while typing "0.5" the first
        // "0" would already move the person to the end.
        cell: (l) => Focus(
              canRequestFocus: false,
              skipTraversal: true,
              onFocusChange: (focused) {
                if (!focused && mounted) setState(b.sortLines);
              },
              child: _NumField(
                enabled: edit,
                key: ValueKey('${l.athleteId}-travel'),
                value: l.travel,
                hint: _fmt(l.defaultTravel),
                max: 1,
                onChanged: (v) => _changed(() => l.travel = v),
              ),
            ),
      ),
      (
        column: _col(tr('Car'), numeric: false),
        cell: (l) => Checkbox(
              value: l.drivesCar,
              onChanged: edit
                  ? (v) => _changed(() {
                        l.drives = v ?? false;
                        b.sortLines();
                      })
                  : null,
            ),
      ),
      (column: _col(tr('Due:\ntravel')), cell: (l) => money(b.travelCost(l))),
      (column: _col(tr('Owed:\ncar')), cell: (l) => money(b.carRefund(l))),
    ];

    final List<_Column<BudgetLine>> accommodation = [
      (
        column: _col(tr('Accom.\n0–1')),
        cell: (l) => _NumField(
              enabled: edit,
              key: ValueKey('${l.athleteId}-accommodation'),
              value: l.accommodation,
              hint: _fmt(l.defaultAccommodation),
              max: 1,
              onChanged: (v) => _changed(() => l.accommodation = v),
            ),
      ),
      (column: _col(tr('Due:\naccom.')), cell: (l) => money(b.accommodationCost(l))),
      (column: _col(tr('Owed:\naccom.')), cell: (l) => money(b.accommodationPaid(l))),
    ];

    // Only in budgets made before the blocks.
    final List<_Column<BudgetLine>> oldOther = [
      if (b.hasOldOther) ...[
        (
          column: _col(tr('Due:\nother')),
          cell: (l) => _NumField(
                enabled: edit,
                key: ValueKey('${l.athleteId}-otherDue'),
                value: l.otherDue == 0 ? null : l.otherDue,
                hint: '0',
                allowNegative: true,
                onChanged: (v) => _changed(() => l.otherDue = v ?? 0),
              ),
        ),
        (
          column: _col(tr('Owed:\nother')),
          cell: (l) => _NumField(
                enabled: edit,
                key: ValueKey('${l.athleteId}-other'),
                value: l.other == 0 ? null : l.other,
                hint: '0',
                allowNegative: true,
                onChanged: (v) => _changed(() => l.other = v ?? 0),
              ),
        ),
      ],
    ];

    DataTable table(List<List<_Column<BudgetLine>>> blocks) => _blockTable<BudgetLine>(
          blocks,
          b.lines,
          rowKey: (l) => ValueKey(l.athleteId),
          color: (l) => _rowColor(b, l),
        );
    return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Padding(
        padding: const EdgeInsets.only(top: _HorizontalScroll.barSpace),
        child: DecoratedBox(
          position: DecorationPosition.foreground,
          decoration: BoxDecoration(
              border: Border(
                  right: BorderSide(color: Theme.of(context).dividerColor, width: 2))),
          child: table([name]),
        ),
      ),
      Expanded(child: _HorizontalScroll(barOnTop: true, child: table([
        entry,
        travel,
        accommodation,
        for (final k in b.blocks) _blockColumns(b, k, edit),
        oldOther,
        [(column: _col(tr('Total')), cell: (l) => _TotalCell(b.total(l)))],
      ]))),
    ]);
  }

  /// The columns of another cost: what the person paid, weight, what is due.
  List<_Column<BudgetLine>> _blockColumns(Budget b, BudgetBlock k, bool edit) => [
        (
          column: DataColumn(
            numeric: true,
            label: Row(children: [
              if (edit)
                PopupMenuButton<VoidCallback>(
                  tooltip: tr('Change {0}', [k.name]),
                  icon: const Icon(Icons.more_vert, size: 18),
                  onSelected: (f) => f(),
                  itemBuilder: (_) => [
                    PopupMenuItem(
                        value: () => _renameBlock(k), child: Text(tr('Rename'))),
                    PopupMenuItem(
                        value: () => _removeBlock(b, k), child: Text(tr('Remove'))),
                  ],
                ),
              _blockLabel(tr('Owed:'), k),
            ]),
          ),
          cell: (l) => _NumField(
                enabled: edit,
                key: ValueKey('${l.athleteId}-${k.id}-owed'),
                value: l.blockOwed[k.id],
                hint: '0',
                onChanged: (v) => _changed(() =>
                    v == null ? l.blockOwed.remove(k.id) : l.blockOwed[k.id] = v),
              ),
        ),
        (
          column: _col(tr('Weight\n0–1')),
          cell: (l) => _NumField(
                enabled: edit,
                key: ValueKey('${l.athleteId}-${k.id}-weight'),
                value: l.blockWeights[k.id],
                hint: _fmt(l.defaultWeight),
                max: 1,
                onChanged: (v) => _changed(() =>
                    v == null ? l.blockWeights.remove(k.id) : l.blockWeights[k.id] = v),
              ),
        ),
        (
          column: DataColumn(numeric: true, label: _blockLabel(tr('Due:'), k)),
          cell: (l) => Text(formatEuro(b.blockCost(k, l))),
        ),
      ];

  /// A heading with the name of a block; a long name is cut.
  static Widget _blockLabel(String what, BudgetBlock k) => ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 110),
        child: Text('$what\n${k.name}',
            textAlign: TextAlign.end, maxLines: 3, overflow: TextOverflow.ellipsis),
      );

  Future<void> _addBlock(Budget b) async {
    final name = await askText(context,
        title: tr('Add block'), label: tr('Name, e.g. Dinner'));
    if (name == null || name.trim().isEmpty || !mounted) return;
    _changed(() => b.blocks.add(BudgetBlock(name: name.trim())));
  }

  Future<void> _renameBlock(BudgetBlock k) async {
    final name = await askText(context, title: tr('Rename block'), label: tr('Name'), initial: k.name);
    if (name == null || name.trim().isEmpty || !mounted) return;
    _changed(() => k.name = name.trim());
  }

  Future<void> _removeBlock(Budget b, BudgetBlock k) async {
    final ok = await confirmDelete(context,
        title: tr('Remove {0}?', [k.name]), message: tr('Its amounts and weights are removed.'));
    if (ok && mounted) _changed(() => b.removeBlock(k));
  }

  /// One row: what the club paid, what comes back and what it costs the club.
  DataTable _clubTable(Budget b, bool edit) {
    _Column<Budget> money(String label, double v, {bool bold = false}) => (
          column: _col(label),
          cell: (_) => Text('${v < -0.005 ? '− ' : ''}${formatEuro(v)}',
              style: bold ? const TextStyle(fontWeight: FontWeight.w600) : null),
        );
    return _blockTable<Budget>(
      [
        [(column: _col(tr('Club'), numeric: false), cell: (_) => Text(widget.clubName))],
        [money(tr('Paid:\nentry fees'), b.feesTotal)],
        [money(tr('Paid:\naccom.'), b.clubAccommodation)],
        for (final k in b.blocks)
          [
            (
              column: DataColumn(numeric: true, label: _blockLabel(tr('Paid:'), k)),
              cell: (_) => _NumField(
                    enabled: edit,
                    key: ValueKey('club-${k.id}'),
                    value: k.clubAmount == 0 ? null : k.clubAmount,
                    hint: '0',
                    onChanged: (v) => _changed(() => k.clubAmount = v ?? 0),
                  ),
            ),
          ],
        [if (b.hasOldOther) money(tr('Paid:\nother'), b.clubOldOther)],
        [
          money(tr('Paid\nin total'), b.clubPaid),
          money(tr('Back from\nthe people'), b.peopleTotal),
        ],
        [
          money(tr('Waivers\ngiven'), b.waiversTotal),
          money(tr('Cost for\nthe club'), b.clubCost, bold: true),
        ],
      ],
      [b],
      rowKey: (_) => const ValueKey('club'),
      color: (_) => const WidgetStatePropertyAll(Color(0xFF000000 | clubColor)),
    );
  }

  /// All expenses, and who bears them in the end.
  Widget _expenses(Budget b) {
    final parts = [
      tr('entry fees {0}', [formatEuro(b.feesTotal)]),
      tr('travel {0}', [formatEuro(b.carsTotal)]),
      tr('accommodation {0}', [formatEuro(b.accommodationTotal)]),
      for (final k in b.blocks) '${k.name} ${formatEuro(b.blockTotal(k))}',
      if (b.hasOldOther) tr('other {0}', [formatEuro(b.lines.fold(0.0, (s, l) => s + l.otherDue))]),
    ];
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(tr('Expenses: {0} = {1}', [parts.join(' + '), formatEuro(b.expenses)])),
      Text(tr('Paid in the end by: people {0} + '
          'club {1} = {2}', [formatEuro(b.expenses - b.clubCost), formatEuro(b.clubCost), formatEuro(b.expenses)])),
      if (b.notShared > 0.005)
        Text(tr('{0} is left to the club because nobody shares it: '
            'check the 0–1 columns.', [formatEuro(b.notShared)]),
            style: TextStyle(color: Theme.of(context).colorScheme.error)),
    ]);
  }

  /// Who paid for an accommodation: the club or anyone with a profile.
  Widget _payerField(Budget b, BudgetAccommodation a, bool edit) {
    String name(String? id) => id == null
        ? tr('Club')
        : b.lines.where((l) => l.athleteId == id).firstOrNull?.name ?? '?';
    if (!edit) return Text(name(a.paidBy));
    const choose = 'choose'; // not an id: opens the list of people
    return DropdownButton<String?>(
      key: ValueKey('${a.id}-payer'),
      value: a.paidBy,
      underline: const SizedBox(),
      items: [
        DropdownMenuItem(value: null, child: Text(tr('Club'))),
        if (a.paidBy != null)
          DropdownMenuItem(value: a.paidBy, child: Text(name(a.paidBy))),
        DropdownMenuItem(value: choose, child: Text(tr('Choose a person…'))),
      ],
      onChanged: (v) async {
        if (v == a.paidBy) return;
        if (v == null) return _changed(() => b.setPayer(a, null));
        final p = await pickClubPerson(context, widget.clubId, title: tr('Who paid?'));
        if (p == null || !mounted) return;
        _changed(() => b.setPayer(a, p.id, name: '${p.lastName} ${p.firstName}'));
      },
    );
  }

  /// A column of one race (class or entry fee). Long titles are cut: the whole title
  /// and the date are in the tooltip.
  DataColumn _raceColumn(String what, BudgetRace r, {bool numeric = true}) => DataColumn(
        numeric: numeric,
        tooltip: '${r.title} · ${fmtDate(r.date)}',
        label: SizedBox(
          width: 110,
          child: Text('$what\n${r.title}',
              textAlign: numeric ? TextAlign.end : TextAlign.start, maxLines: 3, overflow: TextOverflow.ellipsis),
        ),
      );

  DataTable _carsTable(Budget b, List<(BudgetLine, BudgetCar)> drivers, bool edit) =>
      DataTable(
        columnSpacing: 16,
        columns: [
          DataColumn(label: Text(tr('Car of'))),
          DataColumn(label: Text(tr('Km')), numeric: true),
          DataColumn(label: Text(tr('€ per km')), numeric: true),
          DataColumn(label: Text(tr('Fuel €')), numeric: true),
          DataColumn(label: Text(tr('Highway €')), numeric: true),
          DataColumn(label: Text(tr('Other €')), numeric: true),
          DataColumn(label: Text(tr('Car total')), numeric: true),
        ],
        rows: [
          for (final (line, car) in drivers)
            DataRow(key: ValueKey(line.athleteId), color: _rowColor(b, line), cells: [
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
                value: car.euroPerKm == BudgetCar.defaultEuroPerKm ? null : car.euroPerKm,
                hint: _fmt(BudgetCar.defaultEuroPerKm),
                onChanged: (v) =>
                    _changed(() => car.euroPerKm = v ?? BudgetCar.defaultEuroPerKm),
              )),
              DataCell(_NumField(
                enabled: edit,
                key: ValueKey('${car.athleteId}-fuel'),
                value: car.fuel == 0 ? null : car.fuel,
                hint: '0',
                onChanged: (v) => _changed(() => car.fuel = v ?? 0),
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
        columns: [
          DataColumn(label: Text(tr('Accommodation'))),
          DataColumn(label: Text(tr('Total cost €')), numeric: true),
          DataColumn(label: Text(tr('Paid by'))),
          const DataColumn(label: Text('')),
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
                  decoration: InputDecoration(
                      isDense: true, hintText: tr('e.g. Hotel Roma, 2 nights')),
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
              DataCell(_payerField(b, a, edit)),
              DataCell(edit
                  ? IconButton(
                      tooltip: tr('Remove'),
                      icon: const Icon(Icons.delete_outline),
                      onPressed: () => _changed(() => b.removeAccommodation(a)),
                    )
                  : const SizedBox()),
            ]),
        ],
      );

  static String _fmt(double v) =>
      v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toStringAsFixed(2);
}

/// A wide table that scrolls sideways, with a scrollbar that is always
/// visible (Flutter shows none by default). [barOnTop] adds a second one above
/// the table, for tables taller than the screen.
class _HorizontalScroll extends StatefulWidget {
  final Widget child;
  final bool barOnTop;
  const _HorizontalScroll({required this.child, this.barOnTop = false});

  /// Room for a scrollbar, so that it doesn't cover the table.
  static const barSpace = 14.0;

  @override
  State<_HorizontalScroll> createState() => _HorizontalScrollState();
}

class _HorizontalScrollState extends State<_HorizontalScroll> {
  final _controller = ScrollController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Widget _bar(ScrollbarOrientation side, Widget child) => Scrollbar(
        controller: _controller,
        thumbVisibility: true,
        interactive: true, // can be dragged, also on phones
        scrollbarOrientation: side,
        child: child,
      );

  @override
  Widget build(BuildContext context) {
    final table = _bar(
      ScrollbarOrientation.bottom,
      SingleChildScrollView(
        controller: _controller,
        scrollDirection: Axis.horizontal,
        padding: EdgeInsets.only(
            top: widget.barOnTop ? _HorizontalScroll.barSpace : 0,
            bottom: _HorizontalScroll.barSpace),
        child: widget.child,
      ),
    );
    return widget.barOnTop ? _bar(ScrollbarOrientation.top, table) : table;
  }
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
    if (v == null) return tr('Number');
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
      message: owes ? tr('Owes the club') : tr('The club owes them'),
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
