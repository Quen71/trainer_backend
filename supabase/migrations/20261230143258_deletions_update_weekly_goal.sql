-- Migration: deleting a session or a program updates the Objectif de la semaine
-- Description:
-- - remove_deleted_weekly_goal_sessions: writes the goal again without the
--   sessions that no longer exist, as a new version. The weeks that have
--   ended keep theirs. Without any session left, the version is empty: it is
--   the only way to empty a goal
-- - delete_session_from_program and delete_program take the phone's date,
--   optional: without it, the day in Paris (athlete_today). They update the
--   goal in their transaction, all or nothing; the rest of their text is
--   unchanged
-- - dropped and created again rather than overloaded: with two functions, the
--   call of the installed app, the ID alone, would be ambiguous. That call
--   and the answers stay the same

CREATE FUNCTION public.remove_deleted_weekly_goal_sessions(
  p_user_id uuid,
  p_today date
)
RETURNS void
LANGUAGE plpgsql
SET search_path = ''
AS $$
DECLARE
  v_previous_id bigint := public.weekly_goal_version_on(p_user_id, 'infinity');
  v_version_id bigint;
BEGIN
  IF NOT EXISTS (
    SELECT 1
    FROM public.weekly_goal_sessions gs
    WHERE gs.version_id = v_previous_id
      AND NOT EXISTS (SELECT 1 FROM public.sessions s WHERE s.id = gs.session_id)
  ) THEN
    RETURN;
  END IF;

  INSERT INTO public.weekly_goal_versions (user_id, saved_on)
  VALUES (p_user_id, p_today)
  RETURNING id INTO v_version_id;

  INSERT INTO public.weekly_goal_sessions (
    version_id, position, weekday, session_id, session_name, program_name, placed_on
  )
  SELECT
    v_version_id,
    gs.position,
    gs.weekday,
    gs.session_id,
    gs.session_name,
    gs.program_name,
    gs.placed_on
  FROM public.weekly_goal_sessions gs
  JOIN public.sessions s ON s.id = gs.session_id
  WHERE gs.version_id = v_previous_id;
END;
$$;

COMMENT ON FUNCTION public.remove_deleted_weekly_goal_sessions(uuid, date) IS
    'Saves the current goal without its sessions that no longer exist, as a new version dated p_today (a day from athlete_today), empty when none is left. Does nothing when they all exist. To be called after the deletion, in its transaction, which must have called lock_weekly_goal first.';

REVOKE EXECUTE ON FUNCTION public.remove_deleted_weekly_goal_sessions(uuid, date)
  FROM PUBLIC, anon, authenticated;

DROP FUNCTION public.delete_session_from_program(integer);

CREATE FUNCTION public.delete_session_from_program(
    p_session_id integer,
    p_today date DEFAULT NULL
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, pg_temp
AS $$
DECLARE
    v_program_id INT;
    v_user_id UUID := auth.uid();
    session_count INT;
BEGIN
    PERFORM public.lock_weekly_goal(v_user_id);

    -- Find the program_id for the session to be deleted and verify ownership
    SELECT program_id INTO v_program_id
    FROM sessions s
    JOIN programs p ON s.program_id = p.id
    WHERE s.id = p_session_id AND p.user_id = v_user_id;

    IF v_program_id IS NULL THEN
        RAISE EXCEPTION 'Session not found or access denied';
    END IF;

    -- Check if it's the last session in the program
    SELECT COUNT(*) INTO session_count
    FROM sessions
    WHERE program_id = v_program_id;

    IF session_count <= 1 THEN
        RAISE EXCEPTION 'Cannot delete the last session of a program.';
    END IF;

    -- Delete the session (cascades to session_exercises and exercise_progressions)
    DELETE FROM sessions WHERE id = p_session_id;

    PERFORM public.remove_deleted_weekly_goal_sessions(
        v_user_id, public.athlete_today(p_today)
    );

    -- Re-order the remaining sessions
    WITH ranked_sessions AS (
        SELECT
            id,
            ROW_NUMBER() OVER (ORDER BY order_in_program) as new_order
        FROM sessions
        WHERE program_id = v_program_id
    )
    UPDATE sessions s
    SET order_in_program = rs.new_order
    FROM ranked_sessions rs
    WHERE s.id = rs.id;

    -- Return the complete updated program data using the helper function
    RETURN (
       SELECT get_full_program_by_id(v_program_id)
    );
END;
$$;

COMMENT ON FUNCTION public.delete_session_from_program(integer, date) IS
    'Deletes a session of the signed-in athlete, unless it is the last of its program, and takes it out of their Objectif de la semaine in the same operation. Returns the updated program. p_today is the date on the phone, used as athlete_today tells; without it, the day in Paris.';

REVOKE EXECUTE ON FUNCTION public.delete_session_from_program(integer, date) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.delete_session_from_program(integer, date) TO authenticated;

DROP FUNCTION public.delete_program(integer);

CREATE FUNCTION public.delete_program(
    p_program_id integer,
    p_today date DEFAULT NULL
)
RETURNS integer
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, pg_temp
AS $$
DECLARE
    deleted_id INT;
    v_user_id UUID := auth.uid();
BEGIN
    PERFORM public.lock_weekly_goal(v_user_id);

    DELETE FROM programs
    WHERE id = p_program_id AND user_id = v_user_id
    RETURNING id INTO deleted_id;

    IF deleted_id IS NULL THEN
        RAISE EXCEPTION 'Program not found or access denied';
    END IF;

    PERFORM public.remove_deleted_weekly_goal_sessions(
        v_user_id, public.athlete_today(p_today)
    );

    RETURN deleted_id;
END;
$$;

COMMENT ON FUNCTION public.delete_program(integer, date) IS
    'Deletes a program of the signed-in athlete with its sessions, and takes them out of their Objectif de la semaine in the same operation. Returns its ID. p_today is the date on the phone, used as athlete_today tells; without it, the day in Paris.';

REVOKE EXECUTE ON FUNCTION public.delete_program(integer, date) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.delete_program(integer, date) TO authenticated;
