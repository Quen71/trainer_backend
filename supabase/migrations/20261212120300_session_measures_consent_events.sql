-- Migration: Session measures consent journal
-- Description:
-- - every answer to the session measures consent is appended to
--   session_measures_consent_events (status, server date, policy version), so
--   that a grant stays provable after a later withdrawal (GDPR art. 7(1))
-- - profiles keep the latest answer for the app; the journal is the proof
-- - the athlete can read their own journal; nobody writes it but the trigger;
--   it is deleted with the account

CREATE TABLE public.session_measures_consent_events (
  id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  user_id uuid NOT NULL REFERENCES public.profiles (id) ON DELETE CASCADE,
  status public.session_measures_consent NOT NULL,
  answered_at timestamptz NOT NULL,
  policy_version text NOT NULL CHECK (char_length(policy_version) > 0)
);

CREATE INDEX session_measures_consent_events_user_id_idx
  ON public.session_measures_consent_events (user_id, id);

ALTER TABLE public.session_measures_consent_events ENABLE ROW LEVEL SECURITY;

CREATE POLICY "Users can view their own consent answers."
ON public.session_measures_consent_events
AS PERMISSIVE
FOR SELECT
TO authenticated
USING (auth.uid() = user_id);

REVOKE INSERT, UPDATE, DELETE, TRUNCATE ON public.session_measures_consent_events FROM PUBLIC, anon, authenticated;
REVOKE ALL ON public.session_measures_consent_events FROM anon;
GRANT SELECT ON public.session_measures_consent_events TO authenticated;

CREATE OR REPLACE FUNCTION public.journal_session_measures_consent()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, pg_temp
AS $$
BEGIN
  INSERT INTO public.session_measures_consent_events (
    user_id,
    status,
    answered_at,
    policy_version
  )
  VALUES (
    NEW.id,
    NEW.session_measures_consent,
    NEW.session_measures_consent_answered_at,
    NEW.session_measures_consent_policy_version
  );

  RETURN NULL;
END;
$$;

CREATE TRIGGER journal_session_measures_consent
AFTER UPDATE OF
  session_measures_consent,
  session_measures_consent_answered_at,
  session_measures_consent_policy_version
ON public.profiles
FOR EACH ROW
WHEN (NEW.session_measures_consent IS NOT NULL)
EXECUTE FUNCTION public.journal_session_measures_consent();

REVOKE EXECUTE ON FUNCTION public.journal_session_measures_consent() FROM PUBLIC, anon, authenticated;

-- Answers given before the journal existed.
INSERT INTO public.session_measures_consent_events (
  user_id,
  status,
  answered_at,
  policy_version
)
SELECT
  p.id,
  p.session_measures_consent,
  p.session_measures_consent_answered_at,
  p.session_measures_consent_policy_version
FROM public.profiles p
WHERE p.session_measures_consent IS NOT NULL;
