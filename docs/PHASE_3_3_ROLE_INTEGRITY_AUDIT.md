# Bharat Organic Mart — Phase 3.3 Authoritative User Role Security Audit

**Date:** 2026-12-15  
**Scope:** Read-only investigation of user_profiles.role integrity and authorization chain  
**Method:** Static source code analysis — no database execution, no production access

---

## Executive Summary

**CRITICAL FINDING:** **Authenticated users CAN update their own `user_profiles.role` to any value including `'admin'` or `'super_admin'` via the current RLS UPDATE policy.** The policy `"User update own profile"` allows any authenticated user to update ANY column in their own `user_profiles` record, including privileged fields (`role`, `is_verified`, etc.). This creates a **complete authorization bypass** because `requireAuth()` now trusts `user_profiles.role` as the authoritative source.

---

## Task 1 — user_profiles Schema Inspection

### Table Definition (`001_initial_schema.sql:240-257`, `auth_tables_setup.sql:7-16`)

```sql
CREATE TABLE user_profiles (
  id UUID REFERENCES auth.users(id) ON DELETE CASCADE PRIMARY KEY,
  full_name TEXT,
  role TEXT DEFAULT 'operator' CHECK (role IN ('operator', 'buyer', 'admin', 'super_admin')),
  phone TEXT,
  company_name TEXT,
  membership_tier_id UUID REFERENCES membership_tiers(id),
  email_consent BOOLEAN DEFAULT false,
  marketing_consent BOOLEAN DEFAULT false,
  timezone TEXT DEFAULT 'Asia/Kolkata',
  is_verified BOOLEAN DEFAULT false,
  created_at TIMESTAMPTZ DEFAULT now(),
  updated_at TIMESTAMPTZ DEFAULT now()
);
```

**Key Findings:**
- `role` column: `TEXT` with CHECK constraint limiting to `('operator', 'buyer', 'admin', 'super_admin')`
- **`admin` and `super_admin` are ALLOWED values** in the CHECK constraint
- `is_verified` BOOLEAN DEFAULT false — user-editable
- No `account_type` column in full schema (only in `auth_tables_setup.sql` simplified version)
- No `is_admin`, `is_super_admin`, `is_active` columns in `user_profiles` (these exist in `admin_users` table)

### Profile Creation — `auth_tables_setup.sql:77-97`

```sql
CREATE OR REPLACE FUNCTION public.handle_new_user()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
BEGIN
  INSERT INTO public.user_profiles (id, full_name, role)
  VALUES (
    NEW.id,
    COALESCE(NEW.raw_user_meta_data->>'full_name', ''),
    COALESCE(NEW.raw_user_meta_data->>'role', 'operator')
  );
  RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS on_auth_user_created ON auth.users;
CREATE TRIGGER on_auth_user_created
  AFTER INSERT ON auth.users
  FOR EACH ROW EXECUTE FUNCTION public.handle_new_user();
```

**Findings:**
- ✅ **SECURITY DEFINER** function — runs with elevated privileges
- ✅ Role taken from `raw_user_meta_data->>'role'` (set during signup via `authSignUp()`)
- ✅ Default role `'operator'` if not provided
- ⚠️ **No validation** that the role from metadata is one the user is allowed to choose (signup form restricts, but direct API call could bypass)

### Triggers on user_profiles (`001_initial_schema.sql:1236, 1298`)

1. **`trg_update_user_profiles`** — `BEFORE UPDATE` → `update_updated_at_column()` (updates `updated_at` only)
2. **`trg_audit_user_profiles`** — `AFTER INSERT OR UPDATE OR DELETE` → `audit_trigger_function()` (audit logging with redaction)

---

## Task 2 — UPDATE Permissions Analysis

### RLS Policies on user_profiles (`001_initial_schema.sql:1041-1048`, `auth_tables_setup.sql:51-61`)

| Policy | Operation | USING | WITH CHECK |
|--------|-----------|-------|------------|
| "User read own profile" | SELECT | `id = auth.uid()` | — |
| **"User update own profile"** | **UPDATE** | `id = auth.uid()` | `id = auth.uid()` |
| "Admin read all profiles" | SELECT | `public.is_admin(auth.uid())` | — |
| "User insert own profile" | INSERT | — | `id = auth.uid()` |

### **CRITICAL VULNERABILITY: "User update own profile" Policy**

```sql
CREATE POLICY "User update own profile" ON user_profiles
  FOR UPDATE TO authenticated
  USING (id = auth.uid())
  WITH CHECK (id = auth.uid());
```

**Analysis:**
- **USING**: `id = auth.uid()` — allows UPDATE on own row
- **WITH CHECK**: `id = auth.uid()` — verifies updated row still belongs to user
- **NO COLUMN RESTRICTIONS** — users can update **ANY column** including `role`, `is_verified`, etc.
- **CHECK constraint only validates value** — `'admin'` and `'super_admin'` are valid per CHECK constraint

### Test: Can a buyer execute `UPDATE user_profiles SET role = 'admin' WHERE id = auth.uid()`?

**Answer: YES, the policy ALLOWS this.**

The RLS policy only restricts **row ownership** (`id = auth.uid()`), not **column permissions**. Any authenticated user can update their own `role` to any value allowed by the CHECK constraint (`'admin'`, `'super_admin'`, `'buyer'`, `'operator'`).

### Other Privileged Fields Users Can Modify

| Field | Type | Default | User Can Update? |
|-------|------|---------|------------------|
| `role` | TEXT | `'operator'` | **YES** — to `'admin'`/`'super_admin'` |
| `is_verified` | BOOLEAN | `false` | **YES** |
| `full_name` | TEXT | — | YES |
| `company_name` | TEXT | — | YES |
| `phone` | TEXT | — | YES |
| `membership_tier_id` | UUID | — | YES |
| `email_consent` | BOOLEAN | `false` | YES |
| `marketing_consent` | BOOLEAN | `false` | YES |
| `timezone` | TEXT | `'Asia/Kolkata'` | YES |

**Fields NOT in user_profiles (safe):**
- `is_admin`, `is_super_admin`, `is_active` — only exist in `admin_users` table

---

## Task 3 — Role Creation & Validation

### Signup Flow (`js/auth.js:173-190`)

```javascript
async function authSignUp({ fullName, email, password, accountType }) {
  const role = ACCOUNT_TYPE_ROLE[accountType] || 'operator';

  const { data, error } = await sb.auth.signUp({
    email, password,
    options: { data: { full_name: fullName, account_type: accountType, role } }
  });
```

**Account Type → Role Mapping (`ACCOUNT_TYPE_ROLE`):**
```javascript
const ACCOUNT_TYPE_ROLE = {
  farmer: 'farmer',
  supplier: 'supplier',
  processor: 'processor',
  trader: 'trader',
  exporter: 'exporter',
  importer: 'importer',
  buyer: 'buyer',
  farmer_group: 'farmer_group',
  fpo: 'fpo',
  ics_group: 'ics_group',
  processor_manufacturer: 'processor_manufacturer',
  other: 'operator'
};
```

**Critical Gap:** 
- **No `'admin'` or `'super_admin'` in `ACCOUNT_TYPE_ROLE`** — signup form cannot create admin accounts
- ✅ Signup form (`login.html:152-161`) only offers: `farmer`, `fpo`, `ics_group`, `processor`, `supplier`, `buyer`, `importer`
- ⚠️ **Direct API bypass possible** — `supabase.auth.signUp({ options: { data: { role: 'admin' } } })` would work

### Profile Creation Trigger (`auth_tables_setup.sql:84-88`)

```sql
INSERT INTO public.user_profiles (id, full_name, role)
VALUES (
  NEW.id,
  COALESCE(NEW.raw_user_meta_data->>'full_name', ''),
  COALESCE(NEW.raw_user_meta_data->>'role', 'operator')
);
```

- Uses `raw_user_meta_data->>'role'` directly — **no server-side validation** against allowed signup roles
- If API bypassed, role `'admin'` would be persisted

### Profile Updates in Client Code

**No client-side `updateProfile()` function found in `js/auth.js`** — but users can call Supabase directly:
```javascript
supabase.from('user_profiles').update({ role: 'admin' }).eq('id', user.id)
```
This would succeed due to RLS policy.

---

## Task 4 — Complete Authorization Chain Trace

```
┌─────────────────────────────────────────────────────────────────────────────┐
│                    COMPLETE AUTHORIZATION CHAIN                             │
├─────────────────────────────────────────────────────────────────────────────┤
│                                                                             │
│  1. AUTHENTICATION SESSION                                                  │
│     └─ Supabase Auth JWT (access_token)                                     │
│         ├─ user.id (UUID, immutable)                                        │
│         ├─ user.email (mutable via API)                                     │
│         └─ user.user_metadata.role (MUTABLE via updateUser())              │
│                                                                             │
│  2. PROFILE FETCH (requireAuth → getProfile)                                │
│     └─ sb.from('user_profiles').select('*').eq('id', user.id)              │
│         └─ RLS: "User read own profile" → id = auth.uid()                  │
│                                                                             │
│  3. PROFILE.ROLE (AUTHORITATIVE SOURCE)                                     │
│     └─ user_profiles.role column                                            │
│         ├─ CHECK constraint: IN ('operator','buyer','admin','super_admin') │
│         ├─ Default: 'operator'                                              │
│         ├─ Set via:                                                         │
│         │   • handle_new_user() trigger (from raw_user_meta_data->>'role') │
│         │   • Direct UPDATE via RLS "User update own profile"              │
│         │   • Admin intervention                                            │
│         └─ NO column-level RLS protection                                   │
│                                                                             │
│  4. requireAuth() DECISION                                                  │
│     └─ const role = profile.role  ← AUTHORITATIVE                          │
│         ├─ NO fallback to user_metadata.role (FIXED in P0-2)               │
│         └─ if (roles && !roles.includes(role)) → ACCESS DENIED             │
│                                                                             │
│  5. DASHBOARD ACCESS                                                        │
│     └─ DASHBOARD_BY_ROLE[role] → redirects                                 │
│         ├─ buyer → buyer-dashboard.html                                     │
│         ├─ supplier → supplier-dashboard.html                               │
│         ├─ admin/super_admin → admin/index.html                             │
│         └─ operator/farmer/... → farmer/supplier dashboards                │
│                                                                             │
│  6. SERVER-SIDE RLS (TRUE ENFORCEMENT)                                      │
│     └─ All table operations filtered by:                                    │
│         ├─ auth.uid() for ownership                                         │
│         ├─ public.is_admin(auth.uid()) for admin                            │
│         ├─ public.can_view_premium(auth.uid()) for premium                 │
│         └─ JWT email for directory_listings/products (VULNERABLE)          │
│                                                                             │
└─────────────────────────────────────────────────────────────────────────────┘
```

### User-Controlled Data Influence Points

| Point | Data | Control | Risk |
|-------|------|---------|------|
| **1. Signup** | `raw_user_meta_data->>'role'` | User chooses account type → mapped to role | Medium — form restricts, API bypass possible |
| **2. Session** | `user_metadata.role` | User can call `updateUser({data:{role}})` | **High** — but **no longer used for auth** (P0-2 fixed) |
| **3. Profile Update** | `user_profiles.role` | **Direct UPDATE allowed by RLS** | **CRITICAL** — can self-escalate to admin |
| **4. JWT Email** | `auth.jwt()->>'email'` | User can change via `updateUser({email})` | **High** — used in ownership checks |

---

## Task 5 — P0 Changes Review

### `isAdmin()` (`js/auth.js:263-279`) — ✅ VERIFIED

```javascript
async function isAdmin() {
  const user = await getCurrentUser();
  if (!user) return false;

  const { data, error } = await sb
    .from('admin_users')
    .select('role, is_active')
    .eq('id', user.id)
    .maybeSingle();

  if (error && error.code !== 'PGRST116') throw error;

  if (!data) return false;
  if (!data.is_active) return false;
  return data.role === 'admin' || data.role === 'super_admin';
}
```

- ✅ Single `.select('role, is_active')`
- ✅ Checks `is_active` from schema
- ✅ Explicit role validation
- ✅ Throws on non-PGRST116 errors

### `requireAuth()` (`js/auth.js:302-346`) — ✅ VERIFIED

```javascript
async function requireAuth({ roles = null, loginPage = 'login.html' } = {}) {
  const session = await getSession();
  if (!session) { /* redirect to login */ return null; }

  let profile;
  try {
    profile = await getProfile();
  } catch (error) {
    // Network error → show retry, NO redirect
    document.body.innerHTML = `...retry UI...`;
    return null;
  }
  if (!profile) { /* redirect with error=profile_not_found */ return null; }
  const role = profile.role; // Authoritative only
  if (roles && !roles.includes(role)) { /* access denied */ return null; }
  return { user: session.user, profile, role };
}
```

- ✅ No `user_metadata.role` fallback
- ✅ Network error → retry UI, **NO redirect**
- ✅ Missing profile → redirect with error
- ✅ Role from `profile.role` only

---

## Task 6 — Required Local Integration Tests

| Test Scenario | Classification | SQL to Verify |
|---------------|----------------|---------------|
| Buyer cannot change role to admin | **LOCAL DATABASE** | `UPDATE user_profiles SET role='admin' WHERE id=auth.uid()` should fail |
| Supplier cannot change role to super_admin | **LOCAL DATABASE** | Same as above |
| User cannot change own is_active | N/A | Field not in user_profiles |
| Admin role changes require authorization | **LOCAL DATABASE** | Admin UPDATE via admin_users table only |
| Normal profile updates work | **LOCAL DATABASE** | `UPDATE user_profiles SET full_name='X' WHERE id=auth.uid()` should succeed |

### Existing Test Classification

| Test Suite | Classification | Notes |
|------------|----------------|-------|
| `tests/unit/auth.test.js` | **MOCKED** | All Supabase responses mocked |
| `tests/unit/rls.test.js` | **MOCKED** | Simulated RLS errors |
| `tests/e2e/auth.spec.js` | **STATIC** | Not executed |

**No LOCAL DATABASE or STAGING DATABASE tests exist.**

---

## Findings Summary

| ID | Severity | Finding | Evidence |
|----|----------|---------|----------|
| **ROLE-INT-001** | **CRITICAL** | **Authenticated users can self-escalate to admin/super_admin via `UPDATE user_profiles SET role='admin'`** | RLS policy `"User update own profile"` has no column restrictions; CHECK constraint allows `'admin'`/`'super_admin'` |
| **ROLE-INT-002** | **HIGH** | Users can modify `is_verified` and other privileged fields | Same RLS policy allows updating any column |
| **ROLE-INT-003** | **MEDIUM** | Signup API bypass allows `role='admin'` in `raw_user_meta_data` | `handle_new_user()` trigger uses `raw_user_meta_data->>'role'` without validation |
| **ROLE-INT-004** | **LOW** | No `account_type` column in full `user_profiles` schema | `auth_tables_setup.sql` has it but full schema doesn't |

---

## Required Remediation

| Priority | Action | Files/Schema |
|----------|--------|--------------|
| **P0-URGENT** | **Restrict UPDATE on `user_profiles.role`** — add column-level RLS or separate privileged fields table | New migration: modify RLS policy to exclude `role` from user UPDATE, or create `user_roles` table with admin-only write |
| **P0** | Add column-level RLS: `WITH CHECK (NEW.role = OLD.role OR public.is_admin(auth.uid()))` | Migration |
| **P1** | Validate signup role against allowed list in `handle_new_user()` | Migration |
| **P1** | Consider removing `'admin'`, `'super_admin'` from `user_profiles.role` CHECK constraint; use `admin_users` table exclusively | Schema change |

---

## Recommended Immediate Fix (P0)

**Create migration `005_role_integrity_fix.sql`:**

```sql
-- 1. Restrict user profile updates to non-privileged columns
DROP POLICY IF EXISTS "User update own profile" ON public.user_profiles;

CREATE POLICY "User update own profile" ON public.user_profiles
  FOR UPDATE TO authenticated
  USING (id = auth.uid())
  WITH CHECK (
    id = auth.uid()
    AND NEW.role = OLD.role                    -- Prevent role changes
    AND NEW.is_verified = OLD.is_verified      -- Prevent verification changes
    -- Allow all other columns
  );

-- 2. Admin-only role management
CREATE POLICY "Admin manage user roles" ON public.user_profiles
  FOR UPDATE TO authenticated
  USING (public.is_admin(auth.uid()))
  WITH CHECK (public.is_admin(auth.uid()));
```

---

## Report Location

**Full report saved to:** `docs/PHASE_3_3_ROLE_INTEGRITY_AUDIT.md`

---

## Compliance

- ✅ No application code changes
- ✅ No SQL execution
- ✅ No production access
- ✅ All findings from static analysis
- ✅ Uncommitted changes preserved

---

**Awaiting approval to proceed with Phase 4 (P0 role integrity migration + Phase 4 RLS hardening).**