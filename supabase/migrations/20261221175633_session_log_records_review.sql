-- Review of the records content (trainer#206, trainer_backend#16-#22).
--
-- get_session_log_records (20261221165319_session_log_with_records.sql):
-- - `has_sheet`: an exercise has a sheet to open unless the note is its
--   first time in the note's format (later sessions do not give it one), or
--   it is HIIT never loaded.
-- - The AMRAP score's `since_last_time` is a progress only: the same score as
--   the most recent time is no verdict. The score's record égalé stays.
-- - Each element of the histogram gains `order_in_round_log`, its place in
--   its round, so the sets of two places of one exercise can be told apart.
-- - The rules of a repetitions record, and of what beats one, are written
--   once (the CTE reps_record_sessions, over the whole history) for the
--   records of the note, what has beaten them since and the histogram's
--   stars. The output is unchanged (same JSON for the 189 notes of three
--   large histories of the test project, same time).
--
-- get_session_log_with_records (same file): a note that does not exist and
-- another athlete's note raise the same history error,
-- 'HISTORY_SESSION_LOG_NOT_FOUND: session log not found'.
--
-- Surface: get_session_log_with_records is the only one the app calls;
-- get_session_log_records, performed_elements and with_starting_objective
-- are internal (their callers are SECURITY DEFINER functions owned by
-- postgres).

CREATE OR REPLACE FUNCTION public.get_session_log_records(p_session_log_id bigint)
RETURNS jsonb
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = 'public', 'pg_temp'
AS $$
    WITH note AS (
        SELECT
            sl.id,
            sl.user_id,
            sl.session_id,
            sl.session_type,
            sl.started_at,
            sl.planned_session_snapshot AS snapshot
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
    history AS (
        -- Every element of the note's exercises the athlete performed in a
        -- session in the same format, whatever its date: the earlier
        -- sessions, the note itself and the later sessions.
        SELECT
            el.exercise_id,
            sl.id AS session_log_id,
            sl.started_at,
            sl.session_id,
            sl.session_name,
            rl.round_number,
            el.order_in_round_log,
            e.set_number,
            e.weight,
            e.reps
        FROM note
        JOIN public.session_logs sl
          ON sl.user_id = note.user_id
         AND sl.session_type = note.session_type
        JOIN public.round_logs rl ON rl.session_log_id = sl.id
        JOIN public.exercises_logs el ON el.round_log_id = rl.id
        CROSS JOIN LATERAL public.performed_elements(sl.session_type, el.performance) e
        WHERE el.exercise_id IN (SELECT exercise_id FROM exercises)
    ),
    earlier AS (
        -- Every element of the note's exercises the athlete performed in an
        -- earlier session in the same format.
        SELECT h.exercise_id, h.weight, h.reps
        FROM history h
        CROSS JOIN note
        WHERE h.started_at < note.started_at
    ),
    later AS (
        -- Every element of the note's exercises the athlete performed in a
        -- later session in the same format, whatever its program.
        SELECT h.*
        FROM history h
        CROSS JOIN note
        WHERE h.started_at > note.started_at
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
    history_at_weight AS (
        -- The most repetitions at each weight of each session of the
        -- history, and the most at that weight in the earlier sessions.
        -- None in HIIT.
        SELECT
            a.*,
            max(a.reps) OVER (
                PARTITION BY a.exercise_id, a.weight
                ORDER BY a.started_at
                RANGE BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW
                EXCLUDE GROUP
            ) AS earlier_reps
        FROM (
            SELECT
                h.exercise_id,
                h.session_log_id,
                h.started_at,
                h.weight,
                max(h.reps) AS reps
            FROM history h
            CROSS JOIN note
            WHERE note.session_type <> 'HIIT'
              AND h.weight IS NOT NULL
            GROUP BY h.exercise_id, h.session_log_id, h.started_at, h.weight
        ) a
    ),
    reps_record_sessions AS (
        -- Each repetitions record at a weight a session of the history made
        -- at its date, the note's included: more repetitions at a weight
        -- already practiced than ever at it, unless a heavier weight was done
        -- with as many repetitions, before or in that session (60 x 10 is no
        -- record beside 80 x 10). With what has beaten it since: the best
        -- later element with as many repetitions or more at that weight or a
        -- heavier one, with more of either, the heaviest, then the most
        -- repetitions, in the first session that performed it.
        SELECT
            r.exercise_id,
            r.session_log_id,
            r.weight,
            r.earlier_reps AS previous,
            c.weight AS beaten_weight,
            c.reps AS beaten_reps,
            c.session_log_id AS beaten_session_log_id,
            c.started_at AS beaten_started_at
        FROM history_at_weight r
        LEFT JOIN LATERAL (
            SELECT q.weight, q.reps, q.session_log_id, q.started_at
            FROM history_at_weight q
            WHERE q.exercise_id = r.exercise_id
              AND q.started_at > r.started_at
              AND q.weight >= r.weight
              AND q.reps >= r.reps
              AND (q.weight > r.weight OR q.reps > r.reps)
            ORDER BY q.weight DESC, q.reps DESC, q.started_at, q.session_log_id
            LIMIT 1
        ) c ON true
        WHERE r.reps > r.earlier_reps
          AND NOT EXISTS (
              SELECT 1
              FROM history_at_weight q
              WHERE q.exercise_id = r.exercise_id
                AND (q.started_at < r.started_at OR q.session_log_id = r.session_log_id)
                AND q.weight > r.weight
                AND q.reps >= r.reps
          )
    ),
    reps_records AS (
        -- The note's repetitions records, each at the element that made it.
        SELECT m.*, s.previous, s.beaten_weight, s.beaten_reps,
            s.beaten_session_log_id, s.beaten_started_at
        FROM most_reps_at_weight m
        CROSS JOIN note
        JOIN reps_record_sessions s
          ON s.exercise_id = m.exercise_id
         AND s.session_log_id = note.id
         AND s.weight = m.weight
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
        -- A repetitions record comes with what has beaten it since.
        SELECT
            h.exercise_id,
            'max_weight' AS kind,
            h.weight AS value,
            b.weight AS previous,
            h.weight,
            h.reps,
            h.round_number,
            h.order_in_round_log,
            h.set_number,
            NULL::numeric AS beaten_weight,
            NULL::integer AS beaten_reps,
            NULL::bigint AS beaten_session_log_id,
            NULL::timestamptz AS beaten_started_at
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
            r.set_number,
            r.beaten_weight,
            r.beaten_reps,
            r.beaten_session_log_id,
            r.beaten_started_at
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
            q.set_number,
            NULL,
            NULL,
            NULL,
            NULL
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
    records_now AS (
        -- Each record, and what has beaten it since (« de l'époque »): the
        -- best element of the later sessions doing better, the heaviest, then
        -- the most repetitions, in the first session that performed it, with
        -- the gap. A max weight record is beaten by a heavier element; a
        -- repetitions record as reps_record_sessions tells (the rule of the
        -- histogram's stars); a record equalled by a heavier element, or as
        -- heavy with more repetitions.
        SELECT
            r.*,
            CASE WHEN c.session_log_id IS NOT NULL THEN jsonb_build_object(
                'current', jsonb_build_object('weight', c.weight, 'reps', c.reps),
                'session_log_id', c.session_log_id,
                'started_at', c.started_at,
                'gap', jsonb_build_object(
                    'weight', c.weight - r.weight,
                    'reps', c.reps - r.reps
                )
            ) END AS beaten_since
        FROM records r
        LEFT JOIN LATERAL (
            SELECT
                r.beaten_weight AS weight,
                r.beaten_reps AS reps,
                r.beaten_session_log_id AS session_log_id,
                r.beaten_started_at AS started_at
            WHERE r.kind = 'max_reps_at_weight'
            UNION ALL (
                SELECT l.weight, l.reps, l.session_log_id, l.started_at
                FROM later l
                WHERE r.kind <> 'max_reps_at_weight'
                  AND l.exercise_id = r.exercise_id
                  AND (
                      l.weight > r.weight
                      OR (r.kind = 'equalled' AND l.weight = r.weight AND l.reps > r.reps)
                  )
                ORDER BY
                    l.weight DESC,
                    l.reps DESC NULLS LAST,
                    l.started_at,
                    l.session_log_id
                LIMIT 1
            )
        ) c ON true
    ),
    since_last_time AS (
        -- The best element of the note against the last time's. Only
        -- progress and equality are verdicts; heavier with fewer repetitions
        -- gives both performances without a judgement; a drop gives nothing.
        -- What has beaten it since (« de l'époque »): the best of the later
        -- times of the same program session whose best element is a
        -- progress on the note's (heavier with at least as many repetitions,
        -- or as heavy with more), in the first session that performed it,
        -- with the gap.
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
                ),
                'beaten_since', CASE WHEN c.session_log_id IS NOT NULL THEN jsonb_build_object(
                    'current', jsonb_build_object('weight', c.weight, 'reps', c.reps),
                    'session_log_id', c.session_log_id,
                    'started_at', c.started_at,
                    'gap', jsonb_build_object(
                        'weight', c.weight - b.weight,
                        'reps', c.reps - b.reps
                    )
                ) END
            ) AS comparison
        FROM best b
        JOIN last_time l ON l.exercise_id = b.exercise_id
        CROSS JOIN note
        LEFT JOIN LATERAL (
            SELECT t.*
            FROM (
                SELECT DISTINCT ON (x.session_log_id)
                    x.weight,
                    x.reps,
                    x.session_log_id,
                    x.started_at
                FROM later x
                WHERE x.exercise_id = b.exercise_id
                  AND x.session_id = note.session_id
                ORDER BY x.session_log_id, x.weight DESC, x.reps DESC NULLS LAST
            ) t
            WHERE (t.weight > b.weight AND (t.reps < b.reps) IS NOT TRUE)
               OR (t.weight = b.weight AND t.reps > b.reps)
            ORDER BY t.weight DESC, t.reps DESC NULLS LAST, t.started_at, t.session_log_id
            LIMIT 1
        ) c ON true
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
    ),
    compared AS (
        -- The earlier times the note's AMRAP score is compared with: every
        -- earlier note of the same program session whose planned session
        -- snapshot (version 1) has the same duration as the note's, even if
        -- its exercises, repetitions or weights have changed. Without a
        -- snapshot of the note, or without a program session, none.
        SELECT sl.id, sl.started_at
        FROM note
        JOIN public.session_logs sl
          ON sl.user_id = note.user_id
         AND sl.session_id = note.session_id
         AND sl.session_type = note.session_type
         AND sl.started_at < note.started_at
        WHERE note.session_type = 'AMRAP'
          AND note.snapshot->'version' = '1'::jsonb
          AND jsonb_typeof(note.snapshot->'duration') = 'number'
          AND sl.planned_session_snapshot->'version' = '1'::jsonb
          AND sl.planned_session_snapshot->'duration' = note.snapshot->'duration'
    ),
    compared_later AS (
        -- The later times that can beat the note's AMRAP score since
        -- (« de l'époque »): chosen as `compared`, after the note.
        SELECT sl.id, sl.started_at
        FROM note
        JOIN public.session_logs sl
          ON sl.user_id = note.user_id
         AND sl.session_id = note.session_id
         AND sl.session_type = note.session_type
         AND sl.started_at > note.started_at
        WHERE note.session_type = 'AMRAP'
          AND note.snapshot->'version' = '1'::jsonb
          AND jsonb_typeof(note.snapshot->'duration') = 'number'
          AND sl.planned_session_snapshot->'version' = '1'::jsonb
          AND sl.planned_session_snapshot->'duration' = note.snapshot->'duration'
    ),
    scored AS (
        -- The AMRAP notes whose score is computed: the note, the earlier
        -- times it is compared with and the later ones.
        SELECT note.id, note.started_at
        FROM note
        WHERE note.session_type = 'AMRAP'
        UNION ALL
        SELECT c.id, c.started_at
        FROM compared c
        UNION ALL
        SELECT c.id, c.started_at
        FROM compared_later c
    ),
    scored_rounds AS (
        -- Each round of a scored note: whether it is completed, how many
        -- elements of it were performed and their repetitions.
        SELECT
            s.id AS session_log_id,
            rl.is_completed,
            count(e.reps) AS performed,
            COALESCE(sum(e.reps), 0) AS reps
        FROM scored s
        JOIN public.round_logs rl ON rl.session_log_id = s.id
        LEFT JOIN public.exercises_logs el ON el.round_log_id = rl.id
        LEFT JOIN LATERAL public.performed_elements('AMRAP', el.performance) e ON true
        GROUP BY s.id, rl.id, rl.is_completed
    ),
    scores AS (
        -- The AMRAP score of each scored note: its completed rounds holding a
        -- performed element, then the repetitions performed in its unfinished
        -- round.
        SELECT
            s.id,
            s.started_at,
            count(*) FILTER (WHERE r.is_completed AND r.performed > 0) AS rounds,
            COALESCE(sum(r.reps) FILTER (WHERE NOT r.is_completed), 0) AS reps
        FROM scored s
        LEFT JOIN scored_rounds r ON r.session_log_id = s.id
        GROUP BY s.id, s.started_at
    ),
    best_before AS (
        -- The best score of the earlier times compared: the most rounds,
        -- then the most repetitions.
        SELECT s.rounds, s.reps
        FROM scores s
        JOIN compared c ON c.id = s.id
        ORDER BY s.rounds DESC, s.reps DESC
        LIMIT 1
    ),
    latest_before AS (
        -- The score of the most recent earlier time compared.
        SELECT s.rounds, s.reps
        FROM scores s
        JOIN compared c ON c.id = s.id
        ORDER BY s.started_at DESC, s.id DESC
        LIMIT 1
    ),
    best_after AS (
        -- What has beaten the note's score since: the best score of the
        -- later times above it (the most rounds, then the most repetitions),
        -- the first time it was scored.
        SELECT s.id, s.started_at, s.rounds, s.reps
        FROM scores s
        JOIN compared_later c ON c.id = s.id
        CROSS JOIN note
        JOIN scores n ON n.id = note.id
        WHERE (s.rounds, s.reps) > (n.rounds, n.reps)
        ORDER BY s.rounds DESC, s.reps DESC, s.started_at, s.id
        LIMIT 1
    ),
    amrap_score AS (
        -- The note's AMRAP score, its record and its comparison with the
        -- most recent earlier time. More rounds wins, then, at equal rounds,
        -- more repetitions. Beating every earlier time is a record; equalling
        -- the best of them after a most recent time below it is a record
        -- equalled. Only progress since the most recent time is a verdict.
        -- Never the first time. Both verdicts are « de l'époque » once a
        -- later time scored more, with that score, its date and the gap.
        SELECT jsonb_build_object(
            'rounds', n.rounds,
            'reps', n.reps,
            'record', CASE
                WHEN (n.rounds, n.reps) > (b.rounds, b.reps) THEN jsonb_build_object(
                    'kind', 'max_score',
                    'previous', jsonb_build_object('rounds', b.rounds, 'reps', b.reps),
                    'beaten_since', z.beaten_since
                )
                WHEN (n.rounds, n.reps) = (b.rounds, b.reps)
                 AND (l.rounds, l.reps) < (b.rounds, b.reps) THEN jsonb_build_object(
                    'kind', 'equalled',
                    'previous', NULL,
                    'beaten_since', z.beaten_since
                )
            END,
            'since_last_time', CASE
                WHEN (n.rounds, n.reps) > (l.rounds, l.reps) THEN jsonb_build_object(
                    'verdict', 'progress',
                    'previous', jsonb_build_object('rounds', l.rounds, 'reps', l.reps),
                    'beaten_since', z.beaten_since
                )
            END
        ) AS score
        FROM note
        JOIN scores n ON n.id = note.id
        LEFT JOIN best_before b ON true
        LEFT JOIN latest_before l ON true
        LEFT JOIN best_after a ON true
        CROSS JOIN LATERAL (
            SELECT CASE WHEN a.id IS NOT NULL THEN jsonb_build_object(
                'current', jsonb_build_object('rounds', a.rounds, 'reps', a.reps),
                'session_log_id', a.id,
                'started_at', a.started_at,
                'gap', jsonb_build_object(
                    'rounds', a.rounds - n.rounds,
                    'reps', a.reps - n.reps
                )
            ) END AS beaten_since
        ) z
    ),
    history_sessions AS (
        -- Each session of each exercise's histogram: the sessions holding a
        -- performed element of it, with their elements in order.
        SELECT
            h.exercise_id,
            h.session_log_id,
            h.started_at,
            h.session_name,
            h.session_log_id = note.id
                OR COALESCE(h.session_id = note.session_id, false) AS is_same_session,
            max(h.weight) AS max_weight,
            max(h.reps) AS max_reps,
            sum(h.weight * h.reps) AS volume,
            sum(h.reps) AS total_reps,
            jsonb_agg(
                jsonb_build_object(
                    'weight', h.weight,
                    'reps', h.reps,
                    'round_number', h.round_number,
                    'order_in_round_log', h.order_in_round_log,
                    'set_number', h.set_number
                )
                ORDER BY h.round_number, h.order_in_round_log, h.set_number
            ) AS elements
        FROM history h
        CROSS JOIN note
        GROUP BY
            h.exercise_id,
            h.session_log_id,
            h.started_at,
            h.session_name,
            h.session_id,
            note.id,
            note.session_id
    ),
    weight_stars AS (
        -- Each session that made a max weight record at its date: heavier
        -- than every earlier session. It still holds while no later session
        -- is heavier.
        SELECT
            w.exercise_id,
            w.session_log_id,
            w.later_max IS NULL OR w.later_max <= w.max_weight AS holds
        FROM (
            SELECT
                s.exercise_id,
                s.session_log_id,
                s.max_weight,
                max(s.max_weight) OVER (
                    PARTITION BY s.exercise_id
                    ORDER BY s.started_at
                    RANGE BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW
                    EXCLUDE GROUP
                ) AS earlier_max,
                max(s.max_weight) OVER (
                    PARTITION BY s.exercise_id
                    ORDER BY s.started_at
                    RANGE BETWEEN CURRENT ROW AND UNBOUNDED FOLLOWING
                    EXCLUDE GROUP
                ) AS later_max
            FROM history_sessions s
        ) w
        WHERE w.max_weight > w.earlier_max
    ),
    stars AS (
        -- The star of each session that made a record (max weight or
        -- repetitions at a weight, as reps_record_sessions tells; a record
        -- equalled is none): full while one of its records still holds,
        -- empty once all are beaten.
        SELECT
            t.exercise_id,
            t.session_log_id,
            CASE WHEN bool_or(t.holds) THEN 'full' ELSE 'empty' END AS star
        FROM (
            SELECT * FROM weight_stars
            UNION ALL
            SELECT
                r.exercise_id,
                r.session_log_id,
                r.beaten_session_log_id IS NULL AS holds
            FROM reps_record_sessions r
        ) t
        GROUP BY t.exercise_id, t.session_log_id
    ),
    units AS (
        -- What each histogram measures: the repetitions while the exercise
        -- was only ever performed at body weight (never in HIIT), otherwise
        -- the weight over the whole history. A sheet to open unless the note
        -- is the exercise's first time in this format (later sessions do not
        -- give it one), or in HIIT never loaded.
        SELECT
            s.exercise_id,
            CASE
                WHEN note.session_type <> 'HIIT' AND max(s.max_weight) = 0 THEN 'reps'
                ELSE 'weight'
            END AS unit,
            bool_or(s.started_at < note.started_at)
                AND (note.session_type <> 'HIIT' OR max(s.max_weight) > 0) AS has_sheet
        FROM history_sessions s
        CROSS JOIN note
        GROUP BY s.exercise_id, note.session_type, note.started_at
    ),
    current_records AS (
        -- The best element of each exercise's whole history: the heaviest,
        -- then the most repetitions.
        SELECT DISTINCT ON (h.exercise_id) h.exercise_id, h.weight, h.reps
        FROM history h
        ORDER BY h.exercise_id, h.weight DESC NULLS LAST, h.reps DESC NULLS LAST
    ),
    histograms AS (
        -- Each exercise's histogram, its sessions oldest first, in its unit:
        -- the max weight and the volume, or the most repetitions in one
        -- element and their total.
        SELECT
            s.exercise_id,
            jsonb_build_object(
                'unit', u.unit,
                'current_record', (
                    SELECT jsonb_build_object(
                        'value', CASE u.unit WHEN 'reps' THEN c.reps ELSE c.weight END,
                        'weight', c.weight,
                        'reps', c.reps
                    )
                    FROM current_records c
                    WHERE c.exercise_id = s.exercise_id
                ),
                'sessions', jsonb_agg(
                    jsonb_build_object(
                        'session_log_id', s.session_log_id,
                        'started_at', s.started_at,
                        'session_name', s.session_name,
                        'is_same_session', s.is_same_session,
                        'value', CASE u.unit WHEN 'reps' THEN s.max_reps ELSE s.max_weight END,
                        'volume', CASE u.unit WHEN 'reps' THEN s.total_reps ELSE s.volume END,
                        'star', t.star,
                        'elements', s.elements
                    )
                    ORDER BY s.started_at, s.session_log_id
                )
            ) AS histogram,
            u.has_sheet
        FROM history_sessions s
        JOIN units u ON u.exercise_id = s.exercise_id
        LEFT JOIN stars t
          ON t.exercise_id = s.exercise_id
         AND t.session_log_id = s.session_log_id
        GROUP BY s.exercise_id, u.unit, u.has_sheet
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
                                        ),
                                        'beaten_since', r.beaten_since
                                    )
                                    ORDER BY r.rank
                                )
                                FROM records_now r
                                WHERE r.exercise_id = x.exercise_id
                            ),
                            '[]'::jsonb
                        ),
                        'since_last_time', (
                            SELECT s.comparison
                            FROM since_last_time s
                            WHERE s.exercise_id = x.exercise_id
                        ),
                        'histogram', COALESCE(
                            g.histogram,
                            jsonb_build_object(
                                'unit', 'weight',
                                'current_record', NULL,
                                'sessions', '[]'::jsonb
                            )
                        ),
                        'has_sheet', COALESCE(g.has_sheet, false)
                    )
                    ORDER BY x.round_number, x.order_in_round_log
                )
                FROM exercises x
                LEFT JOIN histograms g ON g.exercise_id = x.exercise_id
            ),
            '[]'::jsonb
        ),
        'amrap_score', (SELECT a.score FROM amrap_score a)
    )
    FROM note;
$$;

COMMENT ON FUNCTION public.get_session_log_records(bigint) IS
    'The records content of a note of the signed-in athlete (max weight, repetitions at a weight, record equalled, the main record), computed at the date of the session against the earlier sessions in the same format, and since the last time of its program session; for an AMRAP note, its score compared with the earlier times of its program session at equal duration; each verdict with what has beaten it since in a later session (« de l''époque »), if any; and the Histogramme des charges of each exercise, later sessions included (ADR 0005). NULL for a note that is not theirs.';

CREATE OR REPLACE FUNCTION public.get_session_log_with_records(p_session_log_id bigint)
RETURNS jsonb
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = 'public', 'pg_temp'
AS $$
DECLARE
  v_session_log jsonb := public.get_session_log_by_id(p_session_log_id);
BEGIN
  -- Another athlete's note reads as missing: its existence is not revealed.
  IF v_session_log IS NULL THEN
    RAISE EXCEPTION 'HISTORY_SESSION_LOG_NOT_FOUND: session log not found'
      USING ERRCODE = 'P0002';
  END IF;

  RETURN jsonb_build_object(
    'session_log', v_session_log,
    'records', public.get_session_log_records(p_session_log_id)
  );
END;
$$;

COMMENT ON FUNCTION public.get_session_log_with_records(bigint) IS
    'A note of the signed-in athlete as get_session_log_by_id reads it, with its records content (get_session_log_records), for the detail of a note at each opening (ADR 0005). A missing note and another athlete''s note raise the same error (HISTORY_SESSION_LOG_NOT_FOUND).';

-- ============================================================================
-- Surface
-- ============================================================================

REVOKE EXECUTE ON FUNCTION public.get_session_log_with_records(bigint) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.get_session_log_with_records(bigint) TO authenticated;

REVOKE EXECUTE ON FUNCTION public.get_session_log_records(bigint) FROM PUBLIC, anon, authenticated;
REVOKE EXECUTE ON FUNCTION public.performed_elements(public.session_type, jsonb) FROM PUBLIC, anon, authenticated;
REVOKE EXECUTE ON FUNCTION public.with_starting_objective(jsonb, jsonb, text) FROM PUBLIC, anon, authenticated;
