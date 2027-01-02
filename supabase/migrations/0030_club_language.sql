-- MyOclubApp – language of the club.
--
-- Each club has a language (English, Italian or German), chosen when it is
-- created and changed by its admins under Manage. The app is shown, and the
-- notifications are written, in this language.
--
-- Clubs that exist already start in English: change it in the app.
--
-- Run once in Supabase: SQL Editor → New query → paste → Run.
-- Requires 0001 to 0029. Run it before using the matching app version.

alter table public.clubs
  add column language text not null default 'en'
    check (language in ('en', 'it', 'de'));

-- ---------------------------------------------------------------------------
-- 1. New clubs: the same as before, with the language
-- ---------------------------------------------------------------------------

drop function public.create_club(text, text);
create function public.create_club(p_name text, p_slug text, p_language text default 'en')
returns uuid language plpgsql security definer set search_path = public as $$
declare v_id uuid;
begin
  if not is_platform_admin() then
    raise exception 'Only the platform owner can create clubs';
  end if;
  insert into clubs (name, slug, language) values (p_name, lower(p_slug), p_language)
  returning id into v_id;
  insert into club_members (club_id, account_id, role) values (v_id, auth.uid(), 'admin');
  return v_id;
end;
$$;
revoke execute on function public.create_club(text, text, text) from public, anon;
grant execute on function public.create_club(text, text, text) to authenticated;

-- ---------------------------------------------------------------------------
-- 2. Notifications in the language of the club
-- ---------------------------------------------------------------------------

-- Picks the text in the language of the club.
create function public.club_text(p_club uuid, p_en text, p_it text, p_de text)
returns text language sql stable security definer set search_path = public as $$
  select case language when 'it' then p_it when 'de' then p_de else p_en end
    from clubs where id = p_club;
$$;
revoke execute on function public.club_text(uuid, text, text, text)
  from public, anon, authenticated;

-- The next three functions are those of 0022_notifications.sql: only the
-- texts have changed.

-- Announces every activity and trip whose registration is open and that was
-- not announced yet. Races of a trip are announced with the trip, and a trip
-- once it has a race (its closing date depends on it).
create or replace function public.announce_registrations()
returns void language plpgsql security definer set search_path = public as $$
begin
  with opened as (
    update activities set reg_announced_at = now()
     where reg_announced_at is null and trip_id is null and status = 'open'
       and starts_at > now()
       and (reg_opens is null or reg_opens <= now())
       and (reg_closes is null or reg_closes > now())
    returning id, club_id, title, location, starts_at, reg_closes
  )
  insert into notifications (account_id, club_id, type, title, body, data)
  select m.account_id, o.club_id, 'registration_open', club_text(o.club_id, 'Registration open: ', 'Iscrizioni aperte: ', 'Anmeldung offen: ') || o.title,
         concat_ws(' · ', club_text(o.club_id, 'Register until ', 'Iscriviti entro il ', 'Anmelden bis ') || fmt_day_time(o.reg_closes),
                   club_text(o.club_id, 'Date: ', 'Data: ', 'Datum: ') || fmt_day(o.starts_at), nullif(o.location, '')),
         jsonb_build_object('activity_id', o.id)
    from opened o
    join club_members m on m.club_id = o.club_id
    join accounts a on a.id = m.account_id and a.notify_activities;

  with opened as (
    update trips set reg_announced_at = now()
     where reg_announced_at is null and status = 'open'
       and (reg_opens is null or reg_opens <= now())
       and trip_closes(id) > now()
       and exists (select 1 from activities r where r.trip_id = trips.id)
    returning id, club_id, title, location
  )
  insert into notifications (account_id, club_id, type, title, body, data)
  select m.account_id, o.club_id, 'registration_open', club_text(o.club_id, 'Registration open: ', 'Iscrizioni aperte: ', 'Anmeldung offen: ') || o.title,
         concat_ws(' · ', club_text(o.club_id, 'Register until ', 'Iscriviti entro il ', 'Anmelden bis ') || fmt_day_time(trip_closes(o.id)),
                   club_text(o.club_id, 'Date: ', 'Data: ', 'Datum: ') || (select fmt_day(min(r.starts_at)) from activities r
                                 where r.trip_id = o.id),
                   nullif(o.location, '')),
         jsonb_build_object('trip_id', o.id)
    from opened o
    join club_members m on m.club_id = o.club_id
    join accounts a on a.id = m.account_id and a.notify_activities;

  -- A race taken out of its trip later is not announced again.
  update activities r set reg_announced_at = now()
    from trips t
   where t.id = r.trip_id and t.reg_announced_at is not null and r.reg_announced_at is null;
end;
$$;

-- Closing a budget: one message per login with the total of its people.
create or replace function public.notify_budget_closed()
returns trigger language plpgsql security definer set search_path = public as $$
begin
  if new.status <> 'final' or old.status = 'final' then return null; end if;
  insert into notifications (account_id, club_id, type, title, body, data)
  select x.account_id, new.club_id, 'amount_due', x.title,
         case when x.total > 0 then club_text(new.club_id, 'To pay: ', 'Da pagare: ', 'Zu zahlen: ') || fmt_euro(x.total)
              else club_text(new.club_id, 'Added to your credit: ', 'Aggiunto al tuo credito: ', 'Deinem Guthaben hinzugefügt: ') || fmt_euro(x.total) end,
         '{"tab": "family"}'
    from (select m.account_id, min(l.description) as title, sum(l.amount) as total
            from ledger_entries l join money_accounts() m on m.athlete_id = l.athlete_id
           where l.budget_id = new.id and l.kind in ('fee', 'credit') and l.status = 'approved'
           group by m.account_id) x
   where x.total <> 0;
  return null;
end;
$$;

create or replace function public.send_due_notifications()
returns void language plpgsql security definer set search_path = public as $$
declare
  v_now    timestamp := now() at time zone 'Europe/Rome';
  v_today  date := v_now::date;
begin
  if extract(hour from v_now) not between 8 and 20 then
    return;  -- nobody wants these at night
  end if;

  perform announce_registrations();

  -- Registration closes tomorrow: logins whose people have not answered. Not
  -- on the day registration was opened, and not when the activity is full.
  insert into notifications (account_id, club_id, type, title, body, data, dedupe_key)
  select distinct aa.account_id, x.club_id, 'registration_closing',
         club_text(x.club_id, 'Registration closes tomorrow: ', 'Le iscrizioni chiudono domani: ', 'Anmeldeschluss morgen: ') || x.title,
         club_text(x.club_id, 'Register until ', 'Iscriviti entro il ', 'Anmelden bis ') || fmt_day_time(x.closes) || '.',
         case when x.is_trip then jsonb_build_object('trip_id', x.id)
              else jsonb_build_object('activity_id', x.id) end,
         'closing:' || x.id || ':' || fmt_day(x.closes)
    from (select id, club_id, title, reg_closes as closes, reg_announced_at, false as is_trip
            from activities v
           where trip_id is null and status = 'open' and remind_registration
             and (capacity is null or capacity >
                  (select count(*) from registrations r
                    where r.activity_id = v.id and r.status = 'registered' and not r.coming_along))
          union all
          select id, club_id, title, trip_closes(id), reg_announced_at, true
            from trips
           where status = 'open' and remind_registration) x
    join athletes p on p.club_id = x.club_id and p.participates
    join athlete_access aa on aa.athlete_id = p.id and aa.can_edit
    join accounts a on a.id = aa.account_id and a.notify_activities
   where (x.closes at time zone 'Europe/Rome')::date = v_today + 1
     and (x.reg_announced_at at time zone 'Europe/Rome')::date < v_today
     and not exists (select 1 from athlete_access mine
                       join registrations r on r.athlete_id = mine.athlete_id
                      where mine.account_id = aa.account_id and r.activity_id = x.id)
     and not exists (select 1 from athlete_access mine
                       join trip_participants t on t.athlete_id = mine.athlete_id
                      where mine.account_id = aa.account_id and t.trip_id = x.id)
  on conflict do nothing;

  -- The inbox keeps six months.
  delete from notifications where created_at < now() - interval '6 months';
end;
$$;
