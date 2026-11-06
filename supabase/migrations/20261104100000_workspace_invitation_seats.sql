-- Member limits have no commercial default. NULL means invitations remain closed
-- until an authorized product owner configures the limit on a plan.
ALTER TABLE public.subscription_plans
  ADD COLUMN IF NOT EXISTS max_members integer,
  ADD COLUMN IF NOT EXISTS owner_counts_toward_member_limit boolean,
  ADD CONSTRAINT subscription_plans_max_members_check
    CHECK (max_members IS NULL OR (max_members >= 1 AND owner_counts_toward_member_limit IS NOT NULL));

ALTER TABLE public.workspace_invitations
  ADD COLUMN IF NOT EXISTS target_key varchar(340);

UPDATE public.workspace_invitations
SET target_key = CASE
  WHEN email IS NOT NULL THEN lower(trim(email))
  ELSE trim(phone_number)
END
WHERE target_key IS NULL;

ALTER TABLE public.workspace_invitations
  ALTER COLUMN target_key SET NOT NULL;

ALTER TABLE public.workspace_invitations
  DROP CONSTRAINT IF EXISTS workspace_invitations_status_check;
ALTER TABLE public.workspace_invitations
  ADD CONSTRAINT workspace_invitations_status_check
    CHECK (status IN ('pending','accepted','rejected','expired','revoked'));

CREATE UNIQUE INDEX IF NOT EXISTS uq_workspace_invitation_pending_target
  ON public.workspace_invitations(workspace_id, target_key)
  WHERE status = 'pending';
