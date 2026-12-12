-- Migration: Session measures consent and session measures columns
-- Description:
-- - profiles carry the athlete's answer to the session measures consent
--   (granted / refused, null until answered), when it was given and the
--   privacy policy version in force (GDPR art. 7(1) proof), see ADR 0003 of
--   the trainer app
-- - session_logs gain nullable session measures columns
-- - set_session_measures_consent records the signed-in athlete's answer
-- - moving to refused, by the RPC or by a direct profile update, erases the
--   measures of every session log of the account in the same transaction

-- ============================================================================
-- Schema
-- ============================================================================

CREATE TYPE public.session_measures_consent AS ENUM ('granted', 'refused');

ALTER TABLE public.profiles
  ADD COLUMN session_measures_consent public.session_measures_consent,
  ADD COLUMN session_measures_consent_answered_at timestamptz,
  ADD COLUMN session_measures_consent_policy_version text,
  ADD CONSTRAINT profiles_session_measures_consent_complete CHECK (
    (
      session_measures_consent IS NULL
      AND session_measures_consent_answered_at IS NULL
      AND session_measures_consent_policy_version IS NULL
    )
    OR (
      session_measures_consent IS NOT NULL
      AND session_measures_consent_answered_at IS NOT NULL
      AND char_length(session_measures_consent_policy_version) > 0
    )
  );

-- One heart-rate value per 10 s slice since started_at; a null element is a
-- slice without a measure. The step is fixed in code, not stored.
ALTER TABLE public.session_logs
  ADD COLUMN active_kcal integer CHECK (active_kcal >= 0),
  ADD COLUMN total_kcal integer CHECK (total_kcal >= 0),
  ADD COLUMN avg_heart_rate smallint CHECK (avg_heart_rate > 0),
  ADD COLUMN max_heart_rate smallint CHECK (max_heart_rate > 0),
  ADD COLUMN heart_rate_curve smallint[] CHECK (0 < ALL (heart_rate_curve)),
  ADD COLUMN health_workout_uuid uuid;

-- ============================================================================
-- Consent invariants (hold for the RPC and for direct table writes alike)
-- ============================================================================

CREATE OR REPLACE FUNCTION public.stamp_session_measures_consent()
RETURNS trigger
LANGUAGE plpgsql
SET search_path = public, pg_temp
AS $$
BEGIN
  IF OLD.session_measures_consent IS NOT NULL
     AND NEW.session_measures_consent IS NULL THEN
    RAISE EXCEPTION 'MEASURES_CONSENT_ANSWER_REQUIRED: an answered consent cannot be unset';
  END IF;

  -- The answer date is always the server's clock, never a client value.
  IF NEW.session_measures_consent IS NOT NULL THEN
    NEW.session_measures_consent_answered_at := now();
  END IF;

  RETURN NEW;
END;
$$;

CREATE TRIGGER stamp_session_measures_consent
BEFORE UPDATE OF
  session_measures_consent,
  session_measures_consent_answered_at,
  session_measures_consent_policy_version
ON public.profiles
FOR EACH ROW
EXECUTE FUNCTION public.stamp_session_measures_consent();

CREATE OR REPLACE FUNCTION public.erase_session_measures_on_refusal()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, pg_temp
AS $$
BEGIN
  UPDATE public.session_logs
  SET
    active_kcal = NULL,
    total_kcal = NULL,
    avg_heart_rate = NULL,
    max_heart_rate = NULL,
    heart_rate_curve = NULL,
    health_workout_uuid = NULL
  WHERE user_id = NEW.id
    AND (
      active_kcal IS NOT NULL
      OR total_kcal IS NOT NULL
      OR avg_heart_rate IS NOT NULL
      OR max_heart_rate IS NOT NULL
      OR heart_rate_curve IS NOT NULL
      OR health_workout_uuid IS NOT NULL
    );

  RETURN NULL;
END;
$$;

CREATE TRIGGER erase_session_measures_on_refusal
AFTER UPDATE OF session_measures_consent
ON public.profiles
FOR EACH ROW
WHEN (
  NEW.session_measures_consent = 'refused'
  AND OLD.session_measures_consent IS DISTINCT FROM NEW.session_measures_consent
)
EXECUTE FUNCTION public.erase_session_measures_on_refusal();

-- ============================================================================
-- RPCs
-- ============================================================================

CREATE OR REPLACE FUNCTION public.get_session_measures_consent_json(
  p_user_id uuid
)
RETURNS jsonb
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public, pg_temp
AS $$
  SELECT CASE
    WHEN p.session_measures_consent IS NULL THEN NULL
    ELSE jsonb_build_object(
      'status', p.session_measures_consent,
      'answered_at', p.session_measures_consent_answered_at,
      'policy_version', p.session_measures_consent_policy_version
    )
  END
  FROM public.profiles p
  WHERE p.id = p_user_id;
$$;

CREATE OR REPLACE FUNCTION public.set_session_measures_consent(
  p_consent public.session_measures_consent,
  p_policy_version text
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, pg_temp
AS $$
DECLARE
  v_user_id uuid := auth.uid();
BEGIN
  IF p_consent IS NULL OR p_policy_version IS NULL OR char_length(p_policy_version) = 0 THEN
    RAISE EXCEPTION 'MEASURES_CONSENT_ANSWER_REQUIRED: consent and policy version are required';
  END IF;

  -- The triggers stamp the answer date and, on refusal, erase every measure
  -- kept on the account within this transaction.
  UPDATE public.profiles
  SET
    session_measures_consent = p_consent,
    session_measures_consent_policy_version = p_policy_version
  WHERE id = v_user_id;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'Profile not found';
  END IF;

  RETURN public.get_session_measures_consent_json(v_user_id);
END;
$$;

CREATE OR REPLACE FUNCTION public.get_profile_with_initial_data(p_limit integer)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, pg_temp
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
                        JOIN public.sessions s ON s.id = session_log.session_id
                        JOIN public.programs prog ON prog.id = s.program_id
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

-- ============================================================================
-- Surface
-- ============================================================================

REVOKE EXECUTE ON FUNCTION public.set_session_measures_consent(public.session_measures_consent, text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.set_session_measures_consent(public.session_measures_consent, text) TO authenticated;

REVOKE EXECUTE ON FUNCTION public.get_session_measures_consent_json(uuid) FROM PUBLIC, anon, authenticated;
REVOKE EXECUTE ON FUNCTION public.stamp_session_measures_consent() FROM PUBLIC, anon, authenticated;
REVOKE EXECUTE ON FUNCTION public.erase_session_measures_on_refusal() FROM PUBLIC, anon, authenticated;
