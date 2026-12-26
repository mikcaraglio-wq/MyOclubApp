-- MyOclubApp – "just coming along" in single activities.
--
-- Anyone in the club can register for an activity without taking part, e.g.
-- a parent who drives. They have no category and no SI card, and don't count
-- towards the maximum participants; travel, accommodation and car work as for
-- everyone else. In a trip nothing changes: there you register with no races.
--
-- Also: people with membership 'other' (not club athletes) have no category in
-- any activity; until now only in competitions. Registrations already made
-- keep their category until they are changed.
--
-- Run once in Supabase: SQL Editor → New query → paste → Run.
-- Requires 0001 to 0018. Run it before using the matching app version.

alter table public.registrations
  add column coming_along boolean not null default false;

-- ---------------------------------------------------------------------------
-- 1. No category for people just coming along or not club athletes
-- ---------------------------------------------------------------------------

-- As in 0016_race_category_members.sql, plus the checks for trips and for
-- coming along; membership 'other' now counts in every type of activity.
create or replace function public.check_registration_category()
returns trigger language plpgsql security definer set search_path = public as $$
declare
  v_categories text[];
  v_trip       uuid;
begin
  select categories, trip_id into v_categories, v_trip
    from activities where id = new.activity_id;

  if v_trip is not null then
    new.coming_along := false;  -- a race of a trip lists only who runs
  end if;
  if new.coming_along then
    new.category := null;  -- whatever the app sent
    new.si_card := null;
    return new;
  end if;

  if exists (select 1 from athletes
              where id = new.athlete_id and membership = 'other') then
    new.category := null;  -- whatever the app sent
    return new;
  end if;

  if cardinality(v_categories) = 0 then
    return new;  -- no category list: any text
  end if;
  if new.category is null then
    raise exception 'Choose a category';
  end if;
  if not exists (select 1 from category_options(new.activity_id, new.athlete_id) o
                  where o.code = new.category) then
    raise exception 'This athlete cannot run in category % in this race', new.category;
  end if;
  return new;
end;
$$;

-- Also checked when someone was, or is now, just coming along.
drop trigger registrations_category_update on public.registrations;
create trigger registrations_category_update before update on public.registrations
  for each row
  when (new.status = 'registered'
        and (old.category is distinct from new.category or old.status <> new.status
             or old.coming_along or new.coming_along))
  execute function public.check_registration_category();

-- ---------------------------------------------------------------------------
-- 2. Registration
-- ---------------------------------------------------------------------------

-- As in 0018_travel_questions.sql, plus p_coming_along.
drop function public.register_athlete(uuid, uuid, text, text, text, jsonb, text, boolean, boolean, boolean, int);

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
  p_coming_along boolean default false)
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
                               accommodation_with_club, drives_car, car_seats, coming_along)
    values (p_activity, p_athlete, p_category, p_si_card, p_notes,
            p_admin_note, auth.uid(), v_travels, v_stays, v_drives,
            case when v_drives then p_car_seats end, v_along)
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
-- 3. Who's coming, and the number of people taking part
-- ---------------------------------------------------------------------------

drop function public.activity_participants(uuid);

create or replace function public.activity_participants(p_activity uuid)
returns table (athlete_id uuid, first_name text, last_name text, category text,
               coming_along boolean, notes text, admin_note text)
language sql stable security definer set search_path = public as $$
  select a.id, a.first_name, a.last_name, r.category, r.coming_along, r.notes,
         case when is_club_admin(activity_club(p_activity)) then r.admin_note end
    from registrations r
    join athletes a on a.id = r.athlete_id
   where r.activity_id = p_activity
     and r.status in ('registered', 'attended')
     and is_club_member(activity_club(p_activity))
   order by r.coming_along, r.category nulls last, a.last_name, a.first_name;
$$;

-- For "12 / 30 registered": without the people just coming along.
create or replace function public.activity_counts(p_club uuid)
returns table (activity_id uuid, registered int)
language sql stable security definer set search_path = public as $$
  select r.activity_id, count(*)::int
    from registrations r
    join activities a on a.id = r.activity_id
   where a.club_id = p_club and r.status = 'registered' and not r.coming_along
     and is_club_member(p_club)
   group by r.activity_id;
$$;

-- ---------------------------------------------------------------------------
-- 4. Grants
-- ---------------------------------------------------------------------------

revoke execute on function public.register_athlete(uuid, uuid, text, text, text, jsonb, text, boolean, boolean, boolean, int, boolean) from public, anon;
revoke execute on function public.activity_participants(uuid) from public, anon;
grant execute on function public.register_athlete(uuid, uuid, text, text, text, jsonb, text, boolean, boolean, boolean, int, boolean) to authenticated;
grant execute on function public.activity_participants(uuid) to authenticated;
