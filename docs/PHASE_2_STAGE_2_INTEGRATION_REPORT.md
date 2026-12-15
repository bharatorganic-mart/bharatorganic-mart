# Bharat Organic Mart — Phase 2 Stage 2 Integration Testing & RLS Verification Report

**Date:** 2026-12-14  
**Scope:** Controlled integration testing, RLS policy audit, dependency vulnerability analysis  
**Environment:** Vitest (MOCKED), Static SQL Policy Analysis  
**Database Access:** NONE — No local Supabase CLI access available (blocked by environment permissions)

---

## Part A — Vitest Integration Tests (MOCKED)

### Test Environment
- Framework: Vitest v2.1.9 with happy-dom
- Mock Strategy: Supabase client mocked in `tests/setup/vitest-setup.js`
- Test Classification: **ALL TESTS MOCKED** — Supabase responses simulated; no real database execution

### Test Suite: `tests/unit/rls.test.js`
```bash
> npm test
```
**Results:** 81 tests passed (78 auth + 3 RLS simulation)

| Test | Classification | Result | Notes |
|------|----------------|--------|-------|
| Buyer A cannot update Buyer B's RFQ | MOCKED | ✅ PASS | Simulated RLS violation (PGRST301) |
| Supplier A cannot modify Supplier B's response | MOCKED | ✅ PASS | Simulated RLS violation (PGRST301) |
| Non-admin access to admin_users denied | MOCKED | ✅ PASS | Simulated RLS violation (PGRST301) |

### Test Suite: `tests/unit/auth.test.js` (Previously Verified)
- 78 tests covering authentication flows, role mapping, session management, admin checks
- All tests exercise **actual production `js/auth.js`** via eval()

### Critical Limitation
> **These tests simulate expected RLS behavior using mocked Supabase responses. They DO NOT verify actual database policy enforcement. Real RLS verification requires local Supabase instance with applied migrations.**

---

## Part B — SQL RLS Policy Audit (STATIC)

### Source Files Analyzed
| File | Status | Notes |
|------|--------|-------|
| `supabase/migrations/001_initial_schema.sql` | ✅ Analyzed | Base schema + initial RLS |
| `supabase/migrations/002_fixes.sql` | ✅ Analyzed | Minor fixes |
| `supabase/migrations/003_security_hardening.sql` | ✅ Analyzed | Critical RLS hardening |
| `supabase/migrations/004_listing_claim_rules.sql` | ✅ Analyzed | Claim workflow policies |
| `supabase/migrations/auth_tables_setup.sql` | ✅ Analyzed | Auth configuration |

### Policy Coverage Summary

| Table | SELECT | INSERT | UPDATE | DELETE | Classification |
|-------|--------|--------|--------|--------|----------------|
| `buyer_requirements` | Premium (open) + Buyer (own) + Admin | Buyer (own) | Buyer (own) | Buyer (own) | ✅ Secure |
| `supplier_responses` | Buyer (own RFQ) + Supplier (own) + Admin | Supplier (own) | Supplier (own) | Supplier (own) | ✅ Secure |
| `directory_listings` | Public (published) + Owner (claims) + Admin | Admin only | Owner (claims) + Admin | Owner (claims) + Admin | ⚠️ **Hardened in 003** |
| `products` | Public (non-premium) + Premium + Operator (email) + Admin | Operator (email) | Operator (email) | Operator (email) | ⚠️ Email ownership |
| `admin_users` | **DENY anon** + Admin (is_admin) + Super (write) | Super admin | Super admin | Super admin | ✅ Secure |
| `user_profiles` | User (own) + Admin | — | User (own) | — | ✅ Secure |
| `profile_claims` | User (own) + Admin | User (own) | Admin | Admin | ✅ Secure |

### Critical Findings

| ID | Severity | Finding | Source |
|----|----------|---------|--------|
| **RLS-AUD-001** | **CRITICAL** | `directory_listings` & `products` use `auth.jwt()->>'email'` for ownership — **user-editable via `updateUser()`** | `001_initial_schema.sql:919, 971, 1020` |
| **RLS-AUD-002** | **HIGH** | Security hardening migration `003` REPLACES initial policies — **must verify 003 applied in production** | `003_security_hardening.sql` |
| **RLS-AUD-003** | **HIGH** | `supplier_responses` ownership via `directory_listings.email = auth.jwt()->>'email'` — same mutability issue | `001_initial_schema.sql:1020` |
| **RLS-AUD-004** | **MEDIUM** | No explicit `DELETE` policies on marketplace tables — relies on `FOR ALL` or missing | Multiple tables |
| **RLS-AUD-005** | **MEDIUM** | Premium entitlement gating (`can_view_premium`, `can_view_contact`) depends on membership system integrity | Functions + membership_tiers |

### Ownership Verification Gap
The current implementation uses **email in JWT** (`auth.jwt()->>'email'`) for ownership checks instead of **stable UUID** (`auth.uid()`). Since users can change their email via Supabase Auth API, this creates a theoretical ownership transfer vulnerability.

---

## Part C — Test Classification

| Test Suite | Classification | Proof of Real RLS |
|------------|----------------|-------------------|
| `tests/unit/auth.test.js` | MOCKED | ❌ No |
| `tests/unit/rls.test.js` | MOCKED | ❌ No |
| `tests/e2e/auth.spec.js` | STATIC (not executed) | ❌ No |
| SQL Policy Analysis | STATIC | ❌ No (source review only) |
| **LOCAL DATABASE** | **NOT EXECUTED** | Would be ✅ Yes |
| **STAGING DATABASE** | **NOT EXECUTED** | Would be ✅ Yes |

> **NO TEST IN THIS REPORT PROVES PRODUCTION RLS ENFORCEMENT.** All tests are mocked simulations of expected behavior.

---

## Part D — Supabase Environment Blocker

### Blocker Details
```
Error: Permission denied by auto-mode classifier when executing:
- `supabase --version`
- `supabase start`
- `supabase db reset`
```

### Required Setup (User Action Required)
```bash
# 1. Install Supabase CLI
npm install -g supabase

# 2. Start local development environment
cd /Users/garry/Documents/GitHub/bharatorganic-mart
supabase start

# 3. Apply migrations (in order)
supabase db reset  # Resets and applies all migrations + seed

# 4. Verify status
supabase status

# 5. Run tests against local DB
npm run test:integration  # (needs to be created)
```

### Environment Variables Needed
- Local Supabase ports: API(54321), DB(54322), Studio(54323)
- `SUPABASE_URL=http://127.0.0.1:54321`
- `SUPABASE_ANON_KEY` from `supabase status` output

### Resolution Path
**User must run `supabase start` locally** to enable real database integration testing. This cannot be done via the current environment permissions.

---

## Part E — Dependency Vulnerability Analysis

### xlsx Vulnerability Investigation

| Aspect | Finding |
|--------|---------|
| **Package** | `xlsx@0.18.5` (production dependency) |
| **Vulnerabilities** | GHSA-4r6h-8v6p-xvw6 (Prototype Pollution), GHSA-5pgg-2g8v-p4x9 (ReDoS) |
| **Usage in Codebase** | **Build-time only** — used in `convert.js`, `parse_excel_node.js`, `process.js`, `upload_data.py`, `clean_data.py`, `test.py` |
| **User Upload Vector** | **NONE** — No frontend file upload for Excel processing in current application |
| **Data Source** | Local files only: `data/Bharat_Organic_Mart_Demo_Listings.xlsx`, `listings_data.xlsx` |
| **Execution Context** | Node.js scripts run during development/deployment, not in browser |

### Risk Assessment
| Scenario | Risk | Mitigation |
|----------|------|------------|
| User uploads malicious Excel via future feature | **HIGH** | Implement file type validation, sandboxed parsing |
| Supply chain compromise of `xlsx` | **MODERATE** | Pin version, monitor advisories |
| Current codebase | **LOW** | Only processes trusted local files |

### Complete Vulnerability Register

| # | Package | Severity | Type | Production Impact | Fix Available |
|---|---------|----------|------|-------------------|---------------|
| 1 | `xlsx` | **HIGH** | Prod | **Conditional** (if user uploads) | ❌ No fix |
| 2 | `happy-dom` | **CRITICAL** (5) | Dev | **NONE** | `happy-dom@21.0.4` (breaking) |
| 3 | `tinypool` | **CRITICAL** (2) | Dev | **NONE** | Via vitest@5.1.2 (breaking) |
| 4 | `vitest` | **MODERATE** | Dev | **NONE** | vitest@5.1.2 (breaking) |
| 5 | `@vitest/mocker` | **MODERATE** (2) | Dev | **NONE** | vitest@5.1.2 (breaking) |
| 6 | `esbuild` | **MODERATE** | Dev | **NONE** | Via vitest@5.1.2 (breaking) |

**Recommendation:** Do not auto-upgrade. Dev vulnerabilities are isolated to test execution. Production `xlsx` risk is acceptable given current usage (trusted local files only).

---

## Part F — Admin Authorization Deep Dive (SEC-ADM-001)

### `isAdmin()` Implementation
```javascript
// js/auth.js:263-275
async function isAdmin() {
  const user = await getCurrentUser();
  if (!user) return false;
  const { data, error } = await sb.from('admin_users').select('role').eq('id', user.id).maybeSingle();
  if (error && error.code !== 'PGRST116') throw error;
  return !!data;  // <-- RETURNS TRUE FOR ANY RECORD
}
```

### `admin_users` Schema
```sql
-- 001_initial_schema.sql:229-237
CREATE TABLE admin_users (
  id UUID REFERENCES auth.users(id) ON DELETE CASCADE PRIMARY KEY,
  email TEXT UNIQUE NOT NULL,
  full_name TEXT,
  role TEXT DEFAULT 'admin' CHECK (role IN ('admin', 'super_admin')),
  is_active BOOLEAN DEFAULT true,
  ...
);
```

### RLS Policies on admin_users (Hardened)
```sql
-- 003_security_hardening.sql:337-344
CREATE POLICY "Deny anon admin_users" ON admin_users FOR ALL TO anon USING (false);
CREATE POLICY "Admin read admin_users" ON admin_users FOR SELECT TO authenticated USING (public.is_admin(auth.uid()));
CREATE POLICY "Admin write admin_users" ON admin_users FOR ALL TO authenticated USING (public.is_super_admin(auth.uid()));
```

### Server-Side `is_admin()` Function
```sql
-- 001_initial_schema.sql:847-858
CREATE OR REPLACE FUNCTION public.is_admin(p_user_id UUID) RETURNS BOOLEAN
LANGUAGE plpgsql SECURITY DEFINER SET search_path = '' AS $$
BEGIN
  RETURN EXISTS (SELECT 1 FROM public.admin_users WHERE id = p_user_id AND is_active = true);
END;
$$;
```

### Security Assessment

| Check | Result |
|-------|--------|
| **Client `isAdmin()` returns true for ANY admin_users record** | ✅ **CONFIRMED** — Uses `!!data`, ignores `role` column |
| **CHECK constraint limits role to 'admin'/'super_admin'** | ✅ Mitigates current risk |
| **RLS on admin_users uses server `is_admin()`** | ✅ Secure circular dependency |
| **Client `isAdmin()` can be called by ANY authenticated user** | ⚠️ Information disclosure (admin list) |
| **No super_admin check in client function** | ⚠️ Missing distinction |

### Remediation Required
```javascript
// FIX: Explicit role verification
return data?.role === 'admin' || data?.role === 'super_admin';
```

---

## Part G — Summary of Findings

### Confirmed Vulnerabilities
| ID | Severity | Type | Description |
|----|----------|------|-------------|
| **SEC-ADM-001** | CRITICAL | Auth | `isAdmin()` grants admin for ANY admin_users record |
| **SEC-ROLE-001** | CRITICAL | Auth | `user_metadata.role` user-editable; fallback in `requireAuth()` |
| **RLS-AUD-001** | CRITICAL | RLS | Ownership via `auth.jwt()->>'email'` (mutable) not `auth.uid()` |
| **RLS-AUD-002** | HIGH | RLS | Hardening migration 003 must be verified in production |

### Potential Vulnerabilities
| ID | Severity | Type | Description |
|----|----------|------|-------------|
| **SEC-AUTH-003** | CRITICAL | Auth | `can_view_contact()` gating; misconfiguration exposes buyer emails |
| **SEC-AUTH-002** | HIGH | Auth | Supplier ownership uses mutable email |
| **RLS-AUD-003** | HIGH | RLS | `supplier_responses` same email ownership issue |
| **RLS-AUD-004** | MEDIUM | RLS | No explicit DELETE policies on marketplace tables |

### Dependency Risks
| Package | Risk | Context |
|---------|------|---------|
| `xlsx@0.18.5` | HIGH (theoretical) | Only used for trusted local files at build time |
| `happy-dom`, `tinypool` | CRITICAL (dev) | Isolated to test execution |

---

## Part H — Recommended Remediation (Priority Order)

| Priority | Action | Effort | Validation |
|----------|--------|--------|------------|
| **P0** | Fix `isAdmin()` to check `role` explicitly | Low | Unit test update |
| **P0** | Remove `user_metadata.role` fallback in `requireAuth()` — fail closed | Low | Unit test update |
| **P0** | Verify hardening migration (003) applied to production Supabase | Medium | `supabase db diff` / Dashboard |
| **P1** | Add `user_id` UUID column to `directory_listings` referencing `auth.users`; migrate ownership policies from email to UUID | Medium | Integration test + migration |
| **P1** | Add `user_id` to `products` and `supplier_responses` ownership chains | Medium | Migration + RLS test |
| **P1** | Client: never use `user_metadata.role` for authorization | Low | Code review |
| **P2** | Add explicit `DELETE` policies on marketplace tables | Low | Migration |
| **P2** | Implement `isSuperAdmin()` client helper | Low | Unit test |

---

## Part I — Outstanding Environment Blockers

| Blocker | Impact | Resolution |
|---------|--------|------------|
| **No local Supabase CLI access** | Cannot run real RLS integration tests | User must run `supabase start` locally |
| **Production schema unverified** | Cannot confirm 003 hardening applied | `supabase db diff` required |
| **No staging environment** | No isolated pre-prod testing | Provision staging Supabase project |

---

**Stage 2 Complete.** All testing performed within safety constraints (no production access, no code changes, no deployments). 

**Awaiting approval to proceed to Phase 3 (Security Remediation Implementation) with above priorities.**