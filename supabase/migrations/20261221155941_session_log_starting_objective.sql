-- Migration: The starting objective of each element of a note, and the exercise of each exercise log
-- Description:
-- - public.with_starting_objective(element, objective, reps key): the
--   element (a Classic set, or an AMRAP, EMOM or HIIT exercise log) with
--   'starting_objective' ({reps, weight}, from the planned session
--   snapshot) and 'starting_objective_missed': a lower weight, or the same
--   weight with fewer repetitions; never a heavier weight, never a skipped
--   element. The element unchanged when there is no objective to judge it
--   against
-- - get_session_log_by_id serves 'exercise_id' on each exercise log, and
--   judges each element against the objective of its place in the
--   snapshot: the planned exercise with the log's session_exercise_id (once
--   the planned exercise is deleted and the log's is NULL, the one whose
--   order_in_session is the log's order_in_round_log), then for a Classic
--   set the planned set whose order_in_exercise is the set's number.
--   Without a snapshot, or with one of an unknown version: nothing added.
--   The rest is as in 20261220165746_planned_session_snapshot.sql.
--   create_session_log (its note), get_user_sessions_logs and
--   get_profile_with_initial_data read through it

CREATE OR REPLACE FUNCTION public.with_starting_objective(
    p_element jsonb,
    p_objective jsonb,
    p_reps_key text
)
RETURNS jsonb
LANGUAGE sql
IMMUTABLE
SET search_path = ''
AS $$
  SELECT CASE
    WHEN jsonb_typeof(p_objective->'weight') IS DISTINCT FROM 'number' THEN p_element
    ELSE p_element || jsonb_build_object(
      'starting_objective', jsonb_build_object(
        'reps', CASE WHEN p_reps_key IS NOT NULL THEN p_objective->'reps_number' END,
        'weight', p_objective->'weight'
      ),
      'starting_objective_missed', COALESCE(
        NOT COALESCE((p_element->>'is_skipped')::boolean, false)
        AND (
          (p_element->>'weight')::numeric < (p_objective->>'weight')::numeric
          OR (
            (p_element->>'weight')::numeric = (p_objective->>'weight')::numeric
            AND (p_element->>p_reps_key)::int < (p_objective->>'reps_number')::int
          )
        ),
        false
      )
    )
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
