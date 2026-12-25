-- MyOclubApp – home address on a person's profile.
--
-- A free-text address (street, postcode, town). Like the other profile
-- details it is visible only to admins and to the person's own family: the
-- athletes_select policy already limits who can read a profile row.
--
-- Run once in Supabase: SQL Editor → New query → paste → Run.
-- Requires 0001–0012.

alter table public.athletes add column if not exists address text;
