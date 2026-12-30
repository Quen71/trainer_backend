-- Migration: Objectif de la semaine and current training week
-- Description:
-- - weekly_goal_versions: every version of an athlete's goal, with the local
--   day it was saved on. No week is stored: each one is computed at reading,
--   on the last version saved by its end (ADR 0007 in the app repository)
-- - weekly_goal_sessions: the sessions a version places on the weekdays. Each
--   keeps the ID of its session without a foreign key, its last known names
--   (two triggers follow the renames, so that they are still known once the
--   session is deleted) and the day it was placed on
-- - set_weekly_goal: saves the whole goal, all or nothing, and returns the
--   week up to date
-- - get_training_week: the goal, the current week and whether the athlete has
--   a program. The server judges (ADR 0005), the app only shows
-- - one internal function per rule, so that a rule is corrected in one place
-- - an athlete reads and deletes their own versions directly, as they do their
--   programs and notes, but only set_weekly_goal writes them: the day of a
--   version cannot be forged
-- - additive: nothing the app already installed calls is changed

CREATE TABLE public.weekly_goal_versions (
  id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  user_id uuid NOT NULL REFERENCES public.profiles (id) ON DELETE CASCADE,
  saved_on date NOT NULL,
  created_at timestamptz NOT NULL DEFAULT now()
);

COMMENT ON TABLE public.weekly_goal_versions IS
    'Every version of the Objectif de la semaine of an athlete, never changed once saved. Among those that count for a day, the last one saved (highest id) prevails. A version without any session: the goal was emptied.';
COMMENT ON COLUMN public.weekly_goal_versions.saved_on IS
    'The athlete''s local day at saving (athlete_today).';

CREATE INDEX weekly_goal_versions_user_id_idx
  ON public.weekly_goal_versions (user_id, id DESC);

CREATE TABLE public.weekly_goal_sessions (
  id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  version_id bigint NOT NULL REFERENCES public.weekly_goal_versions (id) ON DELETE CASCADE,
  position smallint NOT NULL,
  weekday smallint NOT NULL CHECK (weekday BETWEEN 1 AND 7),
  session_id bigint NOT NULL,
  session_name text NOT NULL,
  program_name text NOT NULL,
  placed_on date NOT NULL,
  UNIQUE (version_id, position)
);

COMMENT ON TABLE public.weekly_goal_sessions IS
    'The sessions a version of the Objectif de la semaine places on the weekdays, one or two per weekday.';
COMMENT ON COLUMN public.weekly_goal_sessions.position IS
    'Order of placement in the whole goal; it orders the two sessions of a weekday.';
COMMENT ON COLUMN public.weekly_goal_sessions.weekday IS
    'ISO weekday, from 1 (Monday) to 7 (Sunday), whatever the first day of the athlete''s week.';
COMMENT ON COLUMN public.weekly_goal_sessions.session_id IS
    'The program session. Not a link: it may name a session that no longer exists, hence no foreign key.';
COMMENT ON COLUMN public.weekly_goal_sessions.session_name IS
    'The current name of the session, or the last one known once it is deleted. Kept up to date by keep_weekly_goal_session_name.';
COMMENT ON COLUMN public.weekly_goal_sessions.program_name IS
    'The current name of its program, or the last one known. Kept up to date by keep_weekly_goal_program_name.';
COMMENT ON COLUMN public.weekly_goal_sessions.placed_on IS
    'The local day the session was placed on this weekday; copied from one version to the next as long as it stays there.';

CREATE INDEX weekly_goal_sessions_session_id_idx
  ON public.weekly_goal_sessions (session_id);

-- The sessions of a week are found by their local day.
CREATE INDEX idx_session_logs_user_local_day
  ON public.session_logs (user_id, local_day);

ALTER TABLE public.weekly_goal_versions ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.weekly_goal_sessions ENABLE ROW LEVEL SECURITY;

REVOKE ALL ON public.weekly_goal_versions, public.weekly_goal_sessions
  FROM PUBLIC, anon, authenticated;
GRANT SELECT, DELETE ON public.weekly_goal_versions TO authenticated;
GRANT SELECT ON public.weekly_goal_sessions TO authenticated;

CREATE POLICY "Users can view their own weekly goals."
ON public.weekly_goal_versions
FOR SELECT
TO authenticated
USING (auth.uid() = user_id);

CREATE POLICY "Users can delete their own weekly goals."
ON public.weekly_goal_versions
FOR DELETE
TO authenticated
USING (auth.uid() = user_id);

CREATE POLICY "Users can view the sessions of their own weekly goals."
ON public.weekly_goal_sessions
FOR SELECT
TO authenticated
USING (EXISTS (
  SELECT 1
  FROM public.weekly_goal_versions v
  WHERE v.id = version_id
    AND v.user_id = auth.uid()
));

-- Last known names -----------------------------------------------------------

CREATE FUNCTION public.keep_weekly_goal_session_name()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
BEGIN
  UPDATE public.weekly_goal_sessions
  SET session_name = NEW.name
  WHERE session_id = NEW.id;
  RETURN NULL;
END;
$$;

CREATE TRIGGER keep_weekly_goal_session_name
AFTER UPDATE OF name ON public.sessions
FOR EACH ROW
WHEN (OLD.name IS DISTINCT FROM NEW.name)
EXECUTE FUNCTION public.keep_weekly_goal_session_name();

CREATE FUNCTION public.keep_weekly_goal_program_name()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
BEGIN
  UPDATE public.weekly_goal_sessions gs
  SET program_name = NEW.name
  FROM public.sessions s
  WHERE s.program_id = NEW.id
    AND gs.session_id = s.id;
  RETURN NULL;
END;
$$;

CREATE TRIGGER keep_weekly_goal_program_name
AFTER UPDATE OF name ON public.programs
FOR EACH ROW
WHEN (OLD.name IS DISTINCT FROM NEW.name)
EXECUTE FUNCTION public.keep_weekly_goal_program_name();

-- Rules, one function each ---------------------------------------------------

CREATE FUNCTION public.lock_weekly_goal(p_user_id uuid)
RETURNS void
LANGUAGE sql
SET search_path = ''
AS $$
  SELECT pg_catalog.pg_advisory_xact_lock(
    pg_catalog.hashtextextended('weekly_goal:' || p_user_id::text, 0)
  );
$$;

COMMENT ON FUNCTION public.lock_weekly_goal(uuid) IS
    'Makes the other calls that write this athlete''s goal wait until the end of the transaction: a version is written from the one before.';

CREATE FUNCTION public.training_week_start(p_day date, p_first_weekday integer)
RETURNS date
LANGUAGE sql
IMMUTABLE
SET search_path = ''
AS $$
  SELECT p_day - (extract(isodow FROM p_day)::int - p_first_weekday + 7) % 7;
$$;

COMMENT ON FUNCTION public.training_week_start(date, integer) IS
    'The first day of the week holding p_day, for weeks that start on p_first_weekday (ISO, 1 to 7).';

CREATE FUNCTION public.weekly_goal_version_on(p_user_id uuid, p_day date)
RETURNS bigint
LANGUAGE sql
STABLE
SET search_path = ''
AS $$
  SELECT v.id
  FROM public.weekly_goal_versions v
  WHERE v.user_id = p_user_id
    AND v.saved_on <= p_day
  ORDER BY v.id DESC
  LIMIT 1;
$$;

COMMENT ON FUNCTION public.weekly_goal_version_on(uuid, date) IS
    'The version of the goal that counts at the end of p_day: the last one saved by then, NULL before the first. A week is judged on that of its last day.';

CREATE FUNCTION public.performed_session_logs(p_user_id uuid, p_from date, p_to date)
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
      FROM public.round_logs rl
      JOIN public.exercises_logs el ON el.round_log_id = rl.id
      CROSS JOIN LATERAL public.performed_elements(sl.session_type, el.performance) e
      WHERE rl.session_log_id = sl.id
    );
$$;

COMMENT ON FUNCTION public.performed_session_logs(uuid, date, date) IS
    'The recorded sessions of an athlete whose local day is between the two days included, with at least one performed element: the only ones that count in a week.';

CREATE FUNCTION public.ticked_weekly_goal_sessions(
  p_user_id uuid,
  p_version_id bigint,
  p_week_start date
)
RETURNS TABLE (goal_session_id bigint, session_log_id bigint)
LANGUAGE sql
STABLE
SET search_path = ''
AS $$
  SELECT placed.id, done.id
  FROM (
    SELECT
      gs.id,
      gs.session_id,
      p_week_start
        + (gs.weekday - extract(isodow FROM p_week_start)::int + 7) % 7 AS day,
      row_number() OVER (
        PARTITION BY gs.session_id, gs.weekday ORDER BY gs.position
      ) AS turn
    FROM public.weekly_goal_sessions gs
    WHERE gs.version_id = p_version_id
  ) placed
  JOIN (
    SELECT
      sl.id,
      sl.session_id_at_recording AS session_id,
      sl.local_day AS day,
      row_number() OVER (
        PARTITION BY sl.session_id_at_recording, sl.local_day
        ORDER BY sl.started_at, sl.id
      ) AS turn
    FROM public.performed_session_logs(p_user_id, p_week_start, p_week_start + 6) sl
  ) done USING (session_id, day, turn);
$$;

COMMENT ON FUNCTION public.ticked_weekly_goal_sessions(uuid, bigint, date) IS
    'Which recorded session makes which placed session done in the week starting on p_week_start: this very session, recorded on its day. A recorded session ticks one placed session at most.';

CREATE FUNCTION public.training_week_json(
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
    SELECT
      gs.*,
      p_week_start
        + (gs.weekday - extract(isodow FROM p_week_start)::int + 7) % 7 AS day,
      ticked.session_log_id
    FROM version
    JOIN public.weekly_goal_sessions gs ON gs.version_id = version.id
    LEFT JOIN public.ticked_weekly_goal_sessions(
      p_user_id, version.id, p_week_start
    ) ticked ON ticked.goal_session_id = gs.id
  ),
  -- The placed sessions, done or not, and the other sessions done.
  week_sessions AS (
    SELECT
      COALESCE(done.local_day, placed.day) AS day,
      placed.day AS planned_day,
      placed.position,
      done.id AS session_log_id,
      done.local_day AS done_day,
      done.started_at,
      COALESCE(done.session_id, placed.session_id) AS session_id,
      COALESCE(done.session_name, placed.session_name) AS session_name,
      COALESCE(done.program_name, placed.program_name) AS program_name,
      CASE
        WHEN done.id IS NOT NULL THEN 'done'
        WHEN placed.day = p_today THEN 'today'
        WHEN placed.day > p_today THEN 'upcoming'
        ELSE 'to_catch_up'
      END AS state
    FROM placed
    FULL JOIN public.performed_session_logs(
      p_user_id, p_week_start, p_week_start + 6
    ) done ON done.id = placed.session_log_id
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
                  'session_name', ws.session_name,
                  'program_id', s.program_id,
                  'program_name', ws.program_name,
                  'state', ws.state,
                  'planned_day', ws.planned_day,
                  'done_day', ws.done_day,
                  'session_log_id', ws.session_log_id
                )
                ORDER BY ws.position NULLS LAST, ws.started_at, ws.session_log_id
              )
              FROM week_sessions ws
              -- NULL once the session is deleted: nothing to open any more.
              LEFT JOIN public.sessions s ON s.id = ws.session_id
              WHERE ws.day = p_week_start + d.index
            ),
            '[]'::jsonb
          )
        )
        ORDER BY d.index
      )
      FROM generate_series(0, 6) d(index)
    ),
    'done_count', (SELECT count(p.session_log_id) FROM placed p),
    'target_count', (SELECT count(*) FROM placed p),
    'verdict', CASE
      WHEN EXISTS (SELECT 1 FROM placed) THEN 'in_progress'
      ELSE 'no_goal'
    END
  );
$$;

COMMENT ON FUNCTION public.training_week_json(uuid, date, date) IS
    'One week of an athlete, starting on p_week_start and judged on p_today, in the one format every call returns: its seven days with their sessions, the count and the verdict.';

CREATE FUNCTION public.weekly_goal_json(p_version_id bigint)
RETURNS jsonb
LANGUAGE sql
STABLE
SET search_path = ''
AS $$
  SELECT jsonb_build_object(
    'sessions', jsonb_agg(
      jsonb_build_object(
        'weekday', gs.weekday,
        'session_id', gs.session_id,
        'session_name', gs.session_name,
        'program_id', s.program_id,
        'program_name', gs.program_name,
        'placed_on', gs.placed_on
      )
      ORDER BY gs.position
    )
  )
  FROM public.weekly_goal_sessions gs
  JOIN public.sessions s ON s.id = gs.session_id
  WHERE gs.version_id = p_version_id
  HAVING count(*) > 0;
$$;

COMMENT ON FUNCTION public.weekly_goal_json(bigint) IS
    'A version of the goal as the app edits it: its placed sessions that still exist. NULL without any.';

-- Calls ----------------------------------------------------------------------

CREATE FUNCTION public.get_training_week(p_today date, p_first_weekday integer)
RETURNS jsonb
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
  v_user_id uuid := auth.uid();
  v_today date := public.athlete_today(p_today);
BEGIN
  IF p_first_weekday IS NULL OR p_first_weekday NOT BETWEEN 1 AND 7 THEN
    RAISE EXCEPTION 'The first weekday must be from 1 (Monday) to 7 (Sunday)'
      USING ERRCODE = '22023';
  END IF;

  RETURN jsonb_build_object(
    'today', v_today,
    -- The last one saved, even dated of the next day by a phone that has
    -- since moved to another time zone.
    'goal', public.weekly_goal_json(
      public.weekly_goal_version_on(v_user_id, 'infinity')
    ),
    'current_week', public.training_week_json(
      v_user_id,
      public.training_week_start(v_today, p_first_weekday),
      v_today
    ),
    'has_program', EXISTS (
      SELECT 1 FROM public.programs p WHERE p.user_id = v_user_id
    )
  );
END;
$$;

COMMENT ON FUNCTION public.get_training_week(date, integer) IS
    'The Objectif de la semaine of the signed-in athlete (NULL without one), their current week and whether they have a program. p_today is the date on the phone, used as athlete_today tells; p_first_weekday the first day of the week there, ISO, 1 to 7.';

CREATE FUNCTION public.set_weekly_goal(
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

  -- A session placed twice on a weekday: each time keeps its own day.
  INSERT INTO public.weekly_goal_sessions (
    version_id, position, weekday, session_id, session_name, program_name, placed_on
  )
  SELECT
    v_version_id,
    sent.position,
    sent.weekday,
    s.id,
    s.name,
    p.name,
    COALESCE(previous.placed_on, v_today)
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
      row_number() OVER (
        PARTITION BY gs.weekday, gs.session_id ORDER BY gs.placed_on, gs.position
      ) AS turn
    FROM public.weekly_goal_sessions gs
    WHERE gs.version_id = v_previous_id
  ) previous USING (weekday, session_id, turn);

  RETURN public.get_training_week(p_today, p_first_weekday);
END;
$$;

COMMENT ON FUNCTION public.set_weekly_goal(jsonb, date, integer) IS
    'Saves the whole Objectif de la semaine of the signed-in athlete as a new version, all or nothing, and returns get_training_week. p_sessions: [{"weekday": 1 to 7, "session_id": …}], in the order of placement. Refuses an empty goal, more than two sessions on a weekday, and sessions missing or another athlete''s (WEEKLY_GOAL_SESSION_NOT_FOUND, their IDs as a JSON array in the detail).';

REVOKE EXECUTE ON FUNCTION public.get_training_week(date, integer) FROM PUBLIC, anon;
REVOKE EXECUTE ON FUNCTION public.set_weekly_goal(jsonb, date, integer) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.get_training_week(date, integer) TO authenticated;
GRANT EXECUTE ON FUNCTION public.set_weekly_goal(jsonb, date, integer) TO authenticated;

-- Internal: called by triggers, and by SECURITY DEFINER functions owned by
-- postgres.
REVOKE EXECUTE ON FUNCTION public.keep_weekly_goal_session_name() FROM PUBLIC, anon, authenticated;
REVOKE EXECUTE ON FUNCTION public.keep_weekly_goal_program_name() FROM PUBLIC, anon, authenticated;
REVOKE EXECUTE ON FUNCTION public.lock_weekly_goal(uuid) FROM PUBLIC, anon, authenticated;
REVOKE EXECUTE ON FUNCTION public.training_week_start(date, integer) FROM PUBLIC, anon, authenticated;
REVOKE EXECUTE ON FUNCTION public.weekly_goal_version_on(uuid, date) FROM PUBLIC, anon, authenticated;
REVOKE EXECUTE ON FUNCTION public.performed_session_logs(uuid, date, date) FROM PUBLIC, anon, authenticated;
REVOKE EXECUTE ON FUNCTION public.ticked_weekly_goal_sessions(uuid, bigint, date) FROM PUBLIC, anon, authenticated;
REVOKE EXECUTE ON FUNCTION public.training_week_json(uuid, date, date) FROM PUBLIC, anon, authenticated;
REVOKE EXECUTE ON FUNCTION public.weekly_goal_json(bigint) FROM PUBLIC, anon, authenticated;
