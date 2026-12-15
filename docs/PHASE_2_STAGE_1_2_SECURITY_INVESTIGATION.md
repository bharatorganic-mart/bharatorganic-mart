# Bharat Organic Mart — Phase 2 Stage 1.2: Authorization Security Investigation Report

**Date:** 2026-12-14  
**Scope:** Read-only security investigation of authentication, authorization, and RLS boundaries  
**Classification:** CRITICAL / HIGH / MEDIUM / LOW / INFORMATIONAL

---

## Executive Summary

This investigation examined five critical security domains through source code analysis of:
- `js/auth.js` — Client-side authentication module
- `supabase/migrations/001_initial_schema.sql` — Database schema & RLS policies
- `supabase/migrations/003_security_hardening.sql` — Security hardening migration

**Key Finding:** The system employs a **defense-in-depth** approach with client-side guards backed by server-side RLS policies and SECURITY DEFINER functions. However, several **CRITICAL and HIGH severity** gaps exist between client-side trust assumptions and server-side enforcement.

---

## 1. isAdmin() Implementation Analysis

### 1.1 Production Implementation (`js/auth.js:263-275`)
```javascript
async function isAdmin() {
  const user = await getCurrentUser();
  if (!user) return false;

  const { data, error } = await sb
    .from('admin_users')
    .select('role')
    .eq('id', user.id)
    .maybeSingle();

  if (error && error.code !== 'PGRST116') throw error;
  return !!data;  // <-- RETURNS TRUE FOR ANY RECORD
}
```

### 1.2 Database Function (`001_initial_schema.sql:847-858`)
```sql
CREATE OR REPLACE FUNCTION public.is_admin(p_user_id UUID)
RETURNS BOOLEAN
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
BEGIN
  RETURN EXISTS (
    SELECT 1 FROM public.admin_users WHERE id = p_user_id AND is_active = true
  );
END;
$$;
```

### 1.3 Admin Users Table (`001_initial_schema.sql:229-237`)
```sql
CREATE TABLE admin_users (
  id UUID REFERENCES auth.users(id) ON DELETE CASCADE PRIMARY KEY,
  email TEXT UNIQUE NOT NULL,
  full_name TEXT,
  role TEXT DEFAULT 'admin' CHECK (role IN ('admin', 'super_admin')),
  is_active BOOLEAN DEFAULT true,
  created_at TIMESTAMPTZ DEFAULT now(),
  updated_at TIMESTAMPTZ DEFAULT now()
);
```

### 1.4 RLS Policies on admin_users (Security Hardening Migration)
```sql
-- Explicit DENY for anonymous
CREATE POLICY "Deny anon admin_users" ON admin_users
  FOR ALL TO anon USING (false);

-- Admin read (via is_admin)
CREATE POLICY "Admin read admin_users" ON admin_users
  FOR SELECT TO authenticated USING (public.is_admin(auth.uid()));

-- Super admin write
CREATE POLICY "Admin write admin_users" ON admin_users
  FOR ALL TO authenticated USING (public.is_super_admin(auth.uid())) 
  WITH CHECK (public.is_super_admin(auth.uid()));
```

### Findings

| ID | Severity | Finding | Reproduction | Remediation |
|----|----------|---------|--------------|-------------|
| **SEC-ADM-001** | **CRITICAL** | **isAdmin() returns TRUE for ANY admin_users record regardless of role** | 1. User with `role='admin'` in admin_users → isAdmin() = true ✅<br>2. User with `role='super_admin'` → isAdmin() = true ✅<br>3. If malicious INSERT with `role='viewer'` (blocked by CHECK constraint) | **Fix isAdmin() to verify role**: `return data?.role === 'admin' || data?.role === 'super_admin'` |
| **SEC-ADM-002** | **HIGH** | **Client-side isAdmin() queries admin_users directly** — RLS allows SELECT only if `public.is_admin(auth.uid())` = true | 1. Non-admin user calls isAdmin() → RLS blocks SELECT → error → caught as PGRST116 → returns false<br>2. Admin user calls isAdmin() → RLS allows SELECT → returns data | **Acceptable** — RLS creates circular dependency that protects the table. Server-side `is_admin()` function uses SECURITY DEFINER to bypass RLS for the check itself. |
| **SEC-ADM-003** | **MEDIUM** | **Super admin role not distinguished in client-side isAdmin()** | Client isAdmin() returns true for both admin and super_admin. Some operations (user management) require super_admin. | Client should expose `isSuperAdmin()` or `getAdminLevel()` |
| **SEC-ADM-004** | **INFORMATIONAL** | **admin_users table correctly protected** — DENY anon, admin-only read, super_admin-only write | Verified in 003_security_hardening.sql:337-344 | No action needed |

---

## 2. Role Authority Analysis

### 2.1 Role Sources (Priority Order)

| Source | Location | Authority | Tamper Resistance |
|--------|----------|-----------|-------------------|
| **1. user_profiles.role** (DB) | `user_profiles` table | **AUTHORITATIVE** — Server-side, RLS protected | HIGH — Only admins can modify via RLS |
| **2. admin_users.role** (DB) | `admin_users` table | **ADMIN ONLY** — Separate table for admin roles | HIGH — Super admin only write |
| **3. user_metadata.role** (Auth) | Supabase Auth JWT | **CONVENIENCE** — Client-readable fallback | **LOW** — User can modify via `supabase.auth.updateUser()` |

### 2.2 Client-Side Role Usage (`js/auth.js`)

```javascript
// Line 138 (buyer-dashboard.html)
const role = session.user.user_metadata?.role || 'operator';

// Line 307 (requireAuth in auth.js)
const profile = await getProfile().catch(() => null);
const role = profile?.role || session.user.user_metadata?.role || 'operator';

// Line 287 (redirectIfAuthenticated)
const role = user.user_metadata?.role || 'operator';
```

### 2.3 Registration Flow Role Assignment
```javascript
// auth.js:173-186 — signUp sets user_metadata.role from ACCOUNT_TYPE_ROLE
async function authSignUp({ fullName, email, password, accountType }) {
  const role = ACCOUNT_TYPE_ROLE[accountType] || 'operator';
  const { data, error } = await sb.auth.signUp({
    email, password,
    options: { data: { full_name: fullName, account_type: accountType, role } }
  });
}
```

### Findings

| ID | Severity | Finding | Reproduction | Remediation |
|----|----------|---------|--------------|-------------|
| **SEC-ROLE-001** | **CRITICAL** | **user_metadata.role is user-editable via Supabase Auth API** | 1. User registers as `buyer` (role='buyer')<br>2. User calls `supabase.auth.updateUser({ data: { role: 'admin' } })`<br>3. `user_metadata.role` becomes 'admin'<br>4. Client-side `requireAuth()` uses `profile?.role \|\| user_metadata?.role` — if profile fetch fails, falls back to tampered metadata | **Enforce profile.role as authoritative**:<br>1. `requireAuth()` should fail closed if profile fetch fails<br>2. Never fall back to `user_metadata.role` for authorization<br>3. Use `user_profiles` table exclusively for role decisions |
| **SEC-ROLE-002** | **HIGH** | **Client-side role checks NOT backed by server-side authorization for UI navigation** | `redirectIfAuthenticated()` and dashboard guards use `user_metadata.role` for redirects. Server RLS protects data, but UI access control is client-side only. | **Acceptable for UX** — RLS is the true gate. But document clearly: "Frontend navigation must never replace backend authorization or Supabase RLS protection" (CLAUDE.md §8) |
| **SEC-ROLE-003** | **MEDIUM** | **Registration allows any account_type → role mapping without verification** | User selects `accountType: 'admin'` in registration form (if form allowed) → gets `role: 'admin'` in user_metadata | **Form validation**: `regAccountType` dropdown in login.html does NOT include 'admin' — only buyer/supplier/farmer types. Admin accounts must be created via admin panel. |
| **SEC-ROLE-004** | **LOW** | **user_profiles.role CHECK constraint limits values** | `role TEXT DEFAULT 'operator' CHECK (role IN ('operator', 'buyer', 'admin', 'super_admin'))` — prevents invalid roles in DB | Good — but `admin` and `super_admin` should likely be managed only via `admin_users` table, not `user_profiles` |

---

## 3. Authorization Boundaries Analysis

### 3.1 Buyer RFQ Isolation (`buyer_requirements` table)

**RLS Policies:**
```sql
-- Premium: View open requirements
CREATE POLICY "Premium read buyer_requirements" ON buyer_requirements
  FOR SELECT TO authenticated
  USING (status = 'open' AND (is_premium_only = false OR public.can_view_premium(auth.uid())));

-- Buyer: Manage OWN requirements
CREATE POLICY "Buyer manage own requirements" ON buyer_requirements
  FOR ALL TO authenticated
  USING (buyer_id = auth.uid())
  WITH CHECK (buyer_id = auth.uid());

-- Admin: Full access
CREATE POLICY "Admin full buyer_requirements" ON buyer_requirements
  FOR ALL TO authenticated
  USING (public.is_admin(auth.uid()));
```

**Client-side Guard:** `buyer-dashboard.html` `requireBuyerAuth()` checks `['buyer', 'admin', 'super_admin']` roles.

### 3.2 Supplier Data Isolation (`products`, `directory_listings`, `supplier_responses`)

**Products RLS:**
```sql
-- Operator manage own: email match in JWT
CREATE POLICY "Operator manage own products" ON products
  FOR ALL TO authenticated
  USING (EXISTS (SELECT 1 FROM directory_listings dl WHERE dl.id = products.operator_id AND dl.email = auth.jwt()->>'email'))
```

**Supplier Responses RLS:**
```sql
-- Supplier manage own: operator_id via directory_listings email
CREATE POLICY "Supplier manage own responses" ON supplier_responses
  FOR ALL TO authenticated
  USING (operator_id IN (SELECT id FROM directory_listings WHERE email = auth.jwt()->>'email'))

-- Buyer read responses to own RFQs
CREATE POLICY "Buyer read responses to own RFQs" ON supplier_responses
  FOR SELECT TO authenticated
  USING (requirement_id IN (SELECT id FROM buyer_requirements WHERE buyer_id = auth.uid()))
```

### 3.3 Admin Access Control

**RLS uses `public.is_admin(auth.uid())` and `public.is_super_admin(auth.uid())`** — SECURITY DEFINER functions that query `admin_users` table.

### Findings

| ID | Severity | Finding | Reproduction | Remediation |
|----|----------|---------|--------------|-------------|
| **SEC-AUTH-001** | **HIGH** | **Buyer can access another buyer's RFQ if premium and status='open'** | Policy "Premium read buyer_requirements" allows ANY premium user to SELECT open RFQs. This is by design (marketplace), but buyer contact info hidden via `can_view_contact`. | Verify business requirement — is cross-buyer RFQ visibility intended? If not, restrict to own RFQs only. |
| **SEC-AUTH-002** | **HIGH** | **Supplier responses: operator_id resolved via `directory_listings.email = auth.jwt()->>'email'`** | JWT email claim used for ownership. If user changes email in Supabase Auth, ownership chain breaks. | Use `auth.uid()` (stable UUID) instead of email for ownership checks. Add `user_id` column to `directory_listings`. |
| **SEC-AUTH-003** | **CRITICAL** | **Supplier can potentially impersonate buyer if RFQ contact details exposed** | `buyer_requirements.contact_details` contains buyer email. `can_view_contact()` gates this via premium entitlement. If entitlement check fails, contact hidden. | Verify `can_view_contact()` is called in all RFQ display paths. Test with non-premium supplier. |
| **SEC-AUTH-004** | **HIGH** | **Directory listings: public can read 'Unclaimed' status listings** | Policy: `(publication_status = 'published' AND approval_status = 'approved') OR verification_status = 'Unclaimed'` | Unclaimed listings are intentionally public for claim flow. Contact info hidden in view. Verify no PII in public columns. |
| **SEC-AUTH-005** | **MEDIUM** | **Anonymous users CAN read published directory listings and products** | Public policies on `directory_listings` and `products` for `anon` role. Intentional for marketplace discovery. | Acceptable if no PII in public columns. `public_directory_listings` view excludes contact fields. |
| **SEC-AUTH-006** | **LOW** | **User profiles: users can read/update own profile only** | RLS: `id = auth.uid()`. Admin can read all. | Correctly implemented. |

---

## 4. RLS Policy Investigation

### 4.1 Tables with RLS Enabled (from `001_initial_schema.sql:758-783`)
All 25 tables have `ALTER TABLE ... ENABLE ROW LEVEL SECURITY;`

### 4.2 Policy Coverage Analysis

| Table | Public Read | Owner Access | Admin Access | Gaps |
|-------|-------------|--------------|--------------|------|
| `directory_listings` | ✅ (published + unclaimed) | ✅ (approved claims + email match) | ✅ (is_admin) | **Security hardening migration REPLACES these with stricter policies** |
| `products` | ✅ (non-premium from approved) | ✅ (email match) | ✅ | None |
| `buyer_requirements` | ❌ | ✅ (buyer_id) | ✅ | Premium read only for authenticated |
| `supplier_responses` | ❌ | ✅ (operator_id via email) | ✅ | Buyer reads own RFQ responses |
| `user_profiles` | ❌ | ✅ (own) | ✅ | None |
| `admin_users` | ❌ (DENY anon) | ❌ | ✅ (is_admin read, is_super_admin write) | None |
| `profile_claims` | ❌ | ✅ (own) | ✅ | None |
| `notification_profiles` | ❌ | ✅ (own) | — | None |

### 4.3 Security Hardening Migration Differences

**CRITICAL FINDING:** The `003_security_hardening.sql` **REPLACES** the initial schema policies for `directory_listings` and `admin_users` with stricter versions:

| Aspect | Initial Schema (001) | Security Hardening (003) |
|--------|---------------------|-------------------------|
| `directory_listings` anon read | ✅ Published + Unclaimed | ❌ **NO anon access** |
| `directory_listings` auth read | ✅ Owner (email + claims) | ✅ **Only via approved claims** |
| `directory_listings` owner check | `email = auth.jwt()->>'email' OR claims` | **Only `claims` (no email fallback)** |
| `admin_users` anon | Not explicitly denied | **Explicit `DENY anon` policy** |
| `admin_users` auth read | `is_admin` | `is_admin` |
| `admin_users` write | `is_super_admin` | `is_super_admin` |

### 4.4 Missing / Overly Permissive Policies

| ID | Severity | Finding | Table | Remediation |
|----|----------|---------|-------|-------------|
| **SEC-RLS-001** | **CRITICAL** | **Local migration policies may not match production** | All | **Do not assume local migrations applied to production** (CLAUDE.md §6). Must verify production RLS via Supabase dashboard or `supabase db diff`. |
| **SEC-RLS-002** | **HIGH** | **`directory_listings` initial policy allows owner access via email match** — email in JWT is user-controlled | `directory_listings` | **Fixed in 003** — hardening migration removes email fallback, requires approved claim. Ensure 003 is applied. |
| **SEC-RLS-003** | **HIGH** | **`products` operator policy uses email match** — same JWT email issue | `products` | Add `user_id` column to `directory_listings`; reference `auth.uid()` instead of email. |
| **SEC-RLS-004** | **HIGH** | **`supplier_responses` operator policy uses email match** | `supplier_responses` | Same fix as above. |
| **SEC-RLS-005** | **MEDIUM** | **`can_view_premium()` and `can_view_contact()` depend on membership system** — if membership_tiers entitlements misconfigured, premium gating fails | `buyer_requirements`, `products` | Verify membership_tiers entitlements JSONB structure matches function expectations. |
| **SEC-RLS-006** | **MEDIUM** | **Notification tables: users can read own profiles/subscriptions** — no cross-user access, but no admin policies defined | `notification_profiles`, `notification_subscriptions`, `notification_channels` | Add admin read policies if admin needs notification visibility. |
| **SEC-RLS-007** | **LOW** | **`membership_tiers`, `operator_categories`, etc. public read** — reference data, acceptable | Reference tables | Acceptable — no sensitive data. |

---

## 5. Dependency Vulnerabilities (npm audit)

### Complete Vulnerability Report

| # | Package | Severity | Dependency Type | Path | CVE / Advisory | Fix Available |
|---|---------|----------|-----------------|------|----------------|---------------|
| 1 | `@vitest/mocker` | **MODERATE** | dev | `vitest > @vitest/mocker` | GHSA-82fw-gwwq-j7x9 (Path traversal / Arbitrary File Read via Redirect Mock) | `npm audit fix --force` → vitest@5.1.2 (breaking) |
| 2 | `@vitest/mocker` | **MODERATE** | dev | `vitest > @vitest/mocker` | GHSA-qxg6-89mg-rqv8 (Code injection via unauthenticated manual mock registration) | `npm audit fix --force` → vitest@5.1.2 (breaking) |
| 3 | `vitest` | **MODERATE** | dev | `vitest` | Depends on vulnerable `@vitest/mocker`, `tinypool`, `vite` | `npm audit fix --force` → vitest@5.1.2 (breaking) |
| 4 | `esbuild` | **MODERATE** | dev | `vite > esbuild` | GHSA-67mh-4wv8-2f99 (Dev server request/response exposure) | `npm audit fix --force` → vitest@5.1.2 (breaking) |
| 5 | `happy-dom` | **CRITICAL** | dev | `happy-dom` | GHSA-96g7-g7g9-jxw8 (Server-side code execution via `<script>` tag) | `npm audit fix --force` → happy-dom@21.0.4 (breaking) |
| 6 | `happy-dom` | **CRITICAL** | dev | `happy-dom` | GHSA-37j7-fg3j-429f (VM Context Escape → RCE) | `npm audit fix --force` → happy-dom@21.0.4 (breaking) |
| 7 | `happy-dom` | **CRITICAL** | dev | `happy-dom` | GHSA-w4gp-fjgq-3q4g (Fetch credentials use page-origin cookies) | `npm audit fix --force` → happy-dom@21.0.4 (breaking) |
| 8 | `happy-dom` | **CRITICAL** | dev | `happy-dom` | GHSA-c8p4-j97h-3vg8 (SSRF via iframe/link stylesheet) | `npm audit fix --force` → happy-dom@21.0.4 (breaking) |
| 9 | `happy-dom` | **CRITICAL** | dev | `happy-dom` | GHSA-5fpq-26gf-qwcr (Cookie scope forgery) | `npm audit fix --force` → happy-dom@21.0.4 (breaking) |
| 10 | `tinypool` | **CRITICAL** | dev | `vitest > tinypool` | GHSA-5gmw-xhrv-c9v3 (Prototype pollution → RCE) | `npm audit fix --force` → vitest@5.1.2 (breaking) |
| 11 | `tinypool` | **CRITICAL** | dev | `vitest > tinypool` | GHSA-85c8-ppgw-ccpr (Prototype pollution gadget → RCE) | `npm audit fix --force` → vitest@5.1.2 (breaking) |
| 12 | `xlsx` | **HIGH** | **prod** | `xlsx` | GHSA-4r6h-8v6p-xvw6 (Prototype pollution) | **No fix available** |
| 13 | `xlsx` | **HIGH** | **prod** | `xlsx` | GHSA-5pgg-2g8v-p4x9 (ReDoS) | **No fix available** |

### Production vs Development Impact

| Dependency | Type | Production Impact | Test Environment Impact |
|------------|------|-------------------|------------------------|
| `xlsx` | **Production** | HIGH — Prototype pollution if untrusted Excel files parsed | N/A |
| `vitest`, `@vitest/mocker`, `esbuild`, `happy-dom`, `tinypool` | **Dev Only** | **NONE** — Not bundled in production | MODERATE/CRITICAL — Test execution only |
| `@supabase/supabase-js` | Dev (for types) | N/A — CDN version used in production | LOW |

### Remediation Recommendation
**DO NOT apply `npm audit fix --force`** at this time:
- Breaking changes to vitest@5.x would require full test suite revalidation
- All CRITICAL vulns are in dev dependencies (test execution only)
- Production `xlsx` vulnerabilities require file upload vector (not present in current codebase)

---

## 6. Summary Classification

| Severity | Count | Findings |
|----------|-------|----------|
| **CRITICAL** | 5 | SEC-ADM-001, SEC-ROLE-001, SEC-AUTH-003, SEC-RLS-001, SEC-RLS-002 |
| **HIGH** | 7 | SEC-ADM-002, SEC-ROLE-002, SEC-AUTH-001, SEC-AUTH-002, SEC-AUTH-004, SEC-RLS-003, SEC-RLS-004 |
| **MEDIUM** | 5 | SEC-ADM-003, SEC-ROLE-004, SEC-AUTH-005, SEC-RLS-005, SEC-RLS-006 |
| **LOW** | 1 | SEC-RLS-007 |
| **INFORMATIONAL** | 1 | SEC-ADM-004 |

---

## 7. Reproduction Steps for Critical Findings

### SEC-ROLE-001: user_metadata.role Tampering
```bash
# 1. Register as buyer
# 2. Open browser dev tools
# 3. Execute in console:
supabase.auth.updateUser({ data: { role: 'admin' } })
# 4. Refresh dashboard — client-side guards may allow admin UI access
# 5. Server RLS will still block admin data access
```

### SEC-ADM-001: isAdmin() Returns True for Any admin_users Record
```javascript
// Current production code:
return !!data;  // TRUE if ANY row exists in admin_users for user

// If admin_users had role='viewer' (blocked by CHECK), would still return true
// Current CHECK constraint prevents this, but logic is fragile
```

### SEC-AUTH-003: Supplier Impersonation via Contact Details
```javascript
// In supplier-dashboard.html loadOpenRfqs():
const contact = (contactFlag && r.contact_details)
    ? escapeHtml(r.contact_details.name || r.contact_details.email || '')
    : (r.contact_details ? '<span class="text-gray-400"><i class="fas fa-lock mr-1"></i>Premium</span>' : '—');

// If can_view_contact() returns true for non-premium user, buyer email exposed
```

### SEC-RLS-002: JWT Email Fallback in directory_listings (Initial Schema)
```sql
-- 001_initial_schema.sql:918-925 (REPLACED by 003)
USING (
  email = auth.jwt()->>'email'  -- User controls this via supabase.auth.updateUser()
  OR EXISTS (claims check)
)
```

---

## 8. Recommended Remediation Priority

| Priority | Action | Effort |
|----------|--------|--------|
| **P0** | Fix `isAdmin()` to check role explicitly (`admin` or `super_admin`) | Low |
| **P0** | Remove `user_metadata.role` fallback in `requireAuth()` — fail closed if profile unavailable | Low |
| **P0** | Verify security hardening migration (003) is applied to production | Medium (requires approval) |
| **P1** | Add `user_id` column to `directory_listings` referencing `auth.users`; update all ownership policies | Medium |
| **P1** | Client-side: never use `user_metadata.role` for authorization decisions | Low |
| **P2** | Add `isSuperAdmin()` client helper for super_admin operations | Low |
| **P2** | Audit `can_view_contact()` and `can_view_premium()` entitlement configurations | Medium |
| **P3** | Document: "Frontend navigation ≠ Authorization" in all dashboard files | Low |

---

## 9. Final Notes

**All findings based on LOCAL migration files only.** Per CLAUDE.md §6: *"Never assume local migrations have been applied to production."* Production RLS state must be verified independently via Supabase dashboard or `supabase db diff` before any production deployment.

**No application code modified.** This is a read-only investigation report. All existing user modifications preserved.

---

**Awaiting approval to proceed to Phase 2 Stage 2 (Integration Testing & Supabase RLS Verification) with these findings as baseline.**