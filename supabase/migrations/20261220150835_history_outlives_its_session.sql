-- Migration: The history outlives its session
-- Description:
-- - a note outlives its session and its planned exercises: deleting them sets
--   the link to null (ON DELETE SET NULL) instead of failing with 23502
-- - applied only once the notes are read from their frozen fields
--   (20261220150833_read_frozen_history.sql): the former readers joined the
--   session and would have hidden these notes

ALTER TABLE public.session_logs ALTER COLUMN session_id DROP NOT NULL;
ALTER TABLE public.exercises_logs ALTER COLUMN session_exercise_id DROP NOT NULL;
