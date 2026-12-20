-- Migration: Record the history frozen
-- Description:
-- - create_session_log keeps, with the recorded session, the format and the
--   session and program names of the day
-- - each exercise log is linked to the athlete's exercise bearing the name
--   sent by the app, created when no exercise bears it any more (a planned
--   exercise renamed during the session never takes the performance over)
-- - a log sent without a name takes the planned exercise's current name and
--   exercise
-- - the rest is as in 20260422155446_refactor_rpc_surface_and_builders.sql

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
        session_type,
        session_name,
        program_name
    )
    VALUES (
        v_user_id,
        v_session_id,
        (session_log_data->>'started_at')::timestamptz,
        (session_log_data->>'ended_at')::timestamptz,
        v_session_type,
        v_session_name,
        v_program_name
    )
    RETURNING id INTO new_session_log_id;

    FOR round_data IN SELECT * FROM jsonb_array_elements(session_log_data->'rounds')
    LOOP
        INSERT INTO public.round_logs (session_log_id, round_number)
        VALUES (new_session_log_id, (round_data->>'round_number')::int)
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
        'updated_session_preview', v_updated_session_preview
    );
END;
$$;
