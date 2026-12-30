-- Migration: finished weeks, Jokers in the computation, Semaines de suite
-- Description:
-- - jokers: the days an athlete excuses, with their reason. The computation
--   knows them; saving one comes with set_jokers. One taken back is deleted,
--   never marked: the privacy policy promises it
-- - every week is judged from the first goal on, each on the last version of
--   the goal saved by its end; still no week is stored (ADR 0007 in the app
--   repository). New verdicts: missed, excused. New states: not_done, excused
-- - Semaines de suite: the weeks met since the first goal, interrupted by a
--   missed week only. Each week carries the length of the run it belongs to
-- - get_training_week also returns the last four finished weeks and the
--   Semaines de suite; what the offer hides (history_days) is not returned:
--   a session done keeps its day and its tick, without its name nor its note
-- - the rules of a week read a whole range of weeks at once: they judge
--   several years in one call, where one query per week and per session done
--   would not hold. The functions that read one week are replaced
-- - additive for the app: new keys, new states and new verdicts

CREATE TABLE public.jokers (
  user_id uuid NOT NULL REFERENCES public.profiles (id) ON DELETE CASCADE,
  day date NOT NULL,
  reason text NOT NULL
    CHECK (reason IN ('vacation', 'work', 'family', 'rest', 'other')),
  PRIMARY KEY (user_id, day)
);

COMMENT ON TABLE public.jokers IS
    'The days an athlete excuses: a Joker excuses the sessions placed on its day, whichever they are. It stays on its day when the goal changes.';
COMMENT ON COLUMN public.jokers.reason IS
    'Vacances, Travail, Famille, Repos or Autre. None is about health.';

ALTER TABLE public.jokers ENABLE ROW LEVEL SECURITY;

REVOKE ALL ON public.jokers FROM PUBLIC, anon, authenticated;
GRANT SELECT, DELETE ON public.jokers TO authenticated;

CREATE POLICY "Users can view their own jokers."
ON public.jokers
FOR SELECT
TO authenticated
USING (auth.uid() = user_id);

CREATE POLICY "Users can delete their own jokers."
ON public.jokers
FOR DELETE
TO authenticated
USING (auth.uid() = user_id);

-- Rules, one function each. Weeks are named by their first day; a range of
-- weeks goes from the first day of its first week to that of its last one.

DROP FUNCTION public.training_week_json(uuid, date, date);
DROP FUNCTION public.ticked_weekly_goal_sessions(uuid, bigint, date);
DROP FUNCTION public.weekly_goal_sessions_in_week(bigint, date);

-- Same rule, asked otherwise. PostgreSQL expects a thousand performed elements
-- per exercise, so one found at once, and read whole tables for each session.
-- OFFSET 0 makes it find the exercises of a session by their indexes first.
CREATE OR REPLACE FUNCTION public.performed_session_logs(p_user_id uuid, p_from date, p_to date)
RETURNS SETOF public.session_logs
LANGUAGE sql
STABLE
SET search_path = ''
AS $$
  SELECT sl.*
  FROM public.session_logs sl
  WHERE sl.user_id = p_user_id
    AND sl.local_day BETWEEN p_from AND p_to
    AND EXISTS (
      SELECT 1
      FROM (
        SELECT el.performance
        FROM public.round_logs rl
        JOIN public.exercises_logs el ON el.round_log_id = rl.id
        WHERE rl.session_log_id = sl.id
        OFFSET 0
      ) exercise
      CROSS JOIN LATERAL public.performed_elements(sl.session_type, exercise.performance) e
    );
$$;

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
  placed_on date,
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
    gs.placed_on,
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
    'The sessions placed in each week from p_first_week to p_last_week, by the version of the goal that counts at its end, with the day each falls on, whether it was placed once that day had passed (placed_late) and whether that day has a Joker.';

CREATE FUNCTION public.done_sessions_in_weeks(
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
        array_agg(gs.placed_on ORDER BY gs.day, gs.position) AS placed_on_days,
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
        v_done.placed_on_days,
        v_done.are_late,
        v_done.have_joker
      ) WITH ORDINALITY place(id, day, placed_on, is_late, has_joker, rank)
      WHERE place.id <> ALL (v_ticked_ids)
        -- Placed on a day already passed, it only counts this week if it was
        -- already done by then.
        AND (NOT place.is_late OR v_done.local_day <= place.placed_on)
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
    'The sessions done in each week from p_first_week to p_last_week, with the placed session each makes done (goal_session_id): this very session, on any day of the week. Placed several times, a recorded session ticks that of its day first, then the oldest missed, then one placed on a day already passed (only if done by the day it was placed on), then the next to come; those of a day with a Joker come after all the others, but for that of its day. It ticks one at most; one that ticks none is an extra one.';

CREATE FUNCTION public.training_week_sessions(
  p_user_id uuid,
  p_first_week date,
  p_last_week date
)
RETURNS TABLE (
  week_start date,
  planned_day date,
  "position" smallint,
  session_log_id bigint,
  done_day date,
  started_at timestamptz,
  session_id bigint,
  session_name text,
  program_name text,
  starts_next_week boolean,
  is_excused boolean
)
LANGUAGE sql
STABLE
SET search_path = ''
AS $$
  SELECT
    COALESCE(placed.week_start, done.week_start),
    placed.day,
    placed.position,
    done.session_log_id,
    done.done_day,
    done.started_at,
    COALESCE(done.session_id, placed.session_id),
    COALESCE(done.session_name, placed.session_name),
    COALESCE(done.program_name, placed.program_name),
    done.session_log_id IS NULL AND placed.placed_late,
    done.session_log_id IS NULL AND placed.has_joker AND NOT placed.placed_late
  FROM public.weekly_goal_sessions_in_weeks(
    p_user_id, p_first_week, p_last_week
  ) placed
  FULL JOIN public.done_sessions_in_weeks(
    p_user_id, p_first_week, p_last_week
  ) done
    ON done.week_start = placed.week_start
    AND done.goal_session_id = placed.id;
$$;

COMMENT ON FUNCTION public.training_week_sessions(uuid, date, date) IS
    'The sessions of each week from p_first_week to p_last_week, one row each: placed (done_day NULL when not done) or extra (planned_day NULL). starts_next_week: placed on a day already passed and not done by then. is_excused: not done, on a day with a Joker. Neither is to be done this week.';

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
      count(*) FILTER (WHERE s.is_excused) AS excused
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
    CASE
      WHEN r.verdict = 'missed' THEN 0
      ELSE count(*) FILTER (WHERE r.verdict = 'met') OVER (PARTITION BY r.run)
    END
  FROM runs r;
$$;

COMMENT ON FUNCTION public.judged_training_weeks(uuid, date, date) IS
    'Every week of an athlete from that of their first goal to p_current_week, judged on p_today: its counts, its verdict and the length of the Semaines de suite it belongs to, that is the weeks met between two missed ones. A missed week belongs to none (0); a week without a goal, excused or in progress neither interrupts nor adds.';

CREATE FUNCTION public.training_weeks_json(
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
                    'session_log_id', CASE WHEN NOT ds.is_hidden THEN ds.session_log_id END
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
      'streak_length', judged.streak_length
    )
  FROM public.judged_training_weeks(p_user_id, p_current_week, p_today) judged
  WHERE judged.week_start BETWEEN p_first_week AND p_last_week;
$$;

COMMENT ON FUNCTION public.training_weeks_json(uuid, date, date, date, date, date) IS
    'The weeks of an athlete from p_first_week to p_last_week, in the one format every call returns: seven days with their Joker and their sessions, the count, the extra sessions, the verdict and the length of the run. None before that of the first goal, but the current one. A placed session done on another day is listed on both. A session done before p_first_visible_day (NULL: no limit) keeps its days and its state only.';

-- Calls ----------------------------------------------------------------------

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
    'has_program', EXISTS (
      SELECT 1 FROM public.programs p WHERE p.user_id = v_user_id
    )
  );
END;
$$;

COMMENT ON FUNCTION public.get_training_week(date, integer) IS
    'The Objectif de la semaine of the signed-in athlete (NULL without one), their current week, their last four finished weeks since the first goal, the most recent first, their Semaines de suite (NULL without a goal) and whether they have a program. Beyond the history_days of the offer, a session done comes without its name nor its note; the Semaines de suite count the whole history. p_today is the date on the phone, used as athlete_today tells; p_first_weekday the first day of the week there, ISO, 1 to 7.';

-- Internal: called by SECURITY DEFINER functions owned by postgres.
REVOKE EXECUTE ON FUNCTION public.weekly_goal_sessions_in_weeks(uuid, date, date) FROM PUBLIC, anon, authenticated;
REVOKE EXECUTE ON FUNCTION public.done_sessions_in_weeks(uuid, date, date) FROM PUBLIC, anon, authenticated;
REVOKE EXECUTE ON FUNCTION public.training_week_sessions(uuid, date, date) FROM PUBLIC, anon, authenticated;
REVOKE EXECUTE ON FUNCTION public.judged_training_weeks(uuid, date, date) FROM PUBLIC, anon, authenticated;
REVOKE EXECUTE ON FUNCTION public.training_weeks_json(uuid, date, date, date, date, date) FROM PUBLIC, anon, authenticated;
