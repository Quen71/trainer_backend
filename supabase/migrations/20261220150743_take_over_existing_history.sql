-- Migration: Take over the existing history
-- Description:
-- - fills the frozen fields of the history recorded before
--   20261220150742_freeze_history_at_recording.sql, then makes them required
-- - session and program names of the day were never recorded: the current
--   ones are the best known
-- - an exercise log without a recorded name takes the current name of its
--   planned exercise
-- - each exercise log is linked to the athlete's exercise bearing its recorded
--   name; a recorded name no exercise bears any more gets its own exercise, so
--   that a renamed planned exercise never takes over past performances
--   (ADR 0004 in the app repository)

UPDATE public.session_logs sl
SET
  session_type = s.type,
  session_name = s.name,
  program_name = p.name
FROM public.sessions s
JOIN public.programs p ON p.id = s.program_id
WHERE s.id = sl.session_id;

UPDATE public.exercises_logs el
SET performance = el.performance || jsonb_build_object('exercise_name', e.name)
FROM public.session_exercises se
JOIN public.exercises e ON e.id = se.exercise_id
WHERE se.id = el.session_exercise_id
  AND COALESCE(btrim(el.performance->>'exercise_name'), '') = '';

INSERT INTO public.exercises (user_id, name)
SELECT DISTINCT ON (sl.user_id, public.normalize_exercise_name(el.performance->>'exercise_name'))
  sl.user_id,
  btrim(regexp_replace(el.performance->>'exercise_name', '\s+', ' ', 'g'))
FROM public.exercises_logs el
JOIN public.round_logs rl ON rl.id = el.round_log_id
JOIN public.session_logs sl ON sl.id = rl.session_log_id
WHERE NOT EXISTS (
  SELECT 1
  FROM public.exercises e
  WHERE e.user_id = sl.user_id
    AND e.name_key = public.normalize_exercise_name(el.performance->>'exercise_name')
)
ORDER BY sl.user_id, public.normalize_exercise_name(el.performance->>'exercise_name'), el.id DESC
ON CONFLICT (user_id, name_key) DO NOTHING;

UPDATE public.exercises_logs el
SET exercise_id = e.id
FROM public.round_logs rl
JOIN public.session_logs sl ON sl.id = rl.session_log_id
JOIN public.exercises e ON e.user_id = sl.user_id
WHERE rl.id = el.round_log_id
  AND e.name_key = public.normalize_exercise_name(el.performance->>'exercise_name');

ALTER TABLE public.session_logs
  ALTER COLUMN session_type SET NOT NULL,
  ALTER COLUMN session_name SET NOT NULL,
  ALTER COLUMN program_name SET NOT NULL;

ALTER TABLE public.exercises_logs
  ALTER COLUMN exercise_id SET NOT NULL;
