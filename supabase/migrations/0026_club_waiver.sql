-- MyOclubApp – right for the club waiver, and the waiver for juniors.
--
-- athlete_admin holds what only admins may know about a person. Families can
-- read their whole row of "athletes", so this needs a table of its own.
--   · club_waiver: right for the club waiver at competitions, as chosen by an
--     admin. No row = the default: yes for juniors (M/W20 or younger, by the
--     age reached in the year), no for everyone else. This way it follows the
--     age every year without updates.
--
-- budgets.junior_waiver is the amount given to each person with that right.
-- The app works out budget_people.waiver from it; it can no longer be typed
-- person by person. Closed budgets keep their waivers.
--
-- Run once in Supabase: SQL Editor → New query → paste → Run.
-- Requires 0001 to 0025. Run it before using the matching app version.

create table public.athlete_admin (
  athlete_id   uuid primary key references public.athletes(id) on delete cascade,
  club_waiver  boolean not null
);

alter table public.athlete_admin enable row level security;
create policy athlete_admin_all on public.athlete_admin for all
  using (is_club_admin(athlete_club(athlete_id)))
  with check (is_club_admin(athlete_club(athlete_id)));

revoke all on public.athlete_admin from anon;
grant select, insert, update, delete on public.athlete_admin to authenticated;

alter table public.budgets
  add column junior_waiver numeric(10,2) not null default 0 check (junior_waiver >= 0);
