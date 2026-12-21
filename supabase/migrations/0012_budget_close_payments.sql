-- MyOclubApp – closing a budget, and payments.
--
-- A budget is a draft until an admin closes it. Closing writes each person's
-- total into the club balance (ledger_entries, kind 'fee' when they owe the
-- club, 'credit' when the club owes them), with the details of the
-- calculation. A closed budget cannot be changed; an admin can reopen it,
-- which takes its amounts out of the balance again.
--
-- Members then see the amount and can tell the club "I've paid" (a pending
-- payment that an admin approves), or leave it on their balance.
--
-- Run once in Supabase: SQL Editor → New query → paste → Run.
-- Requires 0001 to 0011. Use it together with the matching app version.

alter table public.budgets
  add column status        text not null default 'draft' check (status in ('draft', 'final')),
  add column finalized_by  uuid references public.accounts(id) on delete set null,
  add column finalized_at  timestamptz;

-- Which budget (and trip) an entry of the balance comes from.
alter table public.ledger_entries
  add column trip_id    uuid references public.trips(id) on delete set null,
  add column budget_id  uuid references public.budgets(id) on delete set null;
create index on public.ledger_entries (budget_id);

-- ---------------------------------------------------------------------------
-- A closed budget cannot be changed
-- ---------------------------------------------------------------------------

create or replace function public.budget_is_draft(p_budget uuid)
returns boolean language sql stable security definer set search_path = public as $$
  select coalesce((select status = 'draft' from budgets where id = p_budget), false);
$$;

drop policy budget_people_admin on public.budget_people;
drop policy budget_cars_admin on public.budget_cars;
drop policy budget_accommodations_admin on public.budget_accommodations;

create policy budget_people_select on public.budget_people for select
  using (is_club_admin(budget_club(budget_id)));
create policy budget_people_write on public.budget_people for all
  using (is_club_admin(budget_club(budget_id)) and budget_is_draft(budget_id))
  with check (is_club_admin(budget_club(budget_id)) and budget_is_draft(budget_id)
              and athlete_club(athlete_id) = budget_club(budget_id));

create policy budget_cars_select on public.budget_cars for select
  using (is_club_admin(budget_club(budget_id)));
create policy budget_cars_write on public.budget_cars for all
  using (is_club_admin(budget_club(budget_id)) and budget_is_draft(budget_id))
  with check (is_club_admin(budget_club(budget_id)) and budget_is_draft(budget_id)
              and athlete_club(athlete_id) = budget_club(budget_id));

create policy budget_accommodations_select on public.budget_accommodations for select
  using (is_club_admin(budget_club(budget_id)));
create policy budget_accommodations_write on public.budget_accommodations for all
  using (is_club_admin(budget_club(budget_id)) and budget_is_draft(budget_id))
  with check (is_club_admin(budget_club(budget_id)) and budget_is_draft(budget_id));

-- ---------------------------------------------------------------------------
-- Closing and reopening
-- ---------------------------------------------------------------------------

-- Closes the budget and writes the totals into the balance.
-- p_lines = [{"athlete": "<id>", "amount": 70.00, "details": {...}}, ...]:
-- amount > 0 = the person owes the club, < 0 = the club owes them; 0 is
-- skipped. The app works the amounts out; only admins can call this.
create or replace function public.finalize_budget(p_budget uuid, p_lines jsonb)
returns void language plpgsql security definer set search_path = public as $$
declare
  v_b       budgets;
  v_title   text;
  v_item    jsonb;
  v_amount  numeric(10,2);
begin
  select * into v_b from budgets where id = p_budget for update;
  if not found or not is_club_admin(v_b.club_id) then
    raise exception 'Only club admins can close a budget';
  end if;
  if v_b.status <> 'draft' then
    raise exception 'This budget is already closed';
  end if;
  v_title := coalesce((select title from trips where id = v_b.trip_id),
                      (select title from activities where id = v_b.activity_id));

  for v_item in select * from jsonb_array_elements(coalesce(p_lines, '[]'::jsonb)) loop
    v_amount := round((v_item->>'amount')::numeric, 2);
    if v_amount = 0 then continue; end if;
    if athlete_club((v_item->>'athlete')::uuid) is distinct from v_b.club_id then
      raise exception 'This person belongs to another club';
    end if;
    insert into ledger_entries (club_id, athlete_id, activity_id, trip_id, budget_id, kind,
                                amount, description, details, status, created_by,
                                approved_by, approved_at)
    values (v_b.club_id, (v_item->>'athlete')::uuid, v_b.activity_id, v_b.trip_id, v_b.id,
            case when v_amount > 0 then 'fee' else 'credit' end,
            v_amount, v_title, coalesce(v_item->'details', '{}'::jsonb), 'approved',
            auth.uid(), auth.uid(), now());
  end loop;

  update budgets set status = 'final', finalized_by = auth.uid(), finalized_at = now()
   where id = p_budget;
end;
$$;

-- Reopens a closed budget: its amounts leave the balance again. Payments
-- already made stay (they are separate entries).
create or replace function public.reopen_budget(p_budget uuid)
returns void language plpgsql security definer set search_path = public as $$
declare v_b budgets;
begin
  select * into v_b from budgets where id = p_budget for update;
  if not found or not is_club_admin(v_b.club_id) then
    raise exception 'Only club admins can reopen a budget';
  end if;
  if v_b.status <> 'final' then
    raise exception 'This budget is not closed';
  end if;
  delete from ledger_entries where budget_id = p_budget and kind in ('fee', 'credit');
  update budgets set status = 'draft', finalized_by = null, finalized_at = null
   where id = p_budget;
end;
$$;

revoke execute on function public.budget_is_draft(uuid) from public, anon;
revoke execute on function public.finalize_budget(uuid, jsonb) from public, anon;
revoke execute on function public.reopen_budget(uuid) from public, anon;
grant execute on function public.budget_is_draft(uuid) to authenticated;
grant execute on function public.finalize_budget(uuid, jsonb) to authenticated;
grant execute on function public.reopen_budget(uuid) to authenticated;
