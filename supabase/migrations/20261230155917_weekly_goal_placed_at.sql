-- Migration: the moment a session was placed, and two verdicts for the app
-- Description:
-- - a session placed on a day already passed starts the next week, unless it
--   was already done when it was placed. Only the days were compared: done on
--   the day the goal was saved, but after, it still ticked the day passed.
--   placed_at keeps the moment next to the day (placed_on), carried like it
--   from one version to the next
-- - that moment is compared with the end of the session (ended_at), or with its
--   recording (created_at) when it comes first:
--   - not with local_day (ADR 0006): a day cannot tell
--     two moments of the same day apart
--   - not with created_at alone: a session recorded late, after a failure or
--     offline, was done before its recording
--   - not with started_at, the end minus the active time: a session still
--     going on is not done
--   - ended_at comes from the clock of the phone, and placed_at from that of
--     the server. A phone ahead would put after the goal a session recorded
--     before it: once recorded, a session is done, whatever the phone says
-- - local_day still tells the week of a session, and placed_on whether a day
--   had passed
-- - the server says, the app no longer deduces (ADR 0005):
--   starts_next_week on a week, when its whole goal only starts the next one,
--   and is_hidden on a session, when the offer hides it
-- - additive for the app: two new keys, no signature it calls changes
-- - the ADRs are in the app repository

ALTER TABLE public.weekly_goal_sessions ADD COLUMN placed_at timestamptz;

-- The first version that placed it there on that day.
UPDATE public.weekly_goal_sessions gs
SET placed_at = (
  SELECT min(first_v.created_at)
  FROM public.weekly_goal_versions first_v
  JOIN public.weekly_goal_sessions first_gs ON first_gs.version_id = first_v.id
  WHERE first_v.user_id = v.user_id
    AND first_gs.weekday = gs.weekday
    AND first_gs.session_id = gs.session_id
    AND first_gs.placed_on = gs.placed_on
)
FROM public.weekly_goal_versions v
WHERE v.id = gs.version_id;

ALTER TABLE public.weekly_goal_sessions ALTER COLUMN placed_at SET NOT NULL;

COMMENT ON COLUMN public.weekly_goal_sessions.placed_at IS
    'The moment the session was placed on this weekday, on the server''s clock; copied from one version to the next with placed_on. Placed on a day already passed, the session counts that week only if it was already done at that moment.';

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
    HAVING count(*) > 2
  ) THEN
    RAISE EXCEPTION 'A weekly goal must hold at most two sessions on a weekday'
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

  -- A session placed twice on a weekday: each time keeps its own day and
  -- moment.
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

CREATE OR REPLACE FUNCTION public.remove_deleted_weekly_goal_sessions(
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
    version_id, position, weekday, session_id, session_name, program_name,
    placed_on, placed_at
  )
  SELECT
    v_version_id,
    gs.position,
    gs.weekday,
    gs.session_id,
    gs.session_name,
    gs.program_name,
    gs.placed_on,
    gs.placed_at
  FROM public.weekly_goal_sessions gs
  JOIN public.sessions s ON s.id = gs.session_id
  WHERE gs.version_id = v_previous_id;
END;
$$;

-- Dropped: what they return changes.
DROP FUNCTION public.weekly_goal_sessions_in_weeks(uuid, date, date);
DROP FUNCTION public.judged_training_weeks(uuid, date, date);

CREATE FUNCTION public.weekly_goal_sessions_in_weeks(
  p_user_id uuid,
  p_first_week date,
  p_last_week date
)
RETURNS TABLE (
  week_start date,
  id bigint,
  session_id bigint,
  session_name text,
  program_name text,
  "position" smallint,
  day date,
  placed_at timestamptz,
  placed_late boolean,
  has_joker boolean
)
LANGUAGE sql
STABLE
SET search_path = ''
AS $$
  -- Materialized: the version is looked up once per week.
  WITH week AS MATERIALIZED (
    SELECT
      first_days.day AS start,
      public.weekly_goal_version_on(p_user_id, first_days.day + 6) AS version_id
    FROM (
      SELECT p_first_week + 7 * w.index AS day
      FROM generate_series(0, (p_last_week - p_first_week) / 7) w(index)
    ) first_days
  )
  SELECT
    week.start,
    gs.id,
    gs.session_id,
    gs.session_name,
    gs.program_name,
    gs.position,
    placed.day,
    gs.placed_at,
    placed.day < gs.placed_on,
    j.day IS NOT NULL
  FROM week
  JOIN public.weekly_goal_sessions gs ON gs.version_id = week.version_id
  CROSS JOIN LATERAL (
    SELECT week.start
      + (gs.weekday - extract(isodow FROM week.start)::int + 7) % 7 AS day
  ) placed
  LEFT JOIN public.jokers j ON j.user_id = p_user_id AND j.day = placed.day;
$$;

COMMENT ON FUNCTION public.weekly_goal_sessions_in_weeks(uuid, date, date) IS
    'The sessions placed in each week from p_first_week to p_last_week, by the version of the goal that counts at its end, with the day each falls on, the moment it was placed, whether it was placed once that day had passed (placed_late) and whether that day has a Joker.';

CREATE OR REPLACE FUNCTION public.done_sessions_in_weeks(
  p_user_id uuid,
  p_first_week date,
  p_last_week date
)
RETURNS TABLE (
  week_start date,
  goal_session_id bigint,
  session_log_id bigint,
  done_day date,
  started_at timestamptz,
  session_id bigint,
  session_name text,
  program_name text
)
LANGUAGE plpgsql
STABLE
SET search_path = ''
AS $$
DECLARE
  v_done record;
  v_week date;
  v_ticked_ids bigint[];
BEGIN
  -- In the order they were done: what a session ticked never changes because
  -- of a later one.
  FOR v_done IN
    WITH places AS (
      SELECT
        gs.week_start,
        gs.session_id,
        array_agg(gs.id ORDER BY gs.day, gs.position) AS ids,
        array_agg(gs.day ORDER BY gs.day, gs.position) AS days,
        array_agg(gs.placed_at ORDER BY gs.day, gs.position) AS placed_at_moments,
        array_agg(gs.placed_late ORDER BY gs.day, gs.position) AS are_late,
        array_agg(gs.has_joker ORDER BY gs.day, gs.position) AS have_joker
      FROM public.weekly_goal_sessions_in_weeks(
        p_user_id, p_first_week, p_last_week
      ) gs
      GROUP BY gs.week_start, gs.session_id
    )
    SELECT done.*, places.*
    FROM (
      SELECT
        p_first_week + (sl.local_day - p_first_week) / 7 * 7 AS week,
        sl.id,
        sl.local_day,
        sl.started_at AS log_started_at,
        -- Whatever the clock of the phone, it was done once recorded.
        LEAST(sl.ended_at, sl.created_at) AS done_at,
        sl.session_id AS live_session_id,
        sl.session_id_at_recording,
        sl.session_name AS log_session_name,
        sl.program_name AS log_program_name
      FROM public.performed_session_logs(
        p_user_id, p_first_week, p_last_week + 6
      ) sl
    ) done
    LEFT JOIN places
      ON places.week_start = done.week
      AND places.session_id = done.session_id_at_recording
    ORDER BY done.local_day, done.log_started_at, done.id
  LOOP
    IF v_week IS DISTINCT FROM v_done.week THEN
      v_week := v_done.week;
      v_ticked_ids := '{}';
    END IF;

    goal_session_id := NULL;
    IF v_done.ids IS NOT NULL THEN
      SELECT place.id
      INTO goal_session_id
      FROM unnest(
        v_done.ids,
        v_done.days,
        v_done.placed_at_moments,
        v_done.are_late,
        v_done.have_joker
      ) WITH ORDINALITY place(id, day, placed_at, is_late, has_joker, rank)
      WHERE place.id <> ALL (v_ticked_ids)
        -- Placed on a day already passed, it only counts this week if it was
        -- already done at that moment.
        AND (NOT place.is_late OR v_done.done_at <= place.placed_at)
      ORDER BY
        place.day <> v_done.local_day,
        -- Excused, it is neither missed nor to come: the others first.
        place.has_joker,
        place.day > v_done.local_day,
        -- Among those of the days before, the missed ones first.
        place.day <= v_done.local_day AND place.is_late,
        place.rank
      LIMIT 1;

      IF FOUND THEN
        v_ticked_ids := v_ticked_ids || goal_session_id;
      END IF;
    END IF;

    week_start := v_done.week;
    session_log_id := v_done.id;
    done_day := v_done.local_day;
    started_at := v_done.log_started_at;
    session_id := v_done.live_session_id;
    session_name := v_done.log_session_name;
    program_name := v_done.log_program_name;
    RETURN NEXT;
  END LOOP;
END;
$$;

COMMENT ON FUNCTION public.done_sessions_in_weeks(uuid, date, date) IS
    'The sessions done in each week from p_first_week to p_last_week, with the placed session each makes done (goal_session_id): this very session, on any day of the week. Placed several times, a recorded session ticks that of its day first, then the oldest missed, then one placed on a day already passed (only if already done when it was placed), then the next to come; those of a day with a Joker come after all the others, but for that of its day. It ticks one at most; one that ticks none is an extra one.';

COMMENT ON FUNCTION public.training_week_sessions(uuid, date, date) IS
    'The sessions of each week from p_first_week to p_last_week, one row each: placed (done_day NULL when not done) or extra (planned_day NULL). starts_next_week: placed on a day already passed and not done when it was placed. is_excused: not done, on a day with a Joker. Neither is to be done this week.';

CREATE FUNCTION public.judged_training_weeks(
  p_user_id uuid,
  p_current_week date,
  p_today date
)
RETURNS TABLE (
  week_start date,
  done_count bigint,
  target_count bigint,
  extra_count bigint,
  verdict text,
  starts_next_week boolean,
  streak_length bigint
)
LANGUAGE sql
STABLE
SET search_path = ''
AS $$
  WITH first_week AS (
    -- The current one before the first goal, or when a phone ahead of this one
    -- saved it.
    SELECT LEAST(
      p_current_week,
      public.training_week_start(
        min(v.saved_on), extract(isodow FROM p_current_week)::int
      )
    ) AS start
    FROM public.weekly_goal_versions v
    WHERE v.user_id = p_user_id
  ),
  -- Materialized: read once, for all the weeks.
  sessions AS MATERIALIZED (
    SELECT s.*
    FROM first_week
    CROSS JOIN LATERAL public.training_week_sessions(
      p_user_id, first_week.start, p_current_week
    ) s
  ),
  counts AS (
    SELECT
      first_week.start + 7 * w.index AS week_start,
      count(*) FILTER (WHERE s.planned_day IS NOT NULL AND s.done_day IS NOT NULL) AS done,
      count(*) FILTER (
        WHERE s.planned_day IS NOT NULL AND NOT s.starts_next_week AND NOT s.is_excused
      ) AS target,
      count(*) FILTER (WHERE s.planned_day IS NULL AND s.done_day IS NOT NULL) AS extra,
      count(*) FILTER (WHERE s.is_excused) AS excused,
      count(*) FILTER (WHERE s.starts_next_week) AS starting_next_week
    FROM first_week
    CROSS JOIN LATERAL generate_series(
      0, (p_current_week - first_week.start) / 7
    ) w(index)
    LEFT JOIN sessions s ON s.week_start = first_week.start + 7 * w.index
    GROUP BY 1
  ),
  judged AS (
    SELECT
      c.*,
      CASE
        WHEN c.target = 0 AND c.excused = 0 THEN 'no_goal'
        WHEN c.target = 0 THEN 'excused'
        WHEN c.done = c.target THEN 'met'
        WHEN c.week_start + 6 < p_today THEN 'missed'
        ELSE 'in_progress'
      END AS verdict
    FROM counts c
  ),
  runs AS (
    SELECT
      j.*,
      count(*) FILTER (WHERE j.verdict = 'missed') OVER (ORDER BY j.week_start) AS run
    FROM judged j
  )
  SELECT
    r.week_start,
    r.done,
    r.target,
    r.extra,
    r.verdict,
    r.target = 0 AND r.excused = 0 AND r.starting_next_week > 0,
    CASE
      WHEN r.verdict = 'missed' THEN 0
      ELSE count(*) FILTER (WHERE r.verdict = 'met') OVER (PARTITION BY r.run)
    END
  FROM runs r;
$$;

COMMENT ON FUNCTION public.judged_training_weeks(uuid, date, date) IS
    'Every week of an athlete from that of their first goal to p_current_week, judged on p_today: its counts, its verdict, whether its whole goal only starts the next week (starts_next_week) and the length of the Semaines de suite it belongs to, that is the weeks met between two missed ones. A missed week belongs to none (0); a week without a goal, excused or in progress neither interrupts nor adds.';

CREATE OR REPLACE FUNCTION public.training_weeks_json(
  p_user_id uuid,
  p_current_week date,
  p_today date,
  p_first_visible_day date,
  p_first_week date,
  p_last_week date
)
RETURNS TABLE (week_start date, week jsonb)
LANGUAGE sql
STABLE
SET search_path = ''
AS $$
  WITH week_sessions AS MATERIALIZED (
    SELECT
      ws.*,
      COALESCE(ws.done_day < p_first_visible_day, false) AS is_hidden
    FROM public.training_week_sessions(p_user_id, p_first_week, p_last_week) ws
  ),
  -- What each day shows: a session on the day it was done, and a placed one on
  -- its planned day too, unless it is the same.
  day_sessions AS MATERIALIZED (
    SELECT ws.done_day AS day, 'done' AS state, ws.*
    FROM week_sessions ws
    WHERE ws.done_day IS NOT NULL
    UNION ALL
    SELECT
      ws.planned_day,
      CASE
        WHEN ws.done_day IS NOT NULL THEN 'done_another_day'
        WHEN ws.starts_next_week THEN 'starts_next_week'
        WHEN ws.is_excused THEN 'excused'
        WHEN ws.week_start + 6 < p_today THEN 'not_done'
        WHEN ws.planned_day = p_today THEN 'today'
        WHEN ws.planned_day > p_today THEN 'upcoming'
        ELSE 'to_catch_up'
      END,
      ws.*
    FROM week_sessions ws
    WHERE ws.planned_day IS DISTINCT FROM ws.done_day
      AND ws.planned_day IS NOT NULL
  )
  SELECT
    judged.week_start,
    jsonb_build_object(
      'days', (
        SELECT jsonb_agg(
          jsonb_build_object(
            'day', judged.week_start + d.index,
            'joker', (
              SELECT j.reason
              FROM public.jokers j
              WHERE j.user_id = p_user_id
                AND j.day = judged.week_start + d.index
            ),
            'sessions', COALESCE(
              (
                SELECT jsonb_agg(
                  jsonb_build_object(
                    'session_id', CASE WHEN NOT ds.is_hidden THEN s.id END,
                    'session_name', CASE WHEN NOT ds.is_hidden THEN ds.session_name END,
                    'program_id', CASE WHEN NOT ds.is_hidden THEN s.program_id END,
                    'program_name', CASE WHEN NOT ds.is_hidden THEN ds.program_name END,
                    'state', ds.state,
                    'planned_day', ds.planned_day,
                    'done_day', ds.done_day,
                    'session_log_id', CASE WHEN NOT ds.is_hidden THEN ds.session_log_id END,
                    'is_hidden', ds.is_hidden
                  )
                  ORDER BY
                    CASE WHEN ds.planned_day = ds.day THEN ds.position END NULLS LAST,
                    ds.started_at,
                    ds.session_log_id
                )
                FROM day_sessions ds
                -- NULL once the session is deleted: nothing to open any more.
                LEFT JOIN public.sessions s ON s.id = ds.session_id
                WHERE ds.day = judged.week_start + d.index
              ),
              '[]'::jsonb
            )
          )
          ORDER BY d.index
        )
        FROM generate_series(0, 6) d(index)
      ),
      'done_count', judged.done_count,
      'target_count', judged.target_count,
      'extra_count', judged.extra_count,
      'verdict', judged.verdict,
      'starts_next_week', judged.starts_next_week,
      'streak_length', judged.streak_length
    )
  FROM public.judged_training_weeks(p_user_id, p_current_week, p_today) judged
  WHERE judged.week_start BETWEEN p_first_week AND p_last_week;
$$;

COMMENT ON FUNCTION public.training_weeks_json(uuid, date, date, date, date, date) IS
    'The weeks of an athlete from p_first_week to p_last_week, in the one format every call returns: seven days with their Joker and their sessions, the count, the extra sessions, the verdict, whether the whole goal starts the next week and the length of the run. None before that of the first goal, but the current one. A placed session done on another day is listed on both. A session done before p_first_visible_day (NULL: no limit) keeps its days and its state only, and is told by is_hidden.';

-- Internal: called by SECURITY DEFINER functions owned by postgres.
REVOKE EXECUTE ON FUNCTION public.weekly_goal_sessions_in_weeks(uuid, date, date) FROM PUBLIC, anon, authenticated;
REVOKE EXECUTE ON FUNCTION public.judged_training_weeks(uuid, date, date) FROM PUBLIC, anon, authenticated;
