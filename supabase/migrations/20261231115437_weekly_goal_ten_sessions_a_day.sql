-- Migration: up to ten sessions on a weekday in the weekly goal
-- Description:
-- - set_weekly_goal took two sessions a weekday at most. An athlete may place
--   more: stretching in the morning, a warm-up, then a session. Ten is a
--   safeguard
-- - the rules of the week do not change: every placed session counts in it
-- - compatible with the installed app, which stops at two by itself

CREATE OR REPLACE FUNCTION public.set_weekly_goal(
  p_sessions jsonb,
  p_today date,
  p_first_weekday integer
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
  v_user_id uuid := auth.uid();
  v_today date := public.athlete_today(p_today);
  v_previous_id bigint;
  v_version_id bigint;
  v_missing_ids jsonb;
BEGIN
  IF COALESCE(jsonb_array_length(p_sessions), 0) = 0 THEN
    RAISE EXCEPTION 'A weekly goal must hold at least one session'
      USING ERRCODE = '22023';
  END IF;

  IF EXISTS (
    SELECT 1
    FROM jsonb_array_elements(p_sessions) sent
    GROUP BY sent->>'weekday'
    HAVING count(*) > 10
  ) THEN
    RAISE EXCEPTION 'A weekly goal must hold at most ten sessions on a weekday'
      USING ERRCODE = '22023';
  END IF;

  PERFORM public.lock_weekly_goal(v_user_id);

  -- Another athlete's session reads as missing: its existence is not revealed.
  SELECT jsonb_agg(DISTINCT (sent->>'session_id')::bigint)
  INTO v_missing_ids
  FROM jsonb_array_elements(p_sessions) sent
  WHERE NOT EXISTS (
    SELECT 1
    FROM public.sessions s
    JOIN public.programs p ON p.id = s.program_id
    WHERE s.id = (sent->>'session_id')::bigint
      AND p.user_id = v_user_id
  );

  IF v_missing_ids IS NOT NULL THEN
    RAISE EXCEPTION 'WEEKLY_GOAL_SESSION_NOT_FOUND: session not found'
      USING ERRCODE = 'P0002', DETAIL = v_missing_ids::text;
  END IF;

  v_previous_id := public.weekly_goal_version_on(v_user_id, 'infinity');

  INSERT INTO public.weekly_goal_versions (user_id, saved_on)
  VALUES (v_user_id, v_today)
  RETURNING id INTO v_version_id;

  -- A session placed several times on a weekday: each time keeps its own day
  -- and moment.
  INSERT INTO public.weekly_goal_sessions (
    version_id, position, weekday, session_id, session_name, program_name,
    placed_on, placed_at
  )
  SELECT
    v_version_id,
    sent.position,
    sent.weekday,
    s.id,
    s.name,
    p.name,
    COALESCE(previous.placed_on, v_today),
    COALESCE(previous.placed_at, now())
  FROM (
    SELECT
      e.position,
      (e.placement->>'weekday')::smallint AS weekday,
      (e.placement->>'session_id')::bigint AS session_id,
      row_number() OVER (
        PARTITION BY e.placement->>'weekday', e.placement->>'session_id'
        ORDER BY e.position
      ) AS turn
    FROM jsonb_array_elements(p_sessions) WITH ORDINALITY e(placement, position)
  ) sent
  JOIN public.sessions s ON s.id = sent.session_id
  JOIN public.programs p ON p.id = s.program_id
  LEFT JOIN (
    SELECT
      gs.weekday,
      gs.session_id,
      gs.placed_on,
      gs.placed_at,
      row_number() OVER (
        PARTITION BY gs.weekday, gs.session_id ORDER BY gs.placed_at, gs.position
      ) AS turn
    FROM public.weekly_goal_sessions gs
    WHERE gs.version_id = v_previous_id
  ) previous USING (weekday, session_id, turn);

  RETURN public.get_training_week(p_today, p_first_weekday);
END;
$$;

COMMENT ON FUNCTION public.set_weekly_goal(jsonb, date, integer) IS
    'Saves the whole Objectif de la semaine of the signed-in athlete as a new version, all or nothing, and returns get_training_week. p_sessions: [{"weekday": 1 to 7, "session_id": …}], in the order of placement. Refuses an empty goal, more than ten sessions on a weekday, and sessions missing or another athlete''s (WEEKLY_GOAL_SESSION_NOT_FOUND, their IDs as a JSON array in the detail).';

COMMENT ON COLUMN public.weekly_goal_sessions.position IS
    'Order of placement in the whole goal; it orders the sessions of a weekday.';
