-- Migration: set_session_log_measures and session measures in history
-- Description:
-- - set_session_log_measures completes a recorded session log of the
--   signed-in athlete with its session measures, after the fact
-- - no session measure is ever written without a granted measures consent,
--   whether through the RPC or a direct table write
-- - every session log built by get_session_log_by_id (Notes list, profile,
--   create_session_log response) carries its measures, null when it has none
--
-- Errors the app can tell apart (PostgrestException.message prefix):
-- - SESSION_LOG_NOT_FOUND: no such log for the signed-in athlete
-- - MEASURES_CONSENT_REQUIRED: the athlete's measures consent is not granted

-- ============================================================================
-- Consent guard on session_logs
-- ============================================================================

CREATE OR REPLACE FUNCTION public.guard_session_measures_consent()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, pg_temp
AS $$
BEGIN
  IF (
    NEW.active_kcal IS NOT NULL
    OR NEW.total_kcal IS NOT NULL
    OR NEW.avg_heart_rate IS NOT NULL
    OR NEW.max_heart_rate IS NOT NULL
    OR NEW.heart_rate_curve IS NOT NULL
    OR NEW.health_workout_uuid IS NOT NULL
  ) AND NOT EXISTS (
    SELECT 1
    FROM public.profiles p
    WHERE p.id = NEW.user_id
      AND p.session_measures_consent = 'granted'
  ) THEN
    RAISE EXCEPTION 'MEASURES_CONSENT_REQUIRED: session measures need a granted measures consent';
  END IF;

  RETURN NEW;
END;
$$;

CREATE TRIGGER guard_session_measures_consent
BEFORE INSERT OR UPDATE OF
  active_kcal,
  total_kcal,
  avg_heart_rate,
  max_heart_rate,
  heart_rate_curve,
  health_workout_uuid
ON public.session_logs
FOR EACH ROW
EXECUTE FUNCTION public.guard_session_measures_consent();

-- ============================================================================
-- Session log builder with measures
-- ============================================================================

CREATE OR REPLACE FUNCTION public.get_session_log_by_id(
  p_session_log_id bigint
)
RETURNS jsonb
LANGUAGE sql
SECURITY DEFINER
SET search_path = public, pg_temp
AS $$
  SELECT jsonb_build_object(
    'id', sl.id,
    'session_id', sl.session_id,
    'name', s.name,
    'program_name', p.name,
    'started_at', sl.started_at,
    'ended_at', sl.ended_at,
    'type', s.type,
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
                    'type', s.type,
                    'order_in_round_log', el.order_in_round_log,
                    'exercise_name', ex.name
                  )
                  ORDER BY el.order_in_round_log
                )
                FROM public.exercises_logs el
                JOIN public.session_exercises se ON se.id = el.session_exercise_id
                JOIN public.exercises ex ON ex.id = se.exercise_id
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
  JOIN public.sessions s ON s.id = sl.session_id
  JOIN public.programs p ON p.id = s.program_id
  WHERE sl.id = p_session_log_id
    AND p.user_id = auth.uid();
$$;

-- ============================================================================
-- RPC
-- ============================================================================

-- Sets the measures of a recorded session log. The call carries the whole set:
-- a measure left out (null) is stored as null, e.g. an iPhone without a watch
-- sends active kcal only. The heart-rate curve holds one bpm per 10 s slice
-- since started_at, null for a slice without a measure.
CREATE OR REPLACE FUNCTION public.set_session_log_measures(
  p_session_log_id bigint,
  p_active_kcal integer DEFAULT NULL,
  p_total_kcal integer DEFAULT NULL,
  p_avg_heart_rate smallint DEFAULT NULL,
  p_max_heart_rate smallint DEFAULT NULL,
  p_heart_rate_curve smallint[] DEFAULT NULL,
  p_health_workout_uuid uuid DEFAULT NULL
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, pg_temp
AS $$
DECLARE
  v_user_id uuid := auth.uid();
BEGIN
  -- Another athlete's log reads as missing: its existence is not revealed.
  IF NOT EXISTS (
    SELECT 1
    FROM public.session_logs sl
    WHERE sl.id = p_session_log_id
      AND sl.user_id = v_user_id
  ) THEN
    RAISE EXCEPTION 'SESSION_LOG_NOT_FOUND: session log % not found', p_session_log_id;
  END IF;

  IF NOT EXISTS (
    SELECT 1
    FROM public.profiles p
    WHERE p.id = v_user_id
      AND p.session_measures_consent = 'granted'
  ) THEN
    RAISE EXCEPTION 'MEASURES_CONSENT_REQUIRED: session measures need a granted measures consent';
  END IF;

  UPDATE public.session_logs
  SET
    active_kcal = p_active_kcal,
    total_kcal = p_total_kcal,
    avg_heart_rate = p_avg_heart_rate,
    max_heart_rate = p_max_heart_rate,
    heart_rate_curve = p_heart_rate_curve,
    health_workout_uuid = p_health_workout_uuid
  WHERE id = p_session_log_id
    AND user_id = v_user_id;

  RETURN public.get_session_log_by_id(p_session_log_id);
END;
$$;

-- ============================================================================
-- Surface
-- ============================================================================

REVOKE EXECUTE ON FUNCTION public.set_session_log_measures(bigint, integer, integer, smallint, smallint, smallint[], uuid) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.set_session_log_measures(bigint, integer, integer, smallint, smallint, smallint[], uuid) TO authenticated;

REVOKE EXECUTE ON FUNCTION public.get_session_log_by_id(bigint) FROM PUBLIC, anon, authenticated;
REVOKE EXECUTE ON FUNCTION public.guard_session_measures_consent() FROM PUBLIC, anon, authenticated;
