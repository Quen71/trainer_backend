-- Migration: the older finished weeks, by pages
-- Description:
-- - get_past_weeks returns the finished weeks older than the four that
--   get_training_week returns, ten per page, down to the week of the first
--   goal, and tells whether the page is the last one
-- - the weeks come from training_weeks_json: the same format, the same rules
--   and the same limits of the offer. The Semaines de suite are counted over
--   the whole history, so a run over two pages has its whole length on both
-- - additive: one new function, nothing existing changes

CREATE FUNCTION public.get_past_weeks(
  p_page_number integer,
  p_today date,
  p_first_weekday integer
)
RETURNS jsonb
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
  c_weeks_per_page constant int := 10;
  v_user_id uuid := auth.uid();
  v_today date := public.athlete_today(p_today);
  v_history_days int := (
    public.get_user_subscription_summary(v_user_id)->'limits'->>'history_days'
  )::int;
  v_current_week date;
  v_first_week date;
  v_last_week date;
  v_weeks jsonb;
BEGIN
  IF p_first_weekday IS NULL OR p_first_weekday NOT BETWEEN 1 AND 7 THEN
    RAISE EXCEPTION 'The first weekday must be from 1 (Monday) to 7 (Sunday)'
      USING ERRCODE = '22023';
  END IF;

  IF p_page_number IS NULL OR p_page_number < 0 THEN
    RAISE EXCEPTION 'The page number must be 0 or more'
      USING ERRCODE = '22023';
  END IF;

  v_current_week := public.training_week_start(v_today, p_first_weekday);
  -- The last four finished weeks come with get_training_week.
  v_last_week := v_current_week - 7 * (5 + c_weeks_per_page * p_page_number);
  v_first_week := v_last_week - 7 * (c_weeks_per_page - 1);

  SELECT COALESCE(jsonb_agg(w.week ORDER BY w.week_start DESC), '[]'::jsonb)
  INTO v_weeks
  FROM public.training_weeks_json(
    v_user_id,
    v_current_week,
    v_today,
    v_today - v_history_days,
    v_first_week,
    v_last_week
  ) w;

  RETURN jsonb_build_object(
    'weeks', v_weeks,
    -- The weeks start with that of the first goal.
    'is_last_page', NOT EXISTS (
      SELECT 1
      FROM public.weekly_goal_versions v
      WHERE v.user_id = v_user_id
        AND v.saved_on < v_first_week
    )
  );
END;
$$;

COMMENT ON FUNCTION public.get_past_weeks(integer, date, integer) IS
    'The finished weeks of the signed-in athlete older than the last four, which get_training_week returns: ten per page from p_page_number 0, the most recent first, down to that of their first goal, in the same format and within the same limits of the offer. is_last_page: no older week follows. Empty and last without any. p_today and p_first_weekday as in get_training_week.';

REVOKE EXECUTE ON FUNCTION public.get_past_weeks(integer, date, integer) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.get_past_weeks(integer, date, integer) TO authenticated;
