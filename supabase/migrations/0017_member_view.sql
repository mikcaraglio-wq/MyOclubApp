-- MyOclubApp – "View as a member" for admins.
--
-- While an admin uses the member view, the app sends the header
-- "x-member-view: true" with every database call. is_club_admin() then
-- answers no, so every rule and function treats them as a normal member: they
-- see exactly what a member with their family would see.
--
-- The header can only take rights away, never give any, so it doesn't matter
-- who sends it.
--
-- Replaces is_club_admin of 0001_init.sql (its grants stay).
--
-- Run once in Supabase: SQL Editor → New query → paste → Run.
-- Requires 0001–0016.

create or replace function public.is_club_admin(p_club uuid)
returns boolean language sql stable security definer set search_path = public as $$
  select coalesce(nullif(current_setting('request.headers', true), '')::json
                    ->> 'x-member-view', '') <> 'true'
     and exists (select 1 from club_members
                  where club_id = p_club and account_id = auth.uid() and role = 'admin');
$$;
