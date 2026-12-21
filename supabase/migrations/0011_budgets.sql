-- MyOclubApp – budget of a trip or of a single activity (admins only).
--
-- One budget per trip, or per activity that is not in a trip. It stores only
-- what the admin enters; the app shows defaults for the rest:
--   · budget_people: per person, the travel and accommodation share (0–1),
--     whether their car drove athletes, the entry fee (null = default from
--     the registrations), other amounts due to the club, waiver and other
--     amounts owed by the club
--   · budget_cars: per car owner, km, euro per km, highway and other costs
--   · budget_accommodations: name and total cost
-- Travel and accommodation costs are shared out in the app by the 0–1
-- shares. Nothing is written to the club balance yet (step 3).
--
-- Also: trips ask whether the person's car can drive athletes, and races
-- keep their FISO level (1–4), which decides the default entry fee.
--
-- Run once in Supabase: SQL Editor → New query → paste → Run.
-- Requires 0001 to 0010. Use it together with the matching app version.

-- ---------------------------------------------------------------------------
-- 1. Race level and car at registration
-- ---------------------------------------------------------------------------

alter table public.activities
  add column race_level int check (race_level between 1 and 4);

alter table public.trip_participants
  add column drives_car boolean not null default false;

-- register_trip gets p_drives (whether their car can drive athletes).
drop function if exists public.register_trip(uuid, uuid, boolean, boolean, jsonb, text, text, text);

create or replace function public.register_trip(
  p_trip uuid,
  p_athlete uuid,
  p_travels boolean,
  p_accommodation boolean,
  p_races jsonb default '[]'::jsonb,
  p_si_card text default null,
  p_notes text default null,
  p_admin_note text default null,
  p_drives boolean default false)
returns uuid
language plpgsql security definer set search_path = public as $$
declare
  v_trip    trips;
  v_admin   boolean;
  v_late    boolean;
  v_part    uuid;
  v_item    jsonb;
  v_race    uuid;
  v_cat     text;
  v_reg     registrations;
  v_wanted  uuid[] := '{}';
begin
  select * into v_trip from trips where id = p_trip for update;
  if not found then raise exception 'Trip not found'; end if;
  v_admin := is_club_admin(v_trip.club_id);

  if not (can_edit_athlete(p_athlete) or v_admin) then
    raise exception 'You cannot register this person';
  end if;
  if athlete_club(p_athlete) is distinct from v_trip.club_id then
    raise exception 'This person belongs to another club';
  end if;
  if not v_admin and not trip_open_now(p_trip) then
    raise exception 'Registration is not open for this trip';
  end if;
  if p_travels is null or p_accommodation is null then
    raise exception 'Say whether you travel and stay with the club';
  end if;
  v_late := trip_closes(p_trip) is not null and now() > trip_closes(p_trip);

  insert into trip_participants (trip_id, athlete_id, travels_with_club,
                                 accommodation_with_club, drives_car, notes, admin_note,
                                 created_by)
  values (p_trip, p_athlete, p_travels, p_accommodation, coalesce(p_drives, false),
          p_notes, p_admin_note, auth.uid())
  on conflict (trip_id, athlete_id) do update
     set status = 'registered',
         travels_with_club = excluded.travels_with_club,
         accommodation_with_club = excluded.accommodation_with_club,
         drives_car = excluded.drives_car,
         notes = excluded.notes,
         admin_note = excluded.admin_note,
         cancelled_by = null,
         cancelled_at = null
  returning id into v_part;

  for v_item in select * from jsonb_array_elements(coalesce(p_races, '[]'::jsonb)) loop
    v_race := (v_item->>'activity')::uuid;
    if not exists (select 1 from activities where id = v_race and trip_id = p_trip) then
      raise exception 'This race is not part of the trip';
    end if;
    v_wanted := v_wanted || v_race;
    v_cat := nullif(trim(v_item->>'category'), '');

    select * into v_reg from registrations
     where activity_id = v_race and athlete_id = p_athlete;
    if v_reg.id is null then
      insert into registrations (activity_id, athlete_id, category, si_card, created_by)
      values (v_race, p_athlete, v_cat, p_si_card, auth.uid());
    else
      update registrations
         set status = 'registered', category = v_cat, si_card = p_si_card,
             cancelled_by = null, cancelled_at = null
       where id = v_reg.id;
    end if;
  end loop;

  update registrations r
     set status = case when v_late then 'cancelled_late' else 'cancelled' end,
         cancelled_by = auth.uid(), cancelled_at = now()
   where r.athlete_id = p_athlete and r.status = 'registered'
     and r.activity_id in (select id from activities where trip_id = p_trip)
     and not (r.activity_id = any (v_wanted));

  return v_part;
end;
$$;

revoke execute on function public.register_trip(uuid, uuid, boolean, boolean, jsonb, text, text, text, boolean) from public, anon;
grant execute on function public.register_trip(uuid, uuid, boolean, boolean, jsonb, text, text, text, boolean) to authenticated;

-- ---------------------------------------------------------------------------
-- 2. Budget tables
-- ---------------------------------------------------------------------------

create table public.budgets (
  id           uuid primary key default gen_random_uuid(),
  club_id      uuid not null references public.clubs(id) on delete cascade,
  trip_id      uuid unique references public.trips(id) on delete cascade,
  activity_id  uuid unique references public.activities(id) on delete cascade,
  updated_by   uuid references public.accounts(id) on delete set null,
  updated_at   timestamptz not null default now(),
  check ((trip_id is null) <> (activity_id is null))
);
create trigger budgets_updated before update on public.budgets
  for each row execute function public.set_updated_at();

-- Null = use the default (from the registration, or the FISO fee).
create table public.budget_people (
  budget_id            uuid not null references public.budgets(id) on delete cascade,
  athlete_id           uuid not null references public.athletes(id) on delete cascade,
  travel_share         numeric(4,2) check (travel_share between 0 and 1),
  accommodation_share  numeric(4,2) check (accommodation_share between 0 and 1),
  drives_car           boolean,
  entry_fee            numeric(10,2) check (entry_fee >= 0),
  other_debit          numeric(10,2) not null default 0,   -- due to the club
  waiver               numeric(10,2) not null default 0 check (waiver >= 0),
  other_credit         numeric(10,2) not null default 0,   -- owed by the club
  primary key (budget_id, athlete_id)
);

-- One car per owner (a person whose car drove athletes).
create table public.budget_cars (
  budget_id    uuid not null references public.budgets(id) on delete cascade,
  athlete_id   uuid not null references public.athletes(id) on delete cascade,
  km           numeric(8,1) not null default 0 check (km >= 0),
  euro_per_km  numeric(6,3) not null default 0.21 check (euro_per_km >= 0),
  highway      numeric(10,2) not null default 0 check (highway >= 0),
  other        numeric(10,2) not null default 0,
  primary key (budget_id, athlete_id)
);

create table public.budget_accommodations (
  id         uuid primary key default gen_random_uuid(),
  budget_id  uuid not null references public.budgets(id) on delete cascade,
  position   int not null default 0,
  name       text not null default '',
  total      numeric(10,2) not null default 0 check (total >= 0)
);

-- ---------------------------------------------------------------------------
-- 3. Row-level security: club admins only
-- ---------------------------------------------------------------------------

create or replace function public.budget_club(p_budget uuid)
returns uuid language sql stable security definer set search_path = public as $$
  select club_id from budgets where id = p_budget;
$$;

alter table public.budgets enable row level security;
alter table public.budget_people enable row level security;
alter table public.budget_cars enable row level security;
alter table public.budget_accommodations enable row level security;

-- The trip or activity must be of the same club.
create policy budgets_admin on public.budgets for all
  using (is_club_admin(club_id))
  with check (is_club_admin(club_id)
              and coalesce(trip_club(trip_id), activity_club(activity_id)) = club_id);
create policy budget_people_admin on public.budget_people for all
  using (is_club_admin(budget_club(budget_id)))
  with check (is_club_admin(budget_club(budget_id))
              and athlete_club(athlete_id) = budget_club(budget_id));
create policy budget_cars_admin on public.budget_cars for all
  using (is_club_admin(budget_club(budget_id)))
  with check (is_club_admin(budget_club(budget_id))
              and athlete_club(athlete_id) = budget_club(budget_id));
create policy budget_accommodations_admin on public.budget_accommodations for all
  using (is_club_admin(budget_club(budget_id)))
  with check (is_club_admin(budget_club(budget_id)));

revoke all on public.budgets, public.budget_people, public.budget_cars,
              public.budget_accommodations from anon;
grant select, insert, update, delete on public.budgets, public.budget_people,
      public.budget_cars, public.budget_accommodations to authenticated;

revoke execute on function public.budget_club(uuid) from public, anon;
grant execute on function public.budget_club(uuid) to authenticated;
