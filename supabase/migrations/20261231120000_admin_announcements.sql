-- Global CIME announcements and user read receipts.
-- Access is only through the authenticated backend; direct client access is closed by RLS.
CREATE TABLE public.in_app_announcements (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    title varchar(120) NOT NULL,
    body text NOT NULL,
    kind varchar(16) NOT NULL DEFAULT 'info'
        CHECK (kind IN ('info', 'update', 'maintenance')),
    created_by uuid NOT NULL REFERENCES public.profiles(id),
    created_at timestamptz NOT NULL DEFAULT now(),
    archived_at timestamptz NULL
);
CREATE INDEX ix_in_app_announcements_feed
    ON public.in_app_announcements (archived_at, created_at DESC);

CREATE TABLE public.in_app_announcement_reads (
    user_id uuid NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
    announcement_id uuid NOT NULL REFERENCES public.in_app_announcements(id) ON DELETE CASCADE,
    read_at timestamptz NOT NULL DEFAULT now(),
    PRIMARY KEY (user_id, announcement_id)
);

ALTER TABLE public.in_app_announcements ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.in_app_announcement_reads ENABLE ROW LEVEL SECURITY;
