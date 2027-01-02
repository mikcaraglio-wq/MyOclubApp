import 'package:flutter/material.dart';

import '../data/budget_models.dart';
import '../data/models.dart';
import '../data/repository.dart';
import '../l10n/l10n.dart';
import '../ui/dates.dart';
import '../ui/helpers.dart';
import 'athlete_form_screen.dart';

/// The family: the account's own profile, the other parents and the children,
/// with their club balance and the family total. Profiles are created and edited by club
/// admins; members can change only the SI card. Admins can edit the whole
/// profile from here too.
class FamilyScreen extends StatefulWidget {
  final String clubId;
  final bool isAdmin;
  const FamilyScreen({super.key, required this.clubId, this.isAdmin = false});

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
    setState(() {
      _athletes = f;
    });
    await f;
  }

  /// "I've paid": one pending payment per person, for an admin to approve.
  Future<void> _reportPayment(List<Athlete> athletes) async {
    final owing = athletes.where((a) => a.balance + a.pending > 0.005).toList();
    final result = await showDialog<(Map<String, double>, String?)>(
      context: context,
      builder: (_) => _PaymentDialog(athletes: owing.isEmpty ? athletes : owing),
    );
    if (result == null) return;
    try {
      await _repo.reportPayment(widget.clubId, result.$1, result.$2);
      if (mounted) {
        showInfo(context, tr('Thank you! The club will confirm your payment.'));
        await _reload();
      }
    } catch (e) {
      if (mounted) showError(context, e);
    }
  }

  Future<void> _history(Athlete a) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (_) => _HistorySheet(athlete: a),
    );
  }

  Future<void> _changeSiCard(Athlete a) async {
    final value = await askText(context,
        title: tr('SI card of {0}', [a.firstName]),
        label: tr('SI card number'),
        confirm: tr('Save'),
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

  /// Admins: the whole profile, as under Manage.
  Future<void> _editProfile(Athlete a) async {
    final saved = await Navigator.of(context).push<bool>(MaterialPageRoute(
      builder: (_) => AthleteFormScreen(
        clubId: widget.clubId,
        familyId: a.familyId!,
        athlete: a,
        role: a.familyRole,
      ),
    ));
    if (saved == true && mounted) await _reload();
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
                Text(
                  tr('Your login is not connected to a profile yet. '
                  'Ask your club admin for your personal link.'),
                )
              else
                _BalanceCard(
                  total: total,
                  pending: athletes.fold<double>(0, (s, a) => s + a.pending),
                  count: athletes.length,
                  onPaid: () => _reportPayment(athletes),
                ),
              for (final a in athletes)
                _AthleteCard(
                  athlete: a,
                  onTap: () => _history(a),
                  onEdit: widget.isAdmin ? () => _editProfile(a) : null,
                  // Admins change the SI card in the full profile.
                  onSiCard: !widget.isAdmin && a.canEdit && a.participates
                      ? () => _changeSiCard(a)
                      : null,
                  onChildLogin: a.canEdit &&
                          a.relation == 'guardian' &&
                          a.login != LoginStatus.connected
                      ? () => _loginLink(a)
                      : null,
                ),
              if (athletes.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(tr('Something else to correct? '
                      'Ask your club admin.')),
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
  final double pending;
  final int count;
  final VoidCallback onPaid;
  const _BalanceCard(
      {required this.total, required this.pending, required this.count, required this.onPaid});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final owes = total > 0.005;
    final credit = total < -0.005;
    return Card(
      color: owes ? scheme.errorContainer : scheme.secondaryContainer,
      child: Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          ListTile(
            leading: const Icon(Icons.account_balance_wallet),
            title: Text(count > 1 ? tr('Family balance') : tr('Balance')),
            subtitle: Text([
              owes
                  ? tr('To pay: {0}', [formatEuro(total)])
                  : credit
                      ? tr('Credit: {0}', [formatEuro(total)])
                      : tr('All settled'),
              if (pending.abs() > 0.005)
                tr('Payments waiting for the club to confirm: {0}', [formatEuro(pending)]),
              if (owes || credit)
                tr('You can pay now, or leave it on your balance for the next activities.'),
            ].join('\n')),
          ),
          if (owes)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: FilledButton.icon(
                icon: const Icon(Icons.payments_outlined),
                label: Text(tr("I've paid")),
                onPressed: onPaid,
              ),
            ),
        ]),
      ),
    );
  }
}

/// Amount per person (prefilled with what they owe) and a note.
class _PaymentDialog extends StatefulWidget {
  final List<Athlete> athletes;
  const _PaymentDialog({required this.athletes});

  @override
  State<_PaymentDialog> createState() => _PaymentDialogState();
}

class _PaymentDialogState extends State<_PaymentDialog> {
  late final Map<String, TextEditingController> _amounts = {
    for (final a in widget.athletes)
      a.id: TextEditingController(
          text: (a.balance + a.pending) > 0.005
              ? (a.balance + a.pending).toStringAsFixed(2)
              : ''),
  };
  final _note = TextEditingController();

  @override
  void dispose() {
    for (final c in _amounts.values) {
      c.dispose();
    }
    _note.dispose();
    super.dispose();
  }

  double? _parse(String s) {
    final t = s.trim().replaceAll(',', '.');
    return t.isEmpty ? 0 : double.tryParse(t);
  }

  void _send() {
    final out = <String, double>{};
    for (final e in _amounts.entries) {
      final v = _parse(e.value.text);
      if (v == null || v < 0) {
        showInfo(context, tr('Enter the amounts as numbers, e.g. 25.50'));
        return;
      }
      if (v > 0) out[e.key] = v;
    }
    if (out.isEmpty) {
      showInfo(context, tr('Enter how much you paid.'));
      return;
    }
    Navigator.pop(context, (out, _note.text.trim().isEmpty ? null : _note.text.trim()));
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(tr("I've paid")),
      content: SizedBox(
        width: 360,
        child: ListView(shrinkWrap: true, children: [
          Text(tr('How much did you pay for each person? The club checks and '
              'confirms it.')),
          for (final a in widget.athletes)
            TextField(
              controller: _amounts[a.id],
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              decoration: InputDecoration(labelText: '${a.fullName} (€)'),
            ),
          TextField(
            controller: _note,
            decoration: InputDecoration(
                labelText: tr('Note'), hintText: tr('e.g. bank transfer on 12/03, Satispay')),
          ),
        ]),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: Text(tr('Cancel'))),
        FilledButton(onPressed: _send, child: Text(tr('Send'))),
      ],
    );
  }
}

/// Everything in a person's balance, newest first.
class _HistorySheet extends StatelessWidget {
  final Athlete athlete;
  const _HistorySheet({required this.athlete});

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: SizedBox(
        height: MediaQuery.of(context).size.height * 0.7,
        child: FutureBuilder<List<LedgerEntry>>(
          future: Repo.instance.ledger([athlete.id]),
          builder: (context, snap) {
            if (snap.hasError) return Center(child: Text(errorText(snap.error!)));
            if (!snap.hasData) return const Center(child: CircularProgressIndicator());
            final list = snap.data!;
            return ListView(padding: const EdgeInsets.all(16), children: [
              Text(tr('Balance of {0}', [athlete.fullName]),
                  style: Theme.of(context).textTheme.titleMedium),
              if (list.isEmpty)
                Padding(padding: const EdgeInsets.only(top: 8), child: Text(tr('Nothing yet.'))),
              for (final e in list) _EntryTile(entry: e),
            ]);
          },
        ),
      ),
    );
  }
}

class _EntryTile extends StatelessWidget {
  final LedgerEntry entry;
  const _EntryTile({required this.entry});

  @override
  Widget build(BuildContext context) {
    final e = entry;
    final owes = e.amount > 0;
    final details = BudgetDetails.fromJson(e.details).describe(formatEuro);
    final status = switch (e.status) {
      'pending' => tr(' · waiting for the club to confirm'),
      'rejected' => tr(' · not accepted by the club'),
      _ => '',
    };
    return ListTile(
      contentPadding: EdgeInsets.zero,
      title: Text([ledgerKinds[e.kind] ?? e.kind, if (e.description != null) e.description!]
          .join(' · ')),
      subtitle: Text([
        '${fmtDate(e.createdAt)}$status',
        if (details.isNotEmpty) details.join(' · '),
      ].join('\n')),
      trailing: Text(
        '${owes ? '' : '− '}${formatEuro(e.amount)}',
        style: TextStyle(
          fontWeight: FontWeight.w600,
          color: e.status == 'rejected'
              ? Colors.grey
              : (owes ? Theme.of(context).colorScheme.error : Colors.green.shade700),
          decoration: e.status == 'rejected' ? TextDecoration.lineThrough : null,
        ),
      ),
    );
  }
}

class _AthleteCard extends StatelessWidget {
  final Athlete athlete;
  final VoidCallback? onSiCard;
  final VoidCallback? onChildLogin;
  final VoidCallback? onTap;

  /// Admins only: the whole profile.
  final VoidCallback? onEdit;

  const _AthleteCard({
    required this.athlete,
    this.onTap,
    this.onEdit,
    this.onSiCard,
    this.onChildLogin,
  });

  @override
  Widget build(BuildContext context) {
    final a = athlete;
    final expiry = a.medicalCertExpiry;
    final details = <String>[
      if (!a.participates) tr("Doesn't take part in activities"),
      if (a.birthYear != null) tr('Born {0}', [a.birthYear]),
      if (a.category != null && a.category!.isNotEmpty) a.category!,
      if (a.siCard != null && a.siCard!.isNotEmpty) 'SI ${a.siCard}',
      if (a.membership != null) membershipLabels[a.membership] ?? a.membership!,
      if (a.federationNumber != null) 'FISO ${a.federationNumber}',
      if (a.address != null && a.address!.isNotEmpty) a.address!,
      if (a.phone != null && a.phone!.isNotEmpty) tr('Tel. {0}', [a.phone]),
      if (a.email != null && a.email!.isNotEmpty) a.email!,
      if (expiry != null)
        tr('Medical certificate until {0}',
            ['${expiry.day}/${expiry.month}/${expiry.year}']),
    ];
    final balance = a.balance > 0.005
        ? tr('To pay {0}', [formatEuro(a.balance)])
        : a.balance < -0.005
            ? tr('Credit {0}', [formatEuro(a.balance)])
            : tr('Settled');
    final pending =
        a.pending.abs() > 0.005 ? tr(' · pending {0}', [formatEuro(a.pending)]) : '';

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
        onTap: onTap,
        trailing: (onEdit == null && onSiCard == null && onChildLogin == null)
            ? null
            : PopupMenuButton<VoidCallback>(
                onSelected: (action) => action(),
                itemBuilder: (_) => [
                  if (onEdit != null)
                    PopupMenuItem(value: onEdit, child: Text(tr('Edit profile'))),
                  if (onSiCard != null)
                    PopupMenuItem(
                        value: onSiCard, child: Text(tr('Change SI card'))),
                  if (onChildLogin != null)
                    PopupMenuItem(
                        value: onChildLogin,
                        child: Text(tr('Give {0} a login', [a.firstName]))),
                ],
              ),
      ),
    );
  }
}
