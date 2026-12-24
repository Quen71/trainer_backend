-- Migration: Local day kept with each session, and old times corrected
-- Description:
-- - session_logs.local_day: the date on the athlete's phone when the session
--   really started, pauses included, sent by the app and never derived again
--   (ADR 0006 in the app repository)
-- - until 2026-12-21 the app sent its local times as if they were UTC. Such a
--   session ends after its own recording (created_at), by the phone's offset
--   from UTC: a whole number of hours, give or take the seconds between the
--   end and the recording, or a phone clock slightly ahead. A session is wrong
--   when this gap rounds to one hour or more
-- - the days are filled first, while the wrong sessions still hold their local
--   time: a wrong session keeps the day of its stored value, a right one takes
--   its day in Paris
-- - then started_at and ended_at of each wrong session go back by its own gap,
--   rounded to the hour
-- - run again, the data part changes nothing: every day is filled, and a
--   corrected session's gap rounds to zero
-- - create_session_log keeps the day sent; without one (the app installed
--   before this column) it takes the day of started_at in Paris
-- - get_session_log_by_id returns it, and with it every read of a note: the
--   Notes list, the detail, the profile and the response of the recording

ALTER TABLE public.session_logs ADD COLUMN IF NOT EXISTS local_day date;

UPDATE public.session_logs
SET local_day = (
  started_at AT TIME ZONE CASE
    WHEN round(extract(epoch FROM ended_at - created_at) / 3600) >= 1 THEN 'UTC'
    ELSE 'Europe/Paris'
  END
)::date
WHERE local_day IS NULL;

UPDATE public.session_logs
SET
  started_at = started_at
    - make_interval(hours => round(extract(epoch FROM ended_at - created_at) / 3600)::int),
  ended_at = ended_at
    - make_interval(hours => round(extract(epoch FROM ended_at - created_at) / 3600)::int)
WHERE round(extract(epoch FROM ended_at - created_at) / 3600) >= 1;

ALTER TABLE public.session_logs ALTER COLUMN local_day SET NOT NULL;

COMMENT ON COLUMN public.session_logs.local_day IS
  'Date on the athlete''s phone when the session really started, pauses included. Sent by the app, never derived again; can differ from the day of started_at.';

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

    RETURN jsonb_build_object(
        'session_log', v_created_log,
        'updated_session_preview', v_updated_session_preview,
        'records', public.get_session_log_records(new_session_log_id::bigint)
    );
END;
$$;

CREATE OR REPLACE FUNCTION public.get_session_log_by_id(p_session_log_id bigint)
RETURNS jsonb
LANGUAGE sql
SECURITY DEFINER
SET search_path = 'public', 'pg_temp'
AS $$
  SELECT jsonb_build_object(
    'id', sl.id,
    'session_id', sl.session_id,
    'name', sl.session_name,
    'program_name', sl.program_name,
    'started_at', sl.started_at,
    'ended_at', sl.ended_at,
    'local_day', sl.local_day,
    'type', sl.session_type,
    'measures', CASE
      WHEN sl.active_kcal IS NULL
        AND sl.total_kcal IS NULL
        AND sl.avg_heart_rate IS NULL
        AND sl.max_heart_rate IS NULL
        AND sl.heart_rate_curve IS NULL
        AND sl.health_workout_uuid IS NULL
      THEN NULL
      ELSE jsonb_build_object(
        'active_kcal', sl.active_kcal,
        'total_kcal', sl.total_kcal,
        'avg_heart_rate', sl.avg_heart_rate,
        'max_heart_rate', sl.max_heart_rate,
        'heart_rate_curve', to_jsonb(sl.heart_rate_curve),
        'health_workout_uuid', sl.health_workout_uuid
      )
    END,
    'planned_session_snapshot', sl.planned_session_snapshot,
    'rounds', COALESCE(
      (
        SELECT jsonb_agg(
          jsonb_build_object(
            'id', rl.id,
            'round_number', rl.round_number,
            'is_completed', rl.is_completed,
            'exercises', COALESCE(
              (
                SELECT jsonb_agg(
                  CASE
                    WHEN planned.objective IS NULL THEN el.performance
                    WHEN sl.session_type = 'CLASSIC' THEN el.performance || jsonb_build_object(
                      'sets', (
                        SELECT COALESCE(
                          jsonb_agg(
                            public.with_starting_objective(
                              s.set,
                              (
                                SELECT o
                                FROM jsonb_array_elements(
                                  CASE WHEN jsonb_typeof(planned.objective->'sets') = 'array'
                                    THEN planned.objective->'sets' END
                                ) o
                                WHERE o->'order_in_exercise' = s.set->'number'
                                LIMIT 1
                              ),
                              'reps'
                            )
                            ORDER BY s.ord
                          ),
                          '[]'::jsonb
                        )
                        FROM jsonb_array_elements(el.performance->'sets') WITH ORDINALITY s(set, ord)
                      )
                    )
                    ELSE public.with_starting_objective(
                      el.performance,
                      planned.objective,
                      CASE WHEN sl.session_type <> 'HIIT' THEN 'reps_number' END
                    )
                  END
                  || jsonb_build_object(
                    'type', sl.session_type,
                    'order_in_round_log', el.order_in_round_log,
                    'session_exercise_id', el.session_exercise_id,
                    'exercise_id', el.exercise_id
                  )
                  ORDER BY el.order_in_round_log
                )
                FROM public.exercises_logs el
                LEFT JOIN LATERAL (
                  SELECT pe->'objective' AS objective
                  FROM jsonb_array_elements(
                    CASE WHEN sl.planned_session_snapshot->'version' = '1'::jsonb
                      AND jsonb_typeof(sl.planned_session_snapshot->'exercises') = 'array'
                      THEN sl.planned_session_snapshot->'exercises' END
                  ) pe
                  WHERE CASE
                    WHEN el.session_exercise_id IS NOT NULL
                      THEN pe->>'session_exercise_id' = el.session_exercise_id::text
                    ELSE pe->>'order_in_session' = el.order_in_round_log::text
                  END
                  LIMIT 1
                ) planned ON true
                WHERE el.round_log_id = rl.id
              ),
              '[]'::jsonb
            )
          )
          ORDER BY rl.round_number
        )
        FROM public.round_logs rl
        WHERE rl.session_log_id = sl.id
      ),
      '[]'::jsonb
    )
  )
  FROM public.session_logs sl
  WHERE sl.id = p_session_log_id
    AND sl.user_id = auth.uid();
$$;
