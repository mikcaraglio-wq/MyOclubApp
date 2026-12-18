import 'package:flutter/material.dart';

import '../data/models.dart';
import '../data/repository.dart';
import '../ui/helpers.dart';

/// The people this account manages (itself and/or children), with their club
/// balance and the family total. Profiles are created and edited by club
/// admins; members can change only the SI card.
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

  Future<void> _changeSiCard(Athlete a) async {
    final value = await askText(context,
        title: 'SI card of ${a.firstName}',
        label: 'SI card number',
        confirm: 'Save',
        initial: a.siCard ?? '',
        keyboardType: TextInputType.number);
    if (value == null || value == (a.siCard ?? '')) return;
    try {
      await _repo.updateSiCard(a.id, value);
      await _reload();
    } catch (e) {
      if (mounted) showError(context, e);
    }
  }

  Future<void> _loginLink(Athlete a) async {
    try {
      final token = await _repo.createProfileLink(a.id);
      if (mounted) await showLoginLink(context, a.firstName, token);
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
        final total = athletes.fold<double>(0, (s, a) => s + a.balance);

        return RefreshIndicator(
          onRefresh: _reload,
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              if (athletes.isEmpty)
                const Text(
                  'Your login is not connected to a profile yet. '
                  'Ask your club admin for your personal link.',
                )
              else
                _BalanceCard(total: total, count: athletes.length),
              for (final a in athletes)
                _AthleteCard(
                  athlete: a,
                  onSiCard: a.canEdit && a.participates
                      ? () => _changeSiCard(a)
                      : null,
                  onChildLogin: a.canEdit &&
                          a.relation == 'guardian' &&
                          a.login != LoginStatus.connected
                      ? () => _loginLink(a)
                      : null,
                ),
              if (athletes.isNotEmpty)
                const Padding(
                  padding: EdgeInsets.only(top: 8),
                  child: Text('Something else to correct? '
                      'Ask your club admin.'),
                ),
            ],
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
  final VoidCallback? onSiCard;
  final VoidCallback? onChildLogin;

  const _AthleteCard({
    required this.athlete,
    this.onSiCard,
    this.onChildLogin,
  });

  @override
  Widget build(BuildContext context) {
    final a = athlete;
    final expiry = a.medicalCertExpiry;
    final details = <String>[
      if (!a.participates) "Doesn't take part in activities",
      if (a.birthYear != null) 'Born ${a.birthYear}',
      if (a.category != null && a.category!.isNotEmpty) a.category!,
      if (a.siCard != null && a.siCard!.isNotEmpty) 'SI ${a.siCard}',
      if (a.federationNumber != null) 'FISO ${a.federationNumber}',
      if (expiry != null)
        'Medical certificate until '
            '${expiry.day}/${expiry.month}/${expiry.year}',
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
        trailing: (onSiCard == null && onChildLogin == null)
            ? null
            : PopupMenuButton<VoidCallback>(
                onSelected: (action) => action(),
                itemBuilder: (_) => [
                  if (onSiCard != null)
                    PopupMenuItem(
                        value: onSiCard, child: const Text('Change SI card')),
                  if (onChildLogin != null)
                    PopupMenuItem(
                        value: onChildLogin,
                        child: Text('Give ${a.firstName} a login')),
                ],
              ),
      ),
    );
  }
}
