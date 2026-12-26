-- MyOclubApp – events: just "Taking part?" yes or no.
--
-- An event is a social occasion: there is no category and no SI card, and
-- everyone who comes takes part. "Yes" is a registration; "No" is saved as a
-- cancelled registration, also for someone who never registered, so that the
-- club can tell it from no answer.
--
-- Run once in Supabase: SQL Editor → New query → paste → Run.
-- Requires 0001 to 0020. Run it before using the matching app version.

-- As in 0019_coming_along.sql, plus the check for events.
create or replace function public.check_registration_category()
returns trigger language plpgsql security definer set search_path = public as $$
declare
  v_categories text[];
  v_trip       uuid;
  v_type       text;
begin
  select categories, trip_id, type into v_categories, v_trip, v_type
    from activities where id = new.activity_id;

  if v_type = 'event' then
    new.coming_along := false;  -- whatever the app sent
    new.category := null;
    new.si_card := null;
    return new;
  end if;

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

-- Registrations already made for events: no category, everyone takes part.
update public.registrations r
   set category = null, coming_along = false
  from public.activities a
 where a.id = r.activity_id and a.type = 'event'
   and (r.category is not null or r.coming_along);

-- ---------------------------------------------------------------------------
-- "No"
-- ---------------------------------------------------------------------------

create or replace function public.decline_event(p_activity uuid, p_athlete uuid)
returns void language plpgsql security definer set search_path = public as $$
declare
  v_act  activities;
  v_reg  registrations;
begin
  select * into v_act from activities where id = p_activity for update;
  if not found or v_act.type <> 'event' or v_act.trip_id is not null then
    raise exception 'Event not found';
  end if;
  if not (can_edit_athlete(p_athlete) or is_club_admin(v_act.club_id)) then
    raise exception 'You cannot answer for this person';
  end if;
  if athlete_club(p_athlete) is distinct from v_act.club_id then
    raise exception 'This person belongs to another club';
  end if;

  select * into v_reg from registrations
   where activity_id = p_activity and athlete_id = p_athlete;
  if v_reg.status = 'registered' then
    -- From yes to no: a cancellation, with its deadline.
    perform cancel_registration(v_reg.id);
    return;
  end if;
  if v_reg.status in ('attended', 'no_show') then
    raise exception 'The event is already over';
  end if;
  if v_reg.id is not null then
    return;  -- already no
  end if;

  if not is_club_admin(v_act.club_id)
     and (v_act.status <> 'open' or now() < v_act.reg_opens or now() > v_act.reg_closes) then
    raise exception 'Registration is not open for this event';
  end if;
  insert into registrations (activity_id, athlete_id, status, created_by,
                             cancelled_by, cancelled_at)
  values (p_activity, p_athlete, 'cancelled', auth.uid(), auth.uid(), now());
end;
$$;

revoke execute on function public.decline_event(uuid, uuid) from public, anon;
grant execute on function public.decline_event(uuid, uuid) to authenticated;
