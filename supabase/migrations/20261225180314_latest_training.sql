-- Migration: Last session and last record in one call
-- Description:
-- - get_latest_training: the last session of the signed-in athlete holding a
--   performed element, and the record of the last session that made one, for
--   the You screen (« Dernièrement »)
-- - the records are those get_session_log_records gives, read session by
--   session from the last one: no rule is written again (ADR 0005 in the app
--   repository)
-- - what the offer hides is not returned, from subscription_limits.history_days
--   (NULL: no limit). With 7 days, a session done 7 days ago is still visible.
--   Beyond, the last session is only said to exist, and the record is not
--   returned
-- - athlete_today: the date to count these days from. The phone's when it is at
--   most one day away from the date in Paris, otherwise the date in Paris
-- - session_logs.has_record: whether a session made a record, kept by
--   get_latest_training as it reads. Computing one session reads the whole
--   history of its exercises: on the test data it takes 11 to 39 ms, and a
--   record is never more than 11 sessions back, but an athlete who never makes
--   one (HIIT without weight) would wait 11 s at 100 sessions and 45 s at 200,
--   beyond the 8 s a call may last. Only a session not read yet, and the one
--   that holds the record, are computed
-- - a session recorded or deleted before others changes what they are compared
--   with: theirs is emptied, to be computed again. A session that loses its
--   program session can only lose a record (its AMRAP score): a true one is
--   always computed again when read, so nothing is to be emptied
-- - additive: the app already installed reads and records as before

ALTER TABLE public.session_logs ADD COLUMN IF NOT EXISTS has_record boolean;

COMMENT ON COLUMN public.session_logs.has_record IS
    'Whether the session made a record (never a record equalled), as get_session_log_records tells. NULL: not known yet. Kept by get_latest_training to skip the sessions without one; false is trusted, true is computed again. A migration that changes the rules of the records, or the performances recorded, must empty it.';

CREATE OR REPLACE FUNCTION public.forget_later_has_record()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
BEGIN
  UPDATE public.session_logs sl
  SET has_record = NULL
  FROM (
    SELECT c.user_id, c.session_type, min(c.started_at) AS started_at
    FROM changed c
    GROUP BY c.user_id, c.session_type
  ) first
  WHERE sl.user_id = first.user_id
    AND sl.session_type = first.session_type
    AND sl.started_at > first.started_at
    AND sl.has_record IS NOT NULL;
  RETURN NULL;
END;
$$;

COMMENT ON FUNCTION public.forget_later_has_record() IS
    'Empties has_record on the sessions done after those recorded or deleted, in the same format: they are compared with another history.';

CREATE OR REPLACE TRIGGER forget_later_has_record_on_insert
AFTER INSERT ON public.session_logs
REFERENCING NEW TABLE AS changed
FOR EACH STATEMENT EXECUTE FUNCTION public.forget_later_has_record();

CREATE OR REPLACE TRIGGER forget_later_has_record_on_delete
AFTER DELETE ON public.session_logs
REFERENCING OLD TABLE AS changed
FOR EACH STATEMENT EXECUTE FUNCTION public.forget_later_has_record();

CREATE OR REPLACE FUNCTION public.athlete_today(p_phone_date date)
RETURNS date
LANGUAGE sql
STABLE
SET search_path = ''
AS $$
  SELECT CASE
    WHEN abs(p_phone_date - paris.today) <= 1 THEN p_phone_date
    ELSE paris.today
  END
  FROM (SELECT (now() AT TIME ZONE 'Europe/Paris')::date AS today) paris;
$$;

COMMENT ON FUNCTION public.athlete_today(date) IS
    'The athlete''s current date: the one their phone sends when it is at most one day away from the date in Paris, otherwise (or without one) the date in Paris.';

CREATE OR REPLACE FUNCTION public.get_latest_training(p_today date)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = 'public', 'pg_temp'
AS $$
DECLARE
  v_user_id uuid := auth.uid();
  v_history_days int := (
    public.get_user_subscription_summary(v_user_id)->'limits'->>'history_days'
  )::int;
  -- NULL without a limit.
  v_first_visible_day date := public.athlete_today(p_today) - v_history_days;
  v_last record;
  v_log record;
  v_content jsonb;
  v_record jsonb;
BEGIN
  SELECT sl.id, sl.session_name, sl.local_day, sl.started_at, sl.ended_at
  INTO v_last
  FROM public.session_logs sl
  WHERE sl.user_id = v_user_id
    AND EXISTS (
      SELECT 1
      FROM public.round_logs rl
      JOIN public.exercises_logs el ON el.round_log_id = rl.id
      CROSS JOIN LATERAL public.performed_elements(sl.session_type, el.performance) e
      WHERE rl.session_log_id = sl.id
    )
  ORDER BY sl.started_at DESC, sl.id DESC
  LIMIT 1;

  IF NOT FOUND THEN
    RETURN jsonb_build_object('session', NULL, 'is_session_hidden', false, 'record', NULL);
  END IF;

  IF v_last.local_day < v_first_visible_day THEN
    RETURN jsonb_build_object('session', NULL, 'is_session_hidden', true, 'record', NULL);
  END IF;

  -- From the last session back, until one made a record.
  FOR v_log IN
    SELECT sl.id, sl.session_name, sl.local_day
    FROM public.session_logs sl
    WHERE sl.user_id = v_user_id
      AND sl.has_record IS NOT FALSE
      AND (v_first_visible_day IS NULL OR sl.local_day >= v_first_visible_day)
    ORDER BY sl.started_at DESC, sl.id DESC
  LOOP
    v_content := public.get_session_log_records(v_log.id);

    -- One record of the session: its AMRAP score, otherwise the main record of
    -- an exercise, a max weight first, then the first exercise. A record
    -- equalled is never a main record.
    IF v_content->'amrap_score'->'record'->>'kind' = 'max_score' THEN
      v_record := jsonb_build_object(
        'kind', 'max_score',
        'score', jsonb_build_object(
          'rounds', v_content->'amrap_score'->'rounds',
          'reps', v_content->'amrap_score'->'reps'
        )
      );
    ELSE
      SELECT jsonb_build_object(
        'kind', r.record->'kind',
        'exercise_id', x.exercise->'exercise_id',
        'exercise_name', x.exercise->'exercise_name',
        'value', r.record->'value',
        'weight', r.record->'weight',
        'reps', r.record->'reps'
      )
      INTO v_record
      FROM jsonb_array_elements(v_content->'exercises') WITH ORDINALITY x(exercise, place)
      CROSS JOIN LATERAL jsonb_array_elements(x.exercise->'records') r(record)
      WHERE r.record->'is_main' = 'true'::jsonb
      ORDER BY (r.record->>'kind' = 'max_weight') DESC, x.place
      LIMIT 1;
    END IF;

    UPDATE public.session_logs sl
    SET has_record = v_record IS NOT NULL
    WHERE sl.id = v_log.id
      AND sl.has_record IS DISTINCT FROM (v_record IS NOT NULL);

    IF v_record IS NOT NULL THEN
      v_record := v_record || jsonb_build_object(
        'session_log_id', v_log.id,
        'session_name', v_log.session_name,
        'local_day', v_log.local_day
      );
      EXIT;
    END IF;
  END LOOP;

  RETURN jsonb_build_object(
    'session', jsonb_build_object(
      'session_log_id', v_last.id,
      'session_name', v_last.session_name,
      'local_day', v_last.local_day,
      'duration', (extract(epoch FROM v_last.ended_at - v_last.started_at) * 1000000)::bigint
    ),
    'is_session_hidden', false,
    'record', v_record
  );
END;
$$;

COMMENT ON FUNCTION public.get_latest_training(date) IS
    'The last session of the signed-in athlete holding a performed element (name, local day, duration in microseconds, note), and the last record: of the last session that made one, its AMRAP score, otherwise a max weight, otherwise repetitions at a weight, then the first exercise; never a record equalled (ADR 0005). Beyond the history_days of the offer, counted from athlete_today(p_today), the session is only said to exist (is_session_hidden) and the record is not returned.';

REVOKE EXECUTE ON FUNCTION public.get_latest_training(date) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.get_latest_training(date) TO authenticated;

-- Internal: called by triggers, and by SECURITY DEFINER functions owned by
-- postgres.
REVOKE EXECUTE ON FUNCTION public.athlete_today(date) FROM PUBLIC, anon, authenticated;
REVOKE EXECUTE ON FUNCTION public.forget_later_has_record() FROM PUBLIC, anon, authenticated;
