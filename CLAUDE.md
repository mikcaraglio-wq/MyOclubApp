# MyOclubApp – notes for Claude Code

Club app for orienteering clubs (first user: the owner's club in Italy, ~60
members). Multi-club from day one. Public GitHub repo, no license yet.

## Stack
- Flutter, built as an installable **web app (PWA)**. No store apps for now.
- **Supabase** (free plan, EU region): Postgres + Auth. Security is enforced
  in the database with row-level security (RLS), never only in the app.
- Connection settings come from `env.json` via `--dart-define-from-file`.
  `env.json` is git-ignored and holds only the publishable/anon key.
  **Never** put a secret / service_role key anywhere in the repo.

## Run
```
flutter pub get
flutter analyze
flutter run -d chrome --web-port 3000 --dart-define-from-file=env.json
```
Developer machine: Ubuntu. Hot restart with `R` in the terminal, not the
browser reload button.

## Database rules
- Migrations live in `supabase/migrations/NNNN_name.sql` and are run **by hand,
  once each, in order**, in the Supabase SQL Editor. Never edit a migration
  that has already been run: add a new numbered file instead.
- Business logic that must be trusted (deadlines, capacity, money) goes in
  `security definer` SQL functions with explicit permission checks
  (`is_club_admin`, `is_club_member`, `can_edit_athlete`, …), called from the
  app with `rpc`. Revoke execute from `public, anon`, grant to `authenticated`.
- Every table carries `club_id` directly or through its parent.

## Data model (short)
accounts · platform_admins · clubs(language en/it/de) · club_members(role admin/member) ·
athletes · athlete_admin(admins only; club_waiver, no row = default: juniors) ·
athlete_access(relation self/guardian/partner = other
parent, like guardian but no login link; can_edit) · invites ·
activities(cancel_deadline, categories, trip_id, ask_travel,
ask_accommodation, status
draft/open/closed/completed/archived) · trips(reg_opens, reg_closes null =
automatic from the first race, ask_travel, ask_accommodation, status pushed
to its races) ·
trip_participants(travels_with_club, accommodation_with_club: null = not
asked; departure cuneo/torino/other; drives_car, car_seats,
notes, admin_note) · category_rules · budgets(per trip or single activity,
admin only, status draft/final; junior_waiver → budget_people.waiver; closing writes ledger entries) · budget_people(overrides: null = default; departure groups the car costs; race_fees = per race of a trip, entry_fee = single activity; blocks = paid and weight per block) · budget_cars ·
budget_accommodations(paid_by null = club) · budget_blocks(other costs, max 10) ·
questions(default_value, show_if) · polls · poll_responses · answers ·
registrations(status registered/cancelled/cancelled_late/attended/no_show,
coming_along = without taking part: no category, not in the capacity;
type event: only yes/no, "no" = cancelled, see decline_event;
notes, admin_note, same travel columns as trip_participants) · ledger_entries(trip_id, budget_id) · notifications(dedupe_key = written once per person; pushed_at) ·
push_tokens(one per device, Web Push) · audit_log ·
view athlete_balances.

**Ledger sign convention:** `amount > 0` = debit (athlete owes the club),
`amount < 0` = credit (payment received, waiver, travel expense). Balance =
sum of `approved` entries. Members may only insert `pending` entries of kind
`payment` or `travel_expense`; admins approve.

## People and privacy
- An account (login) can manage several athletes: parents manage children,
  children can have their own login linked by a one-time code.
- Members never see other members' email addresses. "Who's coming" shows
  name, category (races of a trip) and the public note; the Direttivo note and,
  for trips, travel/accommodation only to admins.
- No expected costs: the budget is worked out from real totals afterwards.
- Athlete details (federation number, address, phone, email, medical
  certificate, balance) are visible to admins and to the athlete's own family
  only. Admins can edit every field, before and after the login is connected.
- One-off scripts with real member data go in `supabase/private/`
  (git-ignored), never in `supabase/migrations/`: the repo is public.
- Children under 14: the parent creates the profile (Italian privacy law).

## Notifications
- Triggers and the hourly job `send_due_notifications()` (pg_cron) insert into
  `notifications`; an insert wakes the Edge Function `send-push` through pg_net.
  Insert many rows in one statement: each statement is one call.
- `supabase/functions/` is deployed by hand in the Supabase dashboard.
- `lib/ui/push.dart` uses browser APIs: don't import it from code used in tests.
- Only three messages, chosen by the owner: registration opens, closes tomorrow,
  budget closed.

## Languages
- English, Italian, German; one per club (`clubs.language`). Every text shown to
  people goes through `tr('English text', [values])` (`lib/l10n/l10n.dart`) and
  needs an entry in `it.dart` and `de.dart`, also new `raise exception` messages
  in SQL: `test/l10n_test.dart` checks it. No `const` around `tr`.
- Notification texts in SQL use `club_text(club, en, it, de)`.

## Code layout
- `lib/l10n/` – `tr()` and the translations
- `lib/data/` – models and all database calls (`repository.dart`,
  `activity_repository.dart`, …)
- `lib/screens/` – one file per screen
- `lib/ui/` – shared helpers (dialogs, errors, dates, money)

## Roadmap
1. Done – login, clubs, invite codes, families, athlete profiles
2. Done – activities, custom forms, registration, cancellation, who's coming
3. Done – payments and club balance (budgets, closing, "I've paid", approval)
4. In progress – PDF/CSV reports done; inbox, push notifications and reminders
   being tested. Standalone polls postponed to a later step
5. Pilot with the club (first test started), then open to other clubs

## Working agreements
- The owner reviews and maintains the code: keep it simple and commented.
- Run `flutter analyze` before saying a step is done.
- Ask before `git push`. Check that `env.json` is never staged.
- Keep README.md up to date with setup and usage for each step.
