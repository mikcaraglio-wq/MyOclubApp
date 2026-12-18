-- MyOclubApp – initial database schema
-- Run this once in Supabase: Dashboard → SQL Editor → New query → paste → Run.
-- It creates every table, the security rules (row-level security) and the
-- server functions used by the app. Safe to read; no real data inside.

-- ---------------------------------------------------------------------------
-- 0. Helpers
-- ---------------------------------------------------------------------------

create or replace function public.random_code(len int default 8)
returns text
language sql
volatile
as $$
  -- Codes avoid easily confused characters (0/O, 1/I/L).
  select string_agg(substr('ABCDEFGHJKMNPQRSTUVWXYZ23456789',
                           1 + floor(random() * 31)::int, 1), '')
  from generate_series(1, len);
$$;

create or replace function public.set_updated_at()
returns trigger
language plpgsql
as $$
begin
  new.updated_at := now();
  return new;
end;
$$;

-- ---------------------------------------------------------------------------
-- 1. Tables
-- ---------------------------------------------------------------------------

create table public.accounts (
  id            uuid primary key references auth.users(id) on delete cascade,
  display_name  text not null default '',
  email         text,
  locale        text not null default 'it',
  created_at    timestamptz not null default now(),
  updated_at    timestamptz not null default now()
);

create table public.platform_admins (
  account_id uuid primary key references public.accounts(id) on delete cascade
);

create table public.clubs (
  id             uuid primary key default gen_random_uuid(),
  name           text not null,
  slug           text not null unique check (slug ~ '^[a-z0-9-]{3,40}$'),
  logo_url       text,
  satispay_link  text,
  settings       jsonb not null default '{}'::jsonb,  -- categories, default rules, extra fields
  created_at     timestamptz not null default now(),
  updated_at     timestamptz not null default now()
);

create table public.club_members (
  club_id     uuid not null references public.clubs(id) on delete cascade,
  account_id  uuid not null references public.accounts(id) on delete cascade,
  role        text not null default 'member' check (role in ('admin', 'member')),
  joined_at   timestamptz not null default now(),
  primary key (club_id, account_id)
);

create table public.athletes (
  id                   uuid primary key default gen_random_uuid(),
  club_id              uuid not null references public.clubs(id) on delete cascade,
  first_name           text not null,
  last_name            text not null,
  birth_year           int check (birth_year between 1900 and 2100),
  federation_number    text,
  si_card              text,
  medical_cert_expiry  date,
  category             text,
  extra                jsonb not null default '{}'::jsonb,
  created_by           uuid references public.accounts(id) on delete set null,
  created_at           timestamptz not null default now(),
  updated_at           timestamptz not null default now()
);
create index on public.athletes (club_id);

create table public.athlete_access (
  athlete_id  uuid not null references public.athletes(id) on delete cascade,
  account_id  uuid not null references public.accounts(id) on delete cascade,
  relation    text not null check (relation in ('self', 'guardian')),
  can_edit    boolean not null default true,
  created_at  timestamptz not null default now(),
  primary key (athlete_id, account_id)
);
create index on public.athlete_access (account_id);

create table public.invites (
  id          uuid primary key default gen_random_uuid(),
  club_id     uuid not null references public.clubs(id) on delete cascade,
  code        text not null unique default public.random_code(8),
  kind        text not null check (kind in ('club', 'athlete_link')),
  role        text not null default 'member' check (role in ('admin', 'member')),
  athlete_id  uuid references public.athletes(id) on delete cascade,
  relation    text check (relation in ('self', 'guardian')),
  max_uses    int,              -- null = unlimited
  uses        int not null default 0,
  expires_at  timestamptz not null default now() + interval '14 days',
  revoked     boolean not null default false,
  created_by  uuid references public.accounts(id) on delete set null,
  created_at  timestamptz not null default now(),
  check (kind = 'club' or athlete_id is not null)
);

create table public.activities (
  id                   uuid primary key default gen_random_uuid(),
  club_id              uuid not null references public.clubs(id) on delete cascade,
  title                text not null,
  type                 text not null default 'competition'
                         check (type in ('competition', 'training', 'camp', 'event', 'other')),
  description          text,
  location             text,
  starts_at            timestamptz not null,
  ends_at              timestamptz,
  reg_opens            timestamptz,
  reg_closes           timestamptz,
  cancel_deadline      timestamptz,
  capacity             int check (capacity > 0),
  payment_mode         text not null default 'after' check (payment_mode in ('none', 'after', 'advance')),
  expected_cost        numeric(10,2),                     -- default amount per athlete
  fee_by_category      jsonb not null default '{}'::jsonb, -- {"M21": 12.00, "W14": 6.00}
  late_fee             numeric(10,2),                     -- charged on late cancellation / no-show
  payment_due          timestamptz,
  reminder_start       timestamptz,
  reminder_every_days  int not null default 7 check (reminder_every_days > 0),
  status               text not null default 'draft'
                         check (status in ('draft', 'open', 'closed', 'completed', 'archived')),
  created_by           uuid references public.accounts(id) on delete set null,
  created_at           timestamptz not null default now(),
  updated_at           timestamptz not null default now()
);
create index on public.activities (club_id, starts_at);

create table public.polls (
  id           uuid primary key default gen_random_uuid(),
  club_id      uuid not null references public.clubs(id) on delete cascade,
  title        text not null,
  description  text,
  closes_at    timestamptz,
  status       text not null default 'draft' check (status in ('draft', 'open', 'closed')),
  created_by   uuid references public.accounts(id) on delete set null,
  created_at   timestamptz not null default now()
);

create table public.questions (
  id             uuid primary key default gen_random_uuid(),
  activity_id    uuid references public.activities(id) on delete cascade,
  poll_id        uuid references public.polls(id) on delete cascade,
  position       int not null default 0,
  type           text not null check (type in ('yes_no', 'single', 'multi', 'text', 'number')),
  label          text not null,
  options        jsonb not null default '[]'::jsonb,  -- ["A", "B", "C"] for single/multi
  required       boolean not null default false,
  is_poll        boolean not null default false,       -- tallied in the report summary
  default_value  jsonb,                                -- pre-filled answer
  show_if        jsonb,                                -- {"question_id": "...", "equals": true}
  created_at     timestamptz not null default now(),
  check ((activity_id is null) <> (poll_id is null))
);

create table public.registrations (
  id               uuid primary key default gen_random_uuid(),
  activity_id      uuid not null references public.activities(id) on delete cascade,
  athlete_id       uuid not null references public.athletes(id) on delete cascade,
  status           text not null default 'registered'
                     check (status in ('registered', 'cancelled', 'cancelled_late', 'attended', 'no_show')),
  category         text,
  si_card          text,
  notes            text,
  expected_amount  numeric(10,2),
  created_by       uuid references public.accounts(id) on delete set null,
  cancelled_by     uuid references public.accounts(id) on delete set null,
  cancelled_at     timestamptz,
  created_at       timestamptz not null default now(),
  updated_at       timestamptz not null default now(),
  unique (activity_id, athlete_id)
);

create table public.poll_responses (
  id          uuid primary key default gen_random_uuid(),
  poll_id     uuid not null references public.polls(id) on delete cascade,
  athlete_id  uuid not null references public.athletes(id) on delete cascade,
  created_by  uuid references public.accounts(id) on delete set null,
  created_at  timestamptz not null default now(),
  unique (poll_id, athlete_id)
);

create table public.answers (
  id                uuid primary key default gen_random_uuid(),
  registration_id   uuid references public.registrations(id) on delete cascade,
  poll_response_id  uuid references public.poll_responses(id) on delete cascade,
  question_id       uuid not null references public.questions(id) on delete cascade,
  value             jsonb,
  updated_at        timestamptz not null default now(),
  check ((registration_id is null) <> (poll_response_id is null)),
  unique (registration_id, question_id),
  unique (poll_response_id, question_id)
);

-- Club balance. amount > 0 = debit (athlete owes the club),
-- amount < 0 = credit (club owes the athlete / payment received).
create table public.ledger_entries (
  id               uuid primary key default gen_random_uuid(),
  club_id          uuid not null references public.clubs(id) on delete cascade,
  athlete_id       uuid not null references public.athletes(id) on delete cascade,
  activity_id      uuid references public.activities(id) on delete set null,
  registration_id  uuid references public.registrations(id) on delete set null,
  kind             text not null check (kind in ('fee', 'late_fee', 'waiver', 'discount', 'payment',
                                                 'refund', 'credit', 'travel_expense', 'adjustment')),
  amount           numeric(10,2) not null check (amount <> 0),
  description      text,
  details          jsonb not null default '{}'::jsonb,  -- {"km": 120, "tolls": 8.4, "reference": "..."}
  status           text not null default 'approved' check (status in ('pending', 'approved', 'rejected')),
  payment_group    uuid,   -- one family payment split over several athletes
  created_by       uuid references public.accounts(id) on delete set null,
  approved_by      uuid references public.accounts(id) on delete set null,
  approved_at      timestamptz,
  created_at       timestamptz not null default now()
);
create index on public.ledger_entries (athlete_id);
create index on public.ledger_entries (club_id, status);

create table public.notifications (
  id          uuid primary key default gen_random_uuid(),
  account_id  uuid not null references public.accounts(id) on delete cascade,
  club_id     uuid references public.clubs(id) on delete cascade,
  type        text not null,
  title       text not null,
  body        text,
  data        jsonb not null default '{}'::jsonb,
  read_at     timestamptz,
  created_at  timestamptz not null default now()
);
create index on public.notifications (account_id, created_at desc);

create table public.push_tokens (
  token       text primary key,
  account_id  uuid not null references public.accounts(id) on delete cascade,
  platform    text not null default 'web',
  created_at  timestamptz not null default now()
);

create table public.audit_log (
  id          bigint generated always as identity primary key,
  club_id     uuid,
  table_name  text not null,
  row_id      uuid,
  action      text not null,
  actor       uuid,
  old_data    jsonb,
  new_data    jsonb,
  at          timestamptz not null default now()
);
create index on public.audit_log (club_id, at desc);

-- updated_at triggers
create trigger accounts_updated before update on public.accounts
  for each row execute function public.set_updated_at();
create trigger clubs_updated before update on public.clubs
  for each row execute function public.set_updated_at();
create trigger athletes_updated before update on public.athletes
  for each row execute function public.set_updated_at();
create trigger activities_updated before update on public.activities
  for each row execute function public.set_updated_at();
create trigger registrations_updated before update on public.registrations
  for each row execute function public.set_updated_at();

-- ---------------------------------------------------------------------------
-- 2. Permission helpers (security definer = they can read the tables
--    regardless of row-level security, so the rules below stay simple)
-- ---------------------------------------------------------------------------

create or replace function public.is_platform_admin()
returns boolean language sql stable security definer set search_path = public as $$
  select exists (select 1 from platform_admins where account_id = auth.uid());
$$;

create or replace function public.is_club_member(p_club uuid)
returns boolean language sql stable security definer set search_path = public as $$
  select exists (select 1 from club_members where club_id = p_club and account_id = auth.uid());
$$;

create or replace function public.is_club_admin(p_club uuid)
returns boolean language sql stable security definer set search_path = public as $$
  select exists (select 1 from club_members
                 where club_id = p_club and account_id = auth.uid() and role = 'admin');
$$;

create or replace function public.can_access_athlete(p_athlete uuid)
returns boolean language sql stable security definer set search_path = public as $$
  select exists (select 1 from athlete_access where athlete_id = p_athlete and account_id = auth.uid());
$$;

create or replace function public.can_edit_athlete(p_athlete uuid)
returns boolean language sql stable security definer set search_path = public as $$
  select exists (select 1 from athlete_access
                 where athlete_id = p_athlete and account_id = auth.uid() and can_edit);
$$;

create or replace function public.athlete_club(p_athlete uuid)
returns uuid language sql stable security definer set search_path = public as $$
  select club_id from athletes where id = p_athlete;
$$;

create or replace function public.activity_club(p_activity uuid)
returns uuid language sql stable security definer set search_path = public as $$
  select club_id from activities where id = p_activity;
$$;

create or replace function public.poll_club(p_poll uuid)
returns uuid language sql stable security definer set search_path = public as $$
  select club_id from polls where id = p_poll;
$$;

-- ---------------------------------------------------------------------------
-- 3. Row-level security
-- ---------------------------------------------------------------------------

alter table public.accounts         enable row level security;
alter table public.platform_admins  enable row level security;
alter table public.clubs            enable row level security;
alter table public.club_members     enable row level security;
alter table public.athletes         enable row level security;
alter table public.athlete_access   enable row level security;
alter table public.invites          enable row level security;
alter table public.activities       enable row level security;
alter table public.polls            enable row level security;
alter table public.questions        enable row level security;
alter table public.registrations    enable row level security;
alter table public.poll_responses   enable row level security;
alter table public.answers          enable row level security;
alter table public.ledger_entries   enable row level security;
alter table public.notifications    enable row level security;
alter table public.push_tokens      enable row level security;
alter table public.audit_log        enable row level security;

-- accounts: you see yourself; club admins see the accounts in their clubs.
-- Ordinary members never see other members' email addresses.
create policy accounts_select on public.accounts for select using (
  id = auth.uid()
  or exists (select 1 from club_members other
             where other.account_id = accounts.id and is_club_admin(other.club_id))
);
create policy accounts_update on public.accounts for update using (id = auth.uid());

create policy platform_admins_select on public.platform_admins for select using (account_id = auth.uid());

-- clubs
create policy clubs_select on public.clubs for select using (is_club_member(id) or is_platform_admin());
create policy clubs_update on public.clubs for update using (is_club_admin(id));

-- club_members: members see the member list of their clubs; admins manage it
create policy club_members_select on public.club_members for select using (is_club_member(club_id));
create policy club_members_update on public.club_members for update using (is_club_admin(club_id));
create policy club_members_delete on public.club_members for delete
  using (is_club_admin(club_id) or account_id = auth.uid());

-- athletes: full profile for linked accounts and admins
create policy athletes_select on public.athletes for select
  using (can_access_athlete(id) or is_club_admin(club_id));
create policy athletes_update on public.athletes for update
  using (can_edit_athlete(id) or is_club_admin(club_id));
create policy athletes_delete on public.athletes for delete using (is_club_admin(club_id));
-- inserts go through create_athlete() so the access row is created together

create policy athlete_access_select on public.athlete_access for select
  using (account_id = auth.uid() or can_access_athlete(athlete_id)
         or is_club_admin(athlete_club(athlete_id)));
create policy athlete_access_delete on public.athlete_access for delete
  using (can_edit_athlete(athlete_id) or is_club_admin(athlete_club(athlete_id)));

-- invites: admins see club invites; editors see link codes for their athletes
create policy invites_select on public.invites for select
  using (is_club_admin(club_id) or (kind = 'athlete_link' and can_edit_athlete(athlete_id)));
create policy invites_update on public.invites for update
  using (is_club_admin(club_id) or (kind = 'athlete_link' and can_edit_athlete(athlete_id)));

-- activities & polls
create policy activities_select on public.activities for select
  using (is_club_admin(club_id) or (is_club_member(club_id) and status <> 'draft'));
create policy activities_write on public.activities for all
  using (is_club_admin(club_id)) with check (is_club_admin(club_id));

create policy polls_select on public.polls for select
  using (is_club_admin(club_id) or (is_club_member(club_id) and status <> 'draft'));
create policy polls_write on public.polls for all
  using (is_club_admin(club_id)) with check (is_club_admin(club_id));

create policy questions_select on public.questions for select using (
  is_club_member(coalesce(activity_club(activity_id), poll_club(poll_id)))
);
create policy questions_write on public.questions for all
  using (is_club_admin(coalesce(activity_club(activity_id), poll_club(poll_id))))
  with check (is_club_admin(coalesce(activity_club(activity_id), poll_club(poll_id))));

-- registrations: linked accounts and admins. Members register through
-- register_athlete() (step 2), which checks deadlines; admins can edit directly.
create policy registrations_select on public.registrations for select
  using (can_access_athlete(athlete_id) or is_club_admin(activity_club(activity_id)));
create policy registrations_admin on public.registrations for all
  using (is_club_admin(activity_club(activity_id)))
  with check (is_club_admin(activity_club(activity_id)));

create policy poll_responses_select on public.poll_responses for select
  using (can_access_athlete(athlete_id) or is_club_admin(poll_club(poll_id)));
create policy poll_responses_insert on public.poll_responses for insert
  with check (can_edit_athlete(athlete_id) and is_club_member(poll_club(poll_id)));
create policy poll_responses_delete on public.poll_responses for delete
  using (can_edit_athlete(athlete_id));

create policy answers_select on public.answers for select using (
  exists (select 1 from registrations r where r.id = answers.registration_id)
  or exists (select 1 from poll_responses p where p.id = answers.poll_response_id)
);
create policy answers_write on public.answers for all using (
  exists (select 1 from registrations r where r.id = answers.registration_id
          and (can_edit_athlete(r.athlete_id) or is_club_admin(activity_club(r.activity_id))))
  or exists (select 1 from poll_responses p where p.id = answers.poll_response_id
             and can_edit_athlete(p.athlete_id))
) with check (
  exists (select 1 from registrations r where r.id = answers.registration_id
          and (can_edit_athlete(r.athlete_id) or is_club_admin(activity_club(r.activity_id))))
  or exists (select 1 from poll_responses p where p.id = answers.poll_response_id
             and can_edit_athlete(p.athlete_id))
);

-- ledger: families read their own; members may only add PENDING payments or
-- travel expenses; admins do everything else.
create policy ledger_select on public.ledger_entries for select
  using (can_access_athlete(athlete_id) or is_club_admin(club_id));
create policy ledger_member_insert on public.ledger_entries for insert with check (
  can_edit_athlete(athlete_id)
  and club_id = athlete_club(athlete_id)
  and status = 'pending'
  and approved_by is null
  and ((kind = 'payment' and amount < 0) or (kind = 'travel_expense' and amount < 0))
);
create policy ledger_admin on public.ledger_entries for all
  using (is_club_admin(club_id)) with check (is_club_admin(club_id));

create policy notifications_own on public.notifications for select using (account_id = auth.uid());
create policy notifications_mark_read on public.notifications for update using (account_id = auth.uid());

create policy push_tokens_own on public.push_tokens for all
  using (account_id = auth.uid()) with check (account_id = auth.uid());

create policy audit_admin on public.audit_log for select using (is_club_admin(club_id));

-- ---------------------------------------------------------------------------
-- 4. Automatic account row on sign-up
-- ---------------------------------------------------------------------------

create or replace function public.handle_new_user()
returns trigger language plpgsql security definer set search_path = public as $$
begin
  insert into accounts (id, email, display_name)
  values (new.id, new.email, coalesce(new.raw_user_meta_data->>'display_name', ''));
  return new;
end;
$$;

create trigger on_auth_user_created
  after insert on auth.users
  for each row execute function public.handle_new_user();

-- ---------------------------------------------------------------------------
-- 5. Audit trail for registrations and the club balance
-- ---------------------------------------------------------------------------

create or replace function public.audit_row()
returns trigger language plpgsql security definer set search_path = public as $$
declare
  v_club uuid;
  v_row  jsonb := to_jsonb(coalesce(new, old));
begin
  if tg_table_name = 'registrations' then
    v_club := activity_club((v_row->>'activity_id')::uuid);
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

create trigger registrations_audit after insert or update or delete on public.registrations
  for each row execute function public.audit_row();
create trigger ledger_audit after insert or update or delete on public.ledger_entries
  for each row execute function public.audit_row();

-- ---------------------------------------------------------------------------
-- 6. Server functions called by the app
-- ---------------------------------------------------------------------------

-- Platform owner creates a club and becomes its first admin.
create or replace function public.create_club(p_name text, p_slug text)
returns uuid language plpgsql security definer set search_path = public as $$
declare v_id uuid;
begin
  if not is_platform_admin() then
    raise exception 'Only the platform owner can create clubs';
  end if;
  insert into clubs (name, slug) values (p_name, lower(p_slug)) returning id into v_id;
  insert into club_members (club_id, account_id, role) values (v_id, auth.uid(), 'admin');
  return v_id;
end;
$$;

-- Admin creates a code people use to join the club.
create or replace function public.create_club_invite(
  p_club uuid, p_role text default 'member', p_days int default 14, p_max_uses int default null)
returns text language plpgsql security definer set search_path = public as $$
declare v_code text;
begin
  if not is_club_admin(p_club) then
    raise exception 'Only club admins can create invites';
  end if;
  insert into invites (club_id, kind, role, max_uses, expires_at, created_by)
  values (p_club, 'club', p_role, p_max_uses, now() + make_interval(days => p_days), auth.uid())
  returning code into v_code;
  return v_code;
end;
$$;

-- Anyone logged in redeems a club code.
create or replace function public.join_club(p_code text)
returns uuid language plpgsql security definer set search_path = public as $$
declare v_inv invites;
begin
  select * into v_inv from invites
   where code = upper(trim(p_code)) and kind = 'club' for update;
  if not found or v_inv.revoked or v_inv.expires_at < now()
     or (v_inv.max_uses is not null and v_inv.uses >= v_inv.max_uses) then
    raise exception 'Invalid or expired code';
  end if;
  insert into club_members (club_id, account_id, role)
  values (v_inv.club_id, auth.uid(), v_inv.role)
  on conflict (club_id, account_id) do nothing;
  update invites set uses = uses + 1 where id = v_inv.id;
  return v_inv.club_id;
end;
$$;

-- A member creates an athlete (themselves or a child) and gets access to it.
create or replace function public.create_athlete(
  p_club uuid, p_first_name text, p_last_name text, p_relation text,
  p_birth_year int default null, p_federation_number text default null,
  p_si_card text default null, p_medical_cert_expiry date default null,
  p_category text default null)
returns uuid language plpgsql security definer set search_path = public as $$
declare v_id uuid;
begin
  if not is_club_member(p_club) then
    raise exception 'You are not a member of this club';
  end if;
  if p_relation not in ('self', 'guardian') then
    raise exception 'relation must be self or guardian';
  end if;
  if p_relation = 'self' and exists (
      select 1 from athlete_access aa join athletes a on a.id = aa.athlete_id
      where aa.account_id = auth.uid() and aa.relation = 'self' and a.club_id = p_club) then
    raise exception 'You already have your own athlete profile in this club';
  end if;
  insert into athletes (club_id, first_name, last_name, birth_year, federation_number,
                        si_card, medical_cert_expiry, category, created_by)
  values (p_club, trim(p_first_name), trim(p_last_name), p_birth_year, p_federation_number,
          p_si_card, p_medical_cert_expiry, p_category, auth.uid())
  returning id into v_id;
  insert into athlete_access (athlete_id, account_id, relation) values (v_id, auth.uid(), p_relation);
  return v_id;
end;
$$;

-- Someone who manages an athlete creates a code so that the child (relation
-- 'self') or the other parent (relation 'guardian') can link their login.
create or replace function public.create_athlete_link_code(p_athlete uuid, p_relation text)
returns text language plpgsql security definer set search_path = public as $$
declare v_code text;
begin
  if not can_edit_athlete(p_athlete) then
    raise exception 'You cannot manage this athlete';
  end if;
  if p_relation not in ('self', 'guardian') then
    raise exception 'relation must be self or guardian';
  end if;
  insert into invites (club_id, kind, athlete_id, relation, max_uses, expires_at, created_by)
  values (athlete_club(p_athlete), 'athlete_link', p_athlete, p_relation, 1,
          now() + interval '7 days', auth.uid())
  returning code into v_code;
  return v_code;
end;
$$;

-- The child or other parent redeems the link code. Also joins the club.
create or replace function public.redeem_athlete_link_code(p_code text)
returns uuid language plpgsql security definer set search_path = public as $$
declare v_inv invites;
begin
  select * into v_inv from invites
   where code = upper(trim(p_code)) and kind = 'athlete_link' for update;
  if not found or v_inv.revoked or v_inv.expires_at < now()
     or (v_inv.max_uses is not null and v_inv.uses >= v_inv.max_uses) then
    raise exception 'Invalid or expired code';
  end if;
  insert into club_members (club_id, account_id, role)
  values (v_inv.club_id, auth.uid(), 'member')
  on conflict (club_id, account_id) do nothing;
  insert into athlete_access (athlete_id, account_id, relation)
  values (v_inv.athlete_id, auth.uid(), v_inv.relation)
  on conflict (athlete_id, account_id) do update set relation = excluded.relation;
  update invites set uses = uses + 1 where id = v_inv.id;
  return v_inv.athlete_id;
end;
$$;

-- Balance per athlete (approved entries only). Respects row-level security.
create or replace view public.athlete_balances
with (security_invoker = true) as
select a.id as athlete_id,
       a.club_id,
       coalesce(sum(l.amount) filter (where l.status = 'approved'), 0)::numeric(10,2) as balance,
       coalesce(sum(l.amount) filter (where l.status = 'pending'), 0)::numeric(10,2)  as pending
from public.athletes a
left join public.ledger_entries l on l.athlete_id = a.id
group by a.id, a.club_id;

-- ---------------------------------------------------------------------------
-- 7. Grants (Supabase roles)
-- ---------------------------------------------------------------------------

revoke execute on all functions in schema public from public, anon;
grant execute on all functions in schema public to authenticated;
grant select on public.athlete_balances to authenticated;
