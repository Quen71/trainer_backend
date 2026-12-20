-- Migration: Index the history and the planned exercises
-- Description:
-- - history reads by athlete and date, and by session
-- - cascades from round_logs, session_exercises and exercises
-- - the planned exercises of a session

CREATE INDEX IF NOT EXISTS idx_exercises_logs_exercise_id ON public.exercises_logs (exercise_id);
CREATE INDEX IF NOT EXISTS idx_exercises_logs_round_log_id ON public.exercises_logs (round_log_id);
CREATE INDEX IF NOT EXISTS idx_exercises_logs_session_exercise_id ON public.exercises_logs (session_exercise_id);

CREATE INDEX IF NOT EXISTS idx_round_logs_session_log_id ON public.round_logs (session_log_id);

CREATE INDEX IF NOT EXISTS idx_session_logs_user_started_at ON public.session_logs (user_id, started_at DESC);
CREATE INDEX IF NOT EXISTS idx_session_logs_session_started_at ON public.session_logs (session_id, started_at DESC);

CREATE INDEX IF NOT EXISTS idx_session_exercises_session_id ON public.session_exercises (session_id);
CREATE INDEX IF NOT EXISTS idx_session_exercises_exercise_id ON public.session_exercises (exercise_id);
