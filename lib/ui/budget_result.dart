import 'package:flutter/material.dart';

import '../data/budget_models.dart';
import '../data/models.dart';
import '../l10n/l10n.dart';
import 'helpers.dart';

/// On a trip or activity page: what each person of the family owes the club
/// (or the club owes them) once the budget is closed, with the details.
class BudgetResultCard extends StatelessWidget {
  final List<LedgerEntry> entries;

  /// athlete id → name
  final Map<String, String> names;
  const BudgetResultCard({super.key, required this.entries, required this.names});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Card(
      margin: const EdgeInsets.only(top: 8),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(tr('Budget'), style: Theme.of(context).textTheme.titleSmall),
          for (final e in entries) ...[
            const SizedBox(height: 6),
            Row(children: [
              Expanded(child: Text(names[e.athleteId] ?? '?')),
              Text(
                e.amount > 0
                    ? tr('To pay {0}', [formatEuro(e.amount)])
                    : tr('Credit {0}', [formatEuro(e.amount)]),
                style: TextStyle(
                    fontWeight: FontWeight.w600,
                    color: e.amount > 0 ? scheme.error : Colors.green.shade700),
              ),
            ]),
            Text(BudgetDetails.fromJson(e.details).describe(formatEuro).join(' · '),
                style: Theme.of(context).textTheme.bodySmall),
          ],
          const SizedBox(height: 6),
          Text(tr('It is in your balance (Family tab): pay it there with '
              '"I\'ve paid", or leave it for the next activities.')),
        ]),
      ),
    );
  }
}
