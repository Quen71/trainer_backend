-- Migration: the phone's day is required to record a session and to delete
-- Description:
-- - create_session_log without a local_day, delete_session_from_program and
--   delete_program without p_today are refused, before anything is written.
--   They took the day in Paris, for the app installed before these days were
--   sent
-- - p_today keeps its DEFAULT NULL: a call without it reaches the function and
--   its message, rather than PostgREST's « function not found »
-- - athlete_today does not change: a date too far from the server's is still
--   replaced by the day in Paris
-- - the rest of the three functions is unchanged, and so are their grants
-- - not compatible with an app that does not send the day: it can no longer
--   record a session, nor delete a session or a program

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
    v_local_day DATE := (session_log_data->>'local_day')::date;
BEGIN
    IF v_local_day IS NULL THEN
        RAISE EXCEPTION 'Recording a session needs its local day'
          USING ERRCODE = '22023';
    END IF;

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
        v_local_day,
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

CREATE OR REPLACE FUNCTION public.delete_session_from_program(
    p_session_id integer,
    p_today date DEFAULT NULL
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, pg_temp
AS $$
DECLARE
    v_program_id INT;
    v_user_id UUID := auth.uid();
    session_count INT;
BEGIN
    IF p_today IS NULL THEN
        RAISE EXCEPTION 'Deleting a session needs the date on the phone'
          USING ERRCODE = '22023';
    END IF;

    PERFORM public.lock_weekly_goal(v_user_id);

    -- Find the program_id for the session to be deleted and verify ownership
    SELECT program_id INTO v_program_id
    FROM sessions s
    JOIN programs p ON s.program_id = p.id
    WHERE s.id = p_session_id AND p.user_id = v_user_id;

    IF v_program_id IS NULL THEN
        RAISE EXCEPTION 'Session not found or access denied';
    END IF;

    -- Check if it's the last session in the program
    SELECT COUNT(*) INTO session_count
    FROM sessions
    WHERE program_id = v_program_id;

    IF session_count <= 1 THEN
        RAISE EXCEPTION 'Cannot delete the last session of a program.';
    END IF;

    -- Delete the session (cascades to session_exercises and exercise_progressions)
    DELETE FROM sessions WHERE id = p_session_id;

    PERFORM public.remove_deleted_weekly_goal_sessions(
        v_user_id, public.athlete_today(p_today)
    );

    -- Re-order the remaining sessions
    WITH ranked_sessions AS (
        SELECT
            id,
            ROW_NUMBER() OVER (ORDER BY order_in_program) as new_order
        FROM sessions
        WHERE program_id = v_program_id
    )
    UPDATE sessions s
    SET order_in_program = rs.new_order
    FROM ranked_sessions rs
    WHERE s.id = rs.id;

    -- Return the complete updated program data using the helper function
    RETURN (
       SELECT get_full_program_by_id(v_program_id)
    );
END;
$$;

COMMENT ON FUNCTION public.delete_session_from_program(integer, date) IS
    'Deletes a session of the signed-in athlete, unless it is the last of its program, and takes it out of their Objectif de la semaine in the same operation. Returns the updated program. p_today is the date on the phone, used as athlete_today tells; without it, the call is refused.';

CREATE OR REPLACE FUNCTION public.delete_program(
    p_program_id integer,
    p_today date DEFAULT NULL
)
RETURNS integer
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, pg_temp
AS $$
DECLARE
    deleted_id INT;
    v_user_id UUID := auth.uid();
BEGIN
    IF p_today IS NULL THEN
        RAISE EXCEPTION 'Deleting a program needs the date on the phone'
          USING ERRCODE = '22023';
    END IF;

    PERFORM public.lock_weekly_goal(v_user_id);

    DELETE FROM programs
    WHERE id = p_program_id AND user_id = v_user_id
    RETURNING id INTO deleted_id;

    IF deleted_id IS NULL THEN
        RAISE EXCEPTION 'Program not found or access denied';
    END IF;

    PERFORM public.remove_deleted_weekly_goal_sessions(
        v_user_id, public.athlete_today(p_today)
    );

    RETURN deleted_id;
END;
$$;

COMMENT ON FUNCTION public.delete_program(integer, date) IS
    'Deletes a program of the signed-in athlete with its sessions, and takes them out of their Objectif de la semaine in the same operation. Returns its ID. p_today is the date on the phone, used as athlete_today tells; without it, the call is refused.';
