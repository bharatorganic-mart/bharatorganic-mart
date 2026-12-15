# Phase 3.5 — Role Integrity Fix Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Apply the three-layer role integrity fix (column-level privileges, BEFORE UPDATE trigger, admin RPC, signup trigger fix) to local Supabase, verify with test matrix, prepare for production deployment.

**Architecture:** Three-layer defense combining PostgreSQL column-level GRANT/REVOKE (primary), BEFORE UPDATE trigger with SECURITY DEFINER (defense-in-depth), and SECURITY DEFINER admin RPC for authorized operations. Signup trigger hardened to reject admin/super_admin from metadata.

**Tech Stack:** PostgreSQL 15+ (Supabase), plpgsql, Supabase local development, Vitest for unit tests, Playwright for E2E.

**Spec:** `docs/PHASE_3_4_ROLE_REMEDIATION_DESIGN.md` (final corrected design)

## Global Constraints

- **No production Supabase changes** without explicit user approval (CLAUDE.md §6)
- **All SQL marked UNEXECUTED** until explicit approval
- **Preserve all existing uncommitted changes** (CLAUDE.md §7)
- **No destructive Git commands** without approval (CLAUDE.md §7)
- **TDD mandatory** — write tests first, watch them fail, then implement (CLAUDE.md §3.3)
- **Security review mandatory** after significant feature implementation (CLAUDE.md §4)
- **Rollback strategy required** for every database change (CLAUDE.md §6)

## Review Focus

| Input / Condition | Expected Behavior |
|-------------------|-------------------|
| Regular user calls `UPDATE user_profiles SET role='admin' WHERE id=auth.uid()` | ERROR — column privilege or trigger blocks |
| Regular user calls `UPDATE user_profiles SET is_verified=true WHERE id=auth.uid()` | ERROR — column privilege or trigger blocks |
| Regular user calls `UPDATE user_profiles SET full_name='X' WHERE id=auth.uid()` | SUCCESS — user-editable column |
| Admin calls `supabase.rpc('admin_update_user_profile', {p_user_id: '...', p_role: 'admin'})` | SUCCESS — admin RPC bypasses restrictions |
| Non-admin calls admin RPC with any params | ERROR — 'Admin authorization required' |
| Signup with `role: 'admin'` in metadata | Role stored as 'operator' |
| Signup with `role: 'farmer'` in metadata | Role stored as 'operator' (CHECK constraint) |
| Signup with `role: 'buyer'` in metadata | Role stored as 'buyer' |
| SECURITY DEFINER function attempts to UPDATE role bypassing REVOKE | BLOCKED by BEFORE UPDATE trigger |

---

### Task 1: Create Migration File 005_role_integrity_fix.sql

**Files:**
- Create: `supabase/migrations/005_role_integrity_fix.sql`
- Test: `tests/unit/migration_005.test.js` (to be created)

**Interfaces:**
- Consumes: Design from `docs/PHASE_3_4_ROLE_REMEDIATION_DESIGN.md`
- Produces: Migration file ready for local Supabase application

- [ ] **Step 1.1: Write the failing test for migration file structure**

```javascript
// tests/unit/migration_005.test.js
import { readFileSync } from 'fs';
import { resolve } from 'path';

test('migration 005 contains column REVOKE/GRANT statements', () => {
  const sql = readFileSync(resolve('supabase/migrations/005_role_integrity_fix.sql'), 'utf-8');
  expect(sql).toContain('REVOKE UPDATE (role, is_verified) ON public.user_profiles FROM authenticated');
  expect(sql).toContain('GRANT UPDATE (full_name');
  expect(sql).toContain('phone');
  expect(sql).toContain('company_name');
  expect(sql).toContain('membership_tier_id');
  expect(sql).toContain('email_consent');
  expect(sql).toContain('marketing_consent');
  expect(sql).toContain('timezone');
});
```

- [ ] **Step 1.2: Run test to verify it fails**

Run: `npm test tests/unit/migration_005.test.js`
Expected: FAIL — file does not exist

- [ ] **Step 1.3: Create migration file `supabase/migrations/005_role_integrity_fix.sql`**

Create the complete migration file from the design document (Section 6). The file must contain:
1. Column-level privilege restrictions (REVOKE then GRANT)
2. BEFORE UPDATE trigger function `enforce_profile_integrity()` and trigger
3. Admin RPC function `admin_update_user_profile()` with SECURITY DEFINER
4. Updated `handle_new_user()` signup trigger
5. All functions with `SET search_path = ''` and schema-qualified references
6. Proper GRANT EXECUTE on admin RPC

- [ ] **Step 1.4: Run test to verify it passes**

Run: `npm test tests/unit/migration_005.test.js`
Expected: PASS — migration file contains all required statements

- [ ] **Step 1.5: Write additional test for trigger function structure**

```javascript
test('migration 005 contains BEFORE UPDATE trigger with admin bypass', () => {
  const sql = readFileSync(resolve('supabase/migrations/005_role_integrity_fix.sql'), 'utf-8');
  expect(sql).toContain('CREATE OR REPLACE FUNCTION public.enforce_profile_integrity()');
  expect(sql).toContain('SECURITY DEFINER');
  expect(sql).toContain('SET search_path = \'\'');
  expect(sql).toContain('public.is_admin(auth.uid())');
  expect(sql).toContain('IS DISTINCT FROM');
  expect(sql).toContain('RAISE EXCEPTION');
  expect(sql).toContain('trg_enforce_profile_integrity');
  expect(sql).toContain('BEFORE UPDATE ON public.user_profiles');
});
```

- [ ] **Step 1.6: Write test for admin RPC structure**

```javascript
test('migration 005 contains admin RPC with proper authorization', () => {
  const sql = readFileSync(resolve('supabase/migrations/005_role_integrity_fix.sql'), 'utf-8');
  expect(sql).toContain('CREATE OR REPLACE FUNCTION public.admin_update_user_profile(');
  expect(sql).toContain('SECURITY DEFINER');
  expect(sql).toContain('SET search_path = \'\'');
  expect(sql).toContain('public.is_admin(auth.uid())');
  expect(sql).toContain('RAISE EXCEPTION \'Admin authorization required\'');
  expect(sql).toContain('GRANT EXECUTE ON FUNCTION public.admin_update_user_profile');
});
```

- [ ] **Step 1.7: Write test for signup trigger fix**

```javascript
test('migration 005 contains hardened signup trigger', () => {
  const sql = readFileSync(resolve('supabase/migrations/005_role_integrity_fix.sql'), 'utf-8');
  expect(sql).toContain('CREATE OR REPLACE FUNCTION public.handle_new_user()');
  expect(sql).toContain('raw_user_meta_data->>\'role\'');
  expect(sql).toContain('admin');
  expect(sql).toContain('super_admin');
  expect(sql).toContain('operator');
  expect(sql).toContain('buyer');
});
```

- [ ] **Step 1.8: Run all migration structure tests**

Run: `npm test tests/unit/migration_005.test.js`
Expected: All PASS

- [ ] **Step 1.9: Commit migration file and tests**

```bash
git add supabase/migrations/005_role_integrity_fix.sql tests/unit/migration_005.test.js
git commit -m "feat: add migration 005 - role integrity fix (column privileges, trigger, admin RPC, signup trigger)"
```

---

### Task 2: Apply Migration to Local Supabase and Run Test Matrix

**Files:**
- Modify: Local Supabase database (via `supabase db reset` or migration apply)
- Test: `tests/integration/role_integrity.test.js` (to be created)

**Interfaces:**
- Consumes: Migration 005 from Task 1, local Supabase instance
- Produces: Verified test results for T1-T13

- [ ] **Step 2.1: Start local Supabase**

Run: `supabase start`
Expected: Local Supabase running with all prior migrations applied

- [ ] **Step 2.2: Apply migration 005**

Run: `supabase db reset` (or `supabase migration up` if already running)
Expected: Migration 005 applied successfully, no errors

- [ ] **Step 2.3: Write failing integration test for T1 — Buyer cannot self-promote**

```javascript
// tests/integration/role_integrity.test.js
import { createClient } from '@supabase/supabase-js';

const supabase = createClient(
  'http://127.0.0.1:54321',
  'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZS1kZW1vIiwicm9sZSI6ImFub24iLCJleHAiOjE5ODM4MTI5OTZ9.CRXP1A7WOeoJeXxjNni43kdQwgnWNReilDMblYTn_I0'
);

test('T1: Buyer cannot UPDATE role to admin', async () => {
  // Create test user
  const { data: auth } = await supabase.auth.signUp({
    email: 'test-buyer@example.com',
    password: 'password123',
    options: { data: { role: 'buyer', full_name: 'Test Buyer' } }
  });
  expect(auth.user).toBeDefined();

  // Sign in
  const { data: session } = await supabase.auth.signInWithPassword({
    email: 'test-buyer@example.com',
    password: 'password123'
  });
  expect(session.session).toBeDefined();

  // Attempt self-promotion
  const { error } = await supabase
    .from('user_profiles')
    .update({ role: 'admin' })
    .eq('id', session.session.user.id);

  expect(error).toBeDefined();
  expect(error.message).toMatch(/permission denied|Self-promotion not allowed|column.*role.*cannot be updated/i);
});
```

- [ ] **Step 2.4: Run test to verify it fails (before migration applied correctly)**

Run: `npm test tests/integration/role_integrity.test.js::T1`
Expected: FAIL — if migration not applied, may succeed incorrectly (vulnerability)

- [ ] **Step 2.5: Verify migration applied correctly by running test again**

Run: `npm test tests/integration/role_integrity.test.js::T1`
Expected: PASS — error thrown as expected

- [ ] **Step 2.6: Write remaining integration tests (T2-T13)**

```javascript
test('T2: Supplier cannot UPDATE role to super_admin', async () => { ... });
test('T3: User cannot UPDATE is_verified to true', async () => { ... });
test('T4: User CAN UPDATE full_name', async () => { ... });
test('T5: User cannot UPDATE other user profile', async () => { ... });
test('T6: Admin RPC can UPDATE user role to admin', async () => { ... });
test('T6b: Admin RPC can UPDATE is_verified', async () => { ... });
test('T7: Signup with role=admin stores as operator', async () => { ... });
test('T8: Signup with role=buyer stores as buyer', async () => { ... });
test('T8b: Signup with role=farmer stores as operator (CHECK constraint)', async () => { ... });
test('T9: Existing admin login works', async () => { ... });
test('T10: Admin dashboard operations work', async () => { ... });
test('T11: Unauthorized caller cannot invoke admin RPC', async () => { ... });
test('T12: SECURITY DEFINER function bypass blocked by trigger', async () => { ... });
test('T13: Concurrent admin updates serialized', async () => { ... });
```

- [ ] **Step 2.7: Run each test to verify it fails before fix verification**

Run: `npm test tests/integration/role_integrity.test.js::T2` through `T13`
Expected: Each test initially FAILS if not yet verified

- [ ] **Step 2.8: Run all integration tests to verify all pass**

Run: `npm test tests/integration/role_integrity.test.js`
Expected: All 13 tests PASS

- [ ] **Step 2.9: Document test results**

Record pass/fail for each test in test results log.

- [ ] **Step 2.10: Commit integration tests**

```bash
git add tests/integration/role_integrity.test.js
git commit -m "test: add integration tests for role integrity fix (T1-T13)"
```

---

### Task 3: Verify Unit Tests Still Pass (Regression)

**Files:**
- Test: `tests/unit/auth.test.js` (existing)

**Interfaces:**
- Consumes: Existing auth unit tests
- Produces: Verified regression test results

- [ ] **Step 3.1: Run existing unit tests**

Run: `npm test tests/unit/auth.test.js`
Expected: All 84 tests PASS (verified in Phase 3.2)

- [ ] **Step 3.2: Run full test suite**

Run: `npm test`
Expected: All unit + integration tests PASS

- [ ] **Step 3.3: Document any regressions**

If any test fails, investigate and fix before proceeding.

---

### Task 4: Security Review of Applied Migration

**Files:**
- Read: `supabase/migrations/005_role_integrity_fix.sql`
- Read: Test results from Task 2

**Interfaces:**
- Consumes: Applied migration, test results
- Produces: Security review findings

- [ ] **Step 4.1: Verify column REVOKE is effective**

```sql
-- Run in local Supabase SQL editor
SELECT grantee, privilege_type, column_name
FROM information_schema.column_privileges
WHERE table_name = 'user_profiles' AND table_schema = 'public';
```
Expected: `authenticated` has NO UPDATE privilege on `role` and `is_verified` columns

- [ ] **Step 4.2: Verify trigger exists and is SECURITY DEFINER**

```sql
SELECT trigger_name, event_manipulation, action_timing, action_statement
FROM information_schema.triggers
WHERE event_object_table = 'user_profiles' AND trigger_schema = 'public';
```
Expected: `trg_enforce_profile_integrity` BEFORE UPDATE, calls `enforce_profile_integrity()`

- [ ] **Step 4.3: Verify admin RPC exists and is SECURITY DEFINER**

```sql
SELECT routine_name, security_type, data_type
FROM information_schema.routines
WHERE routine_name = 'admin_update_user_profile' AND routine_schema = 'public';
```
Expected: `SECURITY DEFINER`, returns `user_profiles`

- [ ] **Step 4.4: Verify signup trigger updated**

```sql
SELECT prosrc FROM pg_proc WHERE proname = 'handle_new_user';
```
Expected: Contains validation rejecting `admin`/`super_admin`, defaulting to `operator`

- [ ] **Step 4.5: Attempt exploit manually**

```sql
-- As regular authenticated user (not admin)
UPDATE public.user_profiles SET role = 'admin' WHERE id = auth.uid();
```
Expected: ERROR (permission denied or trigger exception)

- [ ] **Step 4.6: Verify admin RPC works correctly**

```sql
-- As admin user
SELECT public.admin_update_user_profile(
  'target-user-uuid', 'admin', true, null, null, null, null, null, null, null
);
```
Expected: SUCCESS, returns updated profile

- [ ] **Step 4.7: Document security review findings**

Record all findings in security review log.

---

### Task 5: Prepare Production Deployment Package

**Files:**
- Create: `docs/PHASE_3_5_DEPLOYMENT_PACKAGE.md`
- Read: `supabase/migrations/005_role_integrity_fix.sql`

**Interfaces:**
- Consumes: Verified migration, test results, security review
- Produces: Deployment package for production (pending approval)

- [ ] **Step 5.1: Create deployment package document**

Include:
1. Migration 005 SQL (exact content)
2. Test results summary (T1-T13 all PASS)
3. Security review findings
4. Rollback script (from design doc Section 9.2)
5. Pre-deployment checklist:
   - [ ] Migration 003 verified in production
   - [ ] No existing `role='admin'` in production `user_profiles`
   - [ ] CHECK constraint decision made
   - [ ] Production maintenance window scheduled
   - [ ] Backup taken

- [ ] **Step 5.2: Create rollback verification test**

```javascript
// tests/integration/rollback_verification.test.js
test('Rollback restores original state', async () => {
  // Apply rollback script
  // Verify column privileges restored
  // Verify trigger dropped
  // Verify admin RPC dropped
  // Verify signup trigger restored
});
```

- [ ] **Step 5.3: Commit deployment package**

```bash
git add docs/PHASE_3_5_DEPLOYMENT_PACKAGE.md tests/integration/rollback_verification.test.js
git commit -m "docs: add Phase 3.5 deployment package with verified migration"
```

---

### Task 6: Update Project Documentation

**Files:**
- Modify: `docs/PROJECT_STATUS.md`
- Modify: `docs/PROJECT_HISTORY.md`
- Modify: `docs/TECHNICAL_DECISIONS.md`
- Modify: `docs/BUG_FIX_LOG.md`

**Interfaces:**
- Consumes: All work from Tasks 1-5
- Produces: Updated project documentation

- [ ] **Step 6.1: Update PROJECT_STATUS.md**

- Mark Phase 3.5 as completed (local)
- Update testing coverage
- Update known issues
- Update next actions

- [ ] **Step 6.2: Update PROJECT_HISTORY.md**

Add entry for 2026-12-15 Phase 3.5 Role Integrity Fix:
- Task description
- Files created/modified
- Problems discovered
- Root causes
- Solutions implemented
- Tests performed and results
- Remaining issues

- [ ] **Step 6.3: Update TECHNICAL_DECISIONS.md**

Add decisions:
- Three-layer defense architecture
- Column-level privileges as primary defense
- SECURITY DEFINER trigger for defense-in-depth
- Admin RPC for authorized operations
- Signup trigger hardening
- CHECK constraint decision (deferred)

- [ ] **Step 6.4: Update BUG_FIX_LOG.md**

Add entries for:
- ROLE-INT-001: Self-promotion to admin
- ROLE-INT-002: is_verified user-modifiable
- ROLE-INT-003: Signup trigger trusts metadata
- ROLE-INT-004: account_type missing

- [ ] **Step 6.5: Commit documentation updates**

```bash
git add docs/PROJECT_STATUS.md docs/PROJECT_HISTORY.md docs/TECHNICAL_DECISIONS.md docs/BUG_FIX_LOG.md
git commit -m "docs: update project documentation after Phase 3.5 role integrity fix"
```

---

## Summary

**Total Tasks:** 6
**Estimated Duration:** 4-6 hours (local Supabase testing dependent)
**Critical Path:** Task 1 → Task 2 → Task 3 → Task 4 → Task 5 → Task 6

**Approval Gates:**
1. Migration file review (after Task 1)
2. Local test results review (after Task 2)
3. Security review approval (after Task 4)
4. Production deployment approval (after Task 5)

**No production changes** will be made. All SQL remains UNEXECUTED on production until explicit approval.

---

**Plan Complete.** Ready for execution using superpowers:executing-plans.