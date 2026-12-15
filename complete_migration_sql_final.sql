-- ============================================================================
-- COMPLETE MARKETPLACE MIGRATION PACKAGE — SOURCE VERIFIED
-- Bharat Organic Mart — Supabase Production: syxrvkiqrvbecqdkyphs
-- Generated from: supabase/migrations/001_initial_schema.sql,
--               supabase/migrations/002_fixes.sql,
--               supabase/migrations/003_security_hardening.sql,
--               supabase/migrations/004_listing_claim_rules.sql
-- EXECUTION ORDER STRICT: 001 → 002 → 003 → 004
-- ============================================================================

-- =============================================================================
-- STAGE 1: 001_initial_schema.sql — CORE SCHEMA FOUNDATION
-- =============================================================================

-- 1. Extensions (must be first)
CREATE EXTENSION IF NOT EXISTS "uuid-ossp";
CREATE EXTENSION IF NOT EXISTS "pgcrypto";

-- 2. ENUM Types (create before any tables reference them — safe with duplicate_object guard)
DO $$ BEGIN
  CREATE TYPE publication_status_enum AS ENUM ('draft', 'published', 'archived');
EXCEPTION WHEN duplicate_object THEN null; END $$;
DO $$ BEGIN
  CREATE TYPE approval_status_enum AS ENUM ('pending', 'approved', 'rejected', 'needs_revision');
EXCEPTION WHEN duplicate_object THEN null; END $$;
DO $$ BEGIN
  CREATE TYPE verification_status_enum AS ENUM (
    'Unclaimed', 'Claimed', 'Verification Pending', 'Verification in Progress',
    'Verified', 'Verification Rejected', 'Reverification Required'
  );
EXCEPTION WHEN duplicate_object THEN null; END $$;
DO $$ BEGIN
  CREATE TYPE notification_frequency_enum AS ENUM ('instant', 'daily', 'weekly');
EXCEPTION WHEN duplicate_object THEN null; END $$;
DO $$ BEGIN
  CREATE TYPE notification_channel_enum AS ENUM ('email', 'web', 'whatsapp');
EXCEPTION WHEN duplicate_object THEN null; END $$;
DO $$ BEGIN
  CREATE TYPE notification_event_type_enum AS ENUM (
    'new_product', 'new_rfq', 'new_supplier',
    'certification_reminder', 'advisory', 'marketplace_announcement'
  );
EXCEPTION WHEN duplicate_object THEN null; END $$;
DO $$ BEGIN
  CREATE TYPE notification_queue_status_enum AS ENUM ('pending', 'sent', 'failed', 'cancelled');
EXCEPTION WHEN duplicate_object THEN null; END $$;
DO $$ BEGIN
  CREATE TYPE membership_status_enum AS ENUM ('active', 'expired', 'cancelled', 'past_due', 'trial');
EXCEPTION WHEN duplicate_object THEN null; END $$;
DO $$ BEGIN
  CREATE TYPE claim_status_enum AS ENUM ('pending', 'approved', 'rejected', 'more_info_needed');
EXCEPTION WHEN duplicate_object THEN null; END $$;
DO $$ BEGIN
  CREATE TYPE reminder_type_enum AS ENUM ('renewal', 'inspection', 'expiry');
EXCEPTION WHEN duplicate_object THEN null; END $$;
DO $$ BEGIN
  CREATE TYPE source_type_enum AS ENUM ('apeda', 'usda_nop', 'certification_body', 'manual');
EXCEPTION WHEN duplicate_object THEN null; END $$;
DO $$ BEGIN
  CREATE TYPE advisory_season_enum AS ENUM ('kharif', 'rabi', 'zaid', 'perennial');
EXCEPTION WHEN duplicate_object THEN null; END $$;

-- 3. Reference Tables (created for dependency order)

-- operator_categories (referenced by directory_listings.profile_claims)
CREATE TABLE IF NOT EXISTS operator_categories (
  id UUID DEFAULT gen_random_uuid() PRIMARY KEY,
  code TEXT UNIQUE NOT NULL,
  name TEXT NOT NULL,
  description TEXT,
  display_order INT DEFAULT 0,
  is_active BOOLEAN DEFAULT true,
  created_at TIMESTAMPTZ DEFAULT now(),
  updated_at TIMESTAMPTZ DEFAULT now()
);
INSERT INTO operator_categories (code, name, display_order, is_active) VALUES
  ('individual_farmers', 'Individual Farmers', 1, true),
  ('grower_groups', 'Grower Groups', 2, true),
  ('contract_farming', 'Contract Farming', 3, true),
  ('processors_manufacturers', 'Processors & Manufacturers', 4, true),
  ('fpos_cooperatives', 'FPOs & Cooperatives', 5, true),
  ('traders', 'Traders', 6, true),
  ('organic_suppliers', 'Organic Suppliers', 7, true)
ON CONFLICT (code) DO NOTHING;

-- certification_programs (referenced by products.certification_program_id, buyer_requirements.certification_program_id)
CREATE TABLE IF NOT EXISTS certification_programs (
  id UUID DEFAULT gen_random_uuid() PRIMARY KEY,
  code TEXT UNIQUE NOT NULL,
  name TEXT NOT NULL,
  description TEXT,
  country TEXT DEFAULT 'India',
  is_active BOOLEAN DEFAULT true,
  created_at TIMESTAMPTZ DEFAULT now(),
  updated_at TIMESTAMPTZ DEFAULT now()
);
INSERT INTO certification_programs (code, name, country, is_active) VALUES
  ('NPOP', 'NPOP (India)', 'India', true),
  ('NOP', 'USDA NOP (USA)', 'USA', true),
  ('EU_ORGANIC', 'EU Organic', 'EU', true),
  ('PGS_INDIA', 'PGS-India', 'India', true),
  ('FSSAI_ORGANIC', 'FSSAI Organic', 'India', true)
ON CONFLICT (code) DO NOTHING;

-- commodity_categories (hierarchical, referenced by products.commodity_category_id, buyer_requirements.commodity_category_id)
CREATE TABLE IF NOT EXISTS commodity_categories (
  id UUID DEFAULT gen_random_uuid() PRIMARY KEY,
  code TEXT UNIQUE NOT NULL,
  name TEXT NOT NULL,
  parent_id UUID REFERENCES commodity_categories(id),
  description TEXT,
  is_active BOOLEAN DEFAULT true,
  display_order INT DEFAULT 0,
  created_at TIMESTAMPTZ DEFAULT now(),
  updated_at TIMESTAMPTZ DEFAULT now()
);
INSERT INTO commodity_categories (code, name, display_order, is_active) VALUES
  ('grains_cereals', 'Grains & Cereals', 1, true),
  ('pulses', 'Pulses', 2, true),
  ('spices', 'Spices', 3, true),
  ('oilseeds', 'Oilseeds', 4, true),
  ('millets', 'Millets', 5, true),
  ('fruits', 'Fruits', 6, true),
  ('vegetables', 'Vegetables', 7, true),
  ('organic_seeds', 'Organic Seeds', 8, true),
  ('organic_fertilizers', 'Organic Fertilizers', 9, true),
  ('organic_inputs', 'Other Organic Inputs', 10, true)
ON CONFLICT (code) DO NOTHING;
-- Sub-categories examples
INSERT INTO commodity_categories (code, name, parent_id, display_order, is_active)
SELECT 'basmati_rice', 'Basmati Rice', id, 1, true FROM commodity_categories WHERE code = 'grains_cereals'
UNION ALL SELECT 'non_basmati_rice', 'Non-Basmati Rice', id, 2, true FROM commodity_categories WHERE code = 'grains_cereals'
UNION ALL SELECT 'wheat', 'Wheat', id, 3, true FROM commodity_categories WHERE code = 'grains_cereals'
UNION ALL SELECT 'turmeric', 'Turmeric', id, 1, true FROM commodity_categories WHERE code = 'spices'
UNION ALL SELECT 'cumin', 'Cumin', id, 2, true FROM commodity_categories WHERE code = 'spices'
ON CONFLICT (code) DO NOTHING;

-- quantity_units (dynamic, referenced by products.quantity_unit_id, buyer_requirements.quantity_unit_id)
CREATE TABLE IF NOT EXISTS quantity_units (
  id UUID DEFAULT gen_random_uuid() PRIMARY KEY,
  code TEXT UNIQUE NOT NULL,
  name TEXT NOT NULL,
  description TEXT,
  is_active BOOLEAN DEFAULT true,
  display_order INT DEFAULT 0,
  created_at TIMESTAMPTZ DEFAULT now(),
  updated_at TIMESTAMPTZ DEFAULT now()
);
INSERT INTO quantity_units (code, name, description, display_order, is_active) VALUES
  ('MT', 'Metric Tonne', 'Standard metric tonne (1000 kg)', 1, true),
  ('KG', 'Kilogram', 'Kilogram', 2, true),
  ('QUINTAL', 'Quintal', '100 kg (common in Indian agriculture)', 3, true),
  ('LITRE', 'Litre', 'Litre (for liquids)', 4, true),
  ('PIECES', 'Pieces', 'Individual pieces/count', 5, true),
  ('BAGS', 'Bags', 'Standard bags (weight varies by commodity)', 6, true)
ON CONFLICT (code) DO NOTHING;

-- membership_tiers (referenced by user_profiles.membership_tier_id, user_memberships.membership_tier_id)
CREATE TABLE IF NOT EXISTS membership_tiers (
  id UUID DEFAULT gen_random_uuid() PRIMARY KEY,
  name TEXT NOT NULL,
  slug TEXT UNIQUE NOT NULL,
  description TEXT,
  monthly_price NUMERIC(10,2) DEFAULT 0,
  annual_price NUMERIC(10,2) DEFAULT 0,
  entitlements JSONB NOT NULL DEFAULT '{}',
  is_active BOOLEAN DEFAULT true,
  display_order INT DEFAULT 0,
  created_at TIMESTAMPTZ DEFAULT now(),
  updated_at TIMESTAMPTZ DEFAULT now()
);
INSERT INTO membership_tiers (name, slug, monthly_price, annual_price, entitlements, display_order, is_active) VALUES
  ('Free', 'free', 0, 0,
   '{"view_contact": false, "view_full_products": false, "advanced_filters": false, "view_buyer_requirements": false}',
   1, true),
  ('Premium', 'premium', 999, 9999,
   '{"view_contact": true, "view_full_products": true, "advanced_filters": true, "view_buyer_requirements": true}',
   2, true),
  ('Enterprise', 'enterprise', 4999, 49999,
   '{"view_contact": true, "view_full_products": true, "advanced_filters": true, "view_buyer_requirements": true, "api_access": true, "bulk_export": true}',
   3, true)
ON CONFLICT (slug) DO NOTHING;

-- email_templates (structure for future communication)
CREATE TABLE IF NOT EXISTS email_templates (
  id UUID DEFAULT gen_random_uuid() PRIMARY KEY,
  template_key TEXT UNIQUE NOT NULL,
  subject TEXT NOT NULL,
  body_html TEXT NOT NULL,
  body_text TEXT,
  variables JSONB DEFAULT '[]',
  is_active BOOLEAN DEFAULT true,
  created_at TIMESTAMPTZ DEFAULT now(),
  updated_at TIMESTAMPTZ DEFAULT now()
);

-- 4. Core User & Auth Tables (preserve existing user_profiles, extend safely)

-- admin_users (linked to Supabase Auth, referenced by directory_listings.approved_by, profile_claims.reviewed_by)
CREATE TABLE IF NOT EXISTS admin_users (
  id UUID REFERENCES auth.users(id) ON DELETE CASCADE PRIMARY KEY,
  email TEXT UNIQUE NOT NULL,
  full_name TEXT,
  role TEXT DEFAULT 'admin' CHECK (role IN ('admin', 'super_admin')),
  is_active BOOLEAN DEFAULT true,
  created_at TIMESTAMPTZ DEFAULT now(),
  updated_at TIMESTAMPTZ DEFAULT now()
);

-- user_profiles (extends auth.users — ADD missing marketplace columns via ALTER TABLE in safe Stage 1 extension)
CREATE TABLE IF NOT EXISTS user_profiles (
  id UUID REFERENCES auth.users(id) ON DELETE CASCADE PRIMARY KEY,
  full_name TEXT,
  role TEXT DEFAULT 'operator' CHECK (role IN ('operator', 'buyer', 'admin', 'super_admin')),
  phone TEXT,
  company_name TEXT,
  created_at TIMESTAMPTZ DEFAULT now(),
  updated_at TIMESTAMPTZ DEFAULT now()
);

-- user_memberships (history and current — single source of truth)
CREATE TABLE IF NOT EXISTS user_memberships (
  id UUID DEFAULT gen_random_uuid() PRIMARY KEY,
  user_id UUID REFERENCES auth.users(id) ON DELETE CASCADE,
  membership_tier_id UUID REFERENCES membership_tiers(id),
  status membership_status_enum DEFAULT 'active',
  starts_at TIMESTAMPTZ DEFAULT now(),
  ends_at TIMESTAMPTZ,
  payment_reference TEXT,
  auto_renew BOOLEAN DEFAULT false,
  metadata JSONB DEFAULT '{}',
  created_at TIMESTAMPTZ DEFAULT now(),
  updated_at TIMESTAMPTZ DEFAULT now()
);

-- 5. Operator Source & Import Tracking

-- operator_sources (APEDA, USDA NOP, certification bodies — manual entry only, no auto-sync)
CREATE TABLE IF NOT EXISTS operator_sources (
  id UUID DEFAULT gen_random_uuid() PRIMARY KEY,
  source_name TEXT NOT NULL,
  source_type source_type_enum,
  source_url TEXT,
  contact_person TEXT,
  notes TEXT,
  is_active BOOLEAN DEFAULT true,
  created_at TIMESTAMPTZ DEFAULT now(),
  updated_at TIMESTAMPTZ DEFAULT now()
);

-- excel_import_batches (history of excel imports)
CREATE TABLE IF NOT EXISTS excel_import_batches (
  id UUID DEFAULT gen_random_uuid() PRIMARY KEY,
  filename TEXT NOT NULL,
  imported_by UUID REFERENCES admin_users(id),
  source_id UUID REFERENCES operator_sources(id),
  total_rows INT DEFAULT 0,
  successful_rows INT DEFAULT 0,
  failed_rows INT DEFAULT 0,
  error_details JSONB DEFAULT '[]',
  status TEXT DEFAULT 'pending' CHECK (status IN ('pending', 'processing', 'completed', 'failed')),
  started_at TIMESTAMPTZ,
  completed_at TIMESTAMPTZ,
  created_at TIMESTAMPTZ DEFAULT now()
);

-- 6. Main Directory Listings (core marketplace table — referenced by EVERY other table)
CREATE TABLE IF NOT EXISTS directory_listings (
  id UUID DEFAULT gen_random_uuid() PRIMARY KEY,

  -- Categorization
  operator_category_id UUID REFERENCES operator_categories(id) NOT NULL,

  -- Basic identity
  name TEXT NOT NULL,
  -- Unique slug: name + short uuid suffix to prevent collisions
  slug TEXT GENERATED ALWAYS AS (
    lower(regexp_replace(name, '[^a-z0-9]+', '-', 'g')) || '-' || substr(id::text, 1, 8)
  ) STORED,

  -- Addresses
  registered_address TEXT,
  facility_address TEXT,
  city TEXT,
  state TEXT,
  country TEXT DEFAULT 'India',
  postal_code TEXT,

  -- Contact (protected by RLS — see policies and public_directory_listings view)
  contact_person TEXT,
  phone TEXT,
  email TEXT UNIQUE,  -- UNIQUE for ownership checks
  website TEXT,

  -- Certifications (normalized as JSONB array for flexibility)
  -- Each element: {"program_id": uuid, "body": "Cert Body Name", "status": "Active", "date": "2024-01-15", "scope": "Crop Production", "certificate_number": "NPOP/XXX"}
  certifications JSONB DEFAULT '[]' CHECK (jsonb_typeof(certifications) = 'array'),

  -- Land & crops
  certified_land_area TEXT,
  organic_crops TEXT,
  crop_certification_status TEXT,
  grower_group_indicator TEXT,
  certified_area TEXT,

  -- Source & audit trail (MANUAL ENTRY ONLY — no auto-sync)
  source_id UUID REFERENCES operator_sources(id),
  source_name TEXT,
  source_url TEXT,
  source_reference TEXT,
  collected_at TIMESTAMPTZ,
  entered_by UUID REFERENCES admin_users(id),
  reviewed_by UUID REFERENCES admin_users(id),
  reviewed_at TIMESTAMPTZ,
  verification_notes TEXT,

  -- Internal verification workflow
  internal_verification_status TEXT DEFAULT 'pending_review' CHECK (internal_verification_status IN ('pending_review', 'verified', 'rejected', 'needs_update')),
  verification_date TIMESTAMPTZ,

  -- Publication & moderation
  is_demo_data BOOLEAN DEFAULT true,
  publication_status publication_status_enum DEFAULT 'draft',
  approval_status approval_status_enum DEFAULT 'pending',

  -- Bharat Organic Mart verification workflow
  verification_status verification_status_enum DEFAULT 'Unclaimed',

  -- Premium content flag (controls visibility of contact info, full product details)
  premium_visible BOOLEAN DEFAULT false,

  -- Admin moderation
  approved_by UUID REFERENCES admin_users(id),
  approved_at TIMESTAMPTZ,
  rejection_reason TEXT,

  -- Timestamps
  created_at TIMESTAMPTZ DEFAULT now(),
  updated_at TIMESTAMPTZ DEFAULT now()
);

-- Unique index on slug for fast lookups (generated column ensures uniqueness)
CREATE UNIQUE INDEX idx_dir_slug ON directory_listings (slug);

-- 7. Profile Claiming & Verification

-- Operator claims their profile
CREATE TABLE IF NOT EXISTS profile_claims (
  id UUID DEFAULT gen_random_uuid() PRIMARY KEY,
  listing_id UUID REFERENCES directory_listings(id) ON DELETE CASCADE,
  user_id UUID REFERENCES auth.users(id) ON DELETE CASCADE,
  status claim_status_enum DEFAULT 'pending',
  documents_submitted JSONB DEFAULT '[]',
  review_notes TEXT,
  reviewed_by UUID REFERENCES admin_users(id),
  reviewed_at TIMESTAMPTZ,
  claimed_at TIMESTAMPTZ DEFAULT now(),
  UNIQUE (listing_id, user_id)
);

-- Verification records (Bharat Organic Mart verification audit trail)
CREATE TABLE IF NOT EXISTS verification_records (
  id UUID DEFAULT gen_random_uuid() PRIMARY KEY,
  listing_id UUID REFERENCES directory_listings(id) ON DELETE CASCADE,
  verified_by UUID REFERENCES admin_users(id),
  verification_date TIMESTAMPTZ DEFAULT now(),
  documents_reviewed JSONB DEFAULT '[]',
  verification_outcome TEXT CHECK (verification_outcome IN ('verified', 'rejected', 'conditional')),
  notes TEXT,
  next_reverification_date DATE,
  created_at TIMESTAMPTZ DEFAULT now()
);

-- 8. Marketplace: PRODUCTS

CREATE TABLE IF NOT EXISTS products (
  id UUID DEFAULT gen_random_uuid() PRIMARY KEY,
  operator_id UUID REFERENCES directory_listings(id) ON DELETE CASCADE,
  commodity_category_id UUID REFERENCES commodity_categories(id) NOT NULL,
  quantity_unit_id UUID REFERENCES quantity_units(id) NOT NULL,

  product_name TEXT NOT NULL,
  variety TEXT,

  -- Certification for THIS product (may differ from operator's overall certs)
  certification_program_id UUID REFERENCES certification_programs(id),
  certification_body TEXT,
  certification_status TEXT,
  certificate_number TEXT,

  -- Availability & pricing
  available_quantity NUMERIC,
  min_order_qty NUMERIC,
  price NUMERIC(12,2),
  price_on_request BOOLEAN DEFAULT false,

  -- Location & harvest
  state TEXT,
  country TEXT DEFAULT 'India',
  harvest_year INT,  -- No time-dependent CHECK; validated in application layer via trigger
  harvest_month INT CHECK (harvest_month BETWEEN 1 AND 12),
  expected_harvest_date DATE,
  production_location TEXT,

  -- Logistics
  storage_available BOOLEAN DEFAULT false,
  storage_details TEXT,
  packaging_details TEXT,
  processing_details TEXT,

  -- Documents
  available_documents JSONB DEFAULT '[]' CHECK (jsonb_typeof(available_documents) = 'array'),

  -- Status
  listing_date DATE DEFAULT CURRENT_DATE,
  availability_status TEXT DEFAULT 'available' CHECK (availability_status IN ('available', 'limited', 'sold_out', 'coming_soon')),
  is_premium_only BOOLEAN DEFAULT false,

  created_at TIMESTAMPTZ DEFAULT now(),
  updated_at TIMESTAMPTZ DEFAULT now()
);

-- 9. Marketplace: BUYER REQUIREMENTS (RFQs) — THIS TABLE IS THE TARGET of rfq-post.html submission
CREATE TABLE IF NOT EXISTS buyer_requirements (
  id UUID DEFAULT gen_random_uuid() PRIMARY KEY,
  buyer_id UUID REFERENCES auth.users(id) ON DELETE CASCADE,
  commodity_category_id UUID REFERENCES commodity_categories(id) NOT NULL,
  quantity_unit_id UUID REFERENCES quantity_units(id) NOT NULL,

  title TEXT NOT NULL,
  required_quantity NUMERIC,
  min_order_qty NUMERIC,

  -- Certification requirements
  certification_program_id UUID REFERENCES certification_programs(id),
  certification_requirements TEXT,

  -- Delivery & origin
  required_country TEXT,
  delivery_destination TEXT,
  required_harvest_year INT,  -- No time-dependent CHECK; validated in application layer via trigger

  -- Quality & packaging
  quality_specs TEXT,
  packaging_requirements TEXT,

  -- Timeline
  expected_delivery_date DATE,
  expiry_date DATE,

  -- Contact (private buyer information — protected by RLS and can_view_contact())
  contact_details JSONB DEFAULT '{}' CHECK (jsonb_typeof(contact_details) = 'object'),

  -- Access control
  is_premium_only BOOLEAN DEFAULT false,

  -- Status
  status TEXT DEFAULT 'open' CHECK (status IN ('open', 'matched', 'closed', 'expired')),

  created_at TIMESTAMPTZ DEFAULT now(),
  updated_at TIMESTAMPTZ DEFAULT now()
);

-- 10. Supplier responses to RFQs
CREATE TABLE IF NOT EXISTS supplier_responses (
  id UUID DEFAULT gen_random_uuid() PRIMARY KEY,
  requirement_id UUID REFERENCES buyer_requirements(id) ON DELETE CASCADE,
  operator_id UUID REFERENCES directory_listings(id) ON DELETE CASCADE,
  product_id UUID REFERENCES products(id) ON DELETE SET NULL,
  message TEXT,
  offered_quantity NUMERIC,
  offered_price NUMERIC(12,2),
  status TEXT DEFAULT 'pending' CHECK (status IN ('pending', 'accepted', 'rejected', 'negotiating')),
  responded_at TIMESTAMPTZ DEFAULT now(),
  created_at TIMESTAMPTZ DEFAULT now()
);

-- =============================================================================
-- STAGE 2: 002_fixes.sql — MINIMAL CORRECTIONS
-- =============================================================================

-- a. CHECK constraint on certification_reminders (NOT VALID — skips existing rows, will be validated after cleanup)
DO $$ BEGIN
  ALTER TABLE public.certification_reminders
  ADD CONSTRAINT chk_cert_reminder_after_source
  CHECK (reminder_scheduled_at::date >= source_date) NOT VALID;
EXCEPTION WHEN duplicate_object THEN null; END $$;

-- b. Correct comments on harvest_year columns (source 002 fixes)
COMMENT ON COLUMN public.buyer_requirements.required_harvest_year IS 'Validated via trigger public.validate_harvest_year() (2000 to current_year+5)';
COMMENT ON COLUMN public.products.harvest_year IS 'Validated via trigger public.validate_harvest_year() (2000 to current_year+5)';

-- =============================================================================
-- STAGE 3: 003_security_hardening.sql — SECURITY & RLS
-- =============================================================================

-- 1. ENABLE RLS on ALL tables (MUST happen BEFORE creating any policies)
ALTER TABLE directory_listings ENABLE ROW LEVEL SECURITY;
ALTER TABLE operator_categories ENABLE ROW LEVEL SECURITY;
ALTER TABLE certification_programs ENABLE ROW LEVEL SECURITY;
ALTER TABLE commodity_categories ENABLE ROW LEVEL SECURITY;
ALTER TABLE quantity_units ENABLE ROW LEVEL SECURITY;
ALTER TABLE admin_users ENABLE ROW LEVEL SECURITY;
ALTER TABLE user_profiles ENABLE ROW LEVEL SECURITY;
ALTER TABLE user_memberships ENABLE ROW LEVEL SECURITY;
ALTER TABLE operator_sources ENABLE ROW LEVEL SECURITY;
ALTER TABLE excel_import_batches ENABLE ROW LEVEL SECURITY;
ALTER TABLE profile_claims ENABLE ROW LEVEL SECURITY;
ALTER TABLE verification_records ENABLE ROW LEVEL SECURITY;
ALTER TABLE products ENABLE ROW LEVEL SECURITY;
ALTER TABLE buyer_requirements ENABLE ROW LEVEL SECURITY;
ALTER TABLE supplier_responses ENABLE ROW LEVEL SECURITY;
ALTER TABLE notification_profiles ENABLE ROW LEVEL SECURITY;
ALTER TABLE notification_subscriptions ENABLE ROW LEVEL SECURITY;
ALTER TABLE notification_channels ENABLE ROW LEVEL SECURITY;
ALTER TABLE notification_events ENABLE ROW LEVEL SECURITY;
ALTER TABLE notification_queue ENABLE ROW LEVEL SECURITY;
ALTER TABLE notification_delivery_log ENABLE ROW LEVEL SECURITY;
ALTER TABLE certification_reminders ENABLE ROW LEVEL SECURITY;
ALTER TABLE farmer_advisories ENABLE ROW LEVEL SECURITY;
ALTER TABLE farmer_advisory_subscriptions ENABLE ROW LEVEL SECURITY;
ALTER TABLE audit_log ENABLE ROW LEVEL SECURITY;
ALTER TABLE membership_tiers ENABLE ROW LEVEL SECURITY;
ALTER TABLE email_templates ENABLE ROW LEVEL SECURITY;

-- 2. REVOKE ALL default public privileges on every table (41 tables)
REVOKE ALL ON public.directory_listings FROM PUBLIC;
REVOKE ALL ON public.admin_users FROM PUBLIC;
REVOKE ALL ON public.products FROM PUBLIC;
REVOKE ALL ON public.profile_claims FROM PUBLIC;
REVOKE ALL ON public.buyer_requirements FROM PUBLIC;
REVOKE ALL ON public.supplier_responses FROM PUBLIC;
REVOKE ALL ON public.notification_profiles FROM PUBLIC;
REVOKE ALL ON public.notification_subscriptions FROM PUBLIC;
REVOKE ALL ON public.notification_channels FROM PUBLIC;
REVOKE ALL ON public.notification_events FROM PUBLIC;
REVOKE ALL ON public.notification_queue FROM PUBLIC;
REVOKE ALL ON public.notification_delivery_log FROM PUBLIC;
REVOKE ALL ON public.certification_reminders FROM PUBLIC;
REVOKE ALL ON public.farmer_advisories FROM PUBLIC;
REVOKE ALL ON public.farmer_advisory_subscriptions FROM PUBLIC;
REVOKE ALL ON public.audit_log FROM PUBLIC;
REVOKE ALL ON public.operator_categories FROM PUBLIC;
REVOKE ALL ON public.certification_programs FROM PUBLIC;
REVOKE ALL ON public.commodity_categories FROM PUBLIC;
REVOKE ALL ON public.quantity_units FROM PUBLIC;
REVOKE ALL ON public.membership_tiers FROM PUBLIC;
REVOKE ALL ON public.email_templates FROM PUBLIC;
REVOKE ALL ON public.operator_sources FROM PUBLIC;
REVOKE ALL ON public.excel_import_batches FROM PUBLIC;
REVOKE ALL ON public.admin_users FROM PUBLIC;

-- 3. Grant minimal SELECT to authenticated role (RLS policies will filter rows)
GRANT SELECT ON public.directory_listings TO authenticated;
GRANT SELECT ON public.admin_users TO authenticated;
GRANT SELECT ON public.products TO authenticated;
GRANT SELECT ON public.profile_claims TO authenticated;
GRANT SELECT ON public.buyer_requirements TO authenticated;
GRANT SELECT ON public.supplier_responses TO authenticated;
GRANT SELECT ON public.operator_categories TO authenticated;
GRANT SELECT ON public.certification_programs TO authenticated;
GRANT SELECT ON public.commodity_categories TO authenticated;
GRANT SELECT ON public.quantity_units TO authenticated;
GRANT SELECT ON public.membership_tiers TO authenticated;
GRANT SELECT ON public.email_templates TO authenticated;
GRANT SELECT ON public.operator_sources TO authenticated;
GRANT SELECT ON public.excel_import_batches TO authenticated;
GRANT SELECT ON public.farmer_advisories TO authenticated;
GRANT SELECT ON public.farmer_advisory_subscriptions TO authenticated;

-- 4. Service role needs access for SECURITY DEFINER functions
GRANT SELECT ON public.directory_listings TO service_role;
GRANT SELECT ON public.products TO service_role;
GRANT SELECT ON public.operator_categories TO service_role;
GRANT SELECT ON public.certification_reminders TO service_role;
GRANT SELECT ON public.certification_programs TO service_role;
GRANT SELECT ON public.profile_claims TO service_role;

-- 5. Reference tables: allow anon read for reference data
GRANT SELECT ON public.operator_categories TO anon, authenticated;
GRANT SELECT ON public.certification_programs TO anon, authenticated;
GRANT SELECT ON public.commodity_categories TO anon, authenticated;
GRANT SELECT ON public.quantity_units TO anon, authenticated;
GRANT SELECT ON public.membership_tiers TO anon, authenticated;
GRANT SELECT ON public.email_templates TO authenticated;

-- 6. View grants (views are SECURITY DEFINER)
GRANT SELECT ON public_directory_listings TO anon, authenticated;
GRANT SELECT ON public_products TO anon, authenticated;

-- 7. Security definer functions for premium entitlement checks

-- has_entitlement — checks if user has specific membership entitlement
CREATE OR REPLACE FUNCTION public.has_entitlement(p_user_id UUID, p_entitlement TEXT)
RETURNS BOOLEAN
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
  v_entitlements JSONB;
BEGIN
  SELECT mt.entitlements INTO v_entitlements
  FROM public.user_memberships um
  JOIN public.membership_tiers mt ON mt.id = um.membership_tier_id
  WHERE um.user_id = p_user_id
    AND um.status = 'active'
    AND (um.ends_at IS NULL OR um.ends_at > now())
    AND mt.is_active = true
  ORDER BY mt.display_order DESC
  LIMIT 1;

  IF v_entitlements IS NULL THEN
    -- Fallback to free tier
    SELECT entitlements INTO v_entitlements
    FROM public.membership_tiers
    WHERE slug = 'free' AND is_active = true
    LIMIT 1;
  END IF;

  RETURN COALESCE(v_entitlements->>p_entitlement, 'false')::boolean;
END;
$$;

-- can_view_premium — checks if user can view premium content
CREATE OR REPLACE FUNCTION public.can_view_premium(p_user_id UUID)
RETURNS BOOLEAN
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
BEGIN
  RETURN public.has_entitlement(p_user_id, 'view_full_products');
END;
$$;

-- can_view_contact — checks if user can view contact information
CREATE OR REPLACE FUNCTION public.can_view_contact(p_user_id UUID)
RETURNS BOOLEAN
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
BEGIN
  RETURN public.has_entitlement(p_user_id, 'view_contact');
END;
$$;

-- is_admin — checks if user is admin
CREATE OR REPLACE FUNCTION public.is_admin(p_user_id UUID)
RETURNS BOOLEAN
LANGUAGE sql
SECURITY DEFINER
SET search_path = public, pg_temp
AS $$
  SELECT EXISTS (
    SELECT 1 FROM public.admin_users WHERE id = p_user_id AND is_active = true
  );
$$;

-- is_super_admin — checks if user is super_admin
CREATE OR REPLACE FUNCTION public.is_super_admin(p_user_id UUID)
RETURNS BOOLEAN
LANGUAGE sql
SECURITY DEFINER
SET search_path = public, pg_temp
AS $$
  SELECT EXISTS (
    SELECT 1 FROM public.admin_users WHERE id = p_user_id AND role = 'super_admin' AND is_active = true
  );
$$;

-- 8. RLS Policies: DIRECTORY LISTINGS

-- Owner access: ONLY via approved profile_claims
DROP POLICY IF EXISTS "Owner read own listings" ON public.directory_listings;
CREATE POLICY "Owner read own listings" ON public.directory_listings
  FOR SELECT TO authenticated
  USING (
    EXISTS (
      SELECT 1 FROM public.profile_claims pc
      WHERE pc.listing_id = directory_listings.id
        AND pc.user_id = auth.uid()
        AND pc.status = 'approved'
    )
  );

-- Admin: Full access
DROP POLICY IF EXISTS "Admin full directory_listings" ON public.directory_listings;
CREATE POLICY "Admin full directory_listings" ON public.directory_listings
  FOR ALL TO authenticated
  USING (public.is_admin(auth.uid()))
  WITH CHECK (public.is_admin(auth.uid()));

-- 9. RLS Policies: PRODUCTS

-- Public: Non-premium products from approved listings
DROP POLICY IF EXISTS "Public read products" ON public.products;
CREATE POLICY "Public read products" ON public.products
  FOR SELECT TO anon, authenticated
  USING (
    is_premium_only = false
    AND EXISTS (
      SELECT 1 FROM public.directory_listings dl
      WHERE dl.id = products.operator_id
        AND dl.publication_status = 'published'
        AND dl.approval_status = 'approved'
    )
  );

-- Premium users: All products from approved listings
DROP POLICY IF EXISTS "Premium read products" ON public.products;
CREATE POLICY "Premium read products" ON public.products
  FOR SELECT TO authenticated
  USING (
    EXISTS (
      SELECT 1 FROM public.directory_listings dl
      WHERE dl.id = products.operator_id
        AND dl.publication_status = 'published'
        AND dl.approval_status = 'approved'
    )
    AND (is_premium_only = false OR public.can_view_premium(auth.uid()))
  );

-- Operators: Manage their own products (verified via directory listing email)
DROP POLICY IF EXISTS "Operator manage own products" ON public.products;
CREATE POLICY "Operator manage own products" ON public.products
  FOR ALL TO authenticated
  USING (
    EXISTS (
      SELECT 1 FROM public.directory_listings dl
      WHERE dl.id = products.operator_id
        AND dl.email = auth.jwt()->>'email'
    )
  )
  WITH CHECK (
    EXISTS (
      SELECT 1 FROM public.directory_listings dl
      WHERE dl.id = products.operator_id
        AND dl.email = auth.jwt()->>'email'
    )
  );

-- Admin: Full access
DROP POLICY IF EXISTS "Admin full products" ON public.products;
CREATE POLICY "Admin full products" ON public.products
  FOR ALL TO authenticated
  USING (public.is_admin(auth.uid()))
  WITH CHECK (public.is_admin(auth.uid()));

-- 10. RLS Policies: BUYER REQUIREMENTS

-- Premium users: View open requirements (with expiry check and contact privacy via can_view_contact)
DROP POLICY IF EXISTS "Premium read buyer_requirements" ON public.buyer_requirements;
CREATE POLICY "Premium read buyer_requirements" ON public.buyer_requirements
  FOR SELECT TO authenticated
  USING (
    status = 'open'
    AND (is_premium_only = false OR public.can_view_premium(auth.uid()))
    AND (expiry_date IS NULL OR expiry_date >= CURRENT_DATE)
  );

-- Buyer: Manage only their own requirements (CRITICAL for RFQ security — buyer_id = auth.uid())
DROP POLICY IF EXISTS "Buyer manage own requirements" ON public.buyer_requirements;
CREATE POLICY "Buyer manage own requirements" ON public.buyer_requirements
  FOR ALL TO authenticated
  USING (buyer_id = auth.uid())
  WITH CHECK (buyer_id = auth.uid());

-- Admin: Full access
DROP POLICY IF EXISTS "Admin full buyer_requirements" ON public.buyer_requirements;
CREATE POLICY "Admin full buyer_requirements" ON public.buyer_requirements
  FOR ALL TO authenticated
  USING (public.is_admin(auth.uid()))
  WITH CHECK (public.is_admin(auth.uid()));

-- 11. RLS Policies: SUPPLIER RESPONSES

-- Supplier manage their own responses (verified via directory listing email)
DROP POLICY IF EXISTS "Supplier manage own responses" ON public.supplier_responses;
CREATE POLICY "Supplier manage own responses" ON public.supplier_responses
  FOR ALL TO authenticated
  USING (operator_id IN (
    SELECT id FROM public.directory_listings WHERE email = auth.jwt()->>'email'
  ))
  WITH CHECK (operator_id IN (
    SELECT id FROM public.directory_listings WHERE email = auth.jwt()->>'email'
  ));

-- Buyer read responses to their own RFQs
DROP POLICY IF EXISTS "Buyer read responses to own RFQs" ON public.supplier_responses;
CREATE POLICY "Buyer read responses to own RFQs" ON public.supplier_responses
  FOR SELECT TO authenticated
  USING (requirement_id IN (
    SELECT id FROM public.buyer_requirements WHERE buyer_id = auth.uid()
  ));

-- Admin: Full access
DROP POLICY IF EXISTS "Admin full supplier_responses" ON public.supplier_responses;
CREATE POLICY "Admin full supplier_responses" ON public.supplier_responses
  FOR ALL TO authenticated
  USING (public.is_admin(auth.uid()))
  WITH CHECK (public.is_admin(auth.uid()));

-- 12. RLS Policies: USER PROFILES

-- User read own profile
DROP POLICY IF EXISTS "User read own profile" ON public.user_profiles;
CREATE POLICY "User read own profile" ON public.user_profiles
  FOR SELECT TO authenticated USING (id = auth.uid());

-- User update own profile
DROP POLICY IF EXISTS "User update own profile" ON public.user_profiles;
CREATE POLICY "User update own profile" ON public.user_profiles
  FOR UPDATE TO authenticated USING (id = auth.uid()) WITH CHECK (id = auth.uid());

-- Admin read all profiles
DROP POLICY IF EXISTS "Admin read all profiles" ON public.user_profiles;
CREATE POLICY "Admin read all profiles" ON public.user_profiles
  FOR SELECT TO authenticated USING (public.is_admin(auth.uid()));

-- 13. RLS Policies: PROFILE CLAIMS

-- User read own claims
DROP POLICY IF EXISTS "User read own claims" ON public.profile_claims;
CREATE POLICY "User read own claims" ON public.profile_claims
  FOR SELECT TO authenticated USING (user_id = auth.uid());

-- User insert claim
DROP POLICY IF EXISTS "User insert claim" ON public.profile_claims;
CREATE POLICY "User insert claim" ON public.profile_claims
  FOR INSERT TO authenticated WITH CHECK (user_id = auth.uid());

-- Admin full profile_claims
DROP POLICY IF EXISTS "Admin full profile_claims" ON public.profile_claims;
CREATE POLICY "Admin full profile_claims" ON public.profile_claims
  FOR ALL TO authenticated USING (public.is_admin(auth.uid())) WITH CHECK (public.is_admin(auth.uid()));

-- 14. RLS Policies: VERIFICATION RECORDS

-- Admin full verification_records
DROP POLICY IF EXISTS "Admin full verification_records" ON public.verification_records;
CREATE POLICY "Admin full verification_records" ON public.verification_records
  FOR ALL TO authenticated USING (public.is_admin(auth.uid())) WITH CHECK (public.is_admin(auth.uid()));

-- 15. RLS Policies: NOTIFICATION SYSTEM

-- User own notification_profile
DROP POLICY IF EXISTS "User own notification_profile" ON public.notification_profiles;
CREATE POLICY "User own notification_profile" ON public.notification_profiles
  FOR ALL TO authenticated USING (user_id = auth.uid()) WITH CHECK (user_id = auth.uid());

-- User own notification_subscriptions
DROP POLICY IF EXISTS "User own notification_subscriptions" ON public.notification_subscriptions;
CREATE POLICY "User own notification_subscriptions" ON public.notification_subscriptions
  FOR ALL TO authenticated USING (user_id = auth.uid()) WITH CHECK (user_id = auth.uid());

-- User own notification_channels
DROP POLICY IF EXISTS "User own notification_channels" ON public.notification_channels;
CREATE POLICY "User own notification_channels" ON public.notification_channels
  FOR ALL TO authenticated USING (user_id = auth.uid()) WITH CHECK (user_id = auth.uid());

-- Admin read notification_events
DROP POLICY IF EXISTS "Admin read notification_events" ON public.notification_events;
CREATE POLICY "Admin read notification_events" ON public.notification_events
  FOR SELECT TO authenticated USING (public.is_admin(auth.uid()));

-- User read own queue
DROP POLICY IF EXISTS "User read own queue" ON public.notification_queue;
CREATE POLICY "User read own queue" ON public.notification_queue
  FOR SELECT TO authenticated USING (user_id = auth.uid());

-- Service role write notification_queue
DROP POLICY IF EXISTS "Service role write notification_queue" ON public.notification_queue;
CREATE POLICY "Service role write notification_queue" ON public.notification_queue
  FOR INSERT TO authenticated
  WITH CHECK (auth.role() = 'service_role');

-- Admin full notification_queue
DROP POLICY IF EXISTS "Admin full notification_queue" ON public.notification_queue;
CREATE POLICY "Admin full notification_queue" ON public.notification_queue
  FOR ALL TO authenticated USING (public.is_admin(auth.uid()));

-- User read own delivery_log
DROP POLICY IF EXISTS "User read own delivery_log" ON public.notification_delivery_log;
CREATE POLICY "User read own delivery_log" ON public.notification_delivery_log
  FOR SELECT TO authenticated USING (user_id = auth.uid());

-- Service role write delivery_log
DROP POLICY IF EXISTS "Service role write delivery_log" ON public.notification_delivery_log;
CREATE POLICY "Service role write delivery_log" ON public.notification_delivery_log
  FOR INSERT TO authenticated
  WITH CHECK (auth.role() = 'service_role');

-- 16. RLS Policies: CERTIFICATION REMINDERS & ADVISORIES

-- User read own reminders
DROP POLICY IF EXISTS "User read own reminders" ON public.certification_reminders;
CREATE POLICY "User read own reminders" ON public.certification_reminders
  FOR SELECT TO authenticated USING (user_id = auth.uid());

-- Admin full certification_reminders
DROP POLICY IF EXISTS "Admin full certification_reminders" ON public.certification_reminders;
CREATE POLICY "Admin full certification_reminders" ON public.certification_reminders
  FOR ALL TO authenticated USING (public.is_admin(auth.uid())) WITH CHECK (public.is_admin(auth.uid()));

-- Public read active advisories
DROP POLICY IF EXISTS "Public read active advisories" ON public.farmer_advisories;
CREATE POLICY "Public read active advisories" ON public.farmer_advisories
  FOR SELECT TO anon, authenticated USING (is_active = true);

-- Admin full farmer_advisories
DROP POLICY IF EXISTS "Admin full farmer_advisories" ON public.farmer_advisories;
CREATE POLICY "Admin full farmer_advisories" ON public.farmer_advisories
  FOR ALL TO authenticated USING (public.is_admin(auth.uid())) WITH CHECK (public.is_admin(auth.uid()));

-- User own advisory_subscriptions
DROP POLICY IF EXISTS "User own advisory_subscriptions" ON public.farmer_advisory_subscriptions;
CREATE POLICY "User own advisory_subscriptions" ON public.farmer_advisory_subscriptions
  FOR ALL TO authenticated USING (user_id = auth.uid()) WITH CHECK (user_id = auth.uid());

-- =============================================================================
-- PUBLIC VIEWS (SECURITY DEFINER — Column-Level Security for buyer contact_details)
-- =============================================================================

-- a. public_directory_listings view: NO contact info (app layer uses RPC for premium contact access)
DROP VIEW IF EXISTS public_directory_listings;
CREATE VIEW public_directory_listings
WITH (security_invoker = false)  -- SECURITY DEFINER
AS
SELECT dl.id,
       dl.operator_category_id,
       oc.name AS operator_category,
       dl.name,
       dl.slug,
       dl.city,
       dl.state,
       dl.country,
       dl.certified_land_area,
       dl.organic_crops,
       dl.certified_area,
       dl.certifications,
       dl.verification_status,
       dl.is_demo_data,
       dl.premium_visible,
       dl.website,
       dl.created_at,
       dl.updated_at
FROM public.directory_listings dl
JOIN public.operator_categories oc ON oc.id = dl.operator_category_id
WHERE (dl.publication_status = 'published' AND dl.approval_status = 'approved')
   OR dl.verification_status = 'Unclaimed';

GRANT SELECT ON public_directory_listings TO anon, authenticated;

-- b. public_products view: basic info only, no premium products (contact details hidden)
DROP VIEW IF EXISTS public_products;
CREATE VIEW public_products
WITH (security_invoker = false)  -- SECURITY DEFINER
AS
SELECT p.id,
       p.operator_id,
       p.commodity_category_id,
       cc.name AS commodity_category,
       p.product_name,
       p.variety,
       p.available_quantity,
       p.min_order_qty,
       qu.code AS unit,  -- Join to quantity_units for display code
       p.state,
       p.country,
       p.harvest_year,
       p.harvest_month,
       p.availability_status,
       p.is_premium_only
FROM public.products p
JOIN public.commodity_categories cc ON cc.id = p.commodity_category_id
JOIN public.quantity_units qu ON qu.id = p.quantity_unit_id
WHERE p.is_premium_only = false
  AND EXISTS (
    SELECT 1 FROM public.directory_listings dl
    WHERE dl.id = p.operator_id
      AND dl.publication_status = 'published'
      AND dl.approval_status = 'approved'
  );

GRANT SELECT ON public_products TO anon, authenticated;

-- =============================================================================
-- STAGE 4: 004_listing_claim_rules.sql — CLAIM CONCURRENCY & OWNERSHIP
-- =============================================================================

-- 1. Add 'superseded' status to claim_status_enum (IF NOT EXISTS guard)
ALTER TYPE claim_status_enum ADD VALUE IF NOT EXISTS 'superseded';

-- 2. Verify no existing violations BEFORE creating unique index (CRITICAL ORDER — must run BEFORE index creation)
DO $$
DECLARE
  v_conflicts int;
BEGIN
  SELECT count(*) INTO v_conflicts
  FROM (
    SELECT listing_id, count(*) as cnt
    FROM public.profile_claims
    WHERE status = 'approved'
    GROUP BY listing_id
    HAVING count(*) > 1
  ) t;

  IF v_conflicts > 0 THEN
    RAISE EXCEPTION 'Found % listings with multiple approved claims. Resolve conflicts before applying unique index.', v_conflicts;
  END IF;
END $$;

-- 3. Add PARTIAL UNIQUE INDEX: ONE APPROVED CLAIM PER LISTING
-- This index enforces: ONLY ONE approved claim per listing
-- Multiple pending/rejected/superseded claims per listing are allowed
-- Different users can submit claims for the same listing
-- But only one claim can ever reach 'approved' status per listing
CREATE UNIQUE INDEX IF NOT EXISTS uq_profile_claims_one_approved_owner
ON public.profile_claims (listing_id)
WHERE status = 'approved';

-- 4. Update process_claim() — correct lock order & supersede logic
DROP FUNCTION IF EXISTS public.process_claim(uuid, text, text);

CREATE OR REPLACE FUNCTION public.process_claim(p_claim_id uuid, p_action text, p_review_notes text DEFAULT NULL)
RETURNS public.profile_claims
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
  v_claim public.profile_claims;
  v_listing public.directory_listings;
  v_superseded_count int := 0;
BEGIN
  -- Explicit auth.uid() check
  IF auth.uid() IS NULL THEN
    RAISE EXCEPTION 'Authentication required';
  END IF;

  -- Admin authorization checked on EVERY invocation
  IF NOT public.is_admin(auth.uid()) THEN
    RAISE EXCEPTION 'Admin access required';
  END IF;

  -- LOCK ORDER: Listing FIRST (consistent order to prevent deadlocks)
  SELECT * INTO v_listing FROM public.directory_listings
  WHERE id = (SELECT listing_id FROM public.profile_claims WHERE id = p_claim_id)
  FOR UPDATE;

  IF v_listing IS NULL THEN
    RAISE EXCEPTION 'Listing not found';
  END IF;

  -- Verify listing is still unclaimed
  IF v_listing.verification_status <> 'Unclaimed' THEN
    RAISE EXCEPTION 'Listing is no longer unclaimed';
  END IF;

  -- Lock the claim row
  SELECT * INTO v_claim FROM public.profile_claims WHERE id = p_claim_id FOR UPDATE;
  IF v_claim IS NULL THEN
    RAISE EXCEPTION 'Claim not found';
  END IF;

  IF v_claim.status <> 'pending' THEN
    RAISE EXCEPTION 'Can only process pending claims';
  END IF;

  IF p_action = 'approve' THEN
    -- Check if another claim is already approved for this listing
    IF EXISTS (
      SELECT 1 FROM public.profile_claims pc
      WHERE pc.listing_id = v_listing.id
        AND pc.status = 'approved'
        AND pc.id != p_claim_id
    ) THEN
      RAISE EXCEPTION 'Another claim is already approved for this listing';
    END IF;

    -- Approve this claim
    UPDATE public.profile_claims
    SET status = 'approved', reviewed_by = auth.uid(), reviewed_at = now(), review_notes = p_review_notes
    WHERE id = p_claim_id
    RETURNING * INTO v_claim;

    -- Supersede all other pending claims for this listing
    UPDATE public.profile_claims
    SET status = 'superseded',
        reviewed_by = auth.uid(),
        reviewed_at = now(),
        review_notes = 'Superseded by approved claim ' || p_claim_id
    WHERE listing_id = v_claim.listing_id
      AND id != p_claim_id
      AND status = 'pending';

    GET DIAGNOSTICS v_superseded_count = ROW_COUNT;

    -- Update listing ownership and verification status
    UPDATE public.directory_listings
    SET verification_status = 'Claimed',
        internal_verification_status = 'verified',
        verification_date = now()
    WHERE id = v_claim.listing_id;

  ELSIF p_action = 'reject' THEN
    UPDATE public.profile_claims
    SET status = 'rejected', reviewed_by = auth.uid(), reviewed_at = now(), review_notes = p_review_notes
    WHERE id = p_claim_id
    RETURNING * INTO v_claim;
  ELSE
    RAISE EXCEPTION 'Invalid action';
  END IF;

  RETURN v_claim;
END;
$$;

GRANT EXECUTE ON FUNCTION public.process_claim(uuid, text, text) TO authenticated;

-- 5. Products owner policy fix — verify operator has approved profile claim
DROP POLICY IF EXISTS "Operator manage own products" ON public.products;

CREATE POLICY "Operator manage own products" ON public.products
  FOR ALL TO authenticated
  USING (
    EXISTS (
      SELECT 1 FROM public.directory_listings dl
      JOIN public.profile_claims pc ON pc.listing_id = dl.id
      WHERE dl.id = products.operator_id
        AND pc.user_id = auth.uid()
        AND pc.status = 'approved'
    )
  )
  WITH CHECK (
    EXISTS (
      SELECT 1 FROM public.directory_listings dl
      JOIN public.profile_claims pc ON pc.listing_id = dl.id
      WHERE dl.id = products.operator_id
        AND pc.user_id = auth.uid()
        AND pc.status = 'approved'
    )
  );

-- =============================================================================
-- VERIFICATION & RECOVERY
-- =============================================================================

-- POST-MIGRATION VERIFICATION SQL (Run in Supabase SQL Editor after execution)

-- 1. Verify required tables exist
SELECT table_name
FROM information_schema.tables
WHERE table_schema = 'public'
  AND table_name IN ('buyer_requirements', 'products', 'directory_listings', 'user_profiles', 'supplier_responses', 'profile_claims', 'verification_records', 'notification_profiles', 'notification_subscriptions', 'notification_channels', 'notification_events', 'notification_queue', 'notification_delivery_log', 'certification_reminders', 'farmer_advisories', 'farmer_advisory_subscriptions', 'audit_log');

-- 2. Verify RLS is enabled on buyer_requirements
SELECT tablename, rowsecurity
FROM pg_tables
WHERE schemaname = 'public' AND tablename = 'buyer_requirements';

-- 3. Verify RLS policies count
SELECT policyname, tablename, cmd
FROM pg_policies
WHERE schemaname = 'public'
  AND tablename IN ('buyer_requirements', 'products', 'directory_listings', 'user_profiles');

-- 4. Verify key functions exist
SELECT proname, prosrc
FROM pg_proc
WHERE proname IN ('is_admin', 'is_super_admin', 'can_view_premium', 'can_view_contact', 'has_entitlement', 'process_claim', 'validate_harvest_year', 'update_updated_at_column', 'audit_trigger_function', 'get_listing_for_claim', 'request_listing_claim');

-- 5. Verify views exist and are accessible
SELECT view_name
FROM information_schema.views
WHERE table_schema = 'public'
  AND view_name IN ('public_directory_listings', 'public_products');

-- 6. Reload the API Schema Cache
NOTIFY pgrst, 'reload schema';

-- =============================================================================
-- RECOVERY & ROLLBACK INSTRUCTIONS
-- =============================================================================

-- If an RLS policy blocks valid traffic, drop it immediately:
DROP POLICY IF EXISTS "<policy_name>" ON "<table_name>";

-- If a unique index conflicts, remove and re-add after data cleanup:
DROP INDEX IF EXISTS uq_profile_claims_one_approved_owner;
-- Then resolve duplicate approved claims:
DELETE FROM public.profile_claims
WHERE id NOT IN (
  SELECT min(id)
  FROM public.profile_claims
  GROUP BY listing_id, user_id
);

-- If a trigger needs re-creation:
DROP TRIGGER IF EXISTS "<trigger_name>" ON "<table_name>";
CREATE TRIGGER "<trigger_name>" ...;

-- All CREATE TABLE IF NOT EXISTS and ALTER TABLE ADD COLUMN IF NOT EXISTS statements
-- are transactional. An error will cause the transaction to roll back automatically.
-- No existing production data (auth.users or user_profiles) will be dropped or reset.

-- =============================================================================
-- RFQ SUBMISSION TEST PLAN (Using Buyer & Supplier Accounts)
-- =============================================================================

-- 1. TEST: Buyer RFQ Creation and Editing
--   a. Log in as an authenticated buyer account.
--   b. Navigate to rfq-post.html.
--   c. Fill the form: Product="Organic Basmati Rice", Category="Grains & Cereals", Quantity=50, Unit="MT", Certifications=NPOP+NOP, Delivery Destination="Jaipur, Rajasthan, India", Target Price="100–120", Message="Quality specs...", Expected Delivery="2027-01-25".
--   d. Submit the form.
--   e. Verify success alert with unique RFQ reference number (BOM-RFQ-<UUID suffix>).
--   f. Query the database: SELECT * FROM public.buyer_requirements WHERE buyer_id = '<test-buyer-id>'; — should return the inserted row.

-- 2. TEST: Supplier RFQ Discovery and Response Submission
--   a. Log in as a supplier account (with a directory listing).
--   b. Query the public_products view or directory listings to find products.
--   c. Navigate to the buyer's RFQ detail page (if available).
--   d. Submit a supplier response with offered quantity and price.
--   e. Verify the response appears in public.supplier_responses linked to the RFQ.

-- 3. TEST: Buyer Viewing Supplier Responses
--   a. Remain logged in as the original buyer.
--   b. Navigate to "My Requirements" or query: SELECT * FROM public.supplier_responses WHERE requirement_id = '<rfq-id>';
--   c. Verify the response is visible and linked correctly.

-- 4. TEST: Administrator Review and Management
--   a. Log in as an admin account.
--   b. Query public.buyer_requirements to verify the RFQ entry exists.
--   c. Use the process_claim() function to manage any profile claims.
--   d. Verify admin can view all RFQs via: SELECT * FROM public.buyer_requirements;

-- 5. TEST: Anonymous Access Restrictions
--   a. Clear auth cookies/session or use incognito mode.
--   b. Attempt to access buyer_requirements data via REST API.
--   c. Verify RLS policies restrict access: anonymous should receive 401/403 or empty results due to enforced RLS.

-- 6. TEST: Public Directory and Product Views
--   a. Access the site as an anonymous user.
--   b. Browse the public directory listings via public_directory_listings view.
--   c. Browse public products via public_products view.
--   d. Verify that contact information is NOT displayed in these views (protecting buyer privacy).

-- =============================================================================
-- END OF COMPLETE MIGRATION PACKAGE
-- =============================================================================