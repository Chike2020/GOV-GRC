-- ============================================================
-- GovGRC SaaS — Supabase Database Schema
-- Run this entire file in: Supabase Dashboard → SQL Editor
-- ============================================================

-- Extensions
CREATE EXTENSION IF NOT EXISTS "pgcrypto";

-- ============================================================
-- TABLES
-- ============================================================

CREATE TABLE public.organizations (
  id          UUID        PRIMARY KEY DEFAULT gen_random_uuid(),
  name        TEXT        NOT NULL,
  slug        TEXT        UNIQUE NOT NULL,
  plan        TEXT        NOT NULL DEFAULT 'starter',  -- starter | pro | enterprise
  sprs_score  INTEGER     DEFAULT 0,
  created_at  TIMESTAMPTZ DEFAULT now(),
  updated_at  TIMESTAMPTZ DEFAULT now()
);

CREATE TABLE public.profiles (
  id          UUID        PRIMARY KEY REFERENCES auth.users(id) ON DELETE CASCADE,
  org_id      UUID        REFERENCES public.organizations(id) ON DELETE SET NULL,
  full_name   TEXT,
  role        TEXT        NOT NULL DEFAULT 'member',  -- admin | editor | viewer | member
  created_at  TIMESTAMPTZ DEFAULT now(),
  updated_at  TIMESTAMPTZ DEFAULT now()
);

CREATE TABLE public.frameworks (
  id          UUID        PRIMARY KEY DEFAULT gen_random_uuid(),
  org_id      UUID        NOT NULL REFERENCES public.organizations(id) ON DELETE CASCADE,
  name        TEXT        NOT NULL,
  description TEXT,
  category    TEXT,       -- dod | federal_it | export | additional
  tier        TEXT        NOT NULL DEFAULT 'standard',  -- critical | high | medium | standard
  score       INTEGER     NOT NULL DEFAULT 0 CHECK (score >= 0 AND score <= 100),
  active      BOOLEAN     NOT NULL DEFAULT true,
  created_at  TIMESTAMPTZ DEFAULT now(),
  updated_at  TIMESTAMPTZ DEFAULT now()
);

CREATE TABLE public.gaps (
  id           UUID        PRIMARY KEY DEFAULT gen_random_uuid(),
  org_id       UUID        NOT NULL REFERENCES public.organizations(id) ON DELETE CASCADE,
  control_id   TEXT,
  framework    TEXT        NOT NULL,
  description  TEXT        NOT NULL,
  risk_level   TEXT        NOT NULL DEFAULT 'medium',  -- critical | high | medium | low
  status       TEXT        NOT NULL DEFAULT 'open',    -- open | in_progress | remediation | closed
  due_date     DATE,
  assigned_to  UUID        REFERENCES auth.users(id),
  notes        TEXT,
  created_at   TIMESTAMPTZ DEFAULT now(),
  updated_at   TIMESTAMPTZ DEFAULT now()
);

CREATE TABLE public.documents (
  id          UUID        PRIMARY KEY DEFAULT gen_random_uuid(),
  org_id      UUID        NOT NULL REFERENCES public.organizations(id) ON DELETE CASCADE,
  name        TEXT        NOT NULL,
  doc_type    TEXT,       -- ssp | poam | irp | tcp | cui_policy | vpat | etc.
  framework   TEXT,
  status      TEXT        NOT NULL DEFAULT 'draft',   -- draft | current | update_needed | missing | due_soon
  content     TEXT,
  created_by  UUID        REFERENCES auth.users(id),
  created_at  TIMESTAMPTZ DEFAULT now(),
  updated_at  TIMESTAMPTZ DEFAULT now()
);

CREATE TABLE public.chat_messages (
  id          UUID        PRIMARY KEY DEFAULT gen_random_uuid(),
  org_id      UUID        NOT NULL REFERENCES public.organizations(id) ON DELETE CASCADE,
  user_id     UUID        REFERENCES auth.users(id),
  role        TEXT        NOT NULL,   -- user | assistant
  content     TEXT        NOT NULL,
  framework   TEXT,
  created_at  TIMESTAMPTZ DEFAULT now()
);

CREATE TABLE public.invitations (
  id          UUID        PRIMARY KEY DEFAULT gen_random_uuid(),
  org_id      UUID        NOT NULL REFERENCES public.organizations(id) ON DELETE CASCADE,
  invited_by  UUID        REFERENCES auth.users(id),
  email       TEXT        NOT NULL,
  role        TEXT        NOT NULL DEFAULT 'member',
  token       TEXT        UNIQUE NOT NULL DEFAULT encode(gen_random_bytes(32), 'hex'),
  accepted    BOOLEAN     NOT NULL DEFAULT false,
  expires_at  TIMESTAMPTZ DEFAULT now() + interval '7 days',
  created_at  TIMESTAMPTZ DEFAULT now()
);

-- ============================================================
-- ROW LEVEL SECURITY
-- ============================================================

ALTER TABLE public.organizations  ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.profiles        ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.frameworks      ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.gaps            ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.documents       ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.chat_messages   ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.invitations     ENABLE ROW LEVEL SECURITY;

-- Helper: current user's org_id
CREATE OR REPLACE FUNCTION public.my_org_id()
RETURNS UUID LANGUAGE SQL STABLE SECURITY DEFINER AS $$
  SELECT org_id FROM public.profiles WHERE id = auth.uid()
$$;

-- Helper: is current user an admin?
CREATE OR REPLACE FUNCTION public.is_org_admin()
RETURNS BOOLEAN LANGUAGE SQL STABLE SECURITY DEFINER AS $$
  SELECT COALESCE((SELECT role = 'admin' FROM public.profiles WHERE id = auth.uid()), false)
$$;

-- organizations
CREATE POLICY "orgs_select" ON public.organizations FOR SELECT
  USING (id = public.my_org_id());
CREATE POLICY "orgs_insert" ON public.organizations FOR INSERT
  WITH CHECK (true);  -- controlled by app logic during signup
CREATE POLICY "orgs_update" ON public.organizations FOR UPDATE
  USING (id = public.my_org_id() AND public.is_org_admin());

-- profiles
CREATE POLICY "profiles_select" ON public.profiles FOR SELECT
  USING (org_id = public.my_org_id() OR id = auth.uid());
CREATE POLICY "profiles_insert" ON public.profiles FOR INSERT
  WITH CHECK (id = auth.uid());
CREATE POLICY "profiles_update" ON public.profiles FOR UPDATE
  USING (id = auth.uid());

-- frameworks
CREATE POLICY "fw_select" ON public.frameworks FOR SELECT
  USING (org_id = public.my_org_id());
CREATE POLICY "fw_insert" ON public.frameworks FOR INSERT
  WITH CHECK (org_id = public.my_org_id());
CREATE POLICY "fw_update" ON public.frameworks FOR UPDATE
  USING (org_id = public.my_org_id());
CREATE POLICY "fw_delete" ON public.frameworks FOR DELETE
  USING (org_id = public.my_org_id() AND public.is_org_admin());

-- gaps
CREATE POLICY "gaps_select" ON public.gaps FOR SELECT
  USING (org_id = public.my_org_id());
CREATE POLICY "gaps_insert" ON public.gaps FOR INSERT
  WITH CHECK (org_id = public.my_org_id());
CREATE POLICY "gaps_update" ON public.gaps FOR UPDATE
  USING (org_id = public.my_org_id());
CREATE POLICY "gaps_delete" ON public.gaps FOR DELETE
  USING (org_id = public.my_org_id());

-- documents
CREATE POLICY "docs_select" ON public.documents FOR SELECT
  USING (org_id = public.my_org_id());
CREATE POLICY "docs_insert" ON public.documents FOR INSERT
  WITH CHECK (org_id = public.my_org_id());
CREATE POLICY "docs_update" ON public.documents FOR UPDATE
  USING (org_id = public.my_org_id());
CREATE POLICY "docs_delete" ON public.documents FOR DELETE
  USING (org_id = public.my_org_id());

-- chat_messages
CREATE POLICY "chat_select" ON public.chat_messages FOR SELECT
  USING (org_id = public.my_org_id());
CREATE POLICY "chat_insert" ON public.chat_messages FOR INSERT
  WITH CHECK (org_id = public.my_org_id() AND user_id = auth.uid());

-- invitations
CREATE POLICY "inv_select" ON public.invitations FOR SELECT
  USING (org_id = public.my_org_id());
CREATE POLICY "inv_insert" ON public.invitations FOR INSERT
  WITH CHECK (org_id = public.my_org_id() AND public.is_org_admin());
CREATE POLICY "inv_delete" ON public.invitations FOR DELETE
  USING (org_id = public.my_org_id() AND public.is_org_admin());
-- Allow invited user to read their own invite by token (unauthenticated)
CREATE POLICY "inv_select_token" ON public.invitations FOR SELECT
  USING (true);  -- filtered by token in app; tighten in production with anon role check

-- ============================================================
-- TRIGGER: auto-create profile row when auth user is created
-- ============================================================

CREATE OR REPLACE FUNCTION public.handle_new_user()
RETURNS TRIGGER LANGUAGE plpgsql SECURITY DEFINER AS $$
BEGIN
  INSERT INTO public.profiles (id, full_name)
  VALUES (
    NEW.id,
    COALESCE(NEW.raw_user_meta_data->>'full_name', split_part(NEW.email, '@', 1))
  )
  ON CONFLICT (id) DO NOTHING;
  RETURN NEW;
END;
$$;

CREATE OR REPLACE TRIGGER on_auth_user_created
  AFTER INSERT ON auth.users
  FOR EACH ROW EXECUTE FUNCTION public.handle_new_user();

-- ============================================================
-- Done. Now deploy the Edge Function — see README.md
-- ============================================================
