-- Migration: Find exercises by normalized name
-- Description:
-- - create_full_program, add_session_to_program and update_full_session find
--   each exercise by its normalized name, create it when missing and keep the
--   spelling just typed, through upsert_exercise
-- - only the exercise lookup changes; the rest of each function is as before

CREATE OR REPLACE FUNCTION public.create_full_program(full_program_data jsonb)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = 'public', 'pg_temp'
AS $$
DECLARE
    new_program_id INT;
    session_data jsonb;
    new_session_id INT;
    exercise_data jsonb;
    new_exercise_id BIGINT;
    new_session_exercise_id INT;
    v_user_id UUID := auth.uid();
    v_limits jsonb;
    v_sessions_count INT;
    v_max_sessions_per_program INT;
    v_max_exercises_per_session INT;
    v_exercises_in_session INT;
BEGIN
    IF full_program_data ? 'sessions' IS FALSE
       OR jsonb_typeof(full_program_data->'sessions') <> 'array'
       OR jsonb_array_length(full_program_data->'sessions') = 0 THEN
        RAISE EXCEPTION 'A program must have at least one session';
    END IF;

    IF EXISTS (
        SELECT 1
        FROM jsonb_array_elements(full_program_data->'sessions') s
        WHERE s ? 'exercises' IS FALSE
          OR jsonb_typeof(s->'exercises') <> 'array'
          OR jsonb_array_length(s->'exercises') = 0
    ) THEN
        RAISE EXCEPTION 'A session must have at least one exercise';
    END IF;

    v_limits := public.check_user_can_create_resource(v_user_id, 'programs');
    v_max_sessions_per_program := (v_limits->'limits'->>'max_sessions_per_program')::int;
    v_sessions_count := jsonb_array_length(full_program_data->'sessions');

    IF v_max_sessions_per_program IS NOT NULL AND v_sessions_count > v_max_sessions_per_program THEN
        RAISE EXCEPTION 'LIMIT_EXCEEDED:MAX_SESSIONS:%s/%s Ce programme depasse la limite de %s seances par programme. Demande: %s',
            v_sessions_count, v_max_sessions_per_program, v_max_sessions_per_program, v_sessions_count;
    END IF;

    v_max_exercises_per_session := (v_limits->'limits'->>'max_exercises_per_session')::int;

    FOR session_data IN SELECT * FROM jsonb_array_elements(full_program_data->'sessions')
    LOOP
        v_exercises_in_session := jsonb_array_length(session_data->'exercises');

        IF v_max_exercises_per_session IS NOT NULL AND v_exercises_in_session > v_max_exercises_per_session THEN
            RAISE EXCEPTION 'LIMIT_EXCEEDED:MAX_EXERCISES_PER_SESSION:%s/%s La seance depasse la limite de %s exercices par seance. Demande: %s',
                v_exercises_in_session, v_max_exercises_per_session, v_max_exercises_per_session, v_exercises_in_session;
        END IF;
    END LOOP;

    INSERT INTO programs (user_id, name, description)
    VALUES (v_user_id, full_program_data->>'name', full_program_data->>'description')
    RETURNING id INTO new_program_id;

    FOR session_data IN SELECT * FROM jsonb_array_elements(full_program_data->'sessions')
    LOOP
        INSERT INTO sessions (program_id, name, order_in_program, type, style, parameters)
        VALUES (
            new_program_id,
            session_data->>'name',
            (session_data->>'order_in_program')::INT,
            (session_data->>'type')::session_type,
            (session_data->>'style')::session_style,
            CASE
                WHEN (session_data->>'type')::session_type = 'AMRAP' THEN
                    jsonb_build_object('duration', (session_data->>'duration')::bigint)
                WHEN (session_data->>'type')::session_type IN ('EMOM', 'HIIT') THEN
                    jsonb_build_object('round_number', (session_data->>'round_number')::int)
                ELSE '{}'::jsonb
            END
        )
        RETURNING id INTO new_session_id;

        FOR exercise_data IN SELECT * FROM jsonb_array_elements(session_data->'exercises')
        LOOP
            new_exercise_id := public.upsert_exercise(v_user_id, exercise_data->>'name');

            INSERT INTO session_exercises (session_id, exercise_id, order_in_session, parameters)
            VALUES (new_session_id, new_exercise_id, (exercise_data->>'order_in_session')::INT, (exercise_data->'parameters')::jsonb)
            RETURNING id INTO new_session_exercise_id;

            INSERT INTO exercise_progressions (user_id, session_exercise_id, next_objective_parameters)
            VALUES (v_user_id, new_session_exercise_id, COALESCE((exercise_data->'progression'->0->'next_objective_parameters')::jsonb, (exercise_data->'parameters')::jsonb));
        END LOOP;
    END LOOP;

    RETURN (SELECT get_full_program_by_id(new_program_id));
END;
$$;

CREATE OR REPLACE FUNCTION public.add_session_to_program(p_program_id integer, session_data jsonb)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = 'public', 'pg_temp'
AS $$
DECLARE
    new_session_id INT;
    exercise_data jsonb;
    new_exercise_id BIGINT;
    new_session_exercise_id INT;
    new_order_in_program INT;
    v_user_id UUID := auth.uid();
    v_limits jsonb;
    v_max_exercises_per_session INT;
    v_exercises_count INT;
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM programs
        WHERE id = p_program_id AND user_id = v_user_id
    ) THEN
        RAISE EXCEPTION 'Program not found or access denied';
    END IF;

    v_limits := public.check_user_can_create_resource(v_user_id, 'sessions_per_program', p_program_id);

    IF session_data ? 'exercises' AND jsonb_typeof(session_data->'exercises') = 'array' THEN
        v_max_exercises_per_session := (v_limits->'limits'->>'max_exercises_per_session')::int;
        v_exercises_count := jsonb_array_length(session_data->'exercises');

        IF v_max_exercises_per_session IS NOT NULL AND v_exercises_count > v_max_exercises_per_session THEN
            RAISE EXCEPTION 'LIMIT_EXCEEDED:MAX_EXERCISES_PER_SESSION:%s/%s Cette seance depasse la limite de %s exercices par seance. Demande: %s',
                v_exercises_count, v_max_exercises_per_session, v_max_exercises_per_session, v_exercises_count;
        END IF;
    END IF;

    SELECT COALESCE(MAX(order_in_program), 0) + 1
    INTO new_order_in_program
    FROM sessions
    WHERE program_id = p_program_id;

    INSERT INTO sessions (program_id, name, order_in_program, type, style, parameters)
    VALUES (
        p_program_id,
        session_data->>'name',
        new_order_in_program,
        (session_data->>'type')::session_type,
        (session_data->>'style')::session_style,
        CASE
            WHEN (session_data->>'type')::session_type = 'AMRAP' THEN
                jsonb_build_object('duration', (session_data->>'duration')::bigint)
            WHEN (session_data->>'type')::session_type IN ('EMOM', 'HIIT') THEN
                jsonb_build_object('round_number', (session_data->>'round_number')::int)
            ELSE '{}'::jsonb
        END
    )
    RETURNING id INTO new_session_id;

    FOR exercise_data IN SELECT * FROM jsonb_array_elements(session_data->'exercises')
    LOOP
        new_exercise_id := public.upsert_exercise(v_user_id, exercise_data->>'name');

        INSERT INTO session_exercises (session_id, exercise_id, order_in_session, parameters)
        VALUES (
            new_session_id,
            new_exercise_id,
            (exercise_data->>'order_in_session')::INT,
            (exercise_data->'parameters')::jsonb
        )
        RETURNING id INTO new_session_exercise_id;

        INSERT INTO exercise_progressions (user_id, session_exercise_id, next_objective_parameters)
        VALUES (
            v_user_id,
            new_session_exercise_id,
            COALESCE(
                (exercise_data->'progression'->0->'next_objective_parameters')::jsonb,
                (exercise_data->'parameters')::jsonb
            )
        );
    END LOOP;

    RETURN (SELECT get_full_program_by_id(p_program_id));
END;
$$;

CREATE OR REPLACE FUNCTION public.update_full_session(p_session_data jsonb)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = 'public', 'pg_temp'
AS $$
DECLARE
    v_session_id INT;
    v_auth_user_id UUID := auth.uid();
    v_program_id INT;
    exercise_data jsonb;
    v_session_exercise_id INT;
    v_exercise_id BIGINT;
    v_existing_exercise_ids INT[];
    v_ids_to_keep INT[] := '{}'::int[];
    v_limits jsonb;
    v_max_exercises_per_session INT;
    v_exercises_count INT;
BEGIN
    v_session_id := (p_session_data->>'id')::int;
    IF v_session_id IS NULL THEN
        RAISE EXCEPTION 'Session ID is missing from the payload.';
    END IF;

    SELECT s.program_id
    INTO v_program_id
    FROM public.sessions s
    JOIN public.programs p ON p.id = s.program_id
    WHERE s.id = v_session_id
      AND p.user_id = v_auth_user_id;

    IF v_program_id IS NULL THEN
        RAISE EXCEPTION 'Session not found or access denied.';
    END IF;

    IF jsonb_array_length(p_session_data->'exercises') = 0 THEN
        RAISE EXCEPTION 'A session must contain at least one exercise.';
    END IF;

    IF p_session_data ? 'exercises' AND jsonb_typeof(p_session_data->'exercises') = 'array' THEN
        SELECT public.get_user_limits_with_usage(v_auth_user_id) INTO v_limits;
        v_max_exercises_per_session := (v_limits->'limits'->>'max_exercises_per_session')::int;
        v_exercises_count := jsonb_array_length(p_session_data->'exercises');

        IF v_max_exercises_per_session IS NOT NULL AND v_exercises_count > v_max_exercises_per_session THEN
            RAISE EXCEPTION 'LIMIT_EXCEEDED:MAX_EXERCISES_PER_SESSION:%s/%s Cette séance dépasse la limite de %s exercices par séance. Demandé: %s',
                v_exercises_count,
                v_max_exercises_per_session,
                v_max_exercises_per_session,
                v_exercises_count;
        END IF;
    END IF;

    UPDATE public.sessions
    SET
        name = p_session_data->>'name',
        parameters = CASE
            WHEN (p_session_data->>'type')::session_type = 'AMRAP' THEN jsonb_build_object('duration', (p_session_data->>'duration')::bigint)
            WHEN (p_session_data->>'type')::session_type IN ('EMOM', 'HIIT') THEN jsonb_build_object('round_number', (p_session_data->>'round_number')::int)
            ELSE '{}'::jsonb
        END
    WHERE id = v_session_id;

    SELECT array_agg(id) INTO v_existing_exercise_ids
    FROM public.session_exercises
    WHERE session_id = v_session_id;

    FOR exercise_data IN SELECT * FROM jsonb_array_elements(p_session_data->'exercises')
    LOOP
        IF exercise_data->'parameters' IS NULL THEN
            RAISE EXCEPTION 'Exercise "%" is missing required "parameters".', exercise_data->>'name';
        END IF;

        v_exercise_id := public.upsert_exercise(v_auth_user_id, exercise_data->>'name');

        v_session_exercise_id := (exercise_data->>'id')::int;

        IF v_session_exercise_id IS NULL OR v_session_exercise_id = 0 THEN
            INSERT INTO public.session_exercises (session_id, exercise_id, order_in_session, parameters)
            VALUES (
                v_session_id,
                v_exercise_id,
                (exercise_data->>'order_in_session')::int,
                (exercise_data->'parameters')::jsonb
            )
            RETURNING id INTO v_session_exercise_id;

            INSERT INTO public.exercise_progressions (user_id, session_exercise_id, next_objective_parameters)
            VALUES (
                v_auth_user_id,
                v_session_exercise_id,
                COALESCE(
                    (exercise_data->'progression'->0->'next_objective_parameters')::jsonb,
                    (exercise_data->'parameters')::jsonb
                )
            );
        ELSE
            UPDATE public.session_exercises
            SET
                order_in_session = (exercise_data->>'order_in_session')::int,
                parameters = (exercise_data->'parameters')::jsonb,
                exercise_id = v_exercise_id
            WHERE id = v_session_exercise_id
              AND session_id = v_session_id;

            UPDATE public.exercise_progressions
            SET next_objective_parameters = COALESCE(
                (exercise_data->'progression'->0->'next_objective_parameters')::jsonb,
                (exercise_data->'parameters')::jsonb
            )
            WHERE session_exercise_id = v_session_exercise_id;
        END IF;

        v_ids_to_keep := array_append(v_ids_to_keep, v_session_exercise_id);
    END LOOP;

    DELETE FROM public.session_exercises
    WHERE session_id = v_session_id
      AND id = ANY(COALESCE(v_existing_exercise_ids, '{}'::int[]))
      AND id NOT IN (SELECT unnest(v_ids_to_keep));

    RETURN jsonb_build_object(
        'program_id', v_program_id,
        'session', public.get_session_preview_by_id(v_session_id::bigint, v_auth_user_id)
    );
END;
$$;
