-- MyOclubApp – the budget of a trip has one entry fee per race.
--
-- budget_people.race_fees holds the fees typed by the admin, by race:
--   {"<activity id>": 15.00, ...}
-- A race that is missing uses the default (the FISO fee of the category).
-- entry_fee stays in use for single activities and trips without races.
--
-- Run once in Supabase: SQL Editor → New query → paste → Run.
-- Requires 0001 to 0023. Use it together with the matching app version.

alter table public.budget_people
  add column race_fees jsonb not null default '{}'::jsonb
    check (jsonb_typeof(race_fees) = 'object');

-- Totals already typed for a trip: split evenly among the races the person
-- entered (all the races of the trip if none), so that the total stays the
-- same. The cents left over go to the first race.
with entered as (
  select p.budget_id, p.athlete_id, p.entry_fee, a.id as race, a.starts_at,
         r.id is not null as is_entered,
         bool_or(r.id is not null) over (partition by p.budget_id, p.athlete_id) as any_entered
    from budget_people p
    join budgets b on b.id = p.budget_id
    join activities a on a.trip_id = b.trip_id
    left join registrations r
      on r.activity_id = a.id and r.athlete_id = p.athlete_id
     and r.status in ('registered', 'attended', 'no_show', 'cancelled_late')
   where p.entry_fee is not null
), numbered as (
  select *,
         count(*) over (partition by budget_id, athlete_id) as n,
         row_number() over (partition by budget_id, athlete_id order by starts_at, race) as i
    from entered
   where is_entered or not any_entered
), split as (
  select budget_id, athlete_id,
         jsonb_object_agg(race::text,
           case when i = 1 then entry_fee - trunc(entry_fee / n, 2) * (n - 1)
                else trunc(entry_fee / n, 2) end) as fees
    from numbered
   group by budget_id, athlete_id
)
update public.budget_people p
   set race_fees = s.fees, entry_fee = null
  from split s
 where p.budget_id = s.budget_id and p.athlete_id = s.athlete_id;
