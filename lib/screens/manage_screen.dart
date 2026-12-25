import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../data/models.dart';
import '../data/reports.dart';
import '../data/repository.dart';
import '../ui/dates.dart';
import '../ui/helpers.dart';
import '../ui/person_picker.dart';
import '../ui/report_export.dart';
import 'athlete_form_screen.dart';
import 'family_detail_screen.dart';

/// Admin tab: payments to approve, families (all profiles in the club),
/// member roles, renaming and deleting the club.
class ManageScreen extends StatefulWidget {
  final String clubId;
  final String clubName;

  /// Called with the new name after the club was renamed.
  final ValueChanged<String> onRenamed;

  const ManageScreen(
      {super.key,
      required this.clubId,
      required this.clubName,
      required this.onRenamed});

  @override
  State<ManageScreen> createState() => _ManageScreenState();
}

class _ManageScreenState extends State<ManageScreen> {
  final _repo = Repo.instance;
  late Future<(List<Family>, List<ClubMember>, List<LedgerEntry>)> _data;

  @override
  void initState() {
    super.initState();
    _data = _load();
  }

  Future<(List<Family>, List<ClubMember>, List<LedgerEntry>)> _load() async {
    final families = await _repo.families(widget.clubId);
    final members = await _repo.clubMembers(widget.clubId);
    final pending = await _repo.pendingPayments(widget.clubId);
    return (families, members, pending);
  }

  Future<void> _reload() async {
    final f = _load();
    setState(() { _data = f; });
    await f;
  }

  Future<void> _newFamily() async {
    final name = await askText(context,
        title: 'New family', label: 'Family name', confirm: 'Create');
    if (name == null || name.isEmpty) return;
    try {
      final family = await _repo.createFamily(widget.clubId, name);
      if (mounted) await _openFamily(family);
    } catch (e) {
      if (mounted) showError(context, e);
    }
  }

  /// Admin: any person's full profile, found by name, whatever their family
  /// and whether or not their login is connected.
  Future<void> _findPerson() async {
    final person = await pickClubPerson(context, widget.clubId, title: 'Find a person');
    if (person == null || !mounted) return;
    await Navigator.of(context).push(MaterialPageRoute<bool>(
      builder: (_) => AthleteFormScreen(
        clubId: widget.clubId,
        familyId: person.familyId!,
        athlete: person,
        role: person.familyRole,
      ),
    ));
    if (mounted) await _reload();
  }

  /// Approve or reject a payment (or travel expense) reported by a member.
  Future<void> _decide(LedgerEntry e, bool approve) async {
    try {
      await _repo.decidePayment(e.id, approve);
      if (mounted) await _reload();
    } catch (err) {
      if (mounted) showError(context, err);
    }
  }

  /// A payment the club received directly (cash, bank transfer seen by the
  /// treasurer): approved at once.
  Future<void> _recordPayment() async {
    final person = await pickClubPerson(context, widget.clubId);
    if (person == null || !mounted) return;
    final text = await askText(context,
        title: 'Payment from ${person.fullName}',
        label: 'Amount received (€)',
        confirm: 'Record',
        keyboardType: const TextInputType.numberWithOptions(decimal: true));
    final amount = double.tryParse((text ?? '').replaceAll(',', '.'));
    if (amount == null || amount <= 0 || !mounted) return;
    try {
      await _repo.recordPayment(widget.clubId, person.id, amount, 'Payment received');
      if (mounted) await _reload();
    } catch (err) {
      if (mounted) showError(context, err);
    }
  }

  Future<void> _openFamily(Family f) async {
    await Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) =>
          FamilyDetailScreen(clubId: widget.clubId, familyId: f.id),
    ));
    if (mounted) await _reload();
  }

  Future<void> _toggleRole(ClubMember m) async {
    final newRole = m.role == 'admin' ? 'member' : 'admin';
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(newRole == 'admin'
            ? 'Make ${m.displayName} an admin?'
            : 'Remove admin rights from ${m.displayName}?'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel')),
          FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Confirm')),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await _repo.setMemberRole(widget.clubId, m.accountId, newRole);
      _reload();
    } catch (e) {
      if (mounted) showError(context, e);
    }
  }

  Future<void> _removeMember(ClubMember m) async {
    final ok = await confirmDelete(context,
        title: 'Remove ${m.displayName} from the club?',
        message: 'This login leaves the club and loses access to its profiles. '
            'The profiles and their registrations stay: you can send a new '
            'login link later.');
    if (!ok) return;
    try {
      await _repo.removeClubMember(widget.clubId, m.accountId);
      _reload();
    } catch (e) {
      if (mounted) showError(context, e);
    }
  }

  Future<void> _renameClub() async {
    final name = await askText(context,
        title: 'Rename the club',
        label: 'Club name',
        initial: widget.clubName,
        confirm: 'Save');
    if (name == null || name.isEmpty || name == widget.clubName || !mounted) {
      return;
    }
    try {
      await _repo.renameClub(widget.clubId, name);
      widget.onRenamed(name);
    } catch (e) {
      if (mounted) showError(context, e);
    }
  }

  /// Asks for the exact club name, then deletes everything.
  Future<void> _deleteClub() async {
    final name = await askText(context,
        title: 'Delete ${widget.clubName}?',
        label: 'Type the club name to confirm',
        confirm: 'Delete the club');
    if (name == null || !mounted) return;
    if (name != widget.clubName) {
      showInfo(context, 'The name does not match. Nothing was deleted.');
      return;
    }
    try {
      await _repo.deleteClub(widget.clubId, name);
      if (mounted) Navigator.of(context).popUntil((r) => r.isFirst);
    } catch (e) {
      if (mounted) showError(context, e);
    }
  }

  @override
  Widget build(BuildContext context) {
    final me = Supabase.instance.client.auth.currentUser?.id;
    return FutureBuilder<(List<Family>, List<ClubMember>, List<LedgerEntry>)>(
      future: _data,
      builder: (context, snap) {
        if (snap.hasError) return Center(child: Text(errorText(snap.error!)));
        if (!snap.hasData) {
          return const Center(child: CircularProgressIndicator());
        }
        final (families, members, pending) = snap.data!;
        final text = Theme.of(context).textTheme;

        return RefreshIndicator(
          onRefresh: _reload,
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Row(
                children: [
                  Expanded(
                      child: Text('Payments to approve (${pending.length})',
                          style: text.titleMedium)),
                  OutlinedButton.icon(
                    icon: const Icon(Icons.euro),
                    label: const Text('Record a payment'),
                    onPressed: _recordPayment,
                  ),
                ],
              ),
              if (pending.isEmpty)
                const Padding(
                  padding: EdgeInsets.only(top: 8),
                  child: Text('Nothing to approve.'),
                ),
              for (final e in pending)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.hourglass_top),
                  title: Text('${e.athleteName ?? ''} · ${formatEuro(e.amount)}'),
                  subtitle: Text([
                    ledgerKinds[e.kind] ?? e.kind,
                    fmtDate(e.createdAt.toLocal()),
                    if (e.description?.isNotEmpty ?? false) e.description!,
                  ].join(' · ')),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      IconButton(
                        tooltip: 'Reject',
                        icon: const Icon(Icons.close),
                        onPressed: () => _decide(e, false),
                      ),
                      IconButton(
                        tooltip: 'Approve',
                        icon: const Icon(Icons.check),
                        onPressed: () => _decide(e, true),
                      ),
                    ],
                  ),
                ),
              const Divider(height: 32),
              Row(
                children: [
                  Expanded(
                      child: Text('Families (${families.length})',
                          style: text.titleMedium)),
                  OutlinedButton.icon(
                    icon: const Icon(Icons.person_search),
                    label: const Text('Find a person'),
                    onPressed: _findPerson,
                  ),
                  const SizedBox(width: 8),
                  FilledButton.icon(
                    icon: const Icon(Icons.group_add),
                    label: const Text('New family'),
                    onPressed: _newFamily,
                  ),
                ],
              ),
              if (families.isEmpty)
                const Padding(
                  padding: EdgeInsets.only(top: 8),
                  child: Text('Create a family, add its parents and children, '
                      'then send each person their login link.'),
                ),
              for (final f in families)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.family_restroom),
                  title: Text(f.name),
                  subtitle: Text(f.people.isEmpty
                      ? 'Nobody added yet'
                      : f.people.map((p) => p.firstName).join(', ')),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => _openFamily(f),
                ),
              const Divider(height: 32),
              Text('Connected logins (${members.length})', style: text.titleMedium),
              for (final m in members)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(m.role == 'admin'
                      ? Icons.admin_panel_settings
                      : Icons.person),
                  title: Text(m.displayName),
                  subtitle: Text(m.email ?? ''),
                  trailing: m.accountId == me
                      ? const Text('You')
                      : PopupMenuButton<String>(
                          onSelected: (v) =>
                              v == 'role' ? _toggleRole(m) : _removeMember(m),
                          itemBuilder: (_) => [
                            PopupMenuItem(
                                value: 'role',
                                child: Text(m.role == 'admin'
                                    ? 'Remove admin rights'
                                    : 'Make admin')),
                            const PopupMenuItem(
                                value: 'remove', child: Text('Remove from the club')),
                          ],
                        ),
                ),
              const Divider(height: 32),
              Text('Reports', style: text.titleMedium),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.account_balance_wallet),
                title: const Text('Balances'),
                subtitle: const Text('Everyone\'s balance, family by family'),
                trailing: ReportMenuButton(
                  tooltip: 'Export the balances',
                  makeReport: () async => balancesReport(
                    widget.clubName,
                    await _repo.families(widget.clubId),
                    await _repo.clubBalances(widget.clubId),
                    now: DateTime.now(),
                  ),
                ),
              ),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.receipt_long),
                title: const Text('Balance entries'),
                subtitle: const Text('Every fee, payment and expense, for Excel'),
                trailing: ReportMenuButton(
                  tooltip: 'Export the balance entries',
                  csvOnly: true,
                  makeReport: () async {
                    final (entries, titles) = await _repo.clubLedger(widget.clubId);
                    return movementsReport(widget.clubName, entries, titles,
                        now: DateTime.now());
                  },
                ),
              ),
              const Divider(height: 32),
              Text('Club', style: text.titleMedium),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.edit),
                title: Text(widget.clubName),
                subtitle: const Text('Rename the club'),
                onTap: _renameClub,
              ),
              const Divider(height: 32),
              Text('Delete the club', style: text.titleMedium),
              const Text('Deletes the club with all its people, families, '
                  'activities, trips, registrations and balance. This cannot be undone.'),
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton.icon(
                  style: TextButton.styleFrom(
                      foregroundColor: Theme.of(context).colorScheme.error),
                  icon: const Icon(Icons.delete_forever),
                  label: Text('Delete ${widget.clubName}'),
                  onPressed: _deleteClub,
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
