-- MyOclubApp – two notes on every registration.
--   · notes        written by whoever registers, shown to every club member
--                  under "Who's coming"
--   · admin_note   for the club's Direttivo only: shown under "Who's coming"
--                  to admins, and to nobody else except the family that wrote it
-- Replaces register_athlete and activity_participants of 0002_activities.sql.
-- Run once in Supabase: SQL Editor → New query → paste → Run.
-- Requires 0005.

alter table public.registrations add column if not exists admin_note text;

-- ---------------------------------------------------------------------------
-- Register an athlete, or update an existing registration (now with p_admin_note).
-- ---------------------------------------------------------------------------
drop function if exists public.register_athlete(uuid, uuid, text, text, text, jsonb);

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
                               admin_note, expected_amount, created_by)
    values (p_activity, p_athlete, p_category, p_si_card, p_notes,
            p_admin_note, v_amount, auth.uid())
    returning * into v_reg;
  else
    update registrations
       set status = 'registered',
           category = p_category,
           si_card = p_si_card,
           notes = p_notes,
           admin_note = p_admin_note,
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
-- Who's coming: names, categories and the public note for every club member;
-- the Direttivo note only for admins (null for everyone else).
-- ---------------------------------------------------------------------------
drop function if exists public.activity_participants(uuid);

create or replace function public.activity_participants(p_activity uuid)
returns table (athlete_id uuid, first_name text, last_name text, category text,
               notes text, admin_note text)
language sql stable security definer set search_path = public as $$
  select a.id, a.first_name, a.last_name, r.category, r.notes,
         case when is_club_admin(activity_club(p_activity)) then r.admin_note end
    from registrations r
    join athletes a on a.id = r.athlete_id
   where r.activity_id = p_activity
     and r.status in ('registered', 'attended')
     and is_club_member(activity_club(p_activity))
   order by r.category nulls last, a.last_name, a.first_name;
$$;

revoke execute on function public.register_athlete(uuid, uuid, text, text, text, jsonb, text) from public, anon;
revoke execute on function public.activity_participants(uuid) from public, anon;
grant execute on function public.register_athlete(uuid, uuid, text, text, text, jsonb, text) to authenticated;
grant execute on function public.activity_participants(uuid) to authenticated;
