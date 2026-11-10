-- Marketplace listings are explicit seller opt-ins. Conversations are limited
-- to the buyer who opened them and authorized staff in the seller workspace.
CREATE TABLE public.marketplace_listings (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  workspace_id uuid NOT NULL REFERENCES public.workspaces(id) ON DELETE CASCADE,
  created_by uuid NOT NULL REFERENCES public.profiles(id),
  title varchar(120) NOT NULL,
  description text,
  category varchar(80),
  unit varchar(32) NOT NULL,
  price integer NOT NULL CONSTRAINT marketplace_listing_price_nonnegative CHECK (price >= 0),
  currency_code varchar(3) NOT NULL DEFAULT 'XOF',
  listing_kind varchar(16) NOT NULL DEFAULT 'product'
    CONSTRAINT marketplace_listing_kind_check CHECK (listing_kind IN ('product','service')),
  status varchar(16) NOT NULL DEFAULT 'active'
    CONSTRAINT marketplace_listing_status_check CHECK (status IN ('active','paused','removed')),
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now()
);
CREATE INDEX ix_marketplace_listings_status_created
  ON public.marketplace_listings(status, created_at);
CREATE INDEX ix_marketplace_listings_workspace_status
  ON public.marketplace_listings(workspace_id, status);
CREATE INDEX ix_marketplace_listings_created_by
  ON public.marketplace_listings(created_by);

CREATE TABLE public.marketplace_conversations (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  listing_id uuid REFERENCES public.marketplace_listings(id) ON DELETE CASCADE,
  seller_workspace_id uuid NOT NULL REFERENCES public.workspaces(id) ON DELETE CASCADE,
  buyer_workspace_id uuid NOT NULL REFERENCES public.workspaces(id) ON DELETE CASCADE,
  buyer_user_id uuid NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
  subject varchar(120) NOT NULL,
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now()
);
CREATE UNIQUE INDEX uq_marketplace_listing_buyer_workspace_user
  ON public.marketplace_conversations(listing_id, buyer_workspace_id, buyer_user_id)
  WHERE listing_id IS NOT NULL;
CREATE UNIQUE INDEX uq_marketplace_directory_contact
  ON public.marketplace_conversations(seller_workspace_id, buyer_workspace_id, buyer_user_id)
  WHERE listing_id IS NULL;
CREATE INDEX ix_marketplace_conversations_listing_id
  ON public.marketplace_conversations(listing_id);
CREATE INDEX ix_marketplace_conversations_seller_updated
  ON public.marketplace_conversations(seller_workspace_id, updated_at);
CREATE INDEX ix_marketplace_conversations_buyer_workspace_id
  ON public.marketplace_conversations(buyer_workspace_id);
CREATE INDEX ix_marketplace_conversations_buyer_user_updated
  ON public.marketplace_conversations(buyer_user_id, updated_at);

CREATE TABLE public.marketplace_messages (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  conversation_id uuid NOT NULL REFERENCES public.marketplace_conversations(id) ON DELETE CASCADE,
  sender_workspace_id uuid NOT NULL REFERENCES public.workspaces(id) ON DELETE CASCADE,
  sender_user_id uuid NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
  body text NOT NULL CONSTRAINT marketplace_message_body_length_check
    CHECK (length(body) BETWEEN 1 AND 2000),
  created_at timestamptz NOT NULL DEFAULT now()
);
CREATE INDEX ix_marketplace_messages_conversation_created
  ON public.marketplace_messages(conversation_id, created_at, id);
CREATE INDEX ix_marketplace_messages_sender_workspace_id
  ON public.marketplace_messages(sender_workspace_id);
CREATE INDEX ix_marketplace_messages_sender_user_id
  ON public.marketplace_messages(sender_user_id);

CREATE TABLE public.marketplace_business_profiles (
  workspace_id uuid PRIMARY KEY REFERENCES public.workspaces(id) ON DELETE CASCADE,
  public_name varchar(120) NOT NULL,
  category varchar(80),
  description text,
  accepts_service_offers boolean NOT NULL DEFAULT false,
  updated_at timestamptz NOT NULL DEFAULT now()
);

ALTER TABLE public.marketplace_listings ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.marketplace_conversations ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.marketplace_messages ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.marketplace_business_profiles ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON public.marketplace_listings, public.marketplace_conversations,
  public.marketplace_messages, public.marketplace_business_profiles FROM anon, authenticated;
