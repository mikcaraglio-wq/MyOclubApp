-- MyOclubApp – phone and email on a person's profile.
--
-- Contact details for the club, not the login: the login email stays in
-- accounts and is never shown to other members. Like the address, these are
-- visible only to admins and to the person's own family (athletes_select
-- policy). For a child they are usually a parent's.
--
-- Run once in Supabase: SQL Editor → New query → paste → Run.
-- Requires 0001–0013.

alter table public.athletes
  add column if not exists phone text,
  add column if not exists email text;
