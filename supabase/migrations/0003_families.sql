-- MyOclubApp – families and personal login links.
-- Admins create every profile, then send each person a one-time link that
-- connects their login to it. Parents get access to the children in their
-- family automatically.
-- Run once in Supabase: SQL Editor → New query → paste → Run.
-- Requires 0001_init.sql and 0002_activities.sql. Use it together with the
-- matching app version: the old create/join functions are removed here.

-- ---------------------------------------------------------------------------
-- 1. Families
-- ---------------------------------------------------------------------------

create table public.families (
  id          uuid primary key default gen_random_uuid(),
  club_id     uuid not null references public.clubs(id) on delete cascade,
  name        text not null check (trim(name) <> ''),
  created_at  timestamptz not null default now(),
  unique (id, club_id)
);
create index on public.families (club_id);

alter table public.families enable row level security;
create policy families_admin on public.families for all
  using (is_club_admin(club_id)) with check (is_club_admin(club_id));
revoke all on public.families from anon;
grant select, insert, update, delete on public.families to authenticated;

-- Every person is a row in athletes, also a parent who doesn't compete
-- (participates = false). family_id + club_id must point to the same club.
alter table public.athletes
  add column family_id    uuid,
  add column family_role  text not null default 'parent' check (family_role in ('parent', 'child')),
  add column participates boolean not null default true,
  add constraint athletes_family_fk
    foreign key (family_id, club_id) references public.families (id, club_id);
create index on public.athletes (family_id);

-- ---------------------------------------------------------------------------
-- 2. Put existing people into families
-- ---------------------------------------------------------------------------

do $$
declare
  v_g       record;
  v_a       record;
  v_family  uuid;
  v_self    uuid;
  v_name    text;
begin
  -- Every account that manages children, per club.
  for v_g in
    select distinct a.club_id, aa.account_id, acc.display_name, acc.email
      from athlete_access aa
      join athletes a on a.id = aa.athlete_id
      join accounts acc on acc.id = aa.account_id
     where aa.relation = 'guardian'
  loop
    v_name := coalesce(nullif(trim(v_g.display_name), ''),
                       split_part(v_g.email, '@', 1), 'Parent');

    -- Own profile, or a new one for a parent who doesn't compete.
    select a.id into v_self
      from athlete_access aa join athletes a on a.id = aa.athlete_id
     where aa.account_id = v_g.account_id and aa.relation = 'self'
       and a.club_id = v_g.club_id
     order by a.created_at limit 1;
    if v_self is null then
      insert into athletes (club_id, first_name, last_name, participates, created_by)
      values (v_g.club_id, split_part(v_name, ' ', 1),
              trim(substr(v_name, length(split_part(v_name, ' ', 1)) + 1)),
              false, v_g.account_id)
      returning id into v_self;
      insert into athlete_access (athlete_id, account_id, relation)
      values (v_self, v_g.account_id, 'self');
    end if;

    -- Reuse the family the other parent already got, if any.
    select a.family_id into v_family
      from athletes a
     where a.club_id = v_g.club_id and a.family_id is not null
       and (a.id = v_self
            or a.id in (select athlete_id from athlete_access
                         where account_id = v_g.account_id and relation = 'guardian'))
     limit 1;
    if v_family is null then
      insert into families (club_id, name)
      select v_g.club_id, coalesce(nullif(trim(last_name), ''), first_name)
        from athletes where id = v_self
      returning id into v_family;
    end if;

    update athletes set family_id = v_family, family_role = 'child'
     where club_id = v_g.club_id and family_id is null
       and id in (select athlete_id from athlete_access
                   where account_id = v_g.account_id and relation = 'guardian');
    update athletes set family_id = v_family, family_role = 'parent' where id = v_self;
  end loop;

  -- Everybody else: a family of one.
  for v_a in select * from athletes where family_id is null loop
    insert into families (club_id, name)
    values (v_a.club_id, coalesce(nullif(trim(v_a.last_name), ''), nullif(trim(v_a.first_name), ''), '?'))
    returning id into v_family;
    update athletes set family_id = v_family where id = v_a.id;
  end loop;
end;
$$;

alter table public.athletes alter column family_id set not null;

-- Old codes no longer work.
update public.invites set revoked = true where not revoked;

-- ---------------------------------------------------------------------------
-- 3. Parents' access to their children
-- ---------------------------------------------------------------------------

-- Makes the 'guardian' rows match the families: every parent with a login
-- gets every child in the same family, and nothing else.
create or replace function public.sync_guardians(p_club uuid)
returns void language sql security definer set search_path = public as $$
  delete from athlete_access aa
   using athletes c
   where c.id = aa.athlete_id and c.club_id = p_club and aa.relation = 'guardian'
     and not exists (
       select 1 from athletes p
         join athlete_access own on own.athlete_id = p.id and own.relation = 'self'
        where p.family_id = c.family_id and p.family_role = 'parent'
          and c.family_role = 'child' and own.account_id = aa.account_id);

  insert into athlete_access (athlete_id, account_id, relation)
  select distinct c.id, own.account_id, 'guardian'
    from athletes c
    join athletes p on p.family_id = c.family_id and p.family_role = 'parent'
    join athlete_access own on own.athlete_id = p.id and own.relation = 'self'
   where c.club_id = p_club and c.family_role = 'child'
  on conflict (athlete_id, account_id) do nothing;
$$;

create or replace function public.athletes_sync_guardians()
returns trigger language plpgsql security definer set search_path = public as $$
begin
  perform sync_guardians(new.club_id);
  return null;
end;
$$;

create trigger athletes_family_insert after insert on public.athletes
  for each row execute function public.athletes_sync_guardians();
create trigger athletes_family_update after update on public.athletes
  for each row
  when (old.family_id is distinct from new.family_id
        or old.family_role is distinct from new.family_role)
  execute function public.athletes_sync_guardians();

-- ---------------------------------------------------------------------------
-- 4. Who may change what
-- ---------------------------------------------------------------------------

-- Profiles: admins only. Members change the SI card with update_si_card().
drop policy athletes_update on public.athletes;
create policy athletes_insert on public.athletes for insert
  with check (is_club_admin(club_id));
create policy athletes_update on public.athletes for update
  using (is_club_admin(club_id)) with check (is_club_admin(club_id));

drop policy athlete_access_delete on public.athlete_access;
create policy athlete_access_delete on public.athlete_access for delete
  using (is_club_admin(athlete_club(athlete_id)));

drop policy invites_select on public.invites;
create policy invites_select on public.invites for select using (is_club_admin(club_id));
drop policy invites_update on public.invites;
create policy invites_update on public.invites for update
  using (is_club_admin(club_id)) with check (is_club_admin(club_id));

-- ---------------------------------------------------------------------------
-- 5. Server functions called by the app
-- ---------------------------------------------------------------------------

drop function public.create_athlete(uuid, text, text, text, int, text, text, date, text);
drop function public.create_club_invite(uuid, text, int, int);
drop function public.join_club(text);
drop function public.create_athlete_link_code(uuid, text);
drop function public.redeem_athlete_link_code(text);

-- A club admin, or a parent for their child, creates a one-time login link.
-- Returns the token that goes into the link. Earlier unused links stop working.
create or replace function public.create_profile_link(p_athlete uuid)
returns text language plpgsql security definer set search_path = public as $$
declare
  v_club  uuid;
  v_token text := replace(gen_random_uuid()::text, '-', '');
begin
  select club_id into v_club from athletes where id = p_athlete for update;
  if not found
     or not (is_club_admin(v_club)
             or exists (select 1 from athlete_access
                         where athlete_id = p_athlete and account_id = auth.uid()
                           and relation = 'guardian' and can_edit)) then
    raise exception 'You cannot create a link for this person';
  end if;
  if exists (select 1 from athlete_access where athlete_id = p_athlete and relation = 'self') then
    raise exception 'This person already has a login';
  end if;
  update invites set revoked = true
   where athlete_id = p_athlete and kind = 'athlete_link' and not revoked and uses = 0;
  insert into invites (club_id, code, kind, athlete_id, relation, max_uses, expires_at, created_by)
  values (v_club, v_token, 'athlete_link', p_athlete, 'self', 1,
          now() + interval '14 days', auth.uid());
  return v_token;
end;
$$;

-- What the invited person sees before logging in. No row = link not valid.
create or replace function public.preview_profile_link(p_token text)
returns table (first_name text, last_name text, club_name text)
language sql stable security definer set search_path = public as $$
  select a.first_name, a.last_name, c.name
    from invites i
    join athletes a on a.id = i.athlete_id
    join clubs c on c.id = a.club_id
   where i.code = trim(p_token) and i.kind = 'athlete_link'
     and not i.revoked and i.expires_at > now() and i.uses < i.max_uses;
$$;

-- The invited person connects their login to the profile. Also joins the club.
create or replace function public.accept_profile_link(p_token text)
returns uuid language plpgsql security definer set search_path = public as $$
declare
  v_athlete uuid;
  v_inv     invites;
  v_club    uuid;
begin
  if auth.uid() is null then raise exception 'Please sign in first'; end if;

  -- Lock the profile first (same order as create_profile_link), then the link.
  select athlete_id into v_athlete from invites
   where code = trim(p_token) and kind = 'athlete_link';
  select club_id into v_club from athletes where id = v_athlete for update;
  select * into v_inv from invites
   where code = trim(p_token) and kind = 'athlete_link' for update;
  if v_inv.id is null or v_inv.revoked or v_inv.expires_at <= now()
     or v_inv.uses >= v_inv.max_uses then
    raise exception 'This link is no longer valid. Ask for a new one.';
  end if;
  if exists (select 1 from athlete_access where athlete_id = v_athlete and relation = 'self') then
    raise exception 'This profile already has a login';
  end if;

  -- One profile per account and club; also lock the account so that two links
  -- opened at the same time cannot both succeed.
  perform 1 from accounts where id = auth.uid() for update;
  if exists (select 1 from athlete_access aa join athletes a on a.id = aa.athlete_id
              where aa.account_id = auth.uid() and aa.relation = 'self'
                and a.club_id = v_club) then
    raise exception 'Your account is already connected to another profile in this club. Sign out and use a different account for this link.';
  end if;

  insert into club_members (club_id, account_id, role)
  values (v_club, auth.uid(), 'member')
  on conflict (club_id, account_id) do nothing;
  insert into athlete_access (athlete_id, account_id, relation)
  values (v_athlete, auth.uid(), 'self')
  on conflict (athlete_id, account_id) do update set relation = 'self', can_edit = true;
  update invites set uses = uses + 1 where id = v_inv.id;
  perform sync_guardians(v_club);
  return v_athlete;
end;
$$;

-- Admin undoes a connection, e.g. when the wrong person used the link. The
-- account leaves the club too, unless it is an admin.
create or replace function public.disconnect_profile_login(p_athlete uuid)
returns void language plpgsql security definer set search_path = public as $$
declare
  v_club     uuid;
  v_account  uuid;
begin
  select club_id into v_club from athletes where id = p_athlete for update;
  if not found or not is_club_admin(v_club) then
    raise exception 'Only club admins can disconnect a login';
  end if;
  for v_account in
    delete from athlete_access where athlete_id = p_athlete and relation = 'self'
    returning account_id
  loop
    delete from club_members
     where club_id = v_club and account_id = v_account and role = 'member';
  end loop;
  perform sync_guardians(v_club);
end;
$$;

-- The only profile field members may change: for themselves or their children.
create or replace function public.update_si_card(p_athlete uuid, p_si_card text)
returns void language plpgsql security definer set search_path = public as $$
begin
  if not (can_edit_athlete(p_athlete) or is_club_admin(athlete_club(p_athlete))) then
    raise exception 'You cannot change this SI card';
  end if;
  update athletes set si_card = nullif(trim(p_si_card), '') where id = p_athlete;
end;
$$;

-- ---------------------------------------------------------------------------
-- 6. Grants
-- ---------------------------------------------------------------------------

revoke execute on function public.sync_guardians(uuid) from public, anon, authenticated;
revoke execute on function public.athletes_sync_guardians() from public, anon, authenticated;
revoke execute on function public.create_profile_link(uuid) from public, anon;
revoke execute on function public.preview_profile_link(text) from public;
revoke execute on function public.accept_profile_link(text) from public, anon;
revoke execute on function public.disconnect_profile_login(uuid) from public, anon;
revoke execute on function public.update_si_card(uuid, text) from public, anon;
grant execute on function public.create_profile_link(uuid) to authenticated;
grant execute on function public.preview_profile_link(text) to anon, authenticated;
grant execute on function public.accept_profile_link(text) to authenticated;
grant execute on function public.disconnect_profile_login(uuid) to authenticated;
grant execute on function public.update_si_card(uuid, text) to authenticated;
