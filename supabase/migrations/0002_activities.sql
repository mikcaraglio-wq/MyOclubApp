-- MyOclubApp – step 2: registration, cancellation and "who's coming".
-- Run once in Supabase: SQL Editor → New query → paste → Run.
-- Requires 0001_init.sql to have been run first.

-- ---------------------------------------------------------------------------
-- Register an athlete for an activity, or update an existing registration.
-- p_answers = {"<question_id>": <value>, ...}
-- Members: only while registration is open. Admins: any time.
-- ---------------------------------------------------------------------------
create or replace function public.register_athlete(
  p_activity uuid,
  p_athlete uuid,
  p_category text default null,
  p_si_card text default null,
  p_notes text default null,
  p_answers jsonb default '{}'::jsonb)
returns uuid
language plpgsql security definer set search_path = public as $$
declare
  v_act       activities;
  v_admin     boolean;
  v_reg       registrations;
  v_taken     int;
  v_amount    numeric(10,2);
  v_key       text;
  v_val       jsonb;
begin
  select * into v_act from activities where id = p_activity for update;
  if not found then raise exception 'Activity not found'; end if;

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

  -- Expected amount: fee for the category if set, otherwise the default.
  v_amount := coalesce((v_act.fee_by_category->>coalesce(p_category, ''))::numeric,
                       v_act.expected_cost);

  if v_reg.id is null then
    insert into registrations (activity_id, athlete_id, category, si_card, notes,
                               expected_amount, created_by)
    values (p_activity, p_athlete, p_category, p_si_card, p_notes, v_amount, auth.uid())
    returning * into v_reg;
  else
    update registrations
       set status = 'registered',
           category = p_category,
           si_card = p_si_card,
           notes = p_notes,
           -- keep an amount the admin changed by hand
           expected_amount = case when v_reg.status = 'registered' then expected_amount
                                  else v_amount end,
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
-- Cancel a registration. Before the free-cancellation deadline the status
-- becomes 'cancelled'; after it, 'cancelled_late' (charged in step 3).
-- Returns the new status.
-- ---------------------------------------------------------------------------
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
-- Who's coming: names and categories of registered athletes, visible to all
-- club members (no other personal data).
-- ---------------------------------------------------------------------------
create or replace function public.activity_participants(p_activity uuid)
returns table (athlete_id uuid, first_name text, last_name text, category text)
language sql stable security definer set search_path = public as $$
  select a.id, a.first_name, a.last_name, r.category
    from registrations r
    join athletes a on a.id = r.athlete_id
   where r.activity_id = p_activity
     and r.status in ('registered', 'attended')
     and is_club_member(activity_club(p_activity))
   order by r.category nulls last, a.last_name, a.first_name;
$$;

-- Number of active registrations per activity (for "12 / 30 places").
create or replace function public.activity_counts(p_club uuid)
returns table (activity_id uuid, registered int)
language sql stable security definer set search_path = public as $$
  select r.activity_id, count(*)::int
    from registrations r
    join activities a on a.id = r.activity_id
   where a.club_id = p_club and r.status = 'registered' and is_club_member(p_club)
   group by r.activity_id;
$$;

revoke execute on function public.register_athlete(uuid, uuid, text, text, text, jsonb) from public, anon;
revoke execute on function public.cancel_registration(uuid) from public, anon;
revoke execute on function public.activity_participants(uuid) from public, anon;
revoke execute on function public.activity_counts(uuid) from public, anon;
grant execute on function public.register_athlete(uuid, uuid, text, text, text, jsonb) to authenticated;
grant execute on function public.cancel_registration(uuid) to authenticated;
grant execute on function public.activity_participants(uuid) to authenticated;
grant execute on function public.activity_counts(uuid) to authenticated;
