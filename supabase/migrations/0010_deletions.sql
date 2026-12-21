-- MyOclubApp – admins can delete people, logins and the whole club.
-- Activities, trips and empty families are deleted directly by admins (the
-- row-level security of 0001 and 0009 already allows it); these functions
-- handle the cases that need checks.
-- Run once in Supabase: SQL Editor → New query → paste → Run.
-- Requires 0001 to 0009.

-- Deletes a person's profile with their registrations. Refused when they have
-- entries in the club balance, so no money history is lost. A login connected
-- to the profile loses access and leaves the club (unless it is an admin).
create or replace function public.delete_person(p_athlete uuid)
returns void language plpgsql security definer set search_path = public as $$
declare
  v_club     uuid;
  v_account  uuid;
begin
  select club_id into v_club from athletes where id = p_athlete for update;
  if not found or not is_club_admin(v_club) then
    raise exception 'Only club admins can delete a person';
  end if;
  if exists (select 1 from ledger_entries where athlete_id = p_athlete) then
    raise exception 'This person has entries in the club balance and cannot be deleted';
  end if;
  for v_account in
    select account_id from athlete_access where athlete_id = p_athlete and relation = 'self'
  loop
    delete from club_members
     where club_id = v_club and account_id = v_account and role = 'member';
  end loop;
  delete from athletes where id = p_athlete;
  perform sync_guardians(v_club);
end;
$$;

-- Removes a login from the club: it loses its membership and its access to
-- the club's profiles. The profiles stay (a new login link can be sent).
-- Admins cannot remove themselves, so a club always keeps an admin.
create or replace function public.remove_club_member(p_club uuid, p_account uuid)
returns void language plpgsql security definer set search_path = public as $$
begin
  if not is_club_admin(p_club) then
    raise exception 'Only club admins can remove a login';
  end if;
  if p_account = auth.uid() then
    raise exception 'You cannot remove yourself';
  end if;
  delete from athlete_access aa
   using athletes a
   where a.id = aa.athlete_id and a.club_id = p_club and aa.account_id = p_account;
  delete from club_members where club_id = p_club and account_id = p_account;
  perform sync_guardians(p_club);
end;
$$;

-- Deletes the club and everything in it: people, families, activities, trips,
-- registrations, balance. p_name must be the club's exact name, as a check.
create or replace function public.delete_club(p_club uuid, p_name text)
returns void language plpgsql security definer set search_path = public as $$
declare v_name text;
begin
  select name into v_name from clubs where id = p_club for update;
  if not found or not is_club_admin(p_club) then
    raise exception 'Only club admins can delete the club';
  end if;
  if trim(coalesce(p_name, '')) <> v_name then
    raise exception 'The name does not match';
  end if;
  delete from clubs where id = p_club;
end;
$$;

revoke execute on function public.delete_person(uuid) from public, anon;
revoke execute on function public.remove_club_member(uuid, uuid) from public, anon;
revoke execute on function public.delete_club(uuid, text) from public, anon;
grant execute on function public.delete_person(uuid) to authenticated;
grant execute on function public.remove_club_member(uuid, uuid) to authenticated;
grant execute on function public.delete_club(uuid, text) to authenticated;
