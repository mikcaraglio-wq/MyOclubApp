-- MyOclubApp – the waiver of each person can be changed in the budget again.
--
-- budget_people.waiver: null = default (budgets.junior_waiver for people with
-- the right for the club waiver, else 0). Closing a budget saves everyone's
-- amount.
--
-- Run once in Supabase: SQL Editor → New query → paste → Run.
-- Requires 0001 to 0028. Run it before using the matching app version.

alter table public.budget_people
  alter column waiver drop not null,
  alter column waiver drop default;

-- Draft budgets: amounts worked out by the app become the default again.
-- Amounts typed by hand before 0026 (no waiver from the club) are kept.
update public.budget_people p
   set waiver = null
  from public.budgets b
 where b.id = p.budget_id and b.status = 'draft'
   and (b.junior_waiver > 0 or p.waiver = 0);
