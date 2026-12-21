-- MyOclubApp – categories for trainings.
-- A training offers one of three sets (the admin can leave out single ones):
--   · level:  Esperto, Intermedio, Principianti
--   · course: Lungo difficile, Lungo facile, Corto difficile, Corto facile
--   · colours of the national races: Nero, Viola, Azzurro, Rosso, Verde,
--     Giallo, Bianco (already in 0004_categories.sql)
-- They are open courses: anyone may choose them, whatever their sex and age.
-- Run once in Supabase: SQL Editor → New query → paste → Run.
-- Requires 0004.

insert into public.category_rules (code, sector, by_age, position) values
  ('ESPERTO',          'open', false, 400),
  ('INTERMEDIO',       'open', false, 401),
  ('PRINCIPIANTI',     'open', false, 402),
  ('LUNGO DIFFICILE',  'open', false, 410),
  ('LUNGO FACILE',     'open', false, 411),
  ('CORTO DIFFICILE',  'open', false, 412),
  ('CORTO FACILE',     'open', false, 413)
on conflict (code) do nothing;

-- Colours from the hardest to the easiest, like the other two sets.
update public.category_rules r
   set position = v.position
  from (values ('NERO', 302), ('VIOLA', 303), ('AZZURRO', 304), ('ROSSO', 305),
               ('VERDE', 306), ('GIALLO', 307), ('BIANCO', 308)) as v(code, position)
 where r.code = v.code;
