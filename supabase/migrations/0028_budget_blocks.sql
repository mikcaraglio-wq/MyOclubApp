-- MyOclubApp – budget: who paid for an accommodation, and blocks of other
-- costs.
--
--   · budget_accommodations.paid_by: the person who paid, null = the club.
--     The app credits the amount to that person.
--   · budget_blocks: other costs (a dinner, a shirt, …), at most 10 per
--     budget. The cost is what the club paid (club_amount) plus what people
--     paid, and is shared among everyone by their weight.
--   · budget_people.blocks: what each person paid and their weight, by block:
--       {"<block id>": {"owed": 12.50, "weight": 0.5}, ...}
--     A missing weight uses the default (1 for everyone registered).
--
-- The blocks replace "Due: other" and "Owed: other" (other_debit and
-- other_credit). Those columns stay for the budgets that already use them.
--
-- Run once in Supabase: SQL Editor → New query → paste → Run.
-- Requires 0001 to 0027. Run it before using the matching app version.

alter table public.budget_accommodations
  add column paid_by uuid references public.athletes(id) on delete set null;

alter table public.budget_people
  add column blocks jsonb not null default '{}'::jsonb
    check (jsonb_typeof(blocks) = 'object');

create table public.budget_blocks (
  id           uuid primary key default gen_random_uuid(),
  budget_id    uuid not null references public.budgets(id) on delete cascade,
  position     int not null default 0 check (position between 0 and 9),
  name         text not null,
  club_amount  numeric(10,2) not null default 0 check (club_amount >= 0)
);

-- ---------------------------------------------------------------------------
-- Row-level security: club admins only, changes only in a draft
-- ---------------------------------------------------------------------------

alter table public.budget_blocks enable row level security;
create policy budget_blocks_select on public.budget_blocks for select
  using (is_club_admin(budget_club(budget_id)));
create policy budget_blocks_write on public.budget_blocks for all
  using (is_club_admin(budget_club(budget_id)) and budget_is_draft(budget_id))
  with check (is_club_admin(budget_club(budget_id)) and budget_is_draft(budget_id));

revoke all on public.budget_blocks from anon;
grant select, insert, update, delete on public.budget_blocks to authenticated;

-- As in 0012_budget_close_payments.sql, plus: who paid is of the same club.
drop policy budget_accommodations_write on public.budget_accommodations;
create policy budget_accommodations_write on public.budget_accommodations for all
  using (is_club_admin(budget_club(budget_id)) and budget_is_draft(budget_id))
  with check (is_club_admin(budget_club(budget_id)) and budget_is_draft(budget_id)
              and (paid_by is null or athlete_club(paid_by) = budget_club(budget_id)));
