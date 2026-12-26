-- MyOclubApp – in a race only club athletes have a category.
--
-- People with membership 'other' (0015) register for a race without one.
-- Competitive and non-competitive club athletes choose it as before.
-- Trainings and the other activity types don't change: their categories are
-- just courses, open to everyone.
--
-- Replaces check_registration_category of 0004_categories.sql. Registrations
-- already made keep their category until they are changed.
--
-- Run once in Supabase: SQL Editor → New query → paste → Run.
-- Requires 0001–0015.

create or replace function public.check_registration_category()
returns trigger language plpgsql security definer set search_path = public as $$
declare
  v_type       text;
  v_categories text[];
begin
  select type, categories into v_type, v_categories
    from activities where id = new.activity_id;

  if v_type = 'competition'
     and exists (select 1 from athletes
                  where id = new.athlete_id and membership = 'other') then
    new.category := null;  -- whatever the app sent
    return new;
  end if;

  if cardinality(v_categories) = 0 then
    return new;  -- no category list: any text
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
