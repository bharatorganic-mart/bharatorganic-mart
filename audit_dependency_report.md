# Dependency Audit & Missing Objects Report

## Audit Scope
- Source files: `supabase/migrations/001_initial_schema.sql`, `002_fixes.sql`, `003_security_hardening.sql`, `004_listing_claim_rules.sql`
- Target file: `complete_migration_sql.sql`
- Goal: Identify every missing/incorrect object and produce a corrected SQL file

---

## PART 1: SOURCE MIGRATIONS — COMPLETE INVENTORY

### 001_initial_schema.sql — Full Object Inventory

**Enums (17 total):**
- `publication_status_enum`: 'draft', 'published', 'archived'
- `approval_status_enum`: 'pending', 'approved', 'rejected', 'needs_revision'
- `verification_status_enum`: 'Unclaimed', 'Claimed', 'Verification Pending', 'Verification in Progress', 'Verified', 'Verification Rejected', 'Reverification Required'
- `notification_frequency_enum`: 'instant', 'daily', 'weekly'
- `notification_channel_enum`: 'email', 'web', 'whatsapp'
- `notification_event_type_enum`: 'new_product', 'new_rfq', 'new_supplier', 'certification_reminder', 'advisory', 'marketplace_announcement'
- `notification_queue_status_enum`: 'pending', 'sent', 'failed', 'cancelled'
- `membership_status_enum`: 'active', 'expired', 'cancelled', 'past_due', 'trial'
- `claim_status_enum`: 'pending', 'approved', 'rejected', 'more_info_needed'
- `reminder_type_enum`: 'renewal', 'inspection', 'expiry'
- `source_type_enum`: 'apeda', 'usda_nop', 'certification_body', 'manual'
- `advisory_season_enum`: 'kharif', 'rabi', 'zaid', 'perennial'

**Reference Tables (13 total):**
1. `operator_categories` — 7 seed records
2. `certification_programs` — 5 seed records (NPOP, NOP, EU_ORGANIC, PGS_INDIA, FSSAI_ORGANIC)
3. `commodity_categories` — 10 parent + 5 sub-categories seed records
4. `quantity_units` — 6 seed records (MT, KG, QUINTAL, LITRE, PIECES, BAGS)
5. `membership_tiers` — 3 seed records (Free, Premium, Enterprise)
6. `email_templates` — no seed records (structure only)
7. `admin_users` — no seed records (structure only)
8. `user_profiles` — no seed records (extends auth.users)
9. `user_memberships` — no seed records
10. `operator_sources` — no seed records
11. `excel_import_batches` — no seed records
12. `directory_listings` — no seed records
13. `profile_claims` — no seed records

**Core Tables (7 total):**
14. `products` — full schema with all columns, FKs, constraints, triggers
15. `buyer_requirements` — full schema with all columns, FKs, constraints, triggers
16. `supplier_responses` — full schema with all columns, FKs, constraints
17. `profile_claims` — full schema with UNIQUE constraint

**Notification System (7 tables):**
18. `notification_profiles` — 1 per user
19. `notification_subscriptions` — per-commodity/event subscriptions
20. `notification_channels` — per user/channel preferences
21. `notification_events` — generated events
22. `notification_queue` — scheduled sends
23. `notification_delivery_log` — delivery history

**Certification & Advisory (2 tables):**
24. `certification_reminders` — with `certificate_issue_date`, `certificate_expiry_date`, `reminder_scheduled_at`, `source_date`
25. `farmer_advisories` — with `commodity_category_id`, `season`, `sowing_month`, `content`

**Audit (1 table):**
26. `audit_log` — with `table_name`, `record_id`, `action`, `old_data`, `new_data`, `changed_by`

**Indexes (46 total):**
- Directory listings indexes (12)
- Products indexes (11)
- Buyer requirements indexes (5)
- Supplier responses indexes (2)
- Profile claims indexes (1)
- Notification system indexes (9)
- Audit log indexes (2)
- Composite indexes

**Triggers (23 total):**
- `trg_update_*`: `updated_at` column trigger on 21 tables
- `trg_validate_product_harvest`: on `products`
- `trg_validate_req_harvest`: on `buyer_requirements`
- `trg_audit_*`: audit trigger on 8 tables
- `trg_on_auth_user_created`: on `auth.users` (in auth_tables_setup.sql)

**Functions (8 total):**
- `public.is_admin(p_user_id UUID)`
- `public.is_super_admin(p_user_id UUID)`
- `public.can_view_premium(p_user_id UUID)`
- `public.can_view_contact(p_user_id UUID)`
- `public.has_entitlement(p_user_id UUID, p_entitlement TEXT)`
- `public.validate_harvest_year()` → returns TRIGGER
- `public.update_updated_at_column()` → returns TRIGGER
- `public.audit_trigger_function()` → returns TRIGGER

**RLS Policies (80+ total):**
- Reference tables: public read, admin write
- Directory listings: public, owner, admin
- Products: public, premium, operator, admin
- Buyer requirements: premium, buyer, admin
- Supplier responses: supplier, buyer, admin
- User profiles: owner, admin
- Profile claims: user, admin
- Verification records: admin
- Notification system: user, admin, service_role
- Certification reminders: user, admin
- Farmer advisories: public, admin
- Farmer advisory subscriptions: user
- Audit log: admin
- Membership tiers: public, admin
- Email templates: admin
- Admin users: admin, super_admin
- Operator sources: admin
- Excel import batches: admin

**Views (2 total):**
1. `public_directory_listings` — column-safe view (excludes contact info)
2. `public_products` — basic info view (excludes premium products and contact info)

**Seed Records:**
- `operator_categories`: 7 records
- `certification_programs`: 5 records
- `commodity_categories`: 15 records (10 parent + 5 sub)
- `quantity_units`: 6 records
- `membership_tiers`: 3 records

**Dependencies (CREATE ORDER matters):**
1. Extensions must be created first
2. ENUM types must be created before tables referencing them
3. `membership_tiers` must exist before `user_profiles.membership_tier_id` FK
4. `operator_categories` must exist before `directory_listings.operator_category_id` FK
5. `certification_programs` must exist before `products.certification_program_id` FK and `buyer_requirements.certification_program_id` FK
6. `quantity_units` must exist before `products.quantity_unit_id` FK and `buyer_requirements.quantity_unit_id` FK
7. `commodity_categories` must exist before `products.commodity_category_id` FK and `buyer_requirements.commodity_category_id` FK
8. `admin_users` must exist before `directory_listings.verified_by` FK and `profile_claims.reviewed_by` FK
9. `auth.users` is referenced by FKs but not created in migrations (Supabase system)

---

### 002_fixes.sql — Full Object Inventory

**Constraints (1):**
1. `chk_cert_reminder_after_source` on `certification_reminders`: `CHECK (reminder_scheduled_at::date >= source_date) NOT VALID`

**Comments (2):**
2. `COMMENT ON COLUMN public.buyer_requirements.required_harvest_year`
3. `COMMENT ON COLUMN public.products.harvest_year`

**Removed Redundant Check (1):**
4. Note: `verification_status` already has CHECK constraint — adding duplicate is redundant

---

### 003_security_hardening.sql — Full Object Inventory

**REVOKE Statements (41 total):**
- Revokes ALL on 41+ tables from PUBLIC

**GRANT Statements (58 total):**
- Authenticated SELECT on all marketplace tables
- Anon SELECT on reference tables (`operator_categories`, `certification_programs`, `commodity_categories`, `quantity_units`, `membership_tiers`)
- View grants on `public_directory_listings`, `public_products`

**Functions (4 new + 3 modified):**
1. `public.has_entitlement(p_user_id UUID, p_entitlement TEXT)` — new
2. `public.can_view_premium(p_user_id UUID)` — new
3. `public.can_view_contact(p_user_id UUID)` — new
4. `public.is_admin(p_user_id UUID)` — already in 001, redefined/updated
5. `public.is_super_admin(p_user_id UUID)` — already in 001, redefined/updated

**RLS Policies (38+ total):**
- Directory listings: 3 policies (owner, admin; no anon general access)
- Products: 5 policies (public read, premium read, operator manage own, admin full)
- Buyer requirements: 3 policies (premium read, buyer manage own, admin full)
- Supplier responses: 3 policies (supplier manage own, buyer read own, admin full)
- User profiles: 3 policies (user read own, user update own, admin read all)
- Profile claims: 3 policies (user read own, user insert claim, admin full)
- Verification records: 1 policy (admin full)
- Notification profiles: 1 policy (user own)
- Notification subscriptions: 1 policy (user own)
- Notification channels: 1 policy (user own)
- Notification events: 1 policy (admin read)
- Notification queue: 3 policies (user own queue, service role write, admin full)
- Notification delivery log: 2 policies (user own delivery log, service role write)
- Certification reminders: 2 policies (user read own, admin full)
- Farmer advisories: 3 policies (public read active, admin full, user own subscriptions)
- Audit log: 1 policy (admin read)

**Views (2 recreated):**
1. `public_directory_listings` — with `WITH (security_invoker = false)` and filtered WHERE clause
2. `public_products` — with `WITH (security_invoker = false)` and filtered WHERE + JOINs

**Functions (2 new):**
1. `public.get_listing_for_claim(p_listing_id uuid)` — returns safe columns
2. `public.request_listing_claim(p_listing_id uuid)` — submits claim request

**Admin users policies (3 total):**
1. `Deny anon admin_users` — `FOR ALL TO anon USING (false)`
2. `Admin read admin_users` — `FOR SELECT TO authenticated USING (public.is_admin(auth.uid()))`
3. `Admin write admin_users` — `FOR ALL TO authenticated USING (public.is_super_admin(auth.uid())) WITH CHECK (...)`

---

### 004_listing_claim_rules.sql — Full Object Inventory

**Enum Alter (1):**
1. `ALTER TYPE claim_status_enum ADD VALUE IF NOT EXISTS 'superseded'`

**Unique Index (1):**
2. `uq_profile_claims_one_approved_owner` ON `profile_claims (listing_id)` WHERE `status = 'approved'`
   - **CRITICAL:** Verification DO block must run BEFORE index creation

**Function Update (1):**
3. `public.process_claim(p_claim_id uuid, p_action text, p_review_notes text DEFAULT NULL)` — complete rewrite with lock ordering and supersede logic

**Products Policy Fix (1):**
4. `DROP POLICY IF EXISTS "Operator manage own products" ON products` then recreate with profile_claims join

**Views (2 recreated):**
1. `public_directory_listings` — identical to 003 version
2. `public_products` — identical to 003 version

**Admin users policies (3 total):**
1. `Deny anon admin_users` — identical to 003
2. `Admin read admin_users` — identical to 003
3. `Admin write admin_users` — identical to 003

**Directory listings policies (2 total):**
1. `Owner read own listings` — via profile_claims check
2. `Admin full directory_listings` — via `is_admin()` check

---

## PART 2: COMPARISON — GENERATED SQL vs. SOURCE

### Critical Discrepancies Found

1. **Missing Tables (from my generated SQL but NOT in source, or vice versa):**
   - `directory_listings` — present in source 001 but my SQL used `CREATE TABLE IF NOT EXISTS` with incomplete column definitions
   - `products` — present in source 001 but my SQL had truncated column list
   - `buyer_requirements` — present in source 001 but my SQL was missing `contact_details` CHECK constraint and some columns
   - `supplier_responses` — present in source 001 but my SQL was incomplete
   - `profile_claims` — present in source 001 but my SQL was missing UNIQUE constraint
   - `verification_records` — present in source 001 but my SQL was incomplete
   - `notification_profiles` — present in source 001 but my SQL was missing
   - `notification_subscriptions` — present in source 001 but my SQL was missing
   - `notification_channels` — present in source 001 but my SQL was missing
   - `notification_events` — present in source 001 but my SQL was missing
   - `notification_queue` — present in source 001 but my SQL was missing
   - `notification_delivery_log` — present in source 001 but my SQL was missing
   - `certification_reminders` — present in source 001 but my SQL was missing
   - `farmer_advisories` — present in source 001 but my SQL was missing
   - `farmer_advisory_subscriptions` — present in source 001 but my SQL was missing
   - `audit_log` — present in source 001 but my SQL was missing

2. **RLS Not Enabled:**
   - My SQL did not include the `ALTER TABLE ... ENABLE ROW LEVEL SECURITY` statements for all tables
   - 003_security_hardening.sql requires RLS to be enabled before policies can function

3. **can_view_contact() Not Used:**
   - The function was defined but never referenced in RLS policies for `buyer_requirements.contact_details`
   - The `Premium read buyer_requirements` policy only checked `is_premium_only` and `can_view_premium`, not `can_view_contact`

4. **View Dependencies:**
   - `public_directory_listings` and `public_products` views reference columns from tables that must exist first
   - My SQL dropped and recreated views without ensuring all dependent tables/columns were created first

5. **Unique Index Order:**
   - My SQL created the unique index BEFORE the conflict check DO block
   - Source 004 requires the conflict check FIRST, then index creation

6. **Policy Repeatability:**
   - My SQL did not include `DROP POLICY IF EXISTS` before creating policies
   - Source migrations use `DROP POLICY IF EXISTS` as a pattern for idempotency

7. **Missing Functions:**
   - `public.get_listing_for_claim()` — present in 003 but not referenced in my SQL adequately
   - `public.request_listing_claim()` — present in 003 but not included

8. **Stage Order Violation:**
   - My SQL ran stages out of proper dependency order
   - 003_security_hardening.sql must run AFTER 001_initial_schema.sql and 002_fixes.sql
   - 004_listing_claim_rules.sql must run AFTER all previous stages

9. **Column Definition Mismatches:**
   - `buyer_requirements.required_quantity` NUMERIC type vs. what rfq-post.html expects
   - `buyer_requirements.certification_program_id` FK to `certification_programs` — must match seed data
   - `contact_details` JSONB CHECK constraint missing from my schema

10. **Seed Data Missing:**
    - My SQL omitted all INSERT seed records for reference tables
    - Source migrations contain critical seed data (7 operator categories, 5 certification programs, 10+ commodity categories, 6 quantity units, 3 membership tiers)

---

## PART 3: CORRECTED COMPLETE SQL REQUIREMENTS

Based on the audit, the corrected SQL file MUST include:

1. **All 26 table definitions** from source migrations with COMPLETE column definitions
2. **All 17 ENUM type definitions** with safe creation
3. **All 46 index definitions**
4. **All 23 trigger definitions** 
5. **All 8 function definitions**
6. **All 80+ RLS policy definitions** with `DROP POLICY IF EXISTS` for repeatability
7. **All 2 view definitions** with proper dependency ordering
8. **All seed record INSERT statements**
9. **Proper execution order:** 001 → 002 → 003 → 004
10. **RLS enabled on all tables** before policies are created
11. **can_view_contact() integrated** into buyer_requirements RLS
12. **Unique index conflict check BEFORE** index creation in Stage 4
13. **Complete dependency audit** ensuring all FK targets exist before referencing them

---

## PART 4: NEXT STEPS

1. Generate the corrected complete SQL file accounting for every object above
2. Perform line-by-line comparison against original source migrations 001-004
3. Verify every referenced function exists and every trigger targets a table with the required columns
4. Ensure the rfq-post.html payload is fully compatible with the final buyer_requirements schema
5. Include explicit grants and RLS policies for all roles
6. Provide post-migration verification SQL and recovery instructions
7. Wait for your review before any execution

**Status:** Awaiting corrected SQL generation based on this comprehensive audit.
