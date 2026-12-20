-- Migration: Mark the old 0-rep sets as skipped
-- Description:
-- - a set skipped by the athlete is now recorded with is_skipped and the
--   athlete's last target (Quen71/trainer_backend#13); before that flag, a
--   skipped set was recorded as 0 repetitions
-- - every set recorded at 0 repetitions without is_skipped receives
--   is_skipped = true, its values unchanged
-- - other sets, and every key outside performance.sets, are left as they are
-- - no schema change: is_skipped lives in exercises_logs.performance

UPDATE public.exercises_logs el
SET performance = jsonb_set(
    el.performance,
    '{sets}',
    (
        SELECT jsonb_agg(
            CASE
                WHEN (s.value->>'reps')::numeric = 0 AND NOT s.value ? 'is_skipped'
                THEN s.value || '{"is_skipped": true}'::jsonb
                ELSE s.value
            END
            ORDER BY s.ordinality
        )
        FROM jsonb_array_elements(el.performance->'sets') WITH ORDINALITY s
    )
)
WHERE jsonb_typeof(el.performance->'sets') = 'array'
  AND EXISTS (
      SELECT 1
      FROM jsonb_array_elements(el.performance->'sets') s
      WHERE (s->>'reps')::numeric = 0
        AND NOT s ? 'is_skipped'
  );
