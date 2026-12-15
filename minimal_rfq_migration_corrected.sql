-- ============================================================================
-- CORRECTED MINIMAL RFQ SUBMISSION MIGRATION PACKAGE
-- Bharat Organic Mart — making rfq-post.html submission work
-- Source: supabase/migrations/001_initial_schema.sql, 002_fixes.sql, 003_security_hardening.sql
-- Execution order: 001 → 002 → 003
-- ============================================================================

-- =============================================================================
-- STAGE 1: 001_initial_schema.sql — RFQ Core Tables & Reference Data
-- =============================================================================

-- 1. Extensions
CREATE EXTENSION IF NOT EXISTS "uuid-ossp";
CREATE EXTENSION IF NOT EXISTS "pgcrypto";

-- 2. ENUM Types (only the 4 required for RFQ submission)
-- a. publication_status_enum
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
  CREATE TYPE source_type_enum AS ENUM ('apeda', 'usda_nop', 'certification_body', 'manual');
EXCEPTION WHEN duplicate_object THEN null; END $$;

-- 3. Reference Tables with ALL seed data from source 001

-- a. commodity_categories (10 parent + 5 sub-categories)
-- Frontend maps: Grains & Cereals → grains_cereals, Pulses → pulses, etc.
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

-- b. quantity_units (6 units: MT, KG, QUINTAL, LITRE, PIECES, BAGS)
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

-- c. certification_programs (5 programs: NPOP, NOP, EU, PGS, FSSAI)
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

-- d. operator_categories (7 categories — needed for directory_listings)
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

-- 4. Marketplace Tables (COMPLETE definitions from source 001)

-- a. buyer_requirements (THE RFQ TABLE — target of rfq-post.html submission)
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
  required_harvest_year INT,  -- validated via trigger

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

-- b. supplier_responses (supplier responses to RFQs)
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

-- 5. Supporting Tables (if FK referenced by above)

-- directory_listings (minimal: columns actually referenced by buyer_requirements/supplier_responses policies)
CREATE TABLE IF NOT EXISTS directory_listings (
  id UUID DEFAULT gen_random_uuid() PRIMARY KEY,
  email TEXT UNIQUE,
  publication_status publication_status_enum DEFAULT 'draft',
  approval_status approval_status_enum DEFAULT 'pending',
  verification_status verification_status_enum DEFAULT 'Unclaimed'
);

-- operator_sources (referenced by directory_listings FK)
CREATE TABLE IF NOT EXISTS operator_sources (
  id UUID DEFAULT gen_random_uuid() PRIMARY KEY,
  source_name TEXT NOT NULL,
  source_type source_type_enum,
  source_url TEXT,
  contact_person TEXT,
  notes TEXT,
  is_active BOOLEAN DEFAULT true,
  created_at TIMESTAMPTZ DEFAULT now,
  updated_at TIMESTAMPTZ DEFAULT now()
);

-- products (referenced by supplier_responses.product_id FK)
CREATE TABLE IF NOT EXISTS products (
  id UUID DEFAULT gen_random_uuid() PRIMARY KEY,
  operator_id UUID REFERENCES directory_listings(id) ON DELETE CASCADE,
  commodity_category_id UUID REFERENCES commodity_categories(id) NOT NULL,
  quantity_unit_id UUID REFERENCES quantity_units(id) NOT NULL,

  product_name TEXT NOT NULL,
  variety TEXT,

  certification_program_id UUID REFERENCES certification_programs(id),
  certification_body TEXT,
  certification_status TEXT,
  certificate_number TEXT,

  available_quantity NUMERIC,
  min_order_qty NUMERIC,
  price NUMERIC(12,2),
  price_on_request BOOLEAN DEFAULT false,

  state TEXT,
  country TEXT DEFAULT 'India',
  harvest_year INT,  -- validated via trigger
  harvest_month INT CHECK (harvest_month BETWEEN 1 AND 12),
  expected_harvest_date DATE,
  production_location TEXT,

  storage_available BOOLEAN DEFAULT false,
  storage_details TEXT,
  packaging_details TEXT,
  processing_details TEXT,

  available_documents JSONB DEFAULT '[]' CHECK (jsonb_typeof(available_documents) = 'array'),

  listing_date DATE DEFAULT CURRENT_DATE,
  availability_status TEXT DEFAULT 'available' CHECK (availability_status IN ('available', 'limited', 'sold_out', 'coming_soon')),
  is_premium_only BOOLEAN DEFAULT false,

  created_at TIMESTAMPTZ DEFAULT now(),
  updated_at TIMESTAMPTZ DEFAULT now()
);

-- =============================================================================
-- STAGE 2: 002_fixes.sql — MINIMAL CORRECTIONS
-- =============================================================================

-- a. COMMENT on buyer_requirements.required_harvest_year (from 002_fixes.sql)
COMMENT ON COLUMN public.buyer_requirements.required_harvest_year IS 'Validated via trigger public.validate_harvest_year() (2000 to current_year+5)';

-- b. COMMENT on products.harvest_year (from 002_fixes.sql — only if products table created)
COMMENT ON COLUMN public.products.harvest_year IS 'Validated via trigger public.validate_harvest_year() (2000 to current_year+5)';

-- =============================================================================
-- STAGE 3: 003_security_hardening.sql — Security for RFQ Tables Only
-- =============================================================================

-- 1. ALTER TABLE ... ENABLE ROW LEVEL SECURITY on RFQ tables and reference tables
ALTER TABLE buyer_requirements ENABLE ROW LEVEL SECURITY;
ALTER TABLE supplier_responses ENABLE ROW LEVEL SECURITY;
ALTER TABLE commodity_categories ENABLE ROW LEVEL SECURITY;
ALTER TABLE quantity_units ENABLE ROW LEVEL SECURITY;
ALTER TABLE certification_programs ENABLE ROW LEVEL SECURITY;
ALTER TABLE operator_categories ENABLE ROW LEVEL SECURITY;
ALTER TABLE directory_listings ENABLE ROW LEVEL SECURITY;
ALTER TABLE products ENABLE ROW LEVEL SECURITY;
ALTER TABLE operator_sources ENABLE ROW LEVEL SECURITY;

-- 2. REVOKE ALL FROM PUBLIC on these 9 tables
REVOKE ALL ON public.buyer_requirements FROM PUBLIC;
REVOKE ALL ON public.supplier_responses FROM PUBLIC;
REVOKE ALL ON public.commodity_categories FROM PUBLIC;
REVOKE ALL ON public.quantity_units FROM PUBLIC;
REVOKE ALL ON public.certification_programs FROM PUBLIC;
REVOKE ALL ON public.operator_categories FROM PUBLIC;
REVOKE ALL ON public.directory_listings FROM PUBLIC;
REVOKE ALL ON public.products FROM PUBLIC;
REVOKE ALL ON public.operator_sources FROM PUBLIC;

-- 3. GRANT SELECT TO authenticated on these 9 tables (RLS policies will filter rows)
GRANT SELECT ON public.buyer_requirements TO authenticated;
GRANT SELECT ON public.supplier_responses TO authenticated;
GRANT SELECT ON public.commodity_categories TO authenticated;
GRANT SELECT ON public.quantity_units TO authenticated;
GRANT SELECT ON public.certification_programs TO authenticated;
GRANT SELECT ON public.operator_categories TO authenticated;
GRANT SELECT ON public.directory_listings TO authenticated;
GRANT SELECT ON public.products TO authenticated;
GRANT SELECT ON public.operator_sources TO authenticated;

-- 4. GRANT SELECT TO anon, authenticated on reference tables (4 tables)
GRANT SELECT ON public.commodity_categories TO anon, authenticated;
GRANT SELECT ON public.quantity_units TO anon, authenticated;
GRANT SELECT ON public.certification_programs TO anon, authenticated;
GRANT SELECT ON public.operator_categories TO anon, authenticated;

-- 5. Security definer functions (COMPLETE from source 003)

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

-- 5. Triggers (COMPLETE from source — correct harvest-year validation)

-- a. validate_harvest_year trigger on buyer_requirements.required_harvest_year
-- Corriged: references NEW.required_harvest_year (the actual column name)
CREATE OR REPLACE FUNCTION public.validate_harvest_year_buyer()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
BEGIN
  IF NEW.required_harvest_year IS NOT NULL AND (NEW.required_harvest_year < 2000 OR NEW.required_harvest_year > EXTRACT(YEAR FROM CURRENT_DATE)::int + 5) THEN
    RAISE EXCEPTION 'Invalid harvest year: %', NEW.required_harvest_year;
  END IF;
  RETURN NEW;
END;
$$;

CREATE TRIGGER trg_validate_req_harvest
BEFORE INSERT OR UPDATE ON public.buyer_requirements
FOR EACH ROW EXECUTE FUNCTION public.validate_harvest_year_buyer();

-- b. validate_harvest_year trigger on products.harvest_year
CREATE OR REPLACE FUNCTION public.validate_harvest_year_products()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
BEGIN
  IF NEW.harvest_year IS NOT NULL AND (NEW.harvest_year < 2000 OR NEW.harvest_year > EXTRACT(YEAR FROM CURRENT_DATE)::int + 5) THEN
    RAISE EXCEPTION 'Invalid harvest year: %', NEW.harvest_year;
  END IF;
  RETURN NEW;
END;
$$;

CREATE TRIGGER trg_validate_product_harvest
BEFORE INSERT OR UPDATE ON public.products
FOR EACH ROW EXECUTE FUNCTION public.validate_harvest_year_products();

-- 6. RLS Policies (COMPLETE from source — use DROP POLICY IF EXISTS for idempotency)

-- a. buyer_requirements policies

-- Premium read: view open requirements with expiry check and contact privacy
DROP POLICY IF EXISTS "Premium read buyer_requirements" ON public.buyer_requirements;
CREATE POLICY "Premium read buyer_requirements" ON public.buyer_requirements
  FOR SELECT TO authenticated
  USING (
    status = 'open'
    AND (is_premium_only = false OR public.can_view_premium(auth.uid()))
    AND (expiry_date IS NULL OR expiry_date >= CURRENT_DATE)
  );

-- Buyer: manage only their own requirements (critical for RFQ security — INSERT/UPDATE covered by WITH CHECK)
DROP POLICY IF EXISTS "Buyer manage own requirements" ON public.buyer_requirements;
CREATE POLICY "Buyer manage own requirements" ON public.buyer_requirements
  FOR ALL TO authenticated
  USING (buyer_id = auth.uid())
  WITH CHECK (buyer_id = auth.uid());

-- Admin: full access
DROP POLICY IF EXISTS "Admin full buyer_requirements" ON public.buyer_requirements;
CREATE POLICY "Admin full buyer_requirements" ON public.buyer_requirements
  FOR ALL TO authenticated
  USING (public.is_admin(auth.uid()))
  WITH CHECK (public.is_admin(auth.uid()));

-- b. supplier_responses policies

-- Supplier: manage their own responses (verified via directory listing email)
DROP POLICY IF EXISTS "Supplier manage own responses" ON public.supplier_responses;
CREATE POLICY "Supplier manage own responses" ON public.supplier_responses
  FOR ALL TO authenticated
  USING (operator_id IN (
    SELECT id FROM public.directory_listings WHERE email = auth.jwt()->>'email'
  ))
  WITH CHECK (operator_id IN (
    SELECT id FROM public.directory_listings WHERE email = auth.jwt()->>'email'
  ));

-- Buyer: read responses to their own RFQs
DROP POLICY IF EXISTS "Buyer read responses to own RFQs" ON public.supplier_responses;
CREATE POLICY "Buyer read responses to own RFQs" ON public.supplier_responses
  FOR SELECT TO authenticated
  USING (requirement_id IN (
    SELECT id FROM public.buyer_requirements WHERE buyer_id = auth.uid()
  ));

-- Admin: full access
DROP POLICY IF EXISTS "Admin full supplier_responses" ON public.supplier_responses;
CREATE POLICY "Admin full supplier_responses" ON public.supplier_responses
  FOR ALL TO authenticated
  USING (public.is_admin(auth.uid()))
  WITH CHECK (public.is_admin(auth.uid()));

-- b. Reference table policies (public read for anon+authenticated)

DROP POLICY IF EXISTS "Public read commodity_categories" ON public.commodity_categories;
CREATE POLICY "Public read commodity_categories" ON public.commodity_categories
  FOR SELECT TO anon, authenticated USING (is_active = true);

DROP POLICY IF EXISTS "Public read quantity_units" ON public.quantity_units;
CREATE POLICY "Public read quantity_units" ON public.quantity_units
  FOR SELECT TO anon, authenticated USING (is_active = true);

DROP POLICY IF EXISTS "Public read certification_programs" ON public.certification_programs;
CREATE POLICY "Public read certification_programs" ON public.certification_programs
  FOR SELECT TO anon, authenticated USING (is_active = true);

DROP POLICY IF EXISTS "Public read operator_categories" ON public.operator_categories;
CREATE POLICY "Public read operator_categories" ON public.operator_categories
  FOR SELECT TO anon, authenticated USING (is_active = true);

-- c. directory_listings policies (minimal for RFQ flow)

-- Owner access via approved profile claims — need profile_claims table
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

-- Admin full access
DROP POLICY IF EXISTS "Admin full directory_listings" ON public.directory_listings;
CREATE POLICY "Admin full directory_listings" ON public.directory_listings
  FOR ALL TO authenticated
  USING (public.is_admin(auth.uid()))
  WITH CHECK (public.is_admin(auth.uid()));

-- d. products policies

-- Public: non-premium products from approved listings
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

-- Premium users: all products from approved listings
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

-- Operators: manage their own products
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

-- Admin: full access
DROP POLICY IF EXISTS "Admin full products" ON public.products;
CREATE POLICY "Admin full products" ON public.products
  FOR ALL TO authenticated
  USING (public.is_admin(auth.uid()))
  WITH CHECK (public.is_admin(auth.uid()));

-- =============================================================================
-- IMPORTANT: Additional required tables for RFQ submission

-- a. profile_claims (referenced by directory_listings RLS policies)
CREATE TABLE IF NOT EXISTS profile_claims (
  id UUID DEFAULT gen_random_uuid() PRIMARY KEY,
  listing_id UUID REFERENCES directory_listings(id) ON DELETE CASCADE,
  user_id UUID REFERENCES auth.users(id) ON DELETE CASCADE,
  status claim_status_enum DEFAULT 'pending',
  claimed_at TIMESTAMPTZ DEFAULT now(),
  UNIQUE (listing_id, user_id)
);

-- b. admin_users (referenced by is_admin() function)
CREATE TABLE IF NOT EXISTS admin_users (
  id UUID REFERENCES auth.users(id) ON DELETE CASCADE PRIMARY KEY,
  email TEXT UNIQUE NOT NULL,
  full_name TEXT,
  role TEXT DEFAULT 'admin' CHECK (role IN ('admin', 'super_admin')),
  is_active BOOLEAN DEFAULT true,
  created_at TIMESTAMPTZ DEFAULT now(),
  updated_at TIMESTAMPTZ DEFAULT now()
);

-- c. user_memberships and membership_tiers (referenced by has_entitlement)
-- Included minimally since has_entitlement/can_view_contact are used in RLS policies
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

-- =============================================================================
-- TRIGGERS (COMPLETE from source — correct harvest-year validation)

-- a. validate_harvest_year trigger on buyer_requirements.required_harvest_year
-- Corriged: references NEW.required_harvest_year (the actual column name)
CREATE OR REPLACE FUNCTION public.validate_harvest_year_buyer()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
BEGIN
  IF NEW.required_harvest_year IS NOT NULL AND (NEW.required_harvest_year < 2000 OR NEW.required_harvest_year > EXTRACT(YEAR FROM CURRENT_DATE)::int + 5) THEN
    RAISE EXCEPTION 'Invalid harvest year: %', NEW.required_harvest_year;
  END IF;
  RETURN NEW;
END;
$$;

CREATE TRIGGER trg_validate_req_harvest
BEFORE INSERT OR UPDATE ON public.buyer_requirements
FOR EACH ROW EXECUTE FUNCTION public.validate_harvest_year_buyer();

-- b. validate_harvest_year trigger on products.harvest_year
CREATE OR REPLACE FUNCTION public.validate_harvest_year_products()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
BEGIN
  IF NEW.harvest_year IS NOT NULL AND (NEW.harvest_year < 2000 OR NEW.harvest_year > EXTRACT(YEAR FROM CURRENT_DATE)::int + 5) THEN
    RAISE EXCEPTION 'Invalid harvest year: %', NEW.harvest_year;
  END IF;
  RETURN NEW;
END;
$$;

CREATE TRIGGER trg_validate_product_harvest
BEFORE INSERT OR UPDATE ON public.products
FOR EACH ROW EXECUTE FUNCTION public.validate_harvest_year_products();

-- =============================================================================
-- VERIFICATION QUERIES (run after execution in Supabase SQL Editor)

-- 1. Verify required tables exist
SELECT table_name
FROM information_schema.tables
WHERE table_schema = 'public'
  AND table_name IN ('buyer_requirements', 'supplier_responses', 'commodity_categories', 'quantity_units', 'certification_programs', 'operator_categories', 'directory_listings', 'products', 'operator_sources', 'profile_claims', 'admin_users', 'membership_tiers', 'user_memberships');

-- 2. Verify RLS is enabled on buyer_requirements
SELECT tablename, rowsecurity
FROM pg_tables
WHERE schemaname = 'public' AND tablename = 'buyer_requirements';

-- 3. Verify RLS policies count
SELECT policyname, tablename, cmd
FROM pg_policies
WHERE schemaname = 'public'
  AND tablename IN ('buyer_requirements', 'supplier_responses', 'commodity_categories', 'quantity_units');

-- 4. Verify key functions exist
SELECT proname
FROM pg_proc
WHERE proname IN ('has_entitlement', 'can_view_premium', 'can_view_contact', 'is_admin', 'is_super_admin', 'validate_harvest_year_buyer', 'validate_harvest_year_products');

-- 5. Verify policies exist
SELECT policyname, tablename
FROM pg_policies
WHERE schemaname = 'public'
  AND tablename IN ('buyer_requirements', 'supplier_responses');

-- 6. Reload the API Schema Cache
NOTIFY pgrst, 'reload schema';

-- =============================================================================
-- PRE-EXECUTION CHECKLIST

-- □ Every CREATE TABLE has complete column definitions from source
-- □ Every FK references a table created earlier in the same file
-- □ Every policy USING/WITH CHECK clause references existing columns
-- □ Every function body is complete from source (not truncated)
-- □ ALTER TABLE ENABLE RLS appears BEFORE CREATE POLICY for each table
-- □ DROP POLICY IF EXISTS used for all policies
-- □ ALTER TYPE ADD VALUE IF NOT EXISTS for enum additions
-- □ Seed data INSERT statements match source exactly
-- □ Execution order: extensions → enums → reference tables → marketplace tables → fixes → RLS enable → revoke → grant → functions → policies → triggers
-- □ No objects from Stage 4 (004_listing_claim_rules.sql) included
-- □ No notification tables, certification_reminders, farmer_advisories, audit_log, profile_claims (without creation), verification_records, user_memberships (without membership tables), membership_tiers (without creation), email_templates, admin_users (without creation), excel_import_batches
-- □ Corrected harvest-year trigger: buyer_requirements uses required_harvest_year, products uses harvest_year
-- □ Dependency order: 001 → 002 → 003 preserved
-- □ No production database changes executed

-- =============================================================================
-- RFQ SUBMISSION TEST LOGIC (Conceptual — do not execute)

-- Buyer posts RFQ via rfq-post.html:
-- 1. Form validates: title, category (commodity_categories FK), quantity (quantity_units FK),
--    certifications (certification_programs FK), delivery destination, target price, message
-- 2. INSERT INTO public.buyer_requirements with: buyer_id from session,
--    commodity_category_id FK, quantity_unit_id FK, certification_program_id FK
-- 3. Success shows RFQ reference number, verified suppliers contacted

-- Supplier responds to RFQ:
-- 1. Supplier sees RFQ via directory listings / products views
-- 2. Supplier submits response via supplier_responses insert
-- 3. Buyer sees supplier responses in their requirements dashboard

-- =============================================================================
-- NO PRODUCTION DATABASE CHANGES WERE MADE
-- =============================================================================