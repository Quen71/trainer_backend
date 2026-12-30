-- Migration: Prochaine séance in the training week
-- Description:
-- - get_training_week, and so set_weekly_goal, also returns next_sessions: the
--   nearest placed session, today included, that is neither done nor excused;
--   once nothing is left in the current week, one of the next week
-- - both sessions of today when two are left, in the order they were placed;
--   for a later day, only the first
-- - additive for the app: one new key

CREATE FUNCTION public.next_training_sessions_json(
  p_user_id uuid,
  p_current_week date,
  p_today date
)
RETURNS jsonb
LANGUAGE sql
STABLE
SET search_path = ''
AS $$
  WITH to_do AS (
    SELECT
      ws.planned_day,
      s.id AS session_id,
      ws.session_name,
      s.program_id,
      ws.program_name,
      row_number() OVER (ORDER BY ws.planned_day, ws.position) AS rank
    FROM public.training_week_sessions(
      p_user_id, p_current_week, p_current_week + 7
    ) ws
    -- A session deleted directly, not by the calls that update the goal, stays
    -- placed: there is nothing to open any more.
    JOIN public.sessions s ON s.id = ws.session_id
    WHERE ws.planned_day >= p_today
      AND ws.done_day IS NULL
      AND NOT ws.starts_next_week
      AND NOT ws.is_excused
  )
  SELECT COALESCE(
    jsonb_agg(
      jsonb_build_object(
        'day', t.planned_day,
        'session_id', t.session_id,
        'session_name', t.session_name,
        'program_id', t.program_id,
        'program_name', t.program_name
      )
      ORDER BY t.rank
    ),
    '[]'::jsonb
  )
  FROM to_do t
  WHERE t.planned_day = p_today OR t.rank = 1;
$$;

COMMENT ON FUNCTION public.next_training_sessions_json(uuid, date, date) IS
    'The Prochaine séance of an athlete on p_today, in the week that starts on p_current_week or in the next one: the placed sessions of today still to do, in the order they were placed, otherwise the first one of the following days. Never a session missed, already done, excused by a Joker or deleted.';

CREATE OR REPLACE FUNCTION public.get_training_week(p_today date, p_first_weekday integer)
RETURNS jsonb
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
  v_user_id uuid := auth.uid();
  v_today date := public.athlete_today(p_today);
  v_current_week date;
  v_history_days int := (
    public.get_user_subscription_summary(v_user_id)->'limits'->>'history_days'
  )::int;
  v_goal jsonb;
  v_week jsonb;
  v_past_weeks jsonb;
BEGIN
  IF p_first_weekday IS NULL OR p_first_weekday NOT BETWEEN 1 AND 7 THEN
    RAISE EXCEPTION 'The first weekday must be from 1 (Monday) to 7 (Sunday)'
      USING ERRCODE = '22023';
  END IF;

  v_current_week := public.training_week_start(v_today, p_first_weekday);

  -- The last one saved, even dated of the next day by a phone that has since
  -- moved to another time zone.
  v_goal := public.weekly_goal_json(
    public.weekly_goal_version_on(v_user_id, 'infinity')
  );

  SELECT
    jsonb_agg(w.week) FILTER (WHERE w.week_start = v_current_week)->0,
    COALESCE(
      jsonb_agg(w.week ORDER BY w.week_start DESC)
        FILTER (WHERE w.week_start < v_current_week),
      '[]'::jsonb
    )
  INTO v_week, v_past_weeks
  FROM public.training_weeks_json(
    v_user_id,
    v_current_week,
    v_today,
    v_today - v_history_days,
    v_current_week - 4 * 7,
    v_current_week
  ) w;

  RETURN jsonb_build_object(
    'today', v_today,
    'goal', v_goal,
    'current_week', v_week,
    'past_weeks', v_past_weeks,
    'streak', CASE WHEN v_goal IS NOT NULL THEN v_week->'streak_length' END,
    'next_sessions', CASE
      WHEN v_goal IS NOT NULL
        THEN public.next_training_sessions_json(v_user_id, v_current_week, v_today)
      ELSE '[]'::jsonb
    END,
    'has_program', EXISTS (
      SELECT 1 FROM public.programs p WHERE p.user_id = v_user_id
    )
  );
END;
$$;

COMMENT ON FUNCTION public.get_training_week(date, integer) IS
    'The Objectif de la semaine of the signed-in athlete (NULL without one), their current week, their last four finished weeks since the first goal, the most recent first, their Semaines de suite (NULL without a goal), their Prochaine séance (empty without a goal) and whether they have a program. Beyond the history_days of the offer, a session done comes without its name nor its note; the Semaines de suite count the whole history. p_today is the date on the phone, used as athlete_today tells; p_first_weekday the first day of the week there, ISO, 1 to 7.';

-- Internal: called by SECURITY DEFINER functions owned by postgres.
REVOKE EXECUTE ON FUNCTION public.next_training_sessions_json(uuid, date, date) FROM PUBLIC, anon, authenticated;
