# Bharat Organic Mart — Technical Decisions

**Documenting Important Architectural Decisions, Rationale, and Alternatives Considered**

> **Verification Standard:** Decisions recorded here are based on direct code inspection (`js/auth.js`, HTML pages, Supabase migrations) and existing project documentation. Items marked "Not yet verified" lack direct evidence and require confirmation.

---

## 1. Frontend Architecture

### Decision: Vanilla HTML/CSS/JS with CDN Dependencies
- **What:** No build step, no bundler (Webpack/Vite/Rollup). All pages are standalone HTML files loading Tailwind CSS, Supabase JS SDK, and Font Awesome via CDN.
- **Evidence:** Every HTML file includes `<script src="https://cdn.tailwindcss.com"></script>`, `<script src="https://cdn.jsdelivr.net/npm/@supabase/supabase-js@2"></script>`, `<script src="js/auth.js"></script>`
- **Rationale:** Simplicity, zero-config deployment, easy hosting on static hosts (Netlify, Vercel, GitHub Pages), minimal CI/CD complexity.
- **Trade-offs:**
  - ✅ No build pipeline to maintain
  - ✅ Instant browser reload during development
  - ✅ CDN caching for common libraries
  - ❌ No tree-shaking (full Tailwind loaded)
  - ❌ No TypeScript type checking
  - ❌ Duplicate code across pages (headers, styles, auth guards)
  - ❌ Harder to enforce code standards
- **Alternatives Considered:** Not yet verified — no evidence of evaluation docs

### Decision: Shared Auth Module (`js/auth.js`)
- **What:** Single `js/auth.js` file included on all protected pages providing Supabase client, role mapping, dashboard routing, and navigation injection.
- **Evidence:** `js/auth.js` lines 1-100+ contain `SUPABASE_URL`, `SUPABASE_ANON_KEY`, `sb` client, `ACCOUNT_TYPE_ROLE`, `DASHBOARD_BY_ROLE`, `ROLE_NAV`, `ROLE_LABELS`, `AuthHeaderManager` class.
- **Rationale:** DRY principle — centralize auth logic, role definitions, and navigation to avoid duplication across 15+ HTML pages.
- **Trade-offs:**
  - ✅ Single source of truth for roles and routing
  - ✅ Consistent auth behavior across pages
  - ❌ All pages load full auth module (even if only need subset)
  - ❌ Changes to auth.js affect all pages simultaneously (risk of regression)
- **Verified Pattern:** Each dashboard page calls `requireBuyerAuth()` / `requireSupplierAuth()` on `window.onload`

---

## 2. Authentication & Authorization

### Decision: Supabase Auth with Client-Side Session Persistence
- **What:** Use Supabase Auth (email/password) with `persistSession: true`, `autoRefreshToken: true`, `detectSessionInUrl: true`.
- **Evidence:** `js/auth.js` lines 10-16
- **Rationale:** Leverage Supabase's built-in session management, automatic token refresh, OAuth-ready foundation.
- **Role Mapping Strategy:**
  - **Account Type (Registration Form) → DB Role (`user_profiles.role`)**
  - `ACCOUNT_TYPE_ROLE` object maps 12 account types to 11 roles
  - `DASHBOARD_BY_ROLE` maps 13 roles to 6 dashboard pages
  - `ROLE_NAV` defines navigation per role group
- **Verified:** Role mappings cover farmer, supplier, buyer, admin, and operator categories

### Decision: Client-Side Role-Based Redirects (Not Server-Side)
- **What:** Dashboard access controlled by JavaScript `requireBuyerAuth()` / `requireSupplierAuth()` guards that check `session.user.user_metadata.role` and redirect via `window.location.replace()`.
- **Evidence:** `buyer-dashboard.html` lines 124-145, `supplier-dashboard.html` (similar pattern)
- **Rationale:** Simpler implementation with Supabase Auth; RLS policies enforce server-side data access.
- **Security Implication:** **Frontend navigation must never replace backend authorization or Supabase RLS protection** (per `CLAUDE.md` §8).
- **Risk:** If RLS policies are misconfigured, client-side guards provide no real protection.
- **Verification Needed:** End-to-end RLS audit (pending)

### Decision: Single Supabase Client Instance
- **What:** One `supabase.createClient()` call in `js/auth.js`, exported/used globally as `sb`.
- **Evidence:** `js/auth.js` lines 10-16
- **Rationale:** Avoid duplicate connections, connection pooling issues, inconsistent auth state.
- **Compliance:** Aligns with `CLAUDE.md` §8: "Never create duplicate Supabase clients."

---

## 3. Database & Supabase Integration

### Decision: PostgreSQL with Row Level Security (RLS)
- **What:** All data access controlled via Supabase RLS policies defined in migration files.
- **Evidence:** `supabase/migrations/001_initial_schema.sql`, `003_security_hardening.sql`, `004_listing_claim_rules.sql`
- **Rationale:** Zero-trust data access; policies enforced at database level regardless of client.
- **Tables Identified (from migrations):**
  - `user_profiles` — Extended user data, role, verification status
  - `listings` / `products` — Supplier product listings
  - `buyer_requirements` / `rfqs` — Buyer RFQ posts
  - `responses` / `quotations` — Supplier responses to RFQs
  - `claims` — Listing ownership claims
  - `certifications` — Organic certification records
- **Not Yet Verified:** Complete schema, all RLS policies, indexes, triggers

### Decision: Anon Key Only in Frontend
- **What:** `SUPABASE_ANON_KEY` (public) used in `js/auth.js`; `service_role` key never loaded in browser.
- **Evidence:** `js/auth.js` lines 3-8, 10-16
- **Rationale:** Security best practice — service role key has full admin access; must remain server-side only.
- **Compliance:** Aligns with `CLAUDE.md` §6: "The service_role key is NEVER loaded here — it stays server-side / in local scripts."

### Decision: Multiple Migration Files (Iterative Development)
- **What:** Schema evolved through 4+ migration files with backup/recovery variants.
- **Evidence:** `supabase/migrations/` contains `001_initial_schema.sql`, `002_fixes.sql`, `003_security_hardening.sql`, `004_listing_claim_rules.sql`, `auth_tables_setup.sql` + multiple `.backup`, `.recovery1`, `.rls_fix_backup` files
- **Rationale:** Incremental schema changes with rollback capability.
- **Risk:** Migration ordering and production application status not verified. `CLAUDE.md` §6: "Never assume local migrations have been applied to production."

---

## 4. Role & Access Control Model

### Decision: 13 Roles Mapped to 6 Dashboard Destinations
- **What:** Role hierarchy from registration account type → DB role → dashboard page → navigation menu.
- **Evidence:** `js/auth.js` lines 18-66 (`ACCOUNT_TYPE_ROLE`, `DASHBOARD_BY_ROLE`, `ROLE_NAV`)
- **Role Groups:**
  - **Farmer Group:** `farmer`, `farmer_group`, `fpo`, `ics_group` → `farmer-dashboard.html`
  - **Supplier Group:** `supplier`, `processor`, `processor_manufacturer`, `trader`, `exporter` → `supplier-dashboard.html`
  - **Buyer Group:** `buyer`, `importer` → `buyer-dashboard.html`
  - **Admin Group:** `admin`, `super_admin` → `admin/index.html`
  - **Default/Operator:** `operator` → `supplier-dashboard.html`
- **Not Yet Verified:** Whether `user_profiles.role` values exactly match these keys; whether registration flow correctly writes role.

### Decision: Role Stored in `user_metadata` (Not JWT Claims)
- **What:** Role read from `session.user.user_metadata.role` in client-side guards.
- **Evidence:** `buyer-dashboard.html` line 132: `const role = session.user.user_metadata?.role || 'operator';`
- **Rationale:** Supabase Auth stores custom claims in `user_metadata` by default; accessible client-side.
- **Risk:** `user_metadata` is user-editable unless protected by RLS/hooks. Server-side verification via `user_profiles` table required.

---

## 5. Data Flow Patterns

### Decision: Direct Supabase Client Calls from Browser
- **What:** Frontend pages call `sb.from('table').select/insert/update()` directly.
- **Evidence:** `buyer-dashboard.html` `loadMyRfqs()` function (lines 147+), `rfq-post.html` form submission handlers
- **Rationale:** Simplifies architecture; Supabase handles auth context via JWT in request headers.
- **Trade-offs:**
  - ✅ No backend server to maintain
  - ✅ Real-time subscriptions available
  - ❌ Business logic in frontend (harder to audit)
  - ❌ API key exposure (mitigated by anon key + RLS)
  - ❌ Complex queries harder to optimize

### Decision: RFQ (Buyer Requirements) as Core Marketplace Mechanism
- **What:** Buyers post requirements (`buyer_requirements` table), suppliers respond with quotations.
- **Evidence:** `rfq-post.html` form, `buyer-dashboard.html` RFQ activity, `supplier-dashboard.html` "Open Buyer Requirements" section
- **Not Yet Verified:** Complete RFQ lifecycle (post → respond → negotiate → order), notification system

---

## 6. UI/UX Decisions

### Decision: Tailwind CSS via CDN (No Build)
- **What:** `<script src="https://cdn.tailwindcss.com"></script>` on every page.
- **Rationale:** Zero-config, consistent design system, responsive utilities.
- **Trade-off:** Larger initial load (~120KB Tailwind JIT compiler), no custom theme compilation.

### Decision: Font Awesome 6 for Icons
- **What:** `<link rel="stylesheet" href="https://cdnjs.cloudflare.com/ajax/libs/font-awesome/6.0.0/css/all.min.css">`
- **Rationale:** Comprehensive icon set, CDN delivery, familiar API.

### Decision: Organic Green Brand Colors (`#2D5A27`, `#1E401D`)
- **What:** CSS custom properties defined inline on each page.
- **Evidence:** Every HTML file lines 15-21
- **Trade-off:** Duplicated across 20+ files; single source of truth would be better.

---

## 7. Deployment & Operations

### Decision: Static Hosting Target (Not Yet Verified)
- **What:** Architecture supports static hosting (Netlify, Vercel, Cloudflare Pages, GitHub Pages).
- **Evidence:** No server-side code, all assets in repo, `CNAME` file present.
- **Not Yet Verified:** Actual deployment target, CI/CD pipeline, environment variable management.

### Decision: No CI/CD Pipeline Configured
- **What:** No GitHub Actions, GitLab CI, or other pipeline files observed.
- **Evidence:** No `.github/workflows/`, `.gitlab-ci.yml`, `netlify.toml`, `vercel.json` files found.
- **Risk:** Manual deployment process; no automated testing gates.

---

## 8. Open Technical Questions (Not Yet Verified)

| Question | Context | Priority |
|----------|---------|----------|
| Are all local migrations applied to production Supabase? | `CLAUDE.md` §6 warns against assuming this | Critical |
| Do RLS policies correctly enforce role isolation? | Client-side guards only protect UI | Critical |
| Is `user_metadata.role` protected from user tampering? | Used for client-side routing decisions | High |
| How are file uploads (certifications, logos) handled? | No upload logic observed in code | Medium |
| Is there a Supabase Edge Functions backend for complex ops? | None observed; all direct client calls | Medium |
| What is the real-time subscription strategy? | Supabase supports it but not yet used | Low |
| How are email notifications (RFQ responses, verification) sent? | Not implemented in frontend | Medium |

---

## 9. Decisions Requiring Future Validation

1. **Production Database Parity** — Must verify production schema matches `supabase/migrations/` before any production deployment.
2. **RLS Policy Coverage** — Every table with user data must have RLS enabled and policies tested.
3. **Auth Flow Edge Cases** — Token refresh, password reset, email verification, MFA not yet tested.
4. **Scalability Thresholds** — Direct client-to-DB queries may hit connection limits at scale; connection pooling (PgBouncer) via Supabase should be evaluated.

---

*This document reflects decisions observable in code as of 2026-12-14. "Not yet verified" items require dedicated investigation before being treated as factual.*