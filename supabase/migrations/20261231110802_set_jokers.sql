-- Migration: set_jokers, the call that puts, changes and removes Jokers
-- Description:
-- - set_jokers puts a Joker with one reason on several days, or removes theirs
--   without a reason, all or nothing, and returns get_training_week
-- - only on the days of the current week, those to come included, and of the
--   last four finished ones: the ones the app shows day by day. The weeks
--   follow the date and the first weekday of the phone, as everywhere
-- - a Joker removed is deleted, never marked: the privacy policy promises it
-- - additive: one new function, nothing that exists changes

CREATE FUNCTION public.set_jokers(
  p_days date[],
  p_reason text,
  p_today date,
  p_first_weekday integer
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
  v_user_id uuid := auth.uid();
  v_current_week date := public.training_week_start(
    public.athlete_today(p_today), p_first_weekday
  );
  v_refused_days jsonb;
BEGIN
  IF COALESCE(cardinality(p_days), 0) = 0 OR array_position(p_days, NULL) IS NOT NULL THEN
    RAISE EXCEPTION 'Jokers need at least one day, and none missing'
      USING ERRCODE = '22023';
  END IF;

  SELECT jsonb_agg(DISTINCT sent.day)
  INTO v_refused_days
  FROM unnest(p_days) sent(day)
  WHERE sent.day NOT BETWEEN v_current_week - 4 * 7 AND v_current_week + 6;

  IF v_refused_days IS NOT NULL THEN
    RAISE EXCEPTION 'JOKER_DAY_NOT_ALLOWED: day neither in the current week nor in the last four finished ones'
      USING ERRCODE = '22023', DETAIL = v_refused_days::text;
  END IF;

  -- Two calls on the same days would otherwise wait for each other.
  PERFORM public.lock_weekly_goal(v_user_id);

  IF p_reason IS NULL THEN
    DELETE FROM public.jokers j
    WHERE j.user_id = v_user_id
      AND j.day = ANY (p_days);
  ELSE
    BEGIN
      INSERT INTO public.jokers (user_id, day, reason)
      SELECT DISTINCT v_user_id, sent.day, p_reason
      FROM unnest(p_days) sent(day)
      ON CONFLICT (user_id, day) DO UPDATE SET reason = EXCLUDED.reason;
    EXCEPTION WHEN check_violation THEN
      -- The table lists the reasons.
      RAISE EXCEPTION 'Unknown reason for a Joker'
        USING ERRCODE = '22023';
    END;
  END IF;

  RETURN public.get_training_week(p_today, p_first_weekday);
END;
$$;

COMMENT ON FUNCTION public.set_jokers(date[], text, date, integer) IS
    'Puts a Joker with p_reason (vacation, work, family, rest, other) on each of p_days for the signed-in athlete, replacing the reason of a day that has one, or deletes theirs when p_reason is NULL. All or nothing; returns get_training_week. Refuses a day neither in the current week nor in the last four finished ones (JOKER_DAY_NOT_ALLOWED, the days as a JSON array in the detail), an empty list and an unknown reason.';

REVOKE EXECUTE ON FUNCTION public.set_jokers(date[], text, date, integer) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.set_jokers(date[], text, date, integer) TO authenticated;
