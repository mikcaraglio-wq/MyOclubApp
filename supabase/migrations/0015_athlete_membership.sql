-- MyOclubApp – how a person belongs to the club.
--
--   competitive      club athlete, competitive (atleta agonista)
--   non_competitive  club athlete, non-competitive (atleta non agonista)
--   other            anyone else
--
-- Everyone already in the app becomes 'competitive'; for new people the admin
-- chooses in the form. Like the rest of the profile: seen by admins and the
-- person's own family, changed by admins only.
--
-- Run once in Supabase: SQL Editor → New query → paste → Run.
-- Requires 0001–0014.

alter table public.athletes
  add column if not exists membership text not null default 'competitive'
    check (membership in ('competitive', 'non_competitive', 'other'));
