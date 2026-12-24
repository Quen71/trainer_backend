-- Basic and Premium read their whole history: history_days becomes NULL, no
-- limit. The first migrations gave them 30 and 365 days, which would hide
-- sessions already paid for. Free keeps its 7 days.
--
-- No effect on a database where both are already NULL.
UPDATE public.subscription_limits sl
SET history_days = NULL
FROM public.entitlements e
WHERE e.id = sl.entitlement_id
  AND e.entitlement_key IN ('Basic', 'Premium')
  AND sl.history_days IS NOT NULL;

COMMENT ON COLUMN public.subscription_limits.history_days IS
    'Number of days of history the entitlement gives access to. NULL: no limit, the whole history.';
