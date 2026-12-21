-- MyOclubApp – trips (trasferte) and no more expected costs.
--
-- A trip groups several competitions, e.g. the first and second Coppa Italia
-- of a weekend. Each race keeps its own date and categories; the trip holds
-- what concerns the whole journey:
--   · registration dates and status (they apply to all its races)
--   · who comes, also people who don't run (parents, drivers), and whether
--     they travel and stay with the club
-- People register once for the trip and choose the races they run, each with
-- its own category.
--
-- Expected costs are removed: the budget will be worked out from the real
-- totals afterwards (step 3).
--
-- Run once in Supabase: SQL Editor → New query → paste → Run.
-- Requires 0001 to 0008. Use it together with the matching app version.

-- ---------------------------------------------------------------------------
-- 1. No more expected costs
-- ---------------------------------------------------------------------------

drop function if exists public.register_athlete(uuid, uuid, text, text, text, jsonb, text);

alter table public.activities
  drop column if exists payment_mode,
  drop column if exists expected_cost,
  drop column if exists fee_by_category,
  drop column if exists late_fee,
  drop column if exists payment_due;
alter table public.registrations drop column if exists expected_amount;

-- ---------------------------------------------------------------------------
-- 2. Tables
-- ---------------------------------------------------------------------------

create table public.trips (
  id           uuid primary key default gen_random_uuid(),
  club_id      uuid not null references public.clubs(id) on delete cascade,
  title        text not null check (trim(title) <> ''),
  description  text,
  location     text,
  reg_opens    timestamptz,   -- null = open as soon as the trip is published
  reg_closes   timestamptz,   -- null = automatic, from the first race (see trip_closes)
  status       text not null default 'draft'
                 check (status in ('draft', 'open', 'closed', 'completed', 'archived')),
  created_by   uuid references public.accounts(id) on delete set null,
  created_at   timestamptz not null default now(),
  updated_at   timestamptz not null default now()
);
create index on public.trips (club_id);
create trigger trips_updated before update on public.trips
  for each row execute function public.set_updated_at();

alter table public.activities
  add column trip_id uuid references public.trips(id) on delete set null;
create index on public.activities (trip_id);

-- Everyone who comes on a trip, runners or not.
create table public.trip_participants (
  id                       uuid primary key default gen_random_uuid(),
  trip_id                  uuid not null references public.trips(id) on delete cascade,
  athlete_id               uuid not null references public.athletes(id) on delete cascade,
  status                   text not null default 'registered'
                             check (status in ('registered', 'cancelled', 'cancelled_late')),
  travels_with_club        boolean not null,
  accommodation_with_club  boolean not null,
  notes                    text,   -- visible to every club member
  admin_note               text,   -- for the Direttivo only
  created_by               uuid references public.accounts(id) on delete set null,
  cancelled_by             uuid references public.accounts(id) on delete set null,
  cancelled_at             timestamptz,
  created_at               timestamptz not null default now(),
  updated_at               timestamptz not null default now(),
  unique (trip_id, athlete_id)
);
create trigger trip_participants_updated before update on public.trip_participants
  for each row execute function public.set_updated_at();
create trigger trip_participants_audit after insert or update or delete on public.trip_participants
  for each row execute function public.audit_row();

-- audit_row() finds the club of registrations through the activity; trip
-- participants through the trip.
create or replace function public.trip_club(p_trip uuid)
returns uuid language sql stable security definer set search_path = public as $$
  select club_id from trips where id = p_trip;
$$;

create or replace function public.audit_row()
returns trigger language plpgsql security definer set search_path = public as $$
declare
  v_club uuid;
  v_row  jsonb := to_jsonb(coalesce(new, old));
begin
  if tg_table_name = 'registrations' then
    v_club := activity_club((v_row->>'activity_id')::uuid);
  elsif tg_table_name = 'trip_participants' then
    v_club := trip_club((v_row->>'trip_id')::uuid);
  else
    v_club := (v_row->>'club_id')::uuid;
  end if;
  insert into audit_log (club_id, table_name, row_id, action, actor, old_data, new_data)
  values (v_club, tg_table_name, (v_row->>'id')::uuid, tg_op, auth.uid(),
          case when tg_op <> 'INSERT' then to_jsonb(old) end,
          case when tg_op <> 'DELETE' then to_jsonb(new) end);
  return coalesce(new, old);
end;
$$;

-- ---------------------------------------------------------------------------
-- 3. Row-level security
-- ---------------------------------------------------------------------------

alter table public.trips enable row level security;
alter table public.trip_participants enable row level security;

create policy trips_select on public.trips for select
  using (is_club_admin(club_id) or (is_club_member(club_id) and status <> 'draft'));
create policy trips_write on public.trips for all
  using (is_club_admin(club_id)) with check (is_club_admin(club_id));

-- Families read their own rows; members register through register_trip().
create policy trip_participants_select on public.trip_participants for select
  using (can_access_athlete(athlete_id) or is_club_admin(trip_club(trip_id)));
create policy trip_participants_admin on public.trip_participants for all
  using (is_club_admin(trip_club(trip_id))) with check (is_club_admin(trip_club(trip_id)));

revoke all on public.trips, public.trip_participants from anon;
grant select, insert, update, delete on public.trips, public.trip_participants to authenticated;

-- ---------------------------------------------------------------------------
-- 4. Races follow their trip
-- ---------------------------------------------------------------------------

-- A race in a trip has the trip's status, so members see it exactly when they
-- see the trip. Its own registration dates are ignored while it is in a trip.
create or replace function public.activities_follow_trip()
returns trigger language plpgsql security definer set search_path = public as $$
declare v_trip trips;
begin
  if new.trip_id is null then return new; end if;
  select * into v_trip from trips where id = new.trip_id;
  if v_trip.club_id is distinct from new.club_id then
    raise exception 'The trip belongs to another club';
  end if;
  new.status := v_trip.status;
  return new;
end;
$$;
create trigger activities_follow_trip before insert or update on public.activities
  for each row execute function public.activities_follow_trip();

create or replace function public.trips_push_status()
returns trigger language plpgsql security definer set search_path = public as $$
begin
  update activities set status = new.status where trip_id = new.id and status <> new.status;
  return null;
end;
$$;
create trigger trips_push_status after update of status on public.trips
  for each row execute function public.trips_push_status();

-- ---------------------------------------------------------------------------
-- 5. Registration dates of a trip
-- ---------------------------------------------------------------------------

-- When registration closes: the date set by the admin or, by default, 23:59
-- of the 9th day before the first race (the day before if the first race was
-- less than 10 days away when the trip was created). Same rule as the app.
create or replace function public.trip_closes(p_trip uuid)
returns timestamptz language sql stable security definer set search_path = public as $$
  select coalesce(t.reg_closes,
    (select ((x.first_day
              - case when x.first_day - (t.created_at at time zone 'Europe/Rome')::date < 10
                     then 1 else 9 end)
             + time '23:59') at time zone 'Europe/Rome'
       from (select min((a.starts_at at time zone 'Europe/Rome')::date) as first_day
               from activities a where a.trip_id = t.id) x
      where x.first_day is not null))
    from trips t where t.id = p_trip;
$$;

create or replace function public.trip_open_now(p_trip uuid)
returns boolean language sql stable security definer set search_path = public as $$
  select t.status = 'open'
         and (t.reg_opens is null or now() >= t.reg_opens)
         and (trip_closes(t.id) is null or now() <= trip_closes(t.id))
    from trips t where t.id = p_trip;
$$;

-- ---------------------------------------------------------------------------
-- 6. Registering for a trip
-- ---------------------------------------------------------------------------

-- Registers a person for a trip, or changes the registration. p_races lists
-- every race they run: [{"activity": "<id>", "category": "M21"}, ...]; races
-- of the trip not listed are cancelled. After registration has closed a
-- cancelled race counts as a late cancellation.
-- Members: only while registration is open. Admins: any time, anyone.
create or replace function public.register_trip(
  p_trip uuid,
  p_athlete uuid,
  p_travels boolean,
  p_accommodation boolean,
  p_races jsonb default '[]'::jsonb,
  p_si_card text default null,
  p_notes text default null,
  p_admin_note text default null)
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
                                 accommodation_with_club, notes, admin_note, created_by)
  values (p_trip, p_athlete, p_travels, p_accommodation, p_notes, p_admin_note, auth.uid())
  on conflict (trip_id, athlete_id) do update
     set status = 'registered',
         travels_with_club = excluded.travels_with_club,
         accommodation_with_club = excluded.accommodation_with_club,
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

-- Cancels the whole trip for a person, races included. Returns the new
-- status: 'cancelled', or 'cancelled_late' after registration has closed.
create or replace function public.cancel_trip_registration(p_trip uuid, p_athlete uuid)
returns text
language plpgsql security definer set search_path = public as $$
declare
  v_trip    trips;
  v_status  text;
begin
  select * into v_trip from trips where id = p_trip for update;
  if not found then raise exception 'Trip not found'; end if;
  if not (can_edit_athlete(p_athlete) or is_club_admin(v_trip.club_id)) then
    raise exception 'You cannot cancel this registration';
  end if;
  if v_trip.status in ('completed', 'archived') then
    raise exception 'The trip is already completed';
  end if;
  if not exists (select 1 from trip_participants
                  where trip_id = p_trip and athlete_id = p_athlete and status = 'registered') then
    raise exception 'This registration is not active';
  end if;

  v_status := case when trip_closes(p_trip) is not null and now() > trip_closes(p_trip)
                   then 'cancelled_late' else 'cancelled' end;
  update trip_participants
     set status = v_status, cancelled_by = auth.uid(), cancelled_at = now()
   where trip_id = p_trip and athlete_id = p_athlete;
  update registrations
     set status = v_status, cancelled_by = auth.uid(), cancelled_at = now()
   where athlete_id = p_athlete and status = 'registered'
     and activity_id in (select id from activities where trip_id = p_trip);
  return v_status;
end;
$$;

-- Who's coming on a trip, for every club member: the races each person runs
-- with their category and the public note. Travel, accommodation and the
-- Direttivo note only for admins (null for everyone else).
create or replace function public.trip_people(p_trip uuid)
returns table (athlete_id uuid, first_name text, last_name text,
               travels_with_club boolean, accommodation_with_club boolean,
               notes text, admin_note text, races jsonb)
language sql stable security definer set search_path = public as $$
  select a.id, a.first_name, a.last_name,
         case when is_club_admin(trip_club(p_trip)) then p.travels_with_club end,
         case when is_club_admin(trip_club(p_trip)) then p.accommodation_with_club end,
         p.notes,
         case when is_club_admin(trip_club(p_trip)) then p.admin_note end,
         coalesce((select jsonb_agg(jsonb_build_object('activity', r.activity_id,
                                                      'category', r.category))
                     from registrations r join activities act on act.id = r.activity_id
                    where act.trip_id = p_trip and r.athlete_id = a.id
                      and r.status in ('registered', 'attended')), '[]'::jsonb)
    from trip_participants p
    join athletes a on a.id = p.athlete_id
   where p.trip_id = p_trip and p.status = 'registered'
     and is_club_member(trip_club(p_trip))
   order by a.last_name, a.first_name;
$$;

-- Number of people registered per trip (for the activities list).
create or replace function public.trip_counts(p_club uuid)
returns table (trip_id uuid, registered int)
language sql stable security definer set search_path = public as $$
  select p.trip_id, count(*)::int
    from trip_participants p join trips t on t.id = p.trip_id
   where t.club_id = p_club and p.status = 'registered' and is_club_member(p_club)
   group by p.trip_id;
$$;

-- ---------------------------------------------------------------------------
-- 7. Single activities: no expected cost; races of a trip go through the trip
-- ---------------------------------------------------------------------------

create or replace function public.register_athlete(
  p_activity uuid,
  p_athlete uuid,
  p_category text default null,
  p_si_card text default null,
  p_notes text default null,
  p_answers jsonb default '{}'::jsonb,
  p_admin_note text default null)
returns uuid
language plpgsql security definer set search_path = public as $$
declare
  v_act       activities;
  v_admin     boolean;
  v_reg       registrations;
  v_taken     int;
  v_key       text;
  v_val       jsonb;
begin
  select * into v_act from activities where id = p_activity for update;
  if not found then raise exception 'Activity not found'; end if;
  if v_act.trip_id is not null then
    raise exception 'This race is part of a trip: register for the trip';
  end if;

  v_admin := is_club_admin(v_act.club_id);

  if not (can_edit_athlete(p_athlete) or v_admin) then
    raise exception 'You cannot register this athlete';
  end if;
  if athlete_club(p_athlete) <> v_act.club_id then
    raise exception 'Athlete belongs to another club';
  end if;

  if not v_admin then
    if v_act.status <> 'open' then
      raise exception 'Registration is not open for this activity';
    end if;
    if v_act.reg_opens is not null and now() < v_act.reg_opens then
      raise exception 'Registration has not opened yet';
    end if;
    if v_act.reg_closes is not null and now() > v_act.reg_closes then
      raise exception 'Registration is closed';
    end if;
  end if;

  select * into v_reg from registrations
   where activity_id = p_activity and athlete_id = p_athlete;

  -- Capacity applies to new or re-activated registrations.
  if v_act.capacity is not null and (v_reg.id is null or v_reg.status <> 'registered') then
    select count(*) into v_taken from registrations
     where activity_id = p_activity and status = 'registered';
    if v_taken >= v_act.capacity then
      raise exception 'This activity is full';
    end if;
  end if;

  if v_reg.id is null then
    insert into registrations (activity_id, athlete_id, category, si_card, notes,
                               admin_note, created_by)
    values (p_activity, p_athlete, p_category, p_si_card, p_notes,
            p_admin_note, auth.uid())
    returning * into v_reg;
  else
    update registrations
       set status = 'registered',
           category = p_category,
           si_card = p_si_card,
           notes = p_notes,
           admin_note = p_admin_note,
           cancelled_by = null,
           cancelled_at = null
     where id = v_reg.id
    returning * into v_reg;
  end if;

  -- Answers: only for questions of this activity.
  for v_key, v_val in select key, value from jsonb_each(coalesce(p_answers, '{}'::jsonb)) loop
    if exists (select 1 from questions where id = v_key::uuid and activity_id = p_activity) then
      insert into answers (registration_id, question_id, value)
      values (v_reg.id, v_key::uuid, v_val)
      on conflict (registration_id, question_id)
      do update set value = excluded.value, updated_at = now();
    end if;
  end loop;

  return v_reg.id;
end;
$$;

create or replace function public.cancel_registration(p_registration uuid)
returns text
language plpgsql security definer set search_path = public as $$
declare
  v_reg    registrations;
  v_act    activities;
  v_status text;
begin
  select * into v_reg from registrations where id = p_registration for update;
  if not found then raise exception 'Registration not found'; end if;
  select * into v_act from activities where id = v_reg.activity_id;

  if v_act.trip_id is not null then
    raise exception 'This race is part of a trip: change the trip registration';
  end if;
  if not (can_edit_athlete(v_reg.athlete_id) or is_club_admin(v_act.club_id)) then
    raise exception 'You cannot cancel this registration';
  end if;
  if v_reg.status <> 'registered' then
    raise exception 'This registration is not active';
  end if;
  if v_act.status in ('completed', 'archived') then
    raise exception 'The activity is already completed';
  end if;

  v_status := case
    when v_act.cancel_deadline is null or now() <= v_act.cancel_deadline then 'cancelled'
    else 'cancelled_late'
  end;

  update registrations
     set status = v_status, cancelled_by = auth.uid(), cancelled_at = now()
   where id = p_registration;
  return v_status;
end;
$$;

-- ---------------------------------------------------------------------------
-- 8. Grants
-- ---------------------------------------------------------------------------

revoke execute on function public.trip_club(uuid) from public, anon;
revoke execute on function public.activities_follow_trip() from public, anon, authenticated;
revoke execute on function public.trips_push_status() from public, anon, authenticated;
revoke execute on function public.trip_closes(uuid) from public, anon;
revoke execute on function public.trip_open_now(uuid) from public, anon;
revoke execute on function public.register_trip(uuid, uuid, boolean, boolean, jsonb, text, text, text) from public, anon;
revoke execute on function public.cancel_trip_registration(uuid, uuid) from public, anon;
revoke execute on function public.trip_people(uuid) from public, anon;
revoke execute on function public.trip_counts(uuid) from public, anon;
revoke execute on function public.register_athlete(uuid, uuid, text, text, text, jsonb, text) from public, anon;
revoke execute on function public.cancel_registration(uuid) from public, anon;

grant execute on function public.trip_club(uuid) to authenticated;
grant execute on function public.trip_closes(uuid) to authenticated;
grant execute on function public.trip_open_now(uuid) to authenticated;
grant execute on function public.register_trip(uuid, uuid, boolean, boolean, jsonb, text, text, text) to authenticated;
grant execute on function public.cancel_trip_registration(uuid, uuid) to authenticated;
grant execute on function public.trip_people(uuid) to authenticated;
grant execute on function public.trip_counts(uuid) to authenticated;
grant execute on function public.register_athlete(uuid, uuid, text, text, text, jsonb, text) to authenticated;
grant execute on function public.cancel_registration(uuid) to authenticated;
