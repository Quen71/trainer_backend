-- Migration: no direct deletion of the goals and the Jokers
-- Description:
-- - an athlete could delete the versions of their goal and their Jokers
--   directly in the tables. The past weeks are judged on them (ADR 0007 in the
--   app repository): their verdicts and the Semaines de suite would be lost
-- - deleting a session or a program is the only way to empty a goal, which
--   adds a version and erases none. A Joker will be taken back by set_jokers,
--   which refuses the weeks too old
-- - deleting the account still erases both (ON DELETE CASCADE)
-- - the app never deletes them directly: nothing changes for it

DROP POLICY "Users can delete their own weekly goals." ON public.weekly_goal_versions;
REVOKE DELETE ON public.weekly_goal_versions FROM authenticated;

DROP POLICY "Users can delete their own jokers." ON public.jokers;
REVOKE DELETE ON public.jokers FROM authenticated;
