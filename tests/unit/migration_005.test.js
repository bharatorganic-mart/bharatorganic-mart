// tests/unit/migration_005.test.js
import { readFileSync } from 'fs';
import { resolve } from 'path';

test('migration 005 contains column REVOKE/GRANT statements', () => {
  const sql = readFileSync(resolve('supabase/migrations/005_role_integrity_fix.sql'), 'utf-8');
  expect(sql).toContain('REVOKE UPDATE (role, is_verified) ON public.user_profiles FROM authenticated');
  expect(sql).toContain('GRANT UPDATE (');
  expect(sql).toContain('phone');
  expect(sql).toContain('company_name');
  expect(sql).toContain('membership_tier_id');
  expect(sql).toContain('email_consent');
  expect(sql).toContain('marketing_consent');
  expect(sql).toContain('timezone');
});

test('migration 005 contains BEFORE UPDATE trigger with admin bypass', () => {
  const sql = readFileSync(resolve('supabase/migrations/005_role_integrity_fix.sql'), 'utf-8');
  expect(sql).toContain('CREATE OR REPLACE FUNCTION public.enforce_profile_integrity()');
  expect(sql).toContain('SECURITY DEFINER');
  expect(sql).toContain("SET search_path = ''");
  expect(sql).toContain('public.is_admin(auth.uid())');
  expect(sql).toContain('IS DISTINCT FROM');
  expect(sql).toContain('RAISE EXCEPTION');
  expect(sql).toContain('trg_enforce_profile_integrity');
  expect(sql).toContain('BEFORE UPDATE ON public.user_profiles');
});

test('migration 005 contains admin RPC with proper authorization', () => {
  const sql = readFileSync(resolve('supabase/migrations/005_role_integrity_fix.sql'), 'utf-8');
  expect(sql).toContain('CREATE OR REPLACE FUNCTION public.admin_update_user_profile(');
  expect(sql).toContain('SECURITY DEFINER');
  expect(sql).toContain("SET search_path = ''");
  expect(sql).toContain('public.is_admin(auth.uid())');
  expect(sql).toContain("RAISE EXCEPTION 'Admin authorization required'");
  expect(sql).toContain('GRANT EXECUTE ON FUNCTION public.admin_update_user_profile');
});

test('migration 005 contains hardened signup trigger', () => {
  const sql = readFileSync(resolve('supabase/migrations/005_role_integrity_fix.sql'), 'utf-8');
  expect(sql).toContain('CREATE OR REPLACE FUNCTION public.handle_new_user()');
  expect(sql).toContain("raw_user_meta_data->>'role'");
  expect(sql).toContain('admin');
  expect(sql).toContain('super_admin');
  expect(sql).toContain('operator');
  expect(sql).toContain('buyer');
});
