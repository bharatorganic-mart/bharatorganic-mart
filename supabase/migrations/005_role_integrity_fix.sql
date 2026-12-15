-- =============================================================================
-- PHASE 3.5 — ROLE INTEGRITY FIX (FINAL CORRECTED DESIGN)
-- Bharat Organic Mart — Critical Security Fix
-- REVIEW ONLY — DO NOT EXECUTE WITHOUT APPROVAL
-- Depends on: 001_initial_schema.sql, 003_security_hardening.sql
-- =============================================================================

-- =============================================================================
-- 1. COLUMN-LEVEL PRIVILEGE RESTRICTION (PRIMARY DEFENSE)
-- =============================================================================

-- Revoke UPDATE on privileged columns from authenticated role
REVOKE UPDATE (role, is_verified) ON public.user_profiles FROM authenticated;

-- Grant UPDATE only on user-editable columns
GRANT UPDATE (
  full_name,
  phone,
  company_name,
  membership_tier_id,
  email_consent,
  marketing_consent,
  timezone
) ON public.user_profiles TO authenticated;

-- =============================================================================
-- 2. BEFORE UPDATE TRIGGER — DEFENSE IN DEPTH
-- =============================================================================

CREATE OR REPLACE FUNCTION public.enforce_profile_integrity()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
BEGIN
  -- Admin bypass
  IF public.is_admin(auth.uid()) THEN
    RETURN NEW;
  END IF;

  -- Prevent role changes (IS DISTINCT FROM handles NULL)
  IF NEW.role IS DISTINCT FROM OLD.role THEN
    RAISE EXCEPTION 'Self-promotion not allowed: role changes require admin approval';
  END IF;

  -- Prevent self-verification
  IF NEW.is_verified IS DISTINCT FROM OLD.is_verified THEN
    RAISE EXCEPTION 'Self-verification not allowed: verification requires admin approval';
  END IF;

  RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_enforce_profile_integrity ON public.user_profiles;
CREATE TRIGGER trg_enforce_profile_integrity
  BEFORE UPDATE ON public.user_profiles
  FOR EACH ROW EXECUTE FUNCTION public.enforce_profile_integrity();

-- =============================================================================
-- 3. ADMIN RPC — AUTHORIZED PROFILE MANAGEMENT
-- =============================================================================

CREATE OR REPLACE FUNCTION public.admin_update_user_profile(
  p_user_id UUID,
  p_role TEXT DEFAULT NULL,
  p_is_verified BOOLEAN DEFAULT NULL,
  p_full_name TEXT DEFAULT NULL,
  p_company_name TEXT DEFAULT NULL,
  p_phone TEXT DEFAULT NULL,
  p_membership_tier_id UUID DEFAULT NULL,
  p_email_consent BOOLEAN DEFAULT NULL,
  p_marketing_consent BOOLEAN DEFAULT NULL,
  p_timezone TEXT DEFAULT NULL
)
RETURNS user_profiles
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
  v_updates TEXT[] := '{}';
  v_values TEXT[] := '{}';
  v_target user_profiles;
BEGIN
  -- 1. Verify caller is admin
  IF NOT public.is_admin(auth.uid()) THEN
    RAISE EXCEPTION 'Admin authorization required';
  END IF;

  -- 2. Verify target user exists
  IF NOT EXISTS (SELECT 1 FROM public.user_profiles WHERE id = p_user_id) THEN
    RAISE EXCEPTION 'User not found';
  END IF;

  -- 3. Build dynamic update for provided fields
  IF p_role IS NOT NULL THEN
    IF p_role NOT IN ('operator', 'buyer', 'admin', 'super_admin', 'farmer', 'farmer_group', 'fpo', 'ics_group', 'supplier', 'processor', 'processor_manufacturer', 'trader', 'exporter', 'importer') THEN
      RAISE EXCEPTION 'Invalid role: %', p_role;
    END IF;
    v_updates := v_updates || 'role';
    v_values := v_values || quote_literal(p_role);
  END IF;

  IF p_is_verified IS NOT NULL THEN
    v_updates := v_updates || 'is_verified';
    v_values := v_values || p_is_verified::text;
  END IF;

  IF p_full_name IS NOT NULL THEN
    v_updates := v_updates || 'full_name';
    v_values := v_values || quote_literal(p_full_name);
  END IF;

  IF p_company_name IS NOT NULL THEN
    v_updates := v_updates || 'company_name';
    v_values := v_values || quote_literal(p_company_name);
  END IF;

  IF p_phone IS NOT NULL THEN
    v_updates := v_updates || 'phone';
    v_values := v_values || quote_literal(p_phone);
  END IF;

  IF p_membership_tier_id IS NOT NULL THEN
    v_updates := v_updates || 'membership_tier_id';
    v_values := v_values || p_membership_tier_id::text;
  END IF;

  IF p_email_consent IS NOT NULL THEN
    v_updates := v_updates || 'email_consent';
    v_values := v_values || p_email_consent::text;
  END IF;

  IF p_marketing_consent IS NOT NULL THEN
    v_updates := v_updates || 'marketing_consent';
    v_values := v_values || p_marketing_consent::text;
  END IF;

  IF p_timezone IS NOT NULL THEN
    v_updates := v_updates || 'timezone';
    v_values := v_values || quote_literal(p_timezone);
  END IF;

  -- Execute update
  IF array_length(v_updates, 1) > 0 THEN
    EXECUTE format(
      'UPDATE public.user_profiles SET (%s) = (%s) WHERE id = $1 RETURNING *',
      array_to_string(v_updates, ', '),
      array_to_string(v_values, ', ')
    ) USING p_user_id INTO STRICT v_target;
  END IF;

  RETURN v_target;
END;
$$;

-- Restrict EXECUTE to authenticated; authorization enforced inside function
GRANT EXECUTE ON FUNCTION public.admin_update_user_profile(
  UUID, TEXT, BOOLEAN, TEXT, TEXT, TEXT, UUID, BOOLEAN, BOOLEAN, TEXT
) TO authenticated;

-- =============================================================================
-- 4. SIGNUP TRIGGER FIX
-- =============================================================================

CREATE OR REPLACE FUNCTION public.handle_new_user()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
  v_allowed_role TEXT;
BEGIN
  v_allowed_role := COALESCE(NEW.raw_user_meta_data->>'role', 'operator');

  -- Reject admin/super_admin from signup
  IF v_allowed_role IN ('admin', 'super_admin') THEN
    v_allowed_role := 'operator';
  END IF;

  -- Validate against CHECK constraint (current: operator, buyer, admin, super_admin)
  -- Only operator and buyer are signup-allowed
  IF v_allowed_role NOT IN ('operator', 'buyer') THEN
    v_allowed_role := 'operator';
  END IF;

  INSERT INTO public.user_profiles (id, full_name, role)
  VALUES (
    NEW.id,
    COALESCE(NEW.raw_user_meta_data->>'full_name', ''),
    v_allowed_role
  );
  RETURN NEW;
END;
$$;
