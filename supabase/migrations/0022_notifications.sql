-- MyOclubApp – notifications and reminders.
--
-- Every notification is a row in "notifications": the inbox behind the bell in
-- the app. New rows are also sent as push notifications to the devices where
-- the person enabled them (Edge Function "send-push").
--
-- There are three messages:
--   · registration opens for an activity or trip, with its last day
--                                            → everyone in the club *
--   · registration closes tomorrow           → families with no answer yet *
--   · a budget is closed                     → who owes, or gets, money
-- * each person can switch these off (accounts.notify_activities).
--
-- About money, a child with a login is not notified when a parent has one.
--
-- Run once in Supabase: SQL Editor → New query → paste → Run.
-- Requires 0001 to 0021. Run it before using the matching app version. Push
-- needs the setup in README.md ("Push notifications"); without it, the inbox
-- in the app works all the same.

create extension if not exists pg_cron with schema pg_catalog;
create extension if not exists pg_net with schema extensions;

-- ---------------------------------------------------------------------------
-- 1. Settings and tables
-- ---------------------------------------------------------------------------

-- Registration opening and closing, for this person.
alter table public.accounts
  add column notify_activities boolean not null default true;
grant update (notify_activities) on public.accounts to authenticated;

-- Remind families that have not answered before registration closes.
alter table public.activities
  add column remind_registration boolean not null default true;
alter table public.trips
  add column remind_registration boolean not null default true;

-- When the club was told that registration is open; null = not yet. What is
-- already open now counts as announced.
alter table public.activities add column reg_announced_at timestamptz;
alter table public.trips      add column reg_announced_at timestamptz;
update public.activities set reg_announced_at = coalesce(reg_opens, created_at)
 where status <> 'draft' and (reg_opens is null or reg_opens <= now());
update public.trips set reg_announced_at = coalesce(reg_opens, created_at)
 where status <> 'draft' and (reg_opens is null or reg_opens <= now());

-- dedupe_key: the same reminder is never written twice for a person.
-- pushed_at: when it was handed over to be sent to the devices.
alter table public.notifications
  add column dedupe_key text,
  add column pushed_at  timestamptz,
  add constraint notifications_once unique (account_id, dedupe_key);
create index on public.notifications (created_at) where pushed_at is null;

-- People can only mark their own notifications as read, not rewrite them.
revoke insert, update, delete on public.notifications from anon, authenticated;
grant select, update (read_at) on public.notifications to authenticated;

-- One row per device: "token" is the address given by the browser, the other
-- two are the keys to encrypt what is sent to it. Written by save_push_token.
delete from public.push_tokens;
alter table public.push_tokens
  add column p256dh text not null,
  add column auth   text not null;
create index on public.push_tokens (account_id);
drop policy push_tokens_own on public.push_tokens;
create policy push_tokens_select on public.push_tokens for select using (account_id = auth.uid());
create policy push_tokens_delete on public.push_tokens for delete using (account_id = auth.uid());
revoke insert, update on public.push_tokens from anon, authenticated;
grant select, delete on public.push_tokens to authenticated;

-- ---------------------------------------------------------------------------
-- 2. Devices
-- ---------------------------------------------------------------------------

-- Links this device to the person signed in (also when someone else used it
-- before). Only the push services of the browsers are accepted as address.
create or replace function public.save_push_token(p_token text, p_p256dh text, p_auth text)
returns void language plpgsql security definer set search_path = public as $$
begin
  if auth.uid() is null then
    raise exception 'Sign in first';
  end if;
  if p_token !~ '^https://([a-z0-9-]+\.)*(googleapis\.com|push\.apple\.com|push\.services\.mozilla\.com|notify\.windows\.com)/' then
    raise exception 'This browser is not supported for notifications';
  end if;
  insert into push_tokens (token, account_id, p256dh, auth)
  values (p_token, auth.uid(), p_p256dh, p_auth)
  on conflict (token) do update
     set account_id = excluded.account_id, p256dh = excluded.p256dh, auth = excluded.auth;
end;
$$;

-- ---------------------------------------------------------------------------
-- 3. Sending: called only by the Edge Function
-- ---------------------------------------------------------------------------

-- Hands over the notifications not sent yet, one row per device. Each is
-- handed over once; after a day it is too late to send it.
create or replace function public.claim_push_notifications()
returns table (title text, body text, token text, p256dh text, auth text)
language sql security definer set search_path = public as $$
  with claimed as (
    update notifications n set pushed_at = now()
     where n.id in (select x.id from notifications x
                     where x.pushed_at is null and x.created_at > now() - interval '1 day'
                       for update skip locked)
    returning n.account_id, n.title, n.body
  )
  select c.title, c.body, t.token, t.p256dh, t.auth
    from claimed c join push_tokens t on t.account_id = c.account_id;
$$;

-- Forgets devices that no longer accept notifications.
create or replace function public.drop_push_tokens(p_tokens text[])
returns void language sql security definer set search_path = public as $$
  delete from push_tokens where token = any (p_tokens);
$$;

-- Wakes up the Edge Function. Its address and password are in the Supabase
-- Vault (see README.md). A problem here never stops what the user was doing.
create or replace function public.wake_push()
returns trigger language plpgsql security definer set search_path = public as $$
declare
  v_url     text;
  v_secret  text;
begin
  select decrypted_secret into v_url from vault.decrypted_secrets where name = 'push_function_url';
  select decrypted_secret into v_secret from vault.decrypted_secrets where name = 'push_secret';
  if v_url is not null and v_secret is not null then
    perform net.http_post(
      url := v_url,
      headers := jsonb_build_object('Content-Type', 'application/json', 'x-push-secret', v_secret),
      timeout_milliseconds := 20000);
  end if;
  return null;
exception when others then
  raise warning 'Push notifications not sent: %', sqlerrm;
  return null;
end;
$$;
-- Once per statement: 60 notifications written together are one call.
create trigger notifications_wake_push after insert on public.notifications
  for each statement execute function public.wake_push();

-- ---------------------------------------------------------------------------
-- 4. Helpers
-- ---------------------------------------------------------------------------

create or replace function public.fmt_day(p timestamptz)
returns text language sql stable as $$
  select to_char(p at time zone 'Europe/Rome', 'DD/MM/YYYY');
$$;
create or replace function public.fmt_day_time(p timestamptz)
returns text language sql stable as $$
  select to_char(p at time zone 'Europe/Rome', 'DD/MM/YYYY HH24:MI');
$$;
create or replace function public.fmt_euro(p numeric)
returns text language sql immutable as $$
  select '€ ' || to_char(abs(p), 'FM999990.00');
$$;

-- Who is told about a person's money: every login that manages them, but not
-- a child's own login when a parent has one.
create or replace function public.money_accounts()
returns table (account_id uuid, athlete_id uuid, club_id uuid)
language sql stable security definer set search_path = public as $$
  select aa.account_id, a.id, a.club_id
    from athlete_access aa join athletes a on a.id = aa.athlete_id
   where not (a.family_role = 'child' and aa.relation = 'self'
              and exists (select 1 from athlete_access g
                           where g.athlete_id = a.id and g.relation = 'guardian'));
$$;

-- ---------------------------------------------------------------------------
-- 5. Registration opens
-- ---------------------------------------------------------------------------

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
  select m.account_id, o.club_id, 'registration_open', 'Registration open: ' || o.title,
         concat_ws(' · ', 'Register until ' || fmt_day_time(o.reg_closes),
                   'Date: ' || fmt_day(o.starts_at), nullif(o.location, '')),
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
  select m.account_id, o.club_id, 'registration_open', 'Registration open: ' || o.title,
         concat_ws(' · ', 'Register until ' || fmt_day_time(trip_closes(o.id)),
                   'Date: ' || (select fmt_day(min(r.starts_at)) from activities r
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

-- At once when an admin saves an activity or trip that is open. When the
-- opening date is later, the hourly job below announces it.
create or replace function public.announce_registrations_now()
returns trigger language plpgsql security definer set search_path = public as $$
begin
  perform announce_registrations();
  return null;
end;
$$;
create trigger activities_announce
  after insert or update of status, trip_id, starts_at, reg_opens, reg_closes on public.activities
  for each statement execute function public.announce_registrations_now();
create trigger trips_announce
  after insert or update of status, reg_opens, reg_closes on public.trips
  for each statement execute function public.announce_registrations_now();

-- ---------------------------------------------------------------------------
-- 6. A budget is closed
-- ---------------------------------------------------------------------------

-- Closing a budget: one message per login with the total of its people.
create or replace function public.notify_budget_closed()
returns trigger language plpgsql security definer set search_path = public as $$
begin
  if new.status <> 'final' or old.status = 'final' then return null; end if;
  insert into notifications (account_id, club_id, type, title, body, data)
  select x.account_id, new.club_id, 'amount_due', x.title,
         case when x.total > 0 then 'To pay: ' || fmt_euro(x.total)
              else 'Added to your credit: ' || fmt_euro(x.total) end,
         '{"tab": "family"}'
    from (select m.account_id, min(l.description) as title, sum(l.amount) as total
            from ledger_entries l join money_accounts() m on m.athlete_id = l.athlete_id
           where l.budget_id = new.id and l.kind in ('fee', 'credit') and l.status = 'approved'
           group by m.account_id) x
   where x.total <> 0;
  return null;
end;
$$;
create trigger budgets_notify_closed after update of status on public.budgets
  for each row execute function public.notify_budget_closed();

-- ---------------------------------------------------------------------------
-- 7. Every hour, from 8:00 to 20:59 in Italy
-- ---------------------------------------------------------------------------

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
         'Registration closes tomorrow: ' || x.title,
         'Register until ' || fmt_day_time(x.closes) || '.',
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

select cron.schedule('myoclub-notifications', '0 * * * *',
                     'select public.send_due_notifications()');

-- ---------------------------------------------------------------------------
-- 8. Who may call what
-- ---------------------------------------------------------------------------

revoke execute on function
  public.claim_push_notifications(), public.drop_push_tokens(text[]), public.wake_push(),
  public.fmt_day(timestamptz), public.fmt_day_time(timestamptz), public.fmt_euro(numeric),
  public.money_accounts(), public.announce_registrations(),
  public.announce_registrations_now(), public.notify_budget_closed(),
  public.send_due_notifications()
  from public, anon, authenticated;
grant execute on function public.claim_push_notifications(), public.drop_push_tokens(text[])
  to service_role;

revoke execute on function public.save_push_token(text, text, text) from public, anon;
grant execute on function public.save_push_token(text, text, text) to authenticated;
