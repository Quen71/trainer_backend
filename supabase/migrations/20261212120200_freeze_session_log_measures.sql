-- Migration: Freeze session measures once written
-- Description:
-- - set_session_log_measures leaves a log's measures unchanged when it already
--   has some, and returns the log as stored: the first write wins, and a retry
--   is harmless
-- - a log whose measures were erased (consent withdrawn) can be written again,
--   e.g. a session still within its 24 h catch-up window

-- Sets the measures of a recorded session log, once. The call carries the
-- whole set: a measure left out (null) is stored as null, e.g. an iPhone
-- without a watch sends active kcal only. The heart-rate curve holds one bpm
-- per 10 s slice since started_at, null for a slice without a measure.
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
  v_has_measures boolean;
BEGIN
  -- Locks the log so that two writes racing each other (a retry, or a
  -- catch-up racing the watch summary) are applied one after the other.
  SELECT
    sl.active_kcal IS NOT NULL
    OR sl.total_kcal IS NOT NULL
    OR sl.avg_heart_rate IS NOT NULL
    OR sl.max_heart_rate IS NOT NULL
    OR sl.heart_rate_curve IS NOT NULL
    OR sl.health_workout_uuid IS NOT NULL
  INTO v_has_measures
  FROM public.session_logs sl
  WHERE sl.id = p_session_log_id
    AND sl.user_id = v_user_id
  FOR UPDATE;

  -- Another athlete's log reads as missing: its existence is not revealed.
  IF NOT FOUND THEN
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

  -- Measures are frozen once written: the first write wins, later ones leave
  -- the log as it is and get it back.
  IF v_has_measures THEN
    RETURN public.get_session_log_by_id(p_session_log_id);
  END IF;

  UPDATE public.session_logs
  SET
    active_kcal = p_active_kcal,
    total_kcal = p_total_kcal,
    avg_heart_rate = p_avg_heart_rate,
    max_heart_rate = p_max_heart_rate,
    heart_rate_curve = p_heart_rate_curve,
    health_workout_uuid = p_health_workout_uuid
  WHERE id = p_session_log_id;

  RETURN public.get_session_log_by_id(p_session_log_id);
END;
$$;
