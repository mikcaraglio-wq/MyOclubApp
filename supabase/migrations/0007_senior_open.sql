-- MyOclubApp – A, B and C open to everyone who may run Elite.
-- From 17 years (M/W 18) up, juniors and masters may choose Elite, A, B or C
-- besides their own categories (when the race offers them). The proposed age
-- category does not change.
-- Replaces the category_options function of 0005_elite_age.sql.
-- Run once in Supabase: SQL Editor → New query → paste → Run.
-- Requires 0005.

-- The offered categories this athlete may choose. The age counted is the one
-- reached during the year of the race.
--   · M/W 10 stay in their category
--   · juniors may go up to harder junior categories, at most 2 degrees
--   · from 17 years (M/W 18) up: Elite, A, B, C
--   · masters may choose any younger master category
--   · From 2027 FISO asks Italians for more than 40 "Lista Base" points for
--     Elite; this is not checked here.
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
             when 'elite'  then o.age between 17 and 34   -- before A, B, C
             else o.age between 21 and 34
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
           when 'elite'  then o.age >= 17
           when 'senior' then o.age >= 17   -- A, B, C: whoever may run Elite
           when 'master' then o.age >= o.age_limit
           else o.age <= o.age_limit
                and (o.degree = own.degree
                     or (own.degree > 1 and o.degree between own.degree and own.degree + 2))
         end
   order by o.position;
$$;
