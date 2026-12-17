-- 0032_sms_status_values.sql
-- Two new values for sms_status (migration 0001). Kept in their own file because a new enum value cannot be used in the
-- transaction that adds it (supabase/README.md, "Migrations are immutable").
--   sending: claimed by coax-send and the Coax call is in flight. Set before the call, so a crash is never a silent retry.
--   unknown: the outcome is not known (timeout, 5xx, or no message id back). Never resent automatically: staff check Coax first.

alter type public.sms_status add value if not exists 'sending';
alter type public.sms_status add value if not exists 'unknown';
