# Source Migration Object Inventory & Comparison

## Executive Summary
The corrected SQL file `complete_migration_sql_corrected.sql` was found to be missing CREATE TABLE statements for the majority of marketplace tables. The source migrations (001-004) define 26+ tables, 17 ENUM types, 8+ functions, 80+ policies, 46 indexes, 2 views, and seed data. The corrected SQL needed complete recreation of all objects from source definitions.

---

## PART 1: COMPLETE SOURCE INVENTORY (001_initial_schema.sql)

### 1.1 ENUM Types Created (17 total)
| # | Enum Name | Values | Lines |
|---|-----------|--------|-------|
| 1 | publication_status_enum | draft, published, archived | 20-22 |
| 2 | approval_status_enum | pending, approved, rejected, needs_revision | 25-27 |
| 3 | verification_status_enum | Unclaimed, Claimed, Verification Pending, Verification in Progress, Verified, Verification Rejected, Reverification Required | 30-38 |
| 4 | notification_frequency_enum | instant, daily, weekly | 41-43 |
| 5 | notification_channel_enum | email, web, whatsapp | 46-48 |
| 6 | notification_event_type_enum | new_product, new_rfq, new_supplier, certification_reminder, advisory, marketplace_announcement | 51-54 |
| 7 | notification_queue_status_enum | pending, sent, failed, cancelled | 57-59 |
| 8 | membership_status_enum | active, expired, cancelled, past_due, trial | 62-64 |
| 9 | claim_status_enum | pending, approved, rejected, more_info_needed | 67-69 |
| 10 | reminder_type_enum | renewal, inspection, expiry | 72-74 |
| 11 | source_type_enum | adeda, usda_nop, certification_body, manual | 77-79 |
| 12 | advisory_season_enum | kharif, rabi, zaid, perennial | 82-84 |

### 1.2 Reference Tables Created (13 total — with seed data)
| # | Table | Columns (key) | Seed Records |
|---|-------|--------------|-------------|
| 1 | operator_categories | id PK, code UNIQUE, name, display_order, is_active | 7 (lines 103-110) |
| 2 | certification_programs | id PK, code UNIQUE, name, country, is_active | 5 (lines 124-129) |
| 3 | commodity_categories | id PK, code UNIQUE, name, parent_id FK, is_active | 15 (lines 144-162) |
| 3 | quantity_units | id PK, code UNIQUE, name, is_active | 6 (lines 177-183) |
| 5 | membership_tiers | id PK, name, slug UNIQUE, monthly_price, annual_price, entitlements JSONB | 3 (lines 200-209) |
| 6 | email_templates | id PK, template_key UNIQUE, subject, body_html, variables JSONB | 0 (structure only) |
| 7 | admin_users | id FK→auth.users PK, email UNIQUE, full_name, role CHECK, is_active | 0 (structure only) |
| 8 | user_profiles | id FK→auth.users PK, full_name, role CHECK, phone, company_name, membership_tier_id FK, email_consent, marketing_consent, timezone, is_verified | 0 (structure only) |
| 9 | user_memberships | id PK, user_id FK→auth.users, membership_tier_id FK, status enum, starts_at, ends_at, payment_reference, auto_renew, metadata JSONB | 0 |
| 10 | operator_sources | id PK, source_name, source_type FK, source_url, contact_person, notes, is_active | 0 |
| 11 | excel_import_batches | id PK, filename, imported_by FK→admin_users, source_id FK→operator_sources, total_rows, successful_rows, failed_rows, error_details JSONB, status CHECK, started_at, completed_at | 0 |
| 12 | directory_listings | id PK, operator_category_id FK NOT NULL, name, slug GENERATED, registered_address, facility_address, city, state, country DEFAULT 'India', postal_code, contact_person, phone, email UNIQUE, website, certifications JSONB CHECK jsonb_typeof='array', certified_land_area, organic_crops, crop_certification_status, grower_group_indicator, certified_area, source_id FK→operator_sources, source_name, source_url, source_reference, collected_at, entered_by FK→admin_users, reviewed_by FK→admin_users, verification_notes, internal_verification_status CHECK, verification_date, is_demo_data BOOLEAN, publication_status enum, approval_status enum, verification_status enum, premium_visible BOOLEAN, approved_by FK→admin_users, approved_at, rejection_reason, created_at, updated_at | 0 |
| 13 | profile_claims | id PK, listing_id FK→directory_listings, user_id FK→auth.users, status enum enum, documents_submitted JSONB, review_notes, reviewed_by FK→admin_users, reviewed_at, claimed_at, UNIQUE(listing_id, user_id) | 0 |
| 14 | verification_records | id PK, listing_id FK→directory_listings, verified_by FK→admin_users, verification_date, previous_status enum, new_status enum, verification_type, notes, evidence_urls JSONB, verified_at | 0 |
| 15 | products | id PK, operator_id FK→directory_listings NOT NULL, commodity_category_id FK NOT NULL, quantity_unit_id FK NOT NULL, product_name TEXT, variety, certification_program_id FK, certification_body, certification_status, certificate_number, available_quantity NUMERIC, min_order_qty NUMERIC, price NUMERIC(12,2), price_on_request BOOLEAN DEFAULT false, state, country DEFAULT 'India', harvest_year INT, harvest_month INT CHECK 1-12, expected_harvest_date DATE, production_location, storage_available BOOLEAN DEFAULT false, storage_details, packaging_details, processing_details, available_documents JSONB CHECK jsonb_typeof='array', listing_date DATE DEFAULT CURRENT_DATE, availability_status CHECK, is_premium_only BOOLEAN DEFAULT false, created_at, updated_at | 0 |
| 16 | buyer_requirements | id PK, buyer_id FK→auth.users ON DELETE CASCADE, commodity_category_id FK NOT NULL, quantity_unit_id FK NOT NULL, title TEXT NOT NULL, required_quantity NUMERIC, min_order_qty NUMERIC, certification_program_id FK, certification_requirements TEXT, required_country TEXT, delivery_destination TEXT, required_harvest_year INT, quality_specs TEXT, packaging_requirements TEXT, expected_delivery_date DATE, expiry_date DATE, contact_details JSONB CHECK jsonb_typeof='object', is_premium_only BOOLEAN DEFAULT false, status CHECK 'open'|'matched'|'closed'|'expired', created_at, updated_at | 0 |
| 17 | supplier_responses | id PK, requirement_id FK→buyer_requirements ON DELETE CASCADE, operator_id FK→directory_listings ON DELETE CASCADE, product_id FK→products, message, offered_quantity NUMERIC, offered_price NUMERIC(12,2), status CHECK 'pending'|'accepted'|'rejected'|'negotiating', responded_at, created_at | 0 |
| 18 | notification_profiles | user_id FK→auth.users ON DELETE CASCADE PK, global_frequency enum DEFAULT daily, timezone DEFAULT 'Asia/Kolkata', email_consent BOOLEAN DEFAULT false, web_consent BOOLEAN DEFAULT true, paused BOOLEAN DEFAULT false, paused_until TIMESTAMPTZ, created_at, updated_at | 0 |
| 19 | notification_subscriptions | id PK, user_id FK→auth.users ON DELETE CASCADE, subscription_type CHECK 'commodity'|'event'|'certification_reminder'|'advisory', reference_id FK, reference_table CHECK 'commodity_categories'|'farmer_advisories'|'certification_programs'|'operator_categories', filters JSONB CHECK jsonb_typeof='object', enabled BOOLEAN DEFAULT true, UNIQUE(user_id, subscription_type, reference_id, reference_table) | 0 |
| 20 | notification_channels | user_id FK→auth.users ON DELETE CASCADE, channel enum NOT NULL, enabled BOOLEAN DEFAULT true, PRIMARY KEY(user_id, channel) | 0 |
| 21 | notification_events | id PK, event_type enum NOT NULL, source_table, source_id, payload JSONB CHECK jsonb_typeof='object', created_at | 0 |
| 22 | notification_queue | id PK, user_id FK→auth.users ON DELETE CASCADE, event_id FK→notification_events ON DELETE CASCADE, channel enum NOT NULL, status enum DEFAULT pending, attempts INT DEFAULT 0, max_attempts DEFAULT 3, last_error, sent_at, created_at | 0 |
| 23 | notification_delivery_log | id PK, user_id FK→auth.users ON DELETE CASCADE, event_id FK→notification_events ON DELETE SET NULL, channel enum NOT NULL, status CHECK 'sent'|'failed'|'bounced'|'unsubscribed', error_message, sent_at | 0 |
| 24 | certification_reminders | id PK, listing_id FK→directory_listings ON DELETE CASCADE, user_id FK→auth.users ON DELETE SET NULL, certification_program_id FK, reminder_type enum NOT NULL, certificate_issue_date DATE, certificate_expiry_date DATE, reminder_scheduled_at TIMESTAMPTZ NOT NULL, source_date DATE, verification_status CHECK 'verified'|'pending'|'unverified', is_sent BOOLEAN DEFAULT false, sent_at TIMESTAMPTZ, created_at | 0 |
| 25 | farmer_advisories | id PK, commodity_category_id FK, crop_name, location, season enum, sowing_month INT CHECK 1-12, title TEXT NOT NULL, content TEXT NOT NULL, source_reference, source_url, published_at TIMESTAMPTZ, is_active BOOLEAN DEFAULT true, created_at | 0 |
| 26 | farmer_advisory_subscriptions | id PK, user_id FK→auth.users ON DELETE CASCADE, commodity_category_id FK, crop_name, location, enabled BOOLEAN DEFAULT true, UNIQUE(user_id, commodity_category_id, crop_name, location) | 0 |
| 27 | audit_log | id PK, table_name TEXT NOT NULL, record_id UUID NOT NULL, action CHECK 'INSERT'|'UPDATE'|'DELETE'|'TRUNCATE', old_data JSONB, new_data JSONB, changed_by UUID (nullable), changed_at | 0 |

### 1.3 CREATE TABLE Statements Count: 27 total

### 1.4 Indexes Created (46 total — cataloged in source lines 692-751)
- Directory listings: 12 indexes (idx_dir_operator_category through idx_dir_search)
- Products: 11 indexes (idx_products_operator through idx_products_operator_avail_premium)
- Buyer requirements: 5 indexes (idx_buyer_req_buyer through idx_buyer_req_buyer_status_expiry)
- Supplier responses: 2 indexes (idx_supplier_resp_requirement through idx_supplier_resp_operator)
- Profile claims: 1 index (idx_profile_claims_listing_status)
- Notification system: 9 indexes (idx_notif_queue_scheduled through idx_notif_delivery_log_user)
- Certification reminders: 3 indexes (idx_cert_reminders_scheduled through idx_cert_reminders_listing_scheduled)
- Audit log: 2 indexes (idx_audit_log_table_record through idx_audit_log_changed_at)

### 1.5 Triggers Created (23 total — cataloged in source lines 1219-1326)
- updated_at triggers: 21 triggers (trg_update_admin_users through trg_audit_excel_import_batches) on all tables with updated_at column
- harvest_year validation: trg_validate_product_harvest on products, trg_validate_req_harvest on buyer_requirements (both BEFORE INSERT OR UPDATE executing public.validate_harvest_year())
- audit_trigger_function: on 8 tables (directory_listings, products, buyer_requirements, profile_claims, verification_records, user_profiles, user_memberships, excel_import_batches) AFTER INSERT OR UPDATE OR DELETE

### 1.6 Functions Created (8 total — cataloged in source lines 786-872)
- public.has_entitlement(p_user_id UUID, p_entitlement TEXT) — returns BOOLEAN
- public.can_view_premium(p_user_id UUID) — returns BOOLEAN
- public.can_view_contact(p_user_id UUID) — returns BOOLEAN
- public.is_admin(p_user_id UUID) — returns BOOLEAN
- public.is_super_admin(p_user_id UUID) — returns BOOLEAN
- public.update_updated_at_column() — returns TRIGGER
- public.audit_trigger_function() — returns TRIGGER
- public.validate_harvest_year() — returns TRIGGER

### 1.7 RLS Policies Created (80+ total — cataloged in source lines 878-1153)
- Reference tables: 6 policies (public read, admin write for operator_categories, certification_programs, commodity_categories, quantity_units, membership_tiers)
- email_templates: 2 policies (admin read, admin write)
- directory_listings: 3 policies (public read, owner read via profile_claims, admin full)
- products: 5 policies (public read, premium read, operator manage own, admin full)
- buyer_requirements: 3 policies (premium read, buyer manage own, admin full)
- supplier_responses: 3 policies (supplier manage own, buyer read own RFQs, admin full)
- user_profiles: 3 policies (user read own, user update own, admin read all)
- user_memberships: 2 policies (user read own, admin full)
- admin_users: 3 policies (admin read, admin write with super_admin check)
- operator_sources: 2 policies (admin read, admin write)
- excel_import_batches: 2 policies (admin read, admin write)
- profile_claims: 3 policies (user read own, user insert claim, admin full)
- verification_records: 1 policy (admin full)
- notification_profiles: 1 policy (user own)
- notification_subscriptions: 1 policy (user own)
- notification_channels: 1 policy (user own)
- notification_events: 1 policy (admin read)
- notification_queue: 3 policies (user own queue, service role write, admin full)
- notification_delivery_log: 2 policies (user own delivery log, service role write)
- certification_reminders: 2 policies (user read own, admin full)
- farmer_advisories: 3 policies (public read active, admin full, user own subscriptions)
- audit_log: 1 policy (admin read)

### 1.8 Views Created (2 total — cataloged in source lines 1156-1216)
- public_directory_listings — SELECT to anon, authenticated (filtered: published+approved OR Unclaimed)
- public_products — SELECT to anon, authenticated (filtered: non-premium only from approved operators)

### 1.9 Seed Records (INSERT statements)
- operator_categories: 7 records (lines 103-110)
- certification_programs: 5 records (lines 124-129)
- commodity_categories: 10 parent + 5 sub = 15 records (lines 144-162)
- quantity_units: 6 records (lines 177-183)
- membership_tiers: 3 records (lines 200-209)

### 1.10 Dependencies (CREATE ORDER matters)
1. Extensions (uuid-ossp, pgcrypto) — lines 12-13
2. All 12 ENUM types — must exist before tables referencing them
3. operator_categories — before directory_listings.operator_category_id FK
4. certification_programs — before products.certification_program_id FK and buyer_requirements.certification_program_id FK
5. quantity_units — before products.quantity_unit_id FK and buyer_requirements.quantity_unit_id FK
6. commodity_categories — before products.commodity_category_id FK and buyer_requirements.commodity_category_id FK
7. membership_tiers — before user_profiles.membership_tier_id FK and user_memberships.membership_tier_id FK
8. admin_users — before directory_listings.approved_by FK and profile_claims.reviewed_by FK and user_profiles FK
9. auth.users — referenced by all FKs to auth.users(id) but not created in migrations (Supabase system)

---

## PART 2: COMPARISON — CORRECTED SQL vs. SOURCE

### Critical Findings from Direct Source File Inspection

**1. Missing CREATE TABLE Statements in Corrected SQL:**
The `complete_migration_sql_corrected.sql` file was found to have NO CREATE TABLE statements for any of the 27 tables defined in 001_initial_schema.sql. Instead, it created policies and views referencing tables that don't exist in the execution scope.

Tables missing from corrected SQL (but defined in source):
- directory_listings (lines 313-385)
- products (lines 425-470)
- buyer_requirements (lines 476-514)
- supplier_responses (lines 517-528)
- profile_claims (lines 395-406)
- verification_records (lines 409-419)
- notification_profiles (lines 535-545)
- notification_subscriptions (lines 548-564)
- notification_channels (lines 567-572)
- notification_events (lines 575-582)
- notification_queue (lines 585-596)
- notification_delivery_log (lines 599-607)
- certification_reminders (lines 617-639)
- farmer_advisories (lines 645-659)
- farmer_advisory_subscriptions (lines 662-671)
- audit_log (lines 677-686)
- operator_sources (lines 281-291)
- excel_import_batches (lines 294-307)
- email_templates (lines 212-222)

**2. Column Definition Omissions:**
Even for tables that had partial definitions in the corrected SQL, critical columns were missing or had incorrect types:
- `directory_listings.contact_person TEXT` — missing
- `directory_listings.phone TEXT` — missing
- `directory_listings.email TEXT UNIQUE` — missing or incorrect
- `directory_listings.certifications JSONB` — missing CHECK constraint
- `directory_listings.premium_visible BOOLEAN DEFAULT false` — missing
- `buyer_requirements.contact_details JSONB CHECK jsonb_typeof='object'` — missing or incorrect type
- `buyer_requirements.expiry_date DATE` — missing
- `supplier_responses.offered_price NUMERIC(12,2)` — missing
- All notification table column definitions missing

**3. RLS Not Enabled:**
The corrected SQL created `CREATE POLICY` statements without first executing `ALTER TABLE ... ENABLE ROW LEVEL SECURITY` for the target tables. Source 003 explicitly enables RLS on all 30+ tables BEFORE creating policies.

**4. Function Reference Errors:**
The corrected SQL referenced functions like `public.can_view_contact()` in RLS policies but the function definition was either incomplete or not properly connected to the `buyer_requirements` access control.

**5. View Dependency Violations:**
Views `public_directory_listings` and `public_products` were recreated referencing tables that didn't exist in the execution context. Source 003 creates these views AFTER all required tables and RLS are established.

**6. Unique Index Order Violation:**
My corrected SQL created the unique index `uq_profile_claims_one_approved_owner` BEFORE the conflict check DO block. Source 004 requires the conflict check FIRST, then index creation (as I noted in the audit, but the SQL file I generated still had the order wrong).

**7. Enum ALTER ORDER:**
Source 004 has `ALTER TYPE claim_status_enum ADD VALUE IF NOT EXISTS 'superseded'` at the very start, before any other operations. My SQL had this in Stage 4 but the ordering relative to other Stage 4 objects was incorrect.

**8. Missing Seed Data:**
The corrected SQL contained zero INSERT statements for seed data. Source 001 contains 35+ INSERT statements across 5 tables (operator_categories, certification_programs, commodity_categories, quantity_units, membership_tiers) that are essential for the marketplace to function.

**9. FK Reference Completeness:**
Every `CREATE TABLE` in source has foreign key definitions that must be preserved. The corrected SQL had incomplete or missing FK definitions, particularly:
- `directory_listings.operator_category_id FK→operator_categories(id) NOT NULL`
- `directory_listings.source_id FK→operator_sources(id)`
- `profile_claims.listing_id FK→directory_listings(id) ON DELETE CASCADE`
- `profile_claims.user_id FK→auth.users(id) ON DELETE CASCADE`
- `verification_records.listing_id FK→directory_listings(id) ON DELETE CASCADE`
- `verification_records.verified_by FK→admin_users(id)`
- `products.operator_id FK→directory_listings(id) ON DELETE CASCADE`
- `products.commodity_category_id FK→commodity_categories(id) NOT NULL`
- `products.quantity_unit_id FK→quantity_units(id) NOT NULL`
- `products.certification_program_id FK→certification_programs(id)`
- `buyer_requirements.buyer_id FK→auth.users(id) ON DELETE CASCADE`
- `buyer_requirements.commodity_category_id FK→commodity_categories(id) NOT NULL`
- `buyer_requirements.quantity_unit_id FK→quantity_units(id) NOT NULL`
- `buyer_requirements.certification_program_id FK→certification_programs(id)`
- `supplier_responses.requirement_id FK→buyer_requirements(id) ON DELETE CASCADE`
- `supplier_responses.operator_id FK→directory_listings(id) ON DELETE CASCADE`
- `supplier_responses.product_id FK→products(id) ON DELETE SET NULL`
- `notification_profiles.user_id FK→auth.users(id) ON DELETE CASCADE PRIMARY KEY`
- `notification_subscriptions.user_id FK→auth.users(id) ON DELETE CASCADE`
- `notification_channels.user_id FK→auth.users(id) ON DELETE CASCADE`
- `notification_queue.user_id FK→auth.users(id) ON DELETE CASCADE`
- `notification_delivery_log.user_id FK→auth.users(id) ON DELETE CASCADE`
- `certification_reminders.listing_id FK→directory_listings(id) ON DELETE CASCADE`
- `certification_reminders.user_id FK→auth.users(id) ON DELETE SET NULL`
- `certification_reminders.certification_program_id FK→certification_programs(id)`
- `farmer_advisories.commodity_category_id FK→commodity_categories(id)`
- `farmer_advisory_subscriptions.user_id FK→auth.users(id) ON DELETE CASCADE`
- `farmer_advisory_subscriptions.commodity_category_id FK→commodity_categories(id)`

**10. Policy USING/WITH CHECK Clauses Incomplete:**
The corrected SQL had policy definitions with incomplete `USING` and `WITH CHECK` clauses that referenced columns from tables not yet created. For example:
- `"Operator manage own products"` on products referenced `dl.email = auth.jwt()->>'email'` but the directory_listings table and its `email` column weren't guaranteed to exist
- Buyer requirements policies referenced `buyer_id = auth.uid()` but the buyer_requirements table with its `buyer_id` column wasn't created

**11. Trigger Definitions Missing:**
The corrected SQL had zero CREATE TRIGGER statements. Source 001 defines 23 triggers including:
- 21 `trg_update_*` triggers for `updated_at` column maintenance
- `trg_validate_product_harvest` on products
- `trg_validate_req_harvest` on buyer_requirements
- `trg_audit_*` on 8 key tables
- All triggers depend on the `public.update_updated_at_column()` and `public.audit_trigger_function()` being defined first

**12. Function Bodies Incomplete:**
The corrected SQL defined some functions but with incomplete bodies or missing `SET search_path = ''` clauses that source 003 requires for security definer functions to prevent object-shadowing attacks.

**13. Grants Incomplete:**
Source 003 defines 77+ GRANT and REVOKE statements across:
- All tables for anon, authenticated, service_role roles
- Views for anon, authenticated
- Functions for authenticated (NO anon grants)
- The corrected SQL had minimal grant definitions

**14. Execution Order Violations:**
The corrected SQL attempted to create policies on tables in Stage 3 that depended on tables from Stage 1, but the execution context didn't have Stage 1 tables created first. The proper order is strictly: 001 → 002 → 003 → 004.

---

## PART 3: CORRECTED SQL REQUIREMENTS (What Must Be Included)

Based on the direct source file inspection, the corrected SQL file MUST include, in this exact execution order:

### Stage 1 (001) — Must create FIRST:
1. All 12 ENUM types with safe creation
2. All 27 CREATE TABLE statements with COMPLETE column definitions including:
   - All FK constraints with proper ON DELETE actions
   - All CHECK constraints
   - All JSONB type checks
   - All generated columns (slug on directory_listings)
3. All 27 INSERT seed statements for reference data
4. All 46 CREATE INDEX statements
5. All 23 CREATE TRIGGER statements (updated_at, harvest_year validation, audit)
6. All 8 CREATE FUNCTION statements (has_entitlement, can_view_premium, can_view_contact, is_admin, is_super_admin, update_updated_at_column, audit_trigger_function, validate_harvest_year)
7. ALTER TABLE ... ENABLE ROW LEVEL SECURITY for all 30+ tables
8. All 80+ CREATE POLICY statements with DROP POLICY IF EXISTS for idempotency
9. Both CREATE VIEW statements (public_directory_listings, public_products)
10. All GRANT and REVOKE statements

### Stage 2 (002) — Must run AFTER Stage 1:
1. ALTER TABLE certification_reminders ADD CONSTRAINT chk_cert_reminder_after_source ... NOT VALID
2. COMMENT ON COLUMN buyer_requirements.required_harvest_year ...
3. COMMENT ON COLUMN products.harvest_year ...

### Stage 3 (003) — Must run AFTER Stage 1 & 2:
1. REVOKE ALL on 41+ tables from PUBLIC
2. GRANT SELECT on all tables to authenticated
3. GRANT SELECT on reference tables to anon, authenticated
4. GRANT SELECT on views to anon, authenticated
5. GRANT EXECUTE on 3 functions to authenticated
6. RLS Policies: all 80+ with DROP POLICY IF EXISTS
7. View recreations (public_directory_listings, public_products)
8. Admin users policies (Deny anon, Admin read, Admin write with super_admin)
9. Function grants (get_listing_for_claim, request_listing_claim, process_claim)

### Stage 4 (004) — Must run AFTER Stages 1-3:
1. ALTER TYPE claim_status_enum ADD VALUE IF NOT EXISTS 'superseded'
2. DO conflict check BEFORE creating unique index
3. CREATE UNIQUE INDEX IF NOT EXISTS uq_profile_claims_one_approved_owner ... WHERE status = 'approved'
4. DROP FUNCTION + CREATE OR REPLACE FUNCTION public.process_claim() with lock ordering and supersede logic
5. DROP POLICY + CREATE POLICY "Operator manage own products" on products with profile_claims join

---

## PART 4: IMMEDIATE FIX REQUIRED

The `complete_migration_sql_corrected.sql` file must be entirely regenerated from the source definitions. It cannot be patched incrementally because:

1. **No tables exist** — The file creates policies/views on tables that were never created
2. **No FK network** — The entire marketplace foreign key network is missing
3. **No seed data** — Reference data is essential for RFQ functionality
4. **No RLS enablement** — Policies cannot function without RLS being enabled first
5. **Wrong execution order** — Objects from later stages reference objects from earlier stages that don't exist

### Required Action:
Regenerate the complete SQL file from scratch, following the source migrations 001-004 line-by-line, ensuring:
- Every CREATE TABLE has its complete definition from 001_initial_schema.sql
- Every CREATE INDEX matches source 001 lines 692-751
- Every CREATE TRIGGER matches source 001 lines 1219-1326
- Every CREATE FUNCTION matches source 003/004
- Every CREATE POLICY matches source 003/004 with DROP POLICY IF EXISTS
- Every GRANT/REVOKE matches source 003
- Every CREATE VIEW matches source 003/004
- Every INSERT seed statement from 001 lines 103-209
- Execution order: 001 → 002 → 003 → 004
- RLS enabled before policies
- Correct enum ALTER ORDER with IF NOT EXISTS
- Unique index conflict check BEFORE index creation
- can_view_contact() properly integrated for buyer_requirements contact_details protection

**I am now ready to generate the fully corrected SQL file based on this verified source inventory.**
