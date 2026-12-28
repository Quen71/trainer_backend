-- Migration: has_record kept from the recording on
-- Description:
-- - has_record was filled by get_latest_training only. A long history never read
--   (sessions recorded by the app already installed) had to be computed in one
--   call: beyond 8 s it failed, lost what it had computed, and failed again.
--   create_session_log now keeps it with the session it records, from the
--   records content it already returns, and the sessions already recorded
--   receive theirs here
-- - lock_has_record: one athlete's has_record is written by one call at a time.
--   Without it, a session computed while an earlier note was deleted could keep
--   a false that nothing would empty
-- - shown_record: the one record shown of a session, taken from its records
--   content, in one place for the three that need it
-- - this departs on purpose from ADR 0005 of the app repository (« nothing is
--   cached »): whether a session made a record is kept, never the record nor
--   what has beaten it since, which are computed at each read
-- - run again, the data part changes nothing

CREATE OR REPLACE FUNCTION public.shown_record(p_records jsonb)
RETURNS jsonb
LANGUAGE sql
IMMUTABLE
SET search_path = ''
AS $$
  SELECT CASE
    WHEN p_records->'amrap_score'->'record'->>'kind' = 'max_score' THEN jsonb_build_object(
      'kind', 'max_score',
      'score', jsonb_build_object(
        'rounds', p_records->'amrap_score'->'rounds',
        'reps', p_records->'amrap_score'->'reps'
      )
    )
    ELSE (
      SELECT jsonb_build_object(
        'kind', r.record->'kind',
        'exercise_id', x.exercise->'exercise_id',
        'exercise_name', x.exercise->'exercise_name',
        'value', r.record->'value',
        'weight', r.record->'weight',
        'reps', r.record->'reps'
      )
      FROM jsonb_array_elements(p_records->'exercises') WITH ORDINALITY x(exercise, place)
      CROSS JOIN LATERAL jsonb_array_elements(x.exercise->'records') r(record)
      WHERE r.record->'is_main' = 'true'::jsonb
      ORDER BY (r.record->>'kind' = 'max_weight') DESC, x.place
      LIMIT 1
    )
  END;
$$;

COMMENT ON FUNCTION public.shown_record(jsonb) IS
    'The one record shown of a session, from its records content (get_session_log_records): its AMRAP score, otherwise the main record of an exercise, a max weight first, then the first exercise. NULL without one; a record equalled is never a main record.';

CREATE OR REPLACE FUNCTION public.lock_has_record(p_user_id uuid)
RETURNS void
LANGUAGE sql
SET search_path = ''
AS $$
  SELECT pg_catalog.pg_advisory_xact_lock(
    pg_catalog.hashtextextended('session_logs.has_record:' || p_user_id::text, 0)
  );
$$;

COMMENT ON FUNCTION public.lock_has_record(uuid) IS
    'Makes the other calls that write has_record for this athlete wait until the end of the transaction.';

CREATE OR REPLACE FUNCTION public.forget_later_has_record()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
BEGIN
  PERFORM public.lock_has_record(c.user_id)
  FROM (SELECT DISTINCT user_id FROM changed ORDER BY user_id) c;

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
  v_record jsonb;
BEGIN
  PERFORM public.lock_has_record(v_user_id);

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
    v_record := public.shown_record(public.get_session_log_records(v_log.id));

    -- A note being deleted is left alone: waiting for it here, while its
    -- deletion waits for the lock above, would block both.
    UPDATE public.session_logs sl
    SET has_record = v_record IS NOT NULL
    WHERE sl.id = (
      SELECT l.id
      FROM public.session_logs l
      WHERE l.id = v_log.id
        AND l.has_record IS DISTINCT FROM (v_record IS NOT NULL)
      FOR NO KEY UPDATE SKIP LOCKED
    );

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
    'The last session of the signed-in athlete holding a performed element (name, local day, duration in microseconds, note), and the last record: the shown_record of the last session that made one (ADR 0005). Beyond the history_days of the offer, counted from athlete_today(p_today), the session is only said to exist (is_session_hidden) and the record is not returned. It also writes session_logs.has_record where it is not known.';

CREATE OR REPLACE FUNCTION public.create_session_log(session_log_data jsonb)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = 'public', 'pg_temp'
AS $$
DECLARE
    new_session_log_id INT;
    round_data jsonb;
    new_round_log_id INT;
    exercise_log_data jsonb;
    v_user_id UUID := auth.uid();
    v_session_id INT;
    v_session_type session_type;
    v_session_name TEXT;
    v_program_name TEXT;
    v_session_exercise_id INT;
    v_exercise_name TEXT;
    v_exercise_id BIGINT;
    v_created_log jsonb;
    v_session_preview jsonb;
    v_updated_session_preview jsonb;
    first_round_exercises jsonb;
    exercise_log jsonb;
    v_records jsonb;
BEGIN
    v_session_id := (session_log_data->>'session_id')::int;

    SELECT s.type, s.name, p.name
    INTO v_session_type, v_session_name, v_program_name
    FROM public.sessions s
    JOIN public.programs p ON p.id = s.program_id
    WHERE s.id = v_session_id
      AND p.user_id = v_user_id;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Session not found or access denied';
    END IF;

    INSERT INTO public.session_logs (
        user_id,
        session_id,
        session_id_at_recording,
        started_at,
        ended_at,
        local_day,
        session_type,
        session_name,
        program_name,
        planned_session_snapshot
    )
    VALUES (
        v_user_id,
        v_session_id,
        v_session_id,
        (session_log_data->>'started_at')::timestamptz,
        (session_log_data->>'ended_at')::timestamptz,
        COALESCE(
            (session_log_data->>'local_day')::date,
            ((session_log_data->>'started_at')::timestamptz AT TIME ZONE 'Europe/Paris')::date
        ),
        v_session_type,
        v_session_name,
        v_program_name,
        NULLIF(session_log_data->'planned_session_snapshot', 'null'::jsonb)
    )
    RETURNING id INTO new_session_log_id;

    FOR round_data IN SELECT * FROM jsonb_array_elements(session_log_data->'rounds')
    LOOP
        INSERT INTO public.round_logs (session_log_id, round_number, is_completed)
        VALUES (
            new_session_log_id,
            (round_data->>'round_number')::int,
            COALESCE((round_data->>'is_completed')::boolean, true)
        )
        RETURNING id INTO new_round_log_id;

        FOR exercise_log_data IN SELECT * FROM jsonb_array_elements(round_data->'exercises')
        LOOP
            v_session_exercise_id := (exercise_log_data->>'session_exercise_id')::int;
            v_exercise_name := NULLIF(btrim(exercise_log_data->>'exercise_name'), '');
            v_exercise_id := NULL;

            IF v_exercise_name IS NOT NULL THEN
                SELECT e.id INTO v_exercise_id
                FROM public.exercises e
                WHERE e.user_id = v_user_id
                  AND e.name_key = public.normalize_exercise_name(v_exercise_name);

                IF v_exercise_id IS NULL THEN
                    v_exercise_id := public.upsert_exercise(v_user_id, v_exercise_name);
                END IF;
            ELSE
                SELECT e.id, e.name
                INTO v_exercise_id, v_exercise_name
                FROM public.session_exercises se
                JOIN public.exercises e ON e.id = se.exercise_id
                WHERE se.id = v_session_exercise_id
                  AND se.session_id = v_session_id;
            END IF;

            IF v_exercise_id IS NULL THEN
                RAISE EXCEPTION 'Exercise not found for session exercise %', v_session_exercise_id;
            END IF;

            INSERT INTO public.exercises_logs (
                round_log_id,
                session_exercise_id,
                exercise_id,
                performance,
                order_in_round_log
            )
            VALUES (
                new_round_log_id,
                v_session_exercise_id,
                v_exercise_id,
                exercise_log_data || jsonb_build_object('exercise_name', v_exercise_name),
                (exercise_log_data->>'order_in_round_log')::int
            );
        END LOOP;
    END LOOP;

    SELECT public.get_session_log_by_id(new_session_log_id::bigint) INTO v_created_log;
    SELECT public.get_session_preview_by_id(v_session_id::bigint, v_user_id) INTO v_session_preview;

    v_updated_session_preview := v_session_preview;
    first_round_exercises := session_log_data->'rounds'->0->'exercises';

    FOR exercise_log IN SELECT * FROM jsonb_array_elements(first_round_exercises)
    LOOP
        DECLARE
            exercise_index INT;
            session_exercise_id_to_find INT;
            final_exercise_log jsonb;
        BEGIN
            session_exercise_id_to_find := (exercise_log->>'session_exercise_id')::int;

            SELECT idx - 1
            INTO exercise_index
            FROM jsonb_array_elements(v_updated_session_preview->'exercises') WITH ORDINALITY arr(elem, idx)
            WHERE (elem->>'id')::int = session_exercise_id_to_find;

            IF exercise_index IS NOT NULL THEN
                final_exercise_log := exercise_log;

                IF v_session_type = 'CLASSIC' THEN
                    SELECT jsonb_build_object(
                        'sets',
                        (
                            SELECT jsonb_agg(
                                jsonb_build_object(
                                    'order_in_exercise', (s->>'number')::int,
                                    'reps_number', (s->>'reps')::int,
                                    'weight', (s->>'weight')::float,
                                    'rest_duration', (s->>'rest_duration')::bigint
                                )
                            )
                            FROM jsonb_array_elements(exercise_log->'sets') s
                        )
                    )
                    INTO final_exercise_log;
                END IF;

                v_updated_session_preview := jsonb_set(
                    v_updated_session_preview,
                    ARRAY['exercises', exercise_index::text, 'progression'],
                    jsonb_build_array(jsonb_build_object('next_objective_parameters', final_exercise_log)),
                    true
                );
            END IF;
        END;
    END LOOP;

    v_records := public.get_session_log_records(new_session_log_id::bigint);

    UPDATE public.session_logs
    SET has_record = public.shown_record(v_records) IS NOT NULL
    WHERE id = new_session_log_id;

    RETURN jsonb_build_object(
        'session_log', v_created_log,
        'updated_session_preview', v_updated_session_preview,
        'records', v_records
    );
END;
$$;

COMMENT ON COLUMN public.session_logs.has_record IS
    'Whether the session made a record (shown_record of its records content; never a record equalled). Kept at recording; emptied (NULL: not known) when a session done before it is recorded or deleted, then filled again by get_latest_training, which skips the sessions without one: false is trusted, true is computed again. Departs from ADR 0005 of the app repository (nothing cached). A migration that changes the rules of the records, or the performances recorded, must fill it again.';

DO $$
DECLARE
  v_athlete uuid;
BEGIN
  FOR v_athlete IN
    SELECT DISTINCT user_id FROM public.session_logs WHERE has_record IS NULL
  LOOP
    -- get_session_log_records reads the notes of the signed-in athlete.
    PERFORM set_config(
      'request.jwt.claims',
      jsonb_build_object('sub', v_athlete, 'role', 'authenticated')::text,
      true
    );
    UPDATE public.session_logs sl
    SET has_record = public.shown_record(public.get_session_log_records(sl.id)) IS NOT NULL
    WHERE sl.user_id = v_athlete
      AND sl.has_record IS NULL;
  END LOOP;
  PERFORM set_config('request.jwt.claims', '', true);
END;
$$;

-- Internal: called by triggers and SECURITY DEFINER functions owned by postgres.
REVOKE EXECUTE ON FUNCTION public.shown_record(jsonb) FROM PUBLIC, anon, authenticated;
REVOKE EXECUTE ON FUNCTION public.lock_has_record(uuid) FROM PUBLIC, anon, authenticated;
