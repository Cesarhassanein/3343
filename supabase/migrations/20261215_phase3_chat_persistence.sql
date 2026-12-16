-- Phase 3: Permanent Messaging, Groups, Channels & Message Status Persistence
ALTER TABLE public.conversations ADD COLUMN IF NOT EXISTS name TEXT;
ALTER TABLE public.conversations ADD COLUMN IF NOT EXISTS username TEXT;
ALTER TABLE public.conversations ADD COLUMN IF NOT EXISTS description TEXT DEFAULT '';
ALTER TABLE public.conversations ADD COLUMN IF NOT EXISTS avatar_url TEXT DEFAULT '';
ALTER TABLE public.conversations ADD COLUMN IF NOT EXISTS is_group BOOLEAN NOT NULL DEFAULT FALSE;
ALTER TABLE public.conversations ADD COLUMN IF NOT EXISTS is_channel BOOLEAN NOT NULL DEFAULT FALSE;
ALTER TABLE public.conversations ADD COLUMN IF NOT EXISTS owner_username TEXT;
ALTER TABLE public.conversations ADD COLUMN IF NOT EXISTS admin_usernames JSONB DEFAULT '[]'::jsonb;
ALTER TABLE public.conversations ADD COLUMN IF NOT EXISTS member_usernames JSONB DEFAULT '[]'::jsonb;
ALTER TABLE public.conversations ADD COLUMN IF NOT EXISTS banned_usernames JSONB DEFAULT '[]'::jsonb;
ALTER TABLE public.conversations ADD COLUMN IF NOT EXISTS restricted_usernames JSONB DEFAULT '[]'::jsonb;
ALTER TABLE public.conversations ADD COLUMN IF NOT EXISTS last_message TEXT DEFAULT '';
ALTER TABLE public.conversations ADD COLUMN IF NOT EXISTS settings JSONB DEFAULT '{}'::jsonb;

ALTER TABLE public.messages ADD COLUMN IF NOT EXISTS client_msg_id TEXT;
ALTER TABLE public.messages ADD COLUMN IF NOT EXISTS media_type TEXT;
ALTER TABLE public.messages ADD COLUMN IF NOT EXISTS is_voice BOOLEAN NOT NULL DEFAULT FALSE;
ALTER TABLE public.messages ADD COLUMN IF NOT EXISTS voice_duration TEXT;
ALTER TABLE public.messages ADD COLUMN IF NOT EXISTS reactions JSONB DEFAULT '[]'::jsonb;
ALTER TABLE public.messages ADD COLUMN IF NOT EXISTS delivery_status TEXT DEFAULT 'sent';
ALTER TABLE public.messages ADD COLUMN IF NOT EXISTS is_edited BOOLEAN NOT NULL DEFAULT FALSE;
ALTER TABLE public.messages ADD COLUMN IF NOT EXISTS edited_at TIMESTAMPTZ;
ALTER TABLE public.messages ADD COLUMN IF NOT EXISTS deleted_at TIMESTAMPTZ;

CREATE UNIQUE INDEX IF NOT EXISTS idx_messages_client_msg_id
  ON public.messages (conversation_id, client_msg_id)
  WHERE client_msg_id IS NOT NULL;
