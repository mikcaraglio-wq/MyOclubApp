-- MyOclubApp – where people leave from: Cuneo/Borgo, Torino or other.
--
-- Trips and single activities (not trainings and events) that ask about travel
-- also ask people travelling with the club where they leave from. The app
-- proposes the place from the postcode (CAP) of the person's address.
--
-- In the budget the cost of the cars is now shared among the people leaving
-- from the same place as the car. An admin can change the place there:
-- budget_people.departure, null = default (the registration, or the address).
-- Closing a budget saves everyone's place. A closed budget without places was
-- closed before this change: the app still shows it with the cars shared
-- among everyone, as in the club balance.
--
-- Run once in Supabase: SQL Editor → New query → paste → Run.
-- Requires 0001 to 0024. Run it before using the matching app version.

-- Null = not asked, or registered before this was asked.
alter table public.trip_participants
  add column departure text check (departure in ('cuneo', 'torino', 'other'));
alter table public.registrations
  add column departure text check (departure in ('cuneo', 'torino', 'other'));
alter table public.budget_people
  add column departure text check (departure in ('cuneo', 'torino', 'other'));

-- ---------------------------------------------------------------------------
-- Registration
-- ---------------------------------------------------------------------------

-- As in 0018_travel_questions.sql, plus p_departure.
drop function public.register_trip(uuid, uuid, boolean, boolean, jsonb, text, text, text, boolean, int);

create or replace function public.register_trip(
  p_trip uuid,
  p_athlete uuid,
  p_travels boolean,
  p_accommodation boolean,
  p_races jsonb default '[]'::jsonb,
  p_si_card text default null,
  p_notes text default null,
  p_admin_note text default null,
  p_drives boolean default false,
  p_car_seats int default null,
  p_departure text default null)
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
  v_travels boolean;
  v_stays   boolean;
  v_drives  boolean;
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

  -- Keep only the answers to questions that are asked.
  v_travels := case when v_trip.ask_travel then p_travels end;
  v_stays := case when v_trip.ask_accommodation then p_accommodation end;
  if v_trip.ask_travel and v_travels is null then
    raise exception 'Say whether you travel with the club';
  end if;
  if v_trip.ask_accommodation and v_stays is null then
    raise exception 'Say whether you stay in the club accommodation';
  end if;
  v_drives := coalesce(v_travels and p_drives, false) and is_parent(p_athlete);

  v_late := trip_closes(p_trip) is not null and now() > trip_closes(p_trip);

  insert into trip_participants (trip_id, athlete_id, travels_with_club,
                                 accommodation_with_club, drives_car, car_seats, departure,
                                 notes, admin_note,
                                 created_by)
  values (p_trip, p_athlete, v_travels, v_stays, v_drives,
          case when v_drives then p_car_seats end,
          case when v_travels then p_departure end,
          p_notes, p_admin_note, auth.uid())
  on conflict (trip_id, athlete_id) do update
     set status = 'registered',
         travels_with_club = excluded.travels_with_club,
         accommodation_with_club = excluded.accommodation_with_club,
         drives_car = excluded.drives_car,
         car_seats = excluded.car_seats,
         departure = excluded.departure,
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

-- As in 0019_coming_along.sql, plus p_departure.
drop function public.register_athlete(uuid, uuid, text, text, text, jsonb, text, boolean, boolean, boolean, int, boolean);

create or replace function public.register_athlete(
  p_activity uuid,
  p_athlete uuid,
  p_category text default null,
  p_si_card text default null,
  p_notes text default null,
  p_answers jsonb default '{}'::jsonb,
  p_admin_note text default null,
  p_travels boolean default null,
  p_accommodation boolean default null,
  p_drives boolean default false,
  p_car_seats int default null,
  p_coming_along boolean default false,
  p_departure text default null)
returns uuid
language plpgsql security definer set search_path = public as $$
declare
  v_act       activities;
  v_admin     boolean;
  v_reg       registrations;
  v_taken     int;
  v_key       text;
  v_val       jsonb;
  v_travels   boolean;
  v_stays     boolean;
  v_drives    boolean;
  v_along     boolean := coalesce(p_coming_along, false);
  v_departure text;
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

  -- Keep only the answers to questions that are asked.
  v_travels := case when v_act.ask_travel then p_travels end;
  v_stays := case when v_act.ask_accommodation then p_accommodation end;
  if v_act.ask_travel and v_travels is null then
    raise exception 'Say whether you travel with the club';
  end if;
  if v_act.ask_accommodation and v_stays is null then
    raise exception 'Say whether you stay in the club accommodation';
  end if;
  v_drives := coalesce(v_travels and p_drives, false) and is_parent(p_athlete);
  v_departure := case when v_travels and v_act.type not in ('training', 'event')
                      then p_departure end;

  select * into v_reg from registrations
   where activity_id = p_activity and athlete_id = p_athlete;

  -- Capacity applies to people taking part: new or re-activated
  -- registrations, and people who were only coming along before.
  if v_act.capacity is not null and not v_along
     and (v_reg.id is null or v_reg.status <> 'registered' or v_reg.coming_along) then
    select count(*) into v_taken from registrations
     where activity_id = p_activity and status = 'registered' and not coming_along;
    if v_taken >= v_act.capacity then
      raise exception 'This activity is full';
    end if;
  end if;

  if v_reg.id is null then
    insert into registrations (activity_id, athlete_id, category, si_card, notes,
                               admin_note, created_by, travels_with_club,
                               accommodation_with_club, drives_car, car_seats, coming_along,
                               departure)
    values (p_activity, p_athlete, p_category, p_si_card, p_notes,
            p_admin_note, auth.uid(), v_travels, v_stays, v_drives,
            case when v_drives then p_car_seats end, v_along, v_departure)
    returning * into v_reg;
  else
    update registrations
       set status = 'registered',
           category = p_category,
           si_card = p_si_card,
           notes = p_notes,
           admin_note = p_admin_note,
           travels_with_club = v_travels,
           accommodation_with_club = v_stays,
           drives_car = v_drives,
           car_seats = case when v_drives then p_car_seats end,
           coming_along = v_along,
           departure = v_departure,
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

-- ---------------------------------------------------------------------------
-- Who's coming on a trip: also the place, for admins only
-- ---------------------------------------------------------------------------

-- As in 0018_travel_questions.sql, plus departure.
drop function public.trip_people(uuid);

create or replace function public.trip_people(p_trip uuid)
returns table (athlete_id uuid, first_name text, last_name text,
               travels_with_club boolean, accommodation_with_club boolean,
               drives_car boolean, car_seats int, departure text,
               notes text, admin_note text, races jsonb)
language sql stable security definer set search_path = public as $$
  select a.id, a.first_name, a.last_name,
         case when is_club_admin(trip_club(p_trip)) then p.travels_with_club end,
         case when is_club_admin(trip_club(p_trip)) then p.accommodation_with_club end,
         case when is_club_admin(trip_club(p_trip)) then p.drives_car end,
         case when is_club_admin(trip_club(p_trip)) then p.car_seats end,
         case when is_club_admin(trip_club(p_trip)) then p.departure end,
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

-- ---------------------------------------------------------------------------
-- Grants
-- ---------------------------------------------------------------------------

revoke execute on function public.register_trip(uuid, uuid, boolean, boolean, jsonb, text, text, text, boolean, int, text) from public, anon;
revoke execute on function public.register_athlete(uuid, uuid, text, text, text, jsonb, text, boolean, boolean, boolean, int, boolean, text) from public, anon;
revoke execute on function public.trip_people(uuid) from public, anon;
grant execute on function public.register_trip(uuid, uuid, boolean, boolean, jsonb, text, text, text, boolean, int, text) to authenticated;
grant execute on function public.register_athlete(uuid, uuid, text, text, text, jsonb, text, boolean, boolean, boolean, int, boolean, text) to authenticated;
grant execute on function public.trip_people(uuid) to authenticated;
