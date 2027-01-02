-- MyOclubApp – fuel of each car in the budget; default € 0.04 per km.
--
-- The cost of a car is now km × € per km + fuel + highway + other. The fuel
-- is entered apart, so the default per km goes from 0.21 to 0.04.
--
-- Run once in Supabase: SQL Editor → New query → paste → Run.
-- Requires 0001 to 0026. Run it before using the matching app version.

alter table public.budget_cars
  add column fuel numeric(10,2) not null default 0 check (fuel >= 0),
  alter column euro_per_km set default 0.04;

-- Draft budgets: cars without km yet get the new default. Cars with km keep
-- their price, and closed budgets don't change.
update public.budget_cars c
   set euro_per_km = 0.04
  from public.budgets b
 where b.id = c.budget_id and b.status = 'draft'
   and c.euro_per_km = 0.21 and c.km = 0;
