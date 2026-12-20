-- Migration: One exercise per normalized name
-- Description:
-- - one exercise per name and athlete, whatever the case or the stray spaces;
--   accents count ("Développé" and "Developpe" stay two exercises)
-- - exercises.name_key holds the name as compared (normalize_exercise_name)
--   and is unique per athlete; the two case-sensitive (user_id, name)
--   constraints go
-- - duplicates kept by those constraints are merged into the most recently
--   updated row, whose spelling is the last typed, after redirecting the
--   planned exercises pointing at the others
-- - upsert_exercise finds an exercise by its normalized name, creates it when
--   missing and keeps the spelling just typed

CREATE OR REPLACE FUNCTION public.normalize_exercise_name(p_name text)
RETURNS text
LANGUAGE sql
IMMUTABLE
PARALLEL SAFE
SET search_path = ''
AS $$
  SELECT pg_catalog.lower(pg_catalog.btrim(pg_catalog.regexp_replace(p_name, '\s+', ' ', 'g')));
$$;

COMMENT ON FUNCTION public.normalize_exercise_name(text) IS
  'The exercise name as compared: lower case, edge spaces removed, inner runs of spaces reduced to one. Accents count.';

ALTER TABLE public.exercises
  ADD COLUMN name_key text GENERATED ALWAYS AS (public.normalize_exercise_name(name)) STORED;

-- Merge the duplicates into the most recently updated exercise of each group.
CREATE TEMPORARY TABLE merged_exercises AS
SELECT id, kept_id
FROM (
  SELECT
    id,
    first_value(id) OVER (
      PARTITION BY user_id, name_key
      ORDER BY updated_at DESC, id DESC
    ) AS kept_id
  FROM public.exercises
) ranked
WHERE id <> kept_id;

UPDATE public.session_exercises se
SET exercise_id = m.kept_id
FROM merged_exercises m
WHERE se.exercise_id = m.id;

DELETE FROM public.exercises e
USING merged_exercises m
WHERE e.id = m.id;

DROP TABLE merged_exercises;

ALTER TABLE public.exercises DROP CONSTRAINT IF EXISTS exercises_user_id_name_key;
ALTER TABLE public.exercises DROP CONSTRAINT IF EXISTS unique_exercise_per_user;
ALTER TABLE public.exercises
  ADD CONSTRAINT unique_exercise_name_per_user UNIQUE (user_id, name_key);

-- Finds the athlete's exercise by its normalized name, creates it when
-- missing, and keeps the spelling just typed (edge spaces removed, inner runs
-- of spaces reduced to one). Called by the program and session writers.
CREATE OR REPLACE FUNCTION public.upsert_exercise(p_user_id uuid, p_name text)
RETURNS bigint
LANGUAGE plpgsql
SET search_path = 'public', 'pg_temp'
AS $$
DECLARE
  v_name text := pg_catalog.btrim(pg_catalog.regexp_replace(p_name, '\s+', ' ', 'g'));
  v_exercise_id bigint;
BEGIN
  INSERT INTO public.exercises (user_id, name)
  VALUES (p_user_id, v_name)
  ON CONFLICT (user_id, name_key) DO UPDATE
  SET
    name = EXCLUDED.name,
    updated_at = CASE
      WHEN public.exercises.name IS DISTINCT FROM EXCLUDED.name THEN now()
      ELSE public.exercises.updated_at
    END
  RETURNING id INTO v_exercise_id;

  RETURN v_exercise_id;
END;
$$;

REVOKE EXECUTE ON FUNCTION public.upsert_exercise(uuid, text) FROM PUBLIC, anon, authenticated;

-- 20260124220000_remove_exercise_limit_trigger.sql dropped this function and
-- its trigger, but the test environment still has both (see the backend issue
-- on aligning the test environment with the repository). It is redefined so
-- that, wherever the trigger still exists, a known name whatever its case or
-- spaces is not counted as a new exercise.
CREATE OR REPLACE FUNCTION public.check_exercise_limit()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = 'public', 'pg_temp'
AS $$
DECLARE
  v_limits jsonb;
BEGIN
  IF EXISTS (
    SELECT 1 FROM public.exercises
    WHERE user_id = NEW.user_id
      AND name_key = public.normalize_exercise_name(NEW.name)
  ) THEN
    RETURN NEW;
  END IF;

  -- Raises when the limit is reached.
  v_limits := public.check_user_can_create_resource(NEW.user_id, 'exercises');

  RETURN NEW;
END;
$$;
