import 'package:flutter/material.dart';

import '../data/models.dart';
import '../data/repository.dart';
import '../ui/helpers.dart';
import 'athlete_form_screen.dart';

/// The athletes this account manages (itself and/or children), with their
/// club balance and the family total.
class FamilyScreen extends StatefulWidget {
  final String clubId;
  const FamilyScreen({super.key, required this.clubId});

  @override
  State<FamilyScreen> createState() => _FamilyScreenState();
}

class _FamilyScreenState extends State<FamilyScreen> {
  final _repo = Repo.instance;
  late Future<List<Athlete>> _athletes;

  @override
  void initState() {
    super.initState();
    _athletes = _repo.myAthletes(widget.clubId);
  }

  Future<void> _reload() async {
    final f = _repo.myAthletes(widget.clubId);
    setState(() => _athletes = f);
    await f;
  }

  Future<void> _addAthlete(bool hasSelf) async {
    String relation = 'guardian';
    if (!hasSelf) {
      final choice = await showModalBottomSheet<String>(
        context: context,
        builder: (ctx) => SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                leading: const Icon(Icons.person),
                title: const Text('Myself (I take part in activities)'),
                onTap: () => Navigator.pop(ctx, 'self'),
              ),
              ListTile(
                leading: const Icon(Icons.child_care),
                title: const Text('My child'),
                onTap: () => Navigator.pop(ctx, 'guardian'),
              ),
            ],
          ),
        ),
      );
      if (choice == null) return;
      relation = choice;
    }
    if (!mounted) return;
    final saved = await Navigator.of(context).push<bool>(MaterialPageRoute(
      builder: (_) =>
          AthleteFormScreen(clubId: widget.clubId, relation: relation),
    ));
    if (saved == true) _reload();
  }

  Future<void> _edit(Athlete a) async {
    final saved = await Navigator.of(context).push<bool>(MaterialPageRoute(
      builder: (_) => AthleteFormScreen(clubId: widget.clubId, athlete: a),
    ));
    if (saved == true) _reload();
  }

  Future<void> _linkCode(Athlete a, String relation) async {
    try {
      final code = await _repo.createAthleteLinkCode(a.id, relation);
      if (!mounted) return;
      await showCodeDialog(
        context,
        title: relation == 'self'
            ? 'Login code for ${a.firstName}'
            : 'Code for another parent',
        code: code,
        explanation: relation == 'self'
            ? '${a.firstName} creates an account, then taps '
                '"I have a family link code" and enters this code. '
                'Valid for 7 days, one use.'
            : 'The other parent creates an account, then taps '
                '"I have a family link code" and enters this code. '
                'Valid for 7 days, one use.',
      );
    } catch (e) {
      if (mounted) showError(context, e);
    }
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<List<Athlete>>(
      future: _athletes,
      builder: (context, snap) {
        if (snap.hasError) return Center(child: Text(errorText(snap.error!)));
        if (!snap.hasData) {
          return const Center(child: CircularProgressIndicator());
        }
        final athletes = snap.data!;
        final hasSelf = athletes.any((a) => a.relation == 'self');
        final total = athletes.fold<double>(0, (s, a) => s + a.balance);

        return Scaffold(
          floatingActionButton: FloatingActionButton.extended(
            icon: const Icon(Icons.person_add),
            label: Text(hasSelf ? 'Add child' : 'Add athlete'),
            onPressed: () => _addAthlete(hasSelf),
          ),
          body: RefreshIndicator(
            onRefresh: _reload,
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
              children: [
                if (athletes.isEmpty)
                  const Text(
                    'No athletes yet. Add yourself if you take part, '
                    'and add your children.',
                  )
                else
                  _BalanceCard(total: total, count: athletes.length),
                for (final a in athletes)
                  _AthleteCard(
                    athlete: a,
                    onEdit: a.canEdit ? () => _edit(a) : null,
                    onChildLogin: a.canEdit && a.relation == 'guardian'
                        ? () => _linkCode(a, 'self')
                        : null,
                    onOtherParent: a.canEdit && a.relation == 'guardian'
                        ? () => _linkCode(a, 'guardian')
                        : null,
                  ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _BalanceCard extends StatelessWidget {
  final double total;
  final int count;
  const _BalanceCard({required this.total, required this.count});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final owes = total > 0.005;
    final credit = total < -0.005;
    return Card(
      color: owes ? scheme.errorContainer : scheme.secondaryContainer,
      child: ListTile(
        leading: const Icon(Icons.account_balance_wallet),
        title: Text(count > 1 ? 'Family balance' : 'Balance'),
        subtitle: Text(owes
            ? 'To pay: ${formatEuro(total)}'
            : credit
                ? 'Credit: ${formatEuro(total)}'
                : 'All settled'),
      ),
    );
  }
}

class _AthleteCard extends StatelessWidget {
  final Athlete athlete;
  final VoidCallback? onEdit;
  final VoidCallback? onChildLogin;
  final VoidCallback? onOtherParent;

  const _AthleteCard({
    required this.athlete,
    this.onEdit,
    this.onChildLogin,
    this.onOtherParent,
  });

  @override
  Widget build(BuildContext context) {
    final a = athlete;
    final details = <String>[
      if (a.birthYear != null) 'Born ${a.birthYear}',
      if (a.category != null && a.category!.isNotEmpty) a.category!,
      if (a.siCard != null && a.siCard!.isNotEmpty) 'SI ${a.siCard}',
    ];
    final balance = a.balance > 0.005
        ? 'To pay ${formatEuro(a.balance)}'
        : a.balance < -0.005
            ? 'Credit ${formatEuro(a.balance)}'
            : 'Settled';
    final pending =
        a.pending.abs() > 0.005 ? ' · pending ${formatEuro(a.pending)}' : '';

    return Card(
      child: ListTile(
        leading: CircleAvatar(
            child: Text(a.firstName.isEmpty ? '?' : a.firstName[0])),
        title: Text(a.fullName),
        subtitle: Text([
          if (details.isNotEmpty) details.join(' · '),
          '$balance$pending',
        ].join('\n')),
        isThreeLine: details.isNotEmpty,
        onTap: onEdit,
        trailing: (onChildLogin == null && onOtherParent == null)
            ? null
            : PopupMenuButton<String>(
                onSelected: (v) {
                  if (v == 'child') onChildLogin?.call();
                  if (v == 'parent') onOtherParent?.call();
                },
                itemBuilder: (_) => [
                  if (onChildLogin != null)
                    PopupMenuItem(
                        value: 'child',
                        child: Text('Give ${a.firstName} a login')),
                  if (onOtherParent != null)
                    const PopupMenuItem(
                        value: 'parent',
                        child: Text('Add another parent')),
                ],
              ),
      ),
    );
  }
}
