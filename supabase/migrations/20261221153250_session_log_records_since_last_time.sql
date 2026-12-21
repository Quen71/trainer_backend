-- « Depuis la dernière fois » in the records content of a note (trainer#206,
-- trainer_backend#17).
--
-- get_session_log_records (20261221152211_session_log_records.sql) gives each
-- exercise of the note `since_last_time`: its best element compared with its
-- best element the last time (« la dernière fois ») the athlete performed it
-- in the same program session.
-- - The last time: the most recent earlier session log of the same program
--   session (session_id) where the exercise was performed; a session where
--   it was missing or skipped is passed over. The same exercise in another
--   program session is not a last time. A note whose program session was
--   deleted (session_id null) has no last time; its records are kept.
-- - The best element: the heaviest, then, at equal weight, the one with the
--   most repetitions (an EMOM interval, an AMRAP pass; the weight alone in
--   HIIT, which records no repetitions).
-- - Verdicts: `progress` (heavier with at least as many repetitions, or the
--   same weight with more), `equal` (same weight and repetitions), and
--   `heavier_fewer_reps` (heavier with fewer repetitions: both performances,
--   without a judgement). A drop is no verdict: `since_last_time` is null.
--   A HIIT exercise without weight on both days has nothing to compare: null.
-- - Each verdict carries both performances (weight, reps) and the position
--   of the note's best element.
-- The max weight record is unchanged, apart from its ordering: an element
-- without a weight now sorts last instead of first.

CREATE OR REPLACE FUNCTION public.get_session_log_records(p_session_log_id bigint)
RETURNS jsonb
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = 'public', 'pg_temp'
AS $$
    WITH note AS (
        SELECT sl.id, sl.user_id, sl.session_id, sl.session_type, sl.started_at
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
    best AS (
        -- The best element performed of each exercise: the heaviest; at
        -- equal weight, the one with the most repetitions, then the first.
        SELECT DISTINCT ON (p.exercise_id)
            p.exercise_id,
            p.round_number,
            p.order_in_round_log,
            e.set_number,
            e.weight,
            e.reps
        FROM places p
        CROSS JOIN note
        CROSS JOIN LATERAL public.performed_elements(note.session_type, p.performance) e
        ORDER BY
            p.exercise_id,
            e.weight DESC NULLS LAST,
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
    ),
    last_time AS (
        -- The best element of each exercise the last time it was performed
        -- in the note's program session: the most recent earlier log of the
        -- same session_id holding a performed element of it. No session_id,
        -- no last time.
        SELECT DISTINCT ON (el.exercise_id)
            el.exercise_id,
            e.weight,
            e.reps
        FROM note
        JOIN public.session_logs sl
          ON sl.user_id = note.user_id
         AND sl.session_id = note.session_id
         AND sl.session_type = note.session_type
         AND sl.started_at < note.started_at
        JOIN public.round_logs rl ON rl.session_log_id = sl.id
        JOIN public.exercises_logs el ON el.round_log_id = rl.id
        CROSS JOIN LATERAL public.performed_elements(sl.session_type, el.performance) e
        WHERE el.exercise_id IN (SELECT exercise_id FROM exercises)
        ORDER BY
            el.exercise_id,
            sl.started_at DESC,
            sl.id DESC,
            e.weight DESC NULLS LAST,
            e.reps DESC NULLS LAST
    ),
    since_last_time AS (
        -- The best element of the note against the last time's. Only
        -- progress and equality are verdicts; heavier with fewer repetitions
        -- gives both performances without a judgement; a drop gives nothing.
        SELECT
            b.exercise_id,
            jsonb_build_object(
                'verdict', v.verdict,
                'previous', jsonb_build_object('weight', l.weight, 'reps', l.reps),
                'current', jsonb_build_object('weight', b.weight, 'reps', b.reps),
                'position', jsonb_build_object(
                    'round_number', b.round_number,
                    'order_in_round_log', b.order_in_round_log,
                    'set_number', b.set_number
                )
            ) AS comparison
        FROM best b
        JOIN last_time l ON l.exercise_id = b.exercise_id
        CROSS JOIN note
        CROSS JOIN LATERAL (
            SELECT CASE
                WHEN b.weight > l.weight AND b.reps < l.reps THEN 'heavier_fewer_reps'
                WHEN b.weight > l.weight THEN 'progress'
                WHEN b.weight = l.weight AND b.reps > l.reps THEN 'progress'
                WHEN b.weight = l.weight
                 AND b.reps IS NOT DISTINCT FROM l.reps
                 AND (note.session_type <> 'HIIT' OR b.weight > 0) THEN 'equal'
            END AS verdict
        ) v
        WHERE v.verdict IS NOT NULL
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
                                FROM best h
                                JOIN before b ON b.exercise_id = h.exercise_id
                                WHERE h.exercise_id = x.exercise_id
                                  AND h.weight > b.weight
                            ),
                            '[]'::jsonb
                        ),
                        'since_last_time', (
                            SELECT s.comparison
                            FROM since_last_time s
                            WHERE s.exercise_id = x.exercise_id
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
    'The records content of a note of the signed-in athlete, computed at the date of the session against the earlier sessions in the same format, and since the last time of its program session (ADR 0005). NULL for a note that is not theirs.';
