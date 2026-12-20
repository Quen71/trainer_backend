-- Migration: Read the frozen history
-- Description:
-- - get_session_log_by_id, get_user_sessions_logs and
--   get_profile_with_initial_data read the fields frozen at recording: the
--   format, the session, program and exercise names of the day
-- - they no longer join sessions, programs nor session_exercises, which may
--   have been edited or deleted since, and keep the athlete's notes through
--   session_logs.user_id
-- - session_id, and each exercise's session_exercise_id (read from the
--   column, no longer from the copy in performance), are null once the
--   session or the planned exercise is deleted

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
    'rounds', COALESCE(
      (
        SELECT jsonb_agg(
          jsonb_build_object(
            'id', rl.id,
            'round_number', rl.round_number,
            'exercises', COALESCE(
              (
                SELECT jsonb_agg(
                  el.performance || jsonb_build_object(
                    'type', sl.session_type,
                    'order_in_round_log', el.order_in_round_log,
                    'session_exercise_id', el.session_exercise_id
                  )
                  ORDER BY el.order_in_round_log
                )
                FROM public.exercises_logs el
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

CREATE OR REPLACE FUNCTION public.get_user_sessions_logs(page_number integer, page_size integer)
RETURNS jsonb
LANGUAGE sql
SECURITY DEFINER
SET search_path = 'public', 'pg_temp'
AS $$
  SELECT COALESCE(
    (
      SELECT jsonb_agg(
        public.get_session_log_by_id(sl.id)
        ORDER BY sl.started_at DESC
      )
      FROM (
        SELECT session_log.id, session_log.started_at
        FROM public.session_logs session_log
        WHERE session_log.user_id = auth.uid()
        ORDER BY session_log.started_at DESC
        LIMIT page_size
        OFFSET page_number * page_size
      ) sl
    ),
    '[]'::jsonb
  );
$$;

CREATE OR REPLACE FUNCTION public.get_profile_with_initial_data(p_limit integer)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = 'public', 'pg_temp'
AS $$
DECLARE
    v_user_id uuid := auth.uid();
BEGIN
    RETURN (
        SELECT jsonb_build_object(
            'id', p.id,
            'role', p.role,
            'full_name', p.full_name,
            'created_at', p.created_at,
            'updated_at', p.updated_at,
            'username', p.username,
            'session_measures_consent', public.get_session_measures_consent_json(p.id),
            'programs', COALESCE(
                (
                    SELECT jsonb_agg(
                        public.get_full_program_by_id(prog.id)
                        ORDER BY prog.created_at DESC
                    )
                    FROM (
                        SELECT pr.id, pr.created_at
                        FROM public.programs pr
                        WHERE pr.user_id = v_user_id
                        ORDER BY pr.created_at DESC
                        LIMIT p_limit
                    ) prog
                ),
                '[]'::jsonb
            ),
            'session_logs', COALESCE(
                (
                    SELECT jsonb_agg(
                        public.get_session_log_by_id(sl.id)
                        ORDER BY sl.started_at DESC
                    )
                    FROM (
                        SELECT session_log.id, session_log.started_at
                        FROM public.session_logs session_log
                        WHERE session_log.user_id = v_user_id
                        ORDER BY session_log.started_at DESC
                        LIMIT p_limit
                    ) sl
                ),
                '[]'::jsonb
            )
        )
        FROM public.profiles p
        WHERE p.id = v_user_id
    );
END;
$$;
