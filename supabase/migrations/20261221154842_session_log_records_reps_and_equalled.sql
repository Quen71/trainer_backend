-- Repetitions max at a weight, body weight, record égalé and the main record
-- in the records content of a note (trainer#206, trainer_backend#18).
--
-- get_session_log_records (20261221153250_session_log_records_since_last_time.sql)
-- now gives each exercise every record it made, each with the weight and
-- repetitions of the element that made it, and `is_main`:
-- - `max_reps_at_weight`: at a weight already practiced, more repetitions in
--   one element (a set, an EMOM interval, an AMRAP pass) than ever at that
--   weight, unless a heavier weight was done with as many repetitions,
--   before or in the note itself (60 x 10 is no record beside 80 x 10).
--   One per weight of the note. Never in HIIT. `value` is the repetitions,
--   `previous` the most repetitions at that weight before.
-- - Body weight: the same rule at 0 kg gives the most repetitions in one
--   set; the first weight added beats 0 kg, so it is a max weight record.
-- - `equalled` (record égalé): the best element of the note equals the
--   record at the date of the note (the best element before it: the
--   heaviest, then the most repetitions) in weight and repetitions, and the
--   last time (« la dernière fois », same program session) was below it.
--   Without a last time, or after the same performance the last time, none.
--   `value` is the weight, `previous` is null.
-- - `is_main`: the main record of the exercise is its max weight record,
--   otherwise its repetitions record at the heaviest weight. A record
--   equalled is never the main one. Records come in that order: max weight,
--   repetitions from the heaviest weight down, record equalled.
-- `max_weight` and `since_last_time` are unchanged.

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
    elements AS (
        -- Every element of the note the athlete performed.
        SELECT
            p.exercise_id,
            p.round_number,
            p.order_in_round_log,
            e.set_number,
            e.weight,
            e.reps
        FROM places p
        CROSS JOIN note
        CROSS JOIN LATERAL public.performed_elements(note.session_type, p.performance) e
    ),
    best AS (
        -- The best element performed of each exercise: the heaviest; at
        -- equal weight, the one with the most repetitions, then the first.
        SELECT DISTINCT ON (n.exercise_id) n.*
        FROM elements n
        ORDER BY
            n.exercise_id,
            n.weight DESC NULLS LAST,
            n.reps DESC NULLS LAST,
            n.round_number,
            n.order_in_round_log,
            n.set_number
    ),
    earlier AS (
        -- Every element of the note's exercises the athlete performed in an
        -- earlier session in the same format.
        SELECT el.exercise_id, e.weight, e.reps
        FROM note
        JOIN public.session_logs sl
          ON sl.user_id = note.user_id
         AND sl.session_type = note.session_type
         AND sl.started_at < note.started_at
        JOIN public.round_logs rl ON rl.session_log_id = sl.id
        JOIN public.exercises_logs el ON el.round_log_id = rl.id
        CROSS JOIN LATERAL public.performed_elements(sl.session_type, el.performance) e
        WHERE el.exercise_id IN (SELECT exercise_id FROM exercises)
    ),
    record_before AS (
        -- The record of each exercise at the date of the note: its best
        -- element before it, the heaviest (its max weight), then the most
        -- repetitions.
        SELECT DISTINCT ON (x.exercise_id) x.exercise_id, x.weight, x.reps
        FROM earlier x
        ORDER BY x.exercise_id, x.weight DESC NULLS LAST, x.reps DESC NULLS LAST
    ),
    most_reps_at_weight AS (
        -- At each weight of each exercise of the note, the element with the
        -- most repetitions (the first of them). None in HIIT.
        SELECT DISTINCT ON (n.exercise_id, n.weight) n.*
        FROM elements n
        CROSS JOIN note
        WHERE note.session_type <> 'HIIT'
          AND n.weight IS NOT NULL
        ORDER BY
            n.exercise_id,
            n.weight,
            n.reps DESC,
            n.round_number,
            n.order_in_round_log,
            n.set_number
    ),
    reps_records AS (
        -- More repetitions at a weight already practiced than ever at it,
        -- unless a heavier weight was done with as many repetitions, before
        -- or in the note itself (60 x 10 is no record beside 80 x 10).
        SELECT m.*, prev.reps AS previous
        FROM most_reps_at_weight m
        CROSS JOIN LATERAL (
            SELECT max(x.reps) AS reps
            FROM earlier x
            WHERE x.exercise_id = m.exercise_id
              AND x.weight = m.weight
        ) prev
        WHERE m.reps > prev.reps
          AND NOT EXISTS (
              SELECT 1
              FROM earlier x
              WHERE x.exercise_id = m.exercise_id
                AND x.weight > m.weight
                AND x.reps >= m.reps
          )
          AND NOT EXISTS (
              SELECT 1
              FROM elements n
              WHERE n.exercise_id = m.exercise_id
                AND n.weight > m.weight
                AND n.reps >= m.reps
          )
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
    equalled AS (
        -- Record égalé: the best element of the note equals the record, in
        -- weight and repetitions, and the last time was below it. Without a
        -- last time, or with the same performance the last time, none.
        SELECT b.*
        FROM best b
        JOIN record_before r
          ON r.exercise_id = b.exercise_id
         AND r.weight = b.weight
         AND r.reps IS NOT DISTINCT FROM b.reps
        JOIN last_time l ON l.exercise_id = b.exercise_id
        WHERE NOT (l.weight = r.weight AND l.reps IS NOT DISTINCT FROM r.reps)
    ),
    all_records AS (
        -- Every record of the note: max weight, repetitions at each weight,
        -- and the record equalled (which beats nothing: no previous value).
        SELECT
            h.exercise_id,
            'max_weight' AS kind,
            h.weight AS value,
            b.weight AS previous,
            h.weight,
            h.reps,
            h.round_number,
            h.order_in_round_log,
            h.set_number
        FROM best h
        JOIN record_before b ON b.exercise_id = h.exercise_id
        WHERE h.weight > b.weight
        UNION ALL
        SELECT
            r.exercise_id,
            'max_reps_at_weight',
            r.reps,
            r.previous,
            r.weight,
            r.reps,
            r.round_number,
            r.order_in_round_log,
            r.set_number
        FROM reps_records r
        UNION ALL
        SELECT
            q.exercise_id,
            'equalled',
            q.weight,
            NULL,
            q.weight,
            q.reps,
            q.round_number,
            q.order_in_round_log,
            q.set_number
        FROM equalled q
    ),
    records AS (
        -- The records of each exercise in order: max weight, repetitions
        -- from the heaviest weight down, then the record equalled. The first
        -- is the main record, unless it is a record equalled.
        SELECT
            a.*,
            row_number() OVER (
                PARTITION BY a.exercise_id
                ORDER BY
                    CASE a.kind
                        WHEN 'max_weight' THEN 0
                        WHEN 'max_reps_at_weight' THEN 1
                        ELSE 2
                    END,
                    a.weight DESC
            ) AS rank
        FROM all_records a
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
                                        'kind', r.kind,
                                        'value', r.value,
                                        'previous', r.previous,
                                        'weight', r.weight,
                                        'reps', r.reps,
                                        'is_main', r.rank = 1 AND r.kind <> 'equalled',
                                        'position', jsonb_build_object(
                                            'round_number', r.round_number,
                                            'order_in_round_log', r.order_in_round_log,
                                            'set_number', r.set_number
                                        )
                                    )
                                    ORDER BY r.rank
                                )
                                FROM records r
                                WHERE r.exercise_id = x.exercise_id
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
    'The records content of a note of the signed-in athlete (max weight, repetitions at a weight, record equalled, the main record), computed at the date of the session against the earlier sessions in the same format, and since the last time of its program session (ADR 0005). NULL for a note that is not theirs.';
