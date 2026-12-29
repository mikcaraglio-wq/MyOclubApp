-- MyOclubApp – club admins can no longer delete the whole club.
--
-- Removes delete_club of 0010_deletions.sql. No access rule allows deleting a
-- row of "clubs", so nobody can do it from the app. Only the developers can,
-- in the Supabase SQL Editor (see README.md, "Deleting").
--
-- Run once in Supabase: SQL Editor → New query → paste → Run.
-- Requires 0001 to 0022.

drop function if exists public.delete_club(uuid, text);
