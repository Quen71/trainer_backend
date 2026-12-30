-- Migration: sessions placed on a day of the week already passed
-- Description:
-- - such a session starts the following week (state starts_next_week), unless
--   it was already done this week when it was placed: it is never to catch
--   up, and is not counted in what is to be done
-- - done on a later day than its placement, it still starts the following
--   week, and what was done is an extra session
-- - when every placed session starts the following week, the week is not
--   judged (verdict no_goal)
-- - additive for the app: a new state

CREATE OR REPLACE FUNCTION public.ticked_weekly_goal_sessions(
  p_user_id uuid,
  p_version_id bigint,
  p_week_start date
)
RETURNS TABLE (goal_session_id bigint, session_log_id bigint)
LANGUAGE plpgsql
STABLE
SET search_path = ''
AS $$
DECLARE
  v_done record;
  v_ticked_ids bigint[] := '{}';
BEGIN
  -- In the order they were done: what a session ticked never changes because
  -- of a later one.
  FOR v_done IN
    SELECT sl.id, sl.session_id_at_recording AS session_id, sl.local_day
    FROM public.performed_session_logs(p_user_id, p_week_start, p_week_start + 6) sl
    ORDER BY sl.local_day, sl.started_at, sl.id
  LOOP
    SELECT placed.id
    INTO goal_session_id
    FROM public.weekly_goal_sessions_in_week(p_version_id, p_week_start) placed
    WHERE placed.session_id = v_done.session_id
      AND placed.id <> ALL (v_ticked_ids)
      -- Placed on a day already passed, it only counts this week if it was
      -- already done by then.
      AND (placed.day >= placed.placed_on OR v_done.local_day <= placed.placed_on)
    ORDER BY
      placed.day <> v_done.local_day,
      placed.day > v_done.local_day,
      -- Among those of the days before, the missed ones first.
      placed.day <= v_done.local_day AND placed.day < placed.placed_on,
      placed.day,
      placed.position
    LIMIT 1;

    IF FOUND THEN
      session_log_id := v_done.id;
      v_ticked_ids := v_ticked_ids || goal_session_id;
      RETURN NEXT;
    END IF;
  END LOOP;
END;
$$;

COMMENT ON FUNCTION public.ticked_weekly_goal_sessions(uuid, bigint, date) IS
    'Which recorded session makes which placed session done in the week starting on p_week_start: this very session, on any day of the week. Placed several times, a recorded session ticks that of its day first, then the oldest missed, then one placed on a day already passed (only if done by the day it was placed on), then the next to come. It ticks one at most; those that tick none are the extra ones.';

CREATE OR REPLACE FUNCTION public.training_week_json(
  p_user_id uuid,
  p_week_start date,
  p_today date
)
RETURNS jsonb
LANGUAGE sql
STABLE
SET search_path = ''
AS $$
  WITH version AS (
    SELECT public.weekly_goal_version_on(p_user_id, p_week_start + 6) AS id
  ),
  placed AS (
    SELECT gs.*, ticked.session_log_id
    FROM version
    CROSS JOIN LATERAL public.weekly_goal_sessions_in_week(
      version.id, p_week_start
    ) gs
    LEFT JOIN public.ticked_weekly_goal_sessions(
      p_user_id, version.id, p_week_start
    ) ticked ON ticked.goal_session_id = gs.id
  ),
  -- The placed sessions, done or not, and the extra ones.
  week_sessions AS (
    SELECT
      placed.day AS planned_day,
      placed.position,
      done.id IS NULL AND placed.day < placed.placed_on AS starts_next_week,
      done.id AS session_log_id,
      done.local_day AS done_day,
      done.started_at,
      COALESCE(done.session_id, placed.session_id) AS session_id,
      COALESCE(done.session_name, placed.session_name) AS session_name,
      COALESCE(done.program_name, placed.program_name) AS program_name
    FROM placed
    FULL JOIN public.performed_session_logs(
      p_user_id, p_week_start, p_week_start + 6
    ) done ON done.id = placed.session_log_id
  ),
  -- What each day shows: a session on the day it was done, and a placed one on
  -- its planned day too, unless it is the same.
  day_sessions AS (
    SELECT ws.done_day AS day, 'done' AS state, ws.*
    FROM week_sessions ws
    WHERE ws.done_day IS NOT NULL
    UNION ALL
    SELECT
      ws.planned_day,
      CASE
        WHEN ws.done_day IS NOT NULL THEN 'done_another_day'
        WHEN ws.starts_next_week THEN 'starts_next_week'
        WHEN ws.planned_day = p_today THEN 'today'
        WHEN ws.planned_day > p_today THEN 'upcoming'
        ELSE 'to_catch_up'
      END,
      ws.*
    FROM week_sessions ws
    WHERE ws.planned_day IS DISTINCT FROM ws.done_day
      AND ws.planned_day IS NOT NULL
  ),
  counts AS (
    SELECT
      count(*) FILTER (WHERE planned_day IS NOT NULL AND NOT starts_next_week) AS target,
      count(*) FILTER (WHERE planned_day IS NOT NULL AND done_day IS NOT NULL) AS done,
      count(*) FILTER (WHERE planned_day IS NULL) AS extra
    FROM week_sessions
  )
  SELECT jsonb_build_object(
    'days', (
      SELECT jsonb_agg(
        jsonb_build_object(
          'day', p_week_start + d.index,
          'sessions', COALESCE(
            (
              SELECT jsonb_agg(
                jsonb_build_object(
                  'session_id', s.id,
                  'session_name', ds.session_name,
                  'program_id', s.program_id,
                  'program_name', ds.program_name,
                  'state', ds.state,
                  'planned_day', ds.planned_day,
                  'done_day', ds.done_day,
                  'session_log_id', ds.session_log_id
                )
                ORDER BY
                  CASE WHEN ds.planned_day = ds.day THEN ds.position END NULLS LAST,
                  ds.started_at,
                  ds.session_log_id
              )
              FROM day_sessions ds
              -- NULL once the session is deleted: nothing to open any more.
              LEFT JOIN public.sessions s ON s.id = ds.session_id
              WHERE ds.day = p_week_start + d.index
            ),
            '[]'::jsonb
          )
        )
        ORDER BY d.index
      )
      FROM generate_series(0, 6) d(index)
    ),
    'done_count', counts.done,
    'target_count', counts.target,
    'extra_count', counts.extra,
    'verdict', CASE
      WHEN counts.target = 0 THEN 'no_goal'
      WHEN counts.done = counts.target THEN 'met'
      ELSE 'in_progress'
    END
  )
  FROM counts;
$$;

COMMENT ON FUNCTION public.training_week_json(uuid, date, date) IS
    'One week of an athlete, starting on p_week_start and judged on p_today, in the one format every call returns: its seven days with their sessions, the count, the extra sessions and the verdict. A placed session done on another day is listed on both. One placed on a day already passed and not done by then starts the next week: it is not counted, and when all are so, the verdict is no_goal.';
