-- MyOclubApp – race categories (FISO, foot orienteering) and calendar import.
-- An activity can list the categories it offers. Athletes can then register
-- only in a category their sex and age allow.
-- Run once in Supabase: SQL Editor → New query → paste → Run.
-- Requires 0001 to 0003.
--
-- Sources: FISO "Regolamento Gare 2026 CO" (category lists) and "Regolamento
-- Tecnico Federale" art. 6.2.1 and table 6.5.1 (who may run where). Check
-- them again when the 2027 rules are published.

alter table public.athletes
  add column sex text check (sex in ('M', 'W'));

alter table public.activities
  add column race_kind    text check (race_kind in ('campionato_italiano', 'coppa_italia', 'other')),
  add column race_format  text check (race_format in ('sprint', 'middle', 'long', 'relay', 'sprint_relay')),
  add column categories   text[] not null default '{}',  -- empty = free text, no check
  add column external_ref text;                          -- e.g. 'fiso:2027:3' for imported races
create unique index activities_external_ref on public.activities (club_id, external_ref);

-- ---------------------------------------------------------------------------
-- 1. The categories
-- ---------------------------------------------------------------------------

-- sector  junior: for athletes up to age_limit years
--         master: for athletes from age_limit years
--         senior: 21 to 34 years · elite · open (anyone)
-- degree  difficulty of the course (table 6.5.1), used for juniors only
-- A null sex means men and women together.
create table public.category_rules (
  code       text primary key,
  sex        text check (sex in ('M', 'W')),
  sector     text not null check (sector in ('junior', 'senior', 'elite', 'master', 'open')),
  age_limit  int,
  degree     int,
  -- false = can be chosen, but is never proposed as the age category
  by_age     boolean not null default true,
  position   int not null
);
alter table public.category_rules enable row level security;
create policy category_rules_select on public.category_rules for select using (true);
revoke all on public.category_rules from anon, authenticated;
grant select on public.category_rules to authenticated;

-- M, W and mixed (MW, sprint relay) versions of every age category.
insert into public.category_rules (code, sex, sector, age_limit, degree, position)
select p.prefix || c.suffix, p.sex, c.sector, c.age_limit, c.degree, p.pos + c.pos
  from (values ('M', 'M', 0), ('W', 'W', 100), ('MW', null, 200)) as p(prefix, sex, pos)
 cross join (values
    ('10', 'junior', 10, 1, 1),
    ('12', 'junior', 12, 2, 2),
    ('14', 'junior', 14, 3, 3),
    ('15', 'junior', 15, 4, 4),     -- relays
    ('16', 'junior', 16, 4, 5),
    ('18', 'junior', 18, 5, 6),
    ('20', 'junior', 20, 6, 7),
    ('E',  'elite',  null, null, 8),
    ('A',  'senior', null, null, 9),
    ('B',  'senior', null, null, 10),
    ('C',  'senior', null, null, 11),
    ('35', 'master', 35, null, 12),
    ('40', 'master', 40, null, 13),
    ('45', 'master', 45, null, 14),
    ('50', 'master', 50, null, 15),
    ('55', 'master', 55, null, 16),
    ('60', 'master', 60, null, 17),
    ('65', 'master', 65, null, 18),
    ('70', 'master', 70, null, 19),
    ('75', 'master', 75, null, 20),  -- M/W 75-80
    ('81', 'master', 81, null, 21)   -- M/W 81+
  ) as c(suffix, sector, age_limit, degree, pos);

insert into public.category_rules (code, sector, age_limit, by_age, position) values
  ('MASTER195', 'master', 60, false, 300),  -- three runners, 195+ years together
  ('OPEN',      'open', null, false, 301),
  ('BIANCO',    'open', null, false, 302),
  ('GIALLO',    'open', null, false, 303),
  ('VERDE',     'open', null, false, 304),
  ('ROSSO',     'open', null, false, 305),
  ('AZZURRO',   'open', null, false, 306),
  ('VIOLA',     'open', null, false, 307),
  ('NERO',      'open', null, false, 308);

-- ---------------------------------------------------------------------------
-- 2. Who may run where
-- ---------------------------------------------------------------------------

-- The offered categories this athlete may choose. The age counted is the one
-- reached during the year of the race.
--   · M/W 10 stay in their category (Elite excluded too)
--   · juniors may go up to harder junior categories, at most 2 degrees
--   · 21-34: Elite, A, B, C
--   · masters may choose any younger master category
--   · Elite is free for everybody else. From 2027 FISO asks Italians for more
--     than 40 "Lista Base" points; this is not checked here.
--   · women may also run in men's categories by the same rules, not vice versa
-- Without sex or birth year only the open courses are returned.
create or replace function public.category_options(p_activity uuid, p_athlete uuid)
returns table (code text, is_default boolean)
language sql stable security definer set search_path = public as $$
  with me as (
    select a.sex,
           extract(year from act.starts_at at time zone 'Europe/Rome')::int - a.birth_year as age,
           act.categories
      from athletes a, activities act
     where a.id = p_athlete and act.id = p_activity
  ),
  offered as (
    select r.*, me.age, me.sex as my_sex
      from me
      join category_rules r on r.code = any (me.categories)
     where r.sector = 'open'
        or (me.sex is not null and me.age is not null
            and (r.sex is null or r.sex = me.sex or me.sex = 'W'))
  ),
  -- The athlete's own age category in this race.
  own as (
    select o.code, o.degree
      from offered o
     where o.by_age
       and case o.sector
             when 'junior' then o.age <= o.age_limit
             when 'master' then o.age >= o.age_limit
             when 'open'   then false
             else o.age between 11 and 34   -- Elite before A, B, C
           end
     order by case o.sector when 'junior' then 1 when 'master' then 1 when 'elite' then 2 else 3 end,
              coalesce(o.sex, o.my_sex) <> o.my_sex,  -- own sex first
              case o.sector when 'junior' then o.age_limit else -o.age_limit end,
              o.position
     limit 1
  )
  select o.code, coalesce(o.code = own.code, false)
    from offered o left join own on true
   where case o.sector
           when 'open'   then true
           when 'elite'  then o.age > 10
           when 'senior' then o.age between 21 and 34
           when 'master' then o.age >= o.age_limit
           else o.age <= o.age_limit
                and (o.degree = own.degree
                     or (own.degree > 1 and o.degree between own.degree and own.degree + 2))
         end
   order by o.position;
$$;

-- For the app: the same list, only for athletes the caller may see.
create or replace function public.allowed_categories(p_activity uuid, p_athlete uuid)
returns table (code text, is_default boolean)
language plpgsql stable security definer set search_path = public as $$
begin
  if not (can_access_athlete(p_athlete) or is_club_admin(athlete_club(p_athlete))) then
    raise exception 'You cannot see this athlete';
  end if;
  if activity_club(p_activity) is distinct from athlete_club(p_athlete) then
    raise exception 'Athlete belongs to another club';
  end if;
  return query select o.code, o.is_default from category_options(p_activity, p_athlete) o;
end;
$$;

-- Enforced for every registration, whoever makes it.
create or replace function public.check_registration_category()
returns trigger language plpgsql security definer set search_path = public as $$
begin
  if not exists (select 1 from activities
                  where id = new.activity_id and cardinality(categories) > 0) then
    return new;
  end if;
  if new.category is null then
    raise exception 'Choose a category';
  end if;
  if not exists (select 1 from category_options(new.activity_id, new.athlete_id) o
                  where o.code = new.category) then
    raise exception 'This athlete cannot run in category % in this race', new.category;
  end if;
  return new;
end;
$$;

create trigger registrations_category_insert before insert on public.registrations
  for each row execute function public.check_registration_category();
create trigger registrations_category_update before update on public.registrations
  for each row
  when (new.status = 'registered'
        and (old.category is distinct from new.category or old.status <> new.status))
  execute function public.check_registration_category();

revoke execute on function public.category_options(uuid, uuid) from public, anon, authenticated;
revoke execute on function public.check_registration_category() from public, anon, authenticated;
revoke execute on function public.allowed_categories(uuid, uuid) from public, anon;
grant execute on function public.allowed_categories(uuid, uuid) to authenticated;
