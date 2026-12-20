-- Migration: Freeze the history at recording
-- Description:
-- - a recorded session keeps its own copy of what it needs to be read later,
--   so that editing or deleting the program never rewrites or loses a note
--   (ADR 0004 in the app repository)
-- - session_logs: the format, the session name and the program name of the
--   day; the exercise name of the day is already in
--   exercises_logs.performance (exercise_name)
-- - exercises_logs.exercise_id: a direct link to the athlete's exercise.
--   Removing an exercise from a session, or deleting the session or the
--   program, leaves it in place; the athlete's exercise itself is deleted only
--   with the account, which takes its logs along (ON DELETE CASCADE)
-- - the columns are filled for the existing history and made required in
--   20261220150743_take_over_existing_history.sql

ALTER TABLE public.session_logs
  ADD COLUMN session_type public.session_type,
  ADD COLUMN session_name text,
  ADD COLUMN program_name text;

ALTER TABLE public.exercises_logs
  ADD COLUMN exercise_id bigint REFERENCES public.exercises(id) ON DELETE CASCADE;

COMMENT ON COLUMN public.session_logs.session_type IS 'The format of the session on the day it was recorded.';
COMMENT ON COLUMN public.session_logs.session_name IS 'The session name on the day it was recorded.';
COMMENT ON COLUMN public.session_logs.program_name IS 'The program name on the day it was recorded.';
COMMENT ON COLUMN public.exercises_logs.exercise_id IS 'The exercise performed, found by the name recorded in performance.exercise_name.';
