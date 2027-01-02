import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../data/models.dart';
import '../data/reports.dart';
import '../data/repository.dart';
import '../l10n/l10n.dart';
import '../ui/dates.dart';
import '../ui/helpers.dart';
import '../ui/person_picker.dart';
import '../ui/report_export.dart';
import 'athlete_form_screen.dart';
import 'family_detail_screen.dart';

/// Admin tab: payments to approve, families (all profiles in the club),
/// member roles, reports, name and language of the club.
class ManageScreen extends StatefulWidget {
  final String clubId;
  final String clubName;

  /// Language of the club: a key of [languages].
  final String language;

  /// Called with the new name after the club was renamed.
  final ValueChanged<String> onRenamed;

  /// Called with the new code after the club changed its language.
  final ValueChanged<String> onLanguageChanged;

  const ManageScreen(
      {super.key,
      required this.clubId,
      required this.clubName,
      required this.language,
      required this.onRenamed,
      required this.onLanguageChanged});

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
        title: tr('New family'), label: tr('Family name'), confirm: tr('Create'));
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
    final person = await pickClubPerson(context, widget.clubId, title: tr('Find a person'));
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
        title: tr('Payment from {0}', [person.fullName]),
        label: tr('Amount received (€)'),
        confirm: tr('Record'),
        keyboardType: const TextInputType.numberWithOptions(decimal: true));
    final amount = double.tryParse((text ?? '').replaceAll(',', '.'));
    if (amount == null || amount <= 0 || !mounted) return;
    try {
      await _repo.recordPayment(widget.clubId, person.id, amount, tr('Payment received'));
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
            ? tr('Make {0} an admin?', [m.displayName])
            : tr('Remove admin rights from {0}?', [m.displayName])),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: Text(tr('Cancel'))),
          FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: Text(tr('Confirm'))),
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
        title: tr('Remove {0} from the club?', [m.displayName]),
        message: tr('This login leaves the club and loses access to its profiles. '
            'The profiles and their registrations stay: you can send a new '
            'login link later.'));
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
        title: tr('Rename the club'),
        label: tr('Club name'),
        initial: widget.clubName,
        confirm: tr('Save'));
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

  Future<void> _changeLanguage() async {
    final code = await showDialog<String>(
      context: context,
      builder: (ctx) => SimpleDialog(
        title: Text(tr('Language of the club')),
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 0, 24, 8),
            child: Text(tr('Everyone in the club sees the app and gets its '
                'messages in this language')),
          ),
          for (final l in languages.entries)
            ListTile(
              contentPadding: const EdgeInsets.symmetric(horizontal: 24),
              title: Text(l.value),
              trailing: l.key == widget.language ? const Icon(Icons.check) : null,
              onTap: () => Navigator.pop(ctx, l.key),
            ),
        ],
      ),
    );
    if (code == null || code == widget.language || !mounted) return;
    try {
      await _repo.setClubLanguage(widget.clubId, code);
      widget.onLanguageChanged(code);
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
              // The buttons go under the title when they don't fit next to it.
              Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 8,
                runSpacing: 8,
                children: [
                  Text(tr('Payments to approve ({0})', [pending.length]),
                      style: text.titleMedium),
                  OutlinedButton.icon(
                    icon: const Icon(Icons.euro),
                    label: Text(tr('Record a payment')),
                    onPressed: _recordPayment,
                  ),
                ],
              ),
              if (pending.isEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(tr('Nothing to approve.')),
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
                        tooltip: tr('Reject'),
                        icon: const Icon(Icons.close),
                        onPressed: () => _decide(e, false),
                      ),
                      IconButton(
                        tooltip: tr('Approve'),
                        icon: const Icon(Icons.check),
                        onPressed: () => _decide(e, true),
                      ),
                    ],
                  ),
                ),
              const Divider(height: 32),
              Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 8,
                runSpacing: 8,
                children: [
                  Text(tr('Families ({0})', [families.length]), style: text.titleMedium),
                  Wrap(spacing: 8, runSpacing: 8, children: [
                    OutlinedButton.icon(
                      icon: const Icon(Icons.person_search),
                      label: Text(tr('Find a person')),
                      onPressed: _findPerson,
                    ),
                    FilledButton.icon(
                      icon: const Icon(Icons.group_add),
                      label: Text(tr('New family')),
                      onPressed: _newFamily,
                    ),
                  ]),
                ],
              ),
              if (families.isEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(tr('Create a family, add its parents and children, '
                      'then send each person their login link.')),
                ),
              for (final f in families)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.family_restroom),
                  title: Text(f.name),
                  subtitle: Text(f.people.isEmpty
                      ? tr('Nobody added yet')
                      : f.people.map((p) => p.firstName).join(', ')),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => _openFamily(f),
                ),
              const Divider(height: 32),
              Text(tr('Connected logins ({0})', [members.length]), style: text.titleMedium),
              for (final m in members)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(m.role == 'admin'
                      ? Icons.admin_panel_settings
                      : Icons.person),
                  title: Text(m.displayName),
                  subtitle: Text(m.email ?? ''),
                  trailing: m.accountId == me
                      ? Text(tr('You'))
                      : PopupMenuButton<String>(
                          onSelected: (v) =>
                              v == 'role' ? _toggleRole(m) : _removeMember(m),
                          itemBuilder: (_) => [
                            PopupMenuItem(
                                value: 'role',
                                child: Text(m.role == 'admin'
                                    ? tr('Remove admin rights')
                                    : tr('Make admin'))),
                            PopupMenuItem(
                                value: 'remove', child: Text(tr('Remove from the club'))),
                          ],
                        ),
                ),
              const Divider(height: 32),
              Text(tr('Reports'), style: text.titleMedium),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.account_balance_wallet),
                title: Text(tr('Balances')),
                subtitle: Text(tr('Everyone\'s balance, family by family')),
                trailing: ReportMenuButton(
                  tooltip: tr('Export the balances'),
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
                title: Text(tr('Balance entries')),
                subtitle: Text(tr('Every fee, payment and expense, for Excel')),
                trailing: ReportMenuButton(
                  tooltip: tr('Export the balance entries'),
                  csvOnly: true,
                  makeReport: () async {
                    final (entries, titles) = await _repo.clubLedger(widget.clubId);
                    return movementsReport(widget.clubName, entries, titles,
                        now: DateTime.now());
                  },
                ),
              ),
              const Divider(height: 32),
              Text(tr('Club'), style: text.titleMedium),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.edit),
                title: Text(widget.clubName),
                subtitle: Text(tr('Rename the club')),
                onTap: _renameClub,
              ),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.language),
                title: Text(languages[widget.language] ?? widget.language),
                subtitle: Text(tr('Language of the club')),
                onTap: _changeLanguage,
              ),
            ],
          ),
        );
      },
    );
  }
}
