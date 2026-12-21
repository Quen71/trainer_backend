-- Migration: The records content of a note, first path: the max weight record
-- Description:
-- - performed_elements(format, performance): the elements of one exercise
--   log the athlete performed, as rows (set number, weight, reps): each set
--   of a Classic log, the exercise itself in AMRAP, EMOM and HIIT. Skipped
--   elements (is_skipped) are left out, and so are old elements at 0
--   repetitions, except in HIIT, which records no repetitions
-- - get_session_log_records(session log id): the records content of a note
--   (ADR 0005 in the app repository), by exercise_id and in the note's
--   format, against every session of the athlete recorded before it,
--   whatever its program or session, without any history limit. The same
--   exercise at two places of the session is judged once. Only the max
--   weight record so far: the heaviest weight performed beats every earlier
--   session; never the first time. The later rules redefine this function
-- - create_session_log returns it as `records`, beside the new log. The rest
--   is as in 20261220165746_planned_session_snapshot.sql

CREATE OR REPLACE FUNCTION public.performed_elements(
    p_session_type public.session_type,
    p_performance jsonb
)
RETURNS TABLE (set_number int, weight numeric, reps int)
LANGUAGE sql
IMMUTABLE
SET search_path = ''
AS $$
    SELECT e.set_number, e.weight, e.reps
    FROM (
        SELECT
            (s->>'number')::int AS set_number,
            (s->>'weight')::numeric AS weight,
            (s->>'reps')::int AS reps,
            COALESCE((s->>'is_skipped')::boolean, false) AS is_skipped
        FROM jsonb_array_elements(
            CASE
                WHEN p_session_type = 'CLASSIC'
                 AND jsonb_typeof(p_performance->'sets') = 'array'
                THEN p_performance->'sets'
                ELSE '[]'::jsonb
            END
        ) s
        UNION ALL
        SELECT
            NULL,
            (p_performance->>'weight')::numeric,
            (p_performance->>'reps_number')::int,
            COALESCE((p_performance->>'is_skipped')::boolean, false)
        WHERE p_session_type <> 'CLASSIC'
    ) e
    WHERE NOT e.is_skipped
      AND (p_session_type = 'HIIT' OR e.reps > 0);
$$;

COMMENT ON FUNCTION public.performed_elements(public.session_type, jsonb) IS
    'The elements of one exercise log the athlete performed: sets in Classic, the exercise itself otherwise; skipped elements and old 0-rep elements (outside HIIT) left out.';

CREATE OR REPLACE FUNCTION public.get_session_log_records(p_session_log_id bigint)
RETURNS jsonb
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = 'public', 'pg_temp'
AS $$
    WITH note AS (
        SELECT sl.id, sl.user_id, sl.session_type, sl.started_at
        FROM public.session_logs sl
        WHERE sl.id = p_session_log_id
          AND sl.user_id = auth.uid()
    ),
    places AS (
        SELECT
            el.exercise_id,
            el.performance->>'exercise_name' AS exercise_name,
            rl.round_number,
            el.order_in_round_log,
            el.performance
        FROM note
        JOIN public.round_logs rl ON rl.session_log_id = note.id
        JOIN public.exercises_logs el ON el.round_log_id = rl.id
    ),
    exercises AS (
        SELECT DISTINCT ON (p.exercise_id)
            p.exercise_id,
            p.exercise_name,
            p.round_number,
            p.order_in_round_log
        FROM places p
        ORDER BY p.exercise_id, p.round_number, p.order_in_round_log
    ),
    heaviest AS (
        -- The heaviest element performed of each exercise; at equal weight,
        -- the one with the most repetitions, then the first.
        SELECT DISTINCT ON (p.exercise_id)
            p.exercise_id,
            p.round_number,
            p.order_in_round_log,
            e.set_number,
            e.weight
        FROM places p
        CROSS JOIN note
        CROSS JOIN LATERAL public.performed_elements(note.session_type, p.performance) e
        ORDER BY
            p.exercise_id,
            e.weight DESC,
            e.reps DESC NULLS LAST,
            p.round_number,
            p.order_in_round_log,
            e.set_number
    ),
    before AS (
        -- The heaviest weight performed of each exercise in every earlier
        -- session of the athlete in the same format.
        SELECT el.exercise_id, max(e.weight) AS weight
        FROM note
        JOIN public.session_logs sl
          ON sl.user_id = note.user_id
         AND sl.session_type = note.session_type
         AND sl.started_at < note.started_at
        JOIN public.round_logs rl ON rl.session_log_id = sl.id
        JOIN public.exercises_logs el ON el.round_log_id = rl.id
        CROSS JOIN LATERAL public.performed_elements(sl.session_type, el.performance) e
        WHERE el.exercise_id IN (SELECT exercise_id FROM exercises)
        GROUP BY el.exercise_id
    )
    SELECT jsonb_build_object(
        'exercises', COALESCE(
            (
                SELECT jsonb_agg(
                    jsonb_build_object(
                        'exercise_id', x.exercise_id,
                        'exercise_name', x.exercise_name,
                        'records', COALESCE(
                            (
                                SELECT jsonb_agg(
                                    jsonb_build_object(
                                        'kind', 'max_weight',
                                        'value', h.weight,
                                        'previous', b.weight,
                                        'position', jsonb_build_object(
                                            'round_number', h.round_number,
                                            'order_in_round_log', h.order_in_round_log,
                                            'set_number', h.set_number
                                        )
                                    )
                                )
                                FROM heaviest h
                                JOIN before b ON b.exercise_id = h.exercise_id
                                WHERE h.exercise_id = x.exercise_id
                                  AND h.weight > b.weight
                            ),
                            '[]'::jsonb
                        )
                    )
                    ORDER BY x.round_number, x.order_in_round_log
                )
                FROM exercises x
            ),
            '[]'::jsonb
        )
    )
    FROM note;
$$;

COMMENT ON FUNCTION public.get_session_log_records(bigint) IS
    'The records content of a note of the signed-in athlete, computed at the date of the session against the earlier sessions in the same format (ADR 0005). NULL for a note that is not theirs.';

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
        program_name,
        planned_session_snapshot
    )
    VALUES (
        v_user_id,
        v_session_id,
        (session_log_data->>'started_at')::timestamptz,
        (session_log_data->>'ended_at')::timestamptz,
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
