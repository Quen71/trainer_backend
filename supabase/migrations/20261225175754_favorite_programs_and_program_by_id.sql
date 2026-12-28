-- Migration: Every favorite program, and one program by its ID
-- Description:
-- - get_favorite_programs: every favorite of the signed-in athlete, whole, the
--   most recent program first, without pagination. The You screen took them
--   from the 10 programs already loaded, and missed the older ones
-- - get_program: one program of the signed-in athlete by its ID, for a program
--   the app has not loaded
-- - both build a program with get_full_program_by_id, as get_user_programs
--   does. That function reads any program: the owner is checked here

CREATE OR REPLACE FUNCTION public.get_favorite_programs()
RETURNS jsonb
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = 'public', 'pg_temp'
AS $$
  SELECT COALESCE(
    jsonb_agg(
      public.get_full_program_by_id(p.id)
      ORDER BY p.created_at DESC, p.id DESC
    ),
    '[]'::jsonb
  )
  FROM public.programs p
  JOIN public.favorite_programs fp
    ON fp.program_id = p.id
   AND fp.user_id = p.user_id
  WHERE p.user_id = auth.uid();
$$;

COMMENT ON FUNCTION public.get_favorite_programs() IS
    'Every favorite program of the signed-in athlete, whole, as get_user_programs returns it, the most recent program first (the date it was marked does not count). An empty array without a favorite.';

CREATE OR REPLACE FUNCTION public.get_program(p_program_id bigint)
RETURNS jsonb
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = 'public', 'pg_temp'
AS $$
BEGIN
  -- Another athlete's program reads as missing: its existence is not revealed.
  IF NOT EXISTS (
    SELECT 1
    FROM public.programs p
    WHERE p.id = p_program_id
      AND p.user_id = auth.uid()
  ) THEN
    RAISE EXCEPTION 'PROGRAM_NOT_FOUND: program not found'
      USING ERRCODE = 'P0002';
  END IF;

  RETURN public.get_full_program_by_id(p_program_id);
END;
$$;

COMMENT ON FUNCTION public.get_program(bigint) IS
    'One program of the signed-in athlete, whole, as get_user_programs returns it. A missing program and another athlete''s raise the same error (PROGRAM_NOT_FOUND).';

REVOKE EXECUTE ON FUNCTION public.get_favorite_programs() FROM PUBLIC, anon;
REVOKE EXECUTE ON FUNCTION public.get_program(bigint) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.get_favorite_programs() TO authenticated;
GRANT EXECUTE ON FUNCTION public.get_program(bigint) TO authenticated;
