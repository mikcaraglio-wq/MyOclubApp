-- MyOclubApp – parents of a family also see and register each other.
--
-- Until now a login was linked to its own profile and to the children of the
-- family, so the other parent was missing from the Family tab and from the
-- family balance. Now every parent with a login also sees the other parents of
-- the family (relation 'partner'): profile, registrations and balance. As for
-- the children, they can register them, report a payment for them and change
-- their SI card. Only a login link for another parent is still made by an
-- admin (create_profile_link asks for 'guardian'): whoever opens it gets the
-- profile. The other parent doesn't need a login to be seen.
--
-- Run once in Supabase: SQL Editor → New query → paste → Run.
-- Requires 0001 to 0019.

alter table public.athlete_access drop constraint athlete_access_relation_check;
alter table public.athlete_access add constraint athlete_access_relation_check
  check (relation in ('self', 'guardian', 'partner'));

-- Replaces sync_guardians of 0003_families.sql (its grants and the triggers
-- that call it stay). Makes the 'guardian' and 'partner' rows match the
-- families: every parent with a login gets every child ('guardian') and every
-- other parent ('partner') in the same family, and nothing else.
create or replace function public.sync_guardians(p_club uuid)
returns void language sql security definer set search_path = public as $$
  delete from athlete_access aa
   using athletes x
   where x.id = aa.athlete_id and x.club_id = p_club
     and aa.relation in ('guardian', 'partner')
     and not exists (
       select 1 from athletes p
         join athlete_access own on own.athlete_id = p.id and own.relation = 'self'
        where p.family_id = x.family_id and p.family_role = 'parent'
          and own.account_id = aa.account_id
          and aa.relation = case x.family_role when 'child' then 'guardian' else 'partner' end);

  insert into athlete_access (athlete_id, account_id, relation)
  select distinct x.id, own.account_id,
         case x.family_role when 'child' then 'guardian' else 'partner' end
    from athletes x
    join athletes p on p.family_id = x.family_id and p.family_role = 'parent' and p.id <> x.id
    join athlete_access own on own.athlete_id = p.id and own.relation = 'self'
   where x.club_id = p_club
  on conflict (athlete_id, account_id) do nothing;
$$;

-- Families that already exist.
select sync_guardians(id) from public.clubs;
