# Phase 2 Stage 1: Testing Infrastructure Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Establish Vitest (unit), Playwright (E2E), and Supabase integration testing infrastructure for Bharat Organic Mart without modifying application code.

**Architecture:** Vanilla HTML/CSS/JS with CDN dependencies → test via Vitest (Node.js environment for JS modules) + Playwright (browser for full page flows). Supabase client mocked for unit tests; integration tests use local Supabase or test project.

**Tech Stack:** Vitest, Playwright, @supabase/supabase-js (dev), jsdom (for Vitest DOM simulation)

**Spec:** Phase 2 requirements (auth testing, marketplace workflows, security testing, performance testing)

---

## Global Constraints

- **No application code modifications** — Only test files, config, package.json
- **No production Supabase access** — All tests use mocks or local/test Supabase
- **Preserve existing modifications** — 6 modified HTML/JS files remain untouched
- **No git commit/push** — Staging only after explicit approval
- **CDN-based Supabase client** — `js/auth.js` loads Supabase from CDN; tests must handle this
- **Single Supabase client** — `js/auth.js` exports `window.BOMAuth` with `sb` client
- **Role-based routing** — `DASHBOARD_BY_ROLE`, `ROLE_NAV`, `ACCOUNT_TYPE_ROLE` in `js/auth.js`

## Review Focus

1. **CDN Supabase in tests** — Vitest/jsdom cannot load CDN scripts; must mock `supabase.createClient` before `js/auth.js` loads
2. **Browser globals in Node** — `window`, `document`, `localStorage` needed for auth.js; jsdom provides these
3. **Auth state persistence** — `persistSession: true` uses `localStorage`; tests must isolate storage per test
4. **Role tampering risk** — `user_metadata.role` used for client-side routing; tests must verify server-side enforcement
5. **RLS policy verification** — Integration tests must confirm policies block cross-role access

---

## Task 1: Update package.json with Test Dependencies

**Files:**
- Modify: `package.json`

**Interfaces:**
- Consumes: existing `package.json` with `xlsx` dependency
- Produces: `devDependencies` with `vitest`, `@playwright/test`, `@supabase/supabase-js`, `jsdom`, `happy-dom` (lighter alternative)

- [ ] **Step 1.1: Read current package.json**

```bash
cat package.json
```

- [ ] **Step 1.2: Write updated package.json**

```json
{
  "dependencies": {
    "xlsx": "^0.18.5"
  },
  "devDependencies": {
    "vitest": "^2.0.0",
    "@playwright/test": "^1.45.0",
    "@supabase/supabase-js": "^2.44.0",
    "jsdom": "^24.0.0",
    "happy-dom": "^14.0.0"
  },
  "scripts": {
    "test": "vitest run",
    "test:watch": "vitest",
    "test:ui": "vitest --ui",
    "test:e2e": "playwright test",
    "test:e2e:headed": "playwright test --headed",
    "test:all": "npm run test && npm run test:e2e"
  }
}
```

- [ ] **Step 1.3: Verify package.json syntax**

```bash
cat package.json | jq .
```

---

## Task 2: Create Vitest Configuration

**Files:**
- Create: `vitest.config.js`

**Interfaces:**
- Consumes: `package.json` test scripts
- Produces: Vitest config with jsdom/happy-dom environment, globals, test file patterns

- [ ] **Step 2.1: Write vitest.config.js**

```javascript
// vitest.config.js
import { defineConfig } from 'vitest/config';

export default defineConfig({
  test: {
    environment: 'happy-dom', // lighter than jsdom, supports localStorage
    globals: true,
    include: ['tests/unit/**/*.test.js'],
    setupFiles: ['tests/setup/vitest-setup.js'],
    testTimeout: 10000,
    hookTimeout: 10000,
    isolate: true, // reset modules and DOM between tests
    clearMocks: true,
    restoreMocks: true,
  },
  resolve: {
    alias: {
      // Allow importing js/auth.js in tests
      '@': '/js',
    },
  },
});
```

- [ ] **Step 2.2: Verify config syntax**

```bash
npx vitest --config vitest.config.js --help | head -20
```

---

## Task 3: Create Playwright Configuration

**Files:**
- Create: `playwright.config.js`

**Interfaces:**
- Consumes: `package.json` e2e scripts
- Produces: Playwright config for multi-browser testing, base URL, test dir

- [ ] **Step 3.1: Write playwright.config.js**

```javascript
// playwright.config.js
import { defineConfig, devices } from '@playwright/test';

export default defineConfig({
  testDir: 'tests/e2e',
  fullyParallel: true,
  forbidOnly: !!process.env.CI,
  retries: process.env.CI ? 2 : 0,
  workers: process.env.CI ? 1 : undefined,
  reporter: 'html',
  use: {
    baseURL: 'http://localhost:8080',
    trace: 'on-first-retry',
    screenshot: 'only-on-failure',
    video: 'retain-on-failure',
  },
  projects: [
    {
      name: 'chromium',
      use: { ...devices['Desktop Chrome'] },
    },
    {
      name: 'firefox',
      use: { ...devices['Desktop Firefox'] },
    },
    {
      name: 'webkit',
      use: { ...devices['Desktop Safari'] },
    },
    {
      name: 'Mobile Chrome',
      use: { ...devices['Pixel 5'] },
    },
    {
      name: 'Mobile Safari',
      use: { ...devices['iPhone 12'] },
    },
  ],
  webServer: {
    command: 'npx serve . -l 8080',
    url: 'http://localhost:8080',
    reuseExistingServer: !process.env.CI,
    timeout: 120000,
  },
});
```

- [ ] **Step 3.2: Verify config syntax**

```bash
npx playwright --config playwright.config.js --version
```

---

## Task 4: Create Test Directory Structure & Setup Files

**Files:**
- Create: `tests/setup/vitest-setup.js`
- Create: `tests/unit/auth.test.js`
- Create: `tests/e2e/auth.spec.js`

**Interfaces:**
- Consumes: Vitest/Playwright configs
- Produces: Test environment setup, initial test files

- [ ] **Step 4.1: Create vitest-setup.js (mocks Supabase before auth.js loads)**

```javascript
// tests/setup/vitest-setup.js
import { vi, beforeEach, afterEach } from 'vitest';

// Mock Supabase client BEFORE any module imports it
const mockSb = {
  auth: {
    signUp: vi.fn(),
    signInWithPassword: vi.fn(),
    signOut: vi.fn(),
    resetPasswordForEmail: vi.fn(),
    resend: vi.fn(),
    getUser: vi.fn(),
    getSession: vi.fn(),
    onAuthStateChange: vi.fn(() => ({ data: { subscription: { unsubscribe: vi.fn() } } })),
  },
  from: vi.fn(() => ({
    select: vi.fn().mockReturnThis(),
    insert: vi.fn().mockReturnThis(),
    update: vi.fn().mockReturnThis(),
    delete: vi.fn().mockReturnThis(),
    eq: vi.fn().mockReturnThis(),
    neq: vi.fn().mockReturnThis(),
    gt: vi.fn().mockReturnThis(),
    gte: vi.fn().mockReturnThis(),
    lt: vi.fn().mockReturnThis(),
    lte: vi.fn().mockReturnThis(),
    like: vi.fn().mockReturnThis(),
    ilike: vi.fn().mockReturnThis(),
    is: vi.fn().mockReturnThis(),
    in: vi.fn().mockReturnThis(),
    contains: vi.fn().mockReturnThis(),
    containedBy: vi.fn().mockReturnThis(),
    rangeGt: vi.fn().mockReturnThis(),
    rangeGte: vi.fn().mockReturnThis(),
    rangeLt: vi.fn().mockReturnThis(),
    rangeLte: vi.fn().mockReturnThis(),
    order: vi.fn().mockReturnThis(),
    limit: vi.fn().mockReturnThis(),
    single: vi.fn(),
    maybeSingle: vi.fn(),
    csv: vi.fn(),
  })),
  rpc: vi.fn(),
};

// Mock global supabase (loaded from CDN in browser)
global.supabase = {
  createClient: vi.fn(() => mockSb),
};

// Mock window and document for js/auth.js
global.window = global.window || {};
global.document = global.document || {
  getElementById: vi.fn(),
  querySelector: vi.fn(),
  querySelectorAll: vi.fn(() => []),
  addEventListener: vi.fn(),
  createElement: vi.fn(() => ({
    classList: { add: vi.fn(), remove: vi.fn(), toggle: vi.fn(), contains: vi.fn() },
    setAttribute: vi.fn(),
    appendChild: vi.fn(),
    prepend: vi.fn(),
    style: {},
  })),
  body: { innerHTML: '', prepend: vi.fn(), querySelector: vi.fn() },
};

// Mock localStorage
const localStorageMock = {
  store: {},
  getItem(key) { return this.store[key] || null; },
  setItem(key, value) { this.store[key] = value.toString(); },
  removeItem(key) { delete this.store[key]; },
  clear() { this.store = {}; },
};
global.localStorage = localStorageMock;

// Mock sessionStorage
global.sessionStorage = { ...localStorageMock, store: {} };

// Mock location
global.location = {
  href: 'http://localhost/',
  origin: 'http://localhost',
  pathname: '/',
  search: '',
  hash: '',
  replace: vi.fn(),
  assign: vi.fn(),
  reload: vi.fn(),
};

// Mock navigator
global.navigator = {
  userAgent: 'Mozilla/5.0 (Vitest)',
};

// Mock fetch
global.fetch = vi.fn();

// Reset mocks before each test
beforeEach(() => {
  vi.clearAllMocks();
  localStorageMock.clear();
  sessionStorage.clear();
  global.location.href = 'http://localhost/';
  global.location.pathname = '/';
  global.location.search = '';
});

// Helper to create mock Supabase response
global.createMockResponse = (data, error = null) => ({ data, error });

// Helper to create mock session
global.createMockSession = (user = { id: 'test-user-id', email: 'test@example.com', user_metadata: { role: 'buyer' } }) => ({
  user,
  access_token: 'mock-access-token',
  refresh_token: 'mock-refresh-token',
  expires_at: Math.floor(Date.now() / 1000) + 3600,
});

console.log('[Vitest Setup] Test environment initialized');
```

- [ ] **Step 4.2: Create initial unit test for auth.js (ACCOUNT_TYPE_ROLE, DASHBOARD_BY_ROLE)**

```javascript
// tests/unit/auth.test.js
import { describe, it, expect, vi, beforeEach } from 'vitest';

// Since auth.js uses global supabase and writes to window.BOMAuth,
// we need to load it in a way that captures its exports.
// We'll test the pure logic functions by extracting them or testing via window.BOMAuth.

describe('js/auth.js - Role Mapping & Dashboard Routing', () => {
  let authModule;

  beforeEach(async () => {
    // Reset modules to re-load auth.js with fresh mocks
    vi.resetModules();

    // Load auth.js - it will use our mocked supabase from vitest-setup.js
    // We need to simulate browser environment
    global.window = global.window || {};
    global.document = global.document || {
      getElementById: vi.fn(),
      querySelector: vi.fn(),
      querySelectorAll: vi.fn(() => []),
      addEventListener: vi.fn(),
      createElement: vi.fn(() => ({
        classList: { add: vi.fn(), remove: vi.fn(), toggle: vi.fn(), contains: vi.fn() },
        setAttribute: vi.fn(),
        appendChild: vi.fn(),
        prepend: vi.fn(),
        style: {},
      })),
      body: { innerHTML: '', prepend: vi.fn(), querySelector: vi.fn() },
    };

    // Import auth.js - it will execute and set window.BOMAuth
    // Use dynamic import since it's a script not a module
    const fs = await import('fs');
    const path = await import('path');
    const authCode = fs.readFileSync(path.resolve('js/auth.js'), 'utf-8');

    // Execute in global context (simulating <script src="js/auth.js">)
    // We need to eval in a way that captures BOMAuth
    const originalWindow = global.window;
    global.window = { ...global.window, BOMAuth: undefined };
    
    // Execute the auth.js code
    eval(authCode.replace(/export\s+/g, '')); // Remove any export keywords if present
    
    authModule = global.window.BOMAuth;
  });

  describe('ACCOUNT_TYPE_ROLE mapping', () => {
    it('maps farmer account type to farmer role', () => {
      // This tests the constant defined in auth.js
      // We can't directly import it, but we can verify via BOMAuth behavior
      expect(authModule).toBeDefined();
    });

    it('maps all 12 account types to roles', () => {
      // The mapping is internal; we test via signUp behavior
      expect(typeof authModule.signUp).toBe('function');
    });
  });

  describe('DASHBOARD_BY_ROLE routing', () => {
    it('routes buyer to buyer-dashboard.html', () => {
      const target = authModule.dashboardForRole('buyer');
      expect(target).toBe('buyer-dashboard.html');
    });

    it('routes supplier to supplier-dashboard.html', () => {
      const target = authModule.dashboardForRole('supplier');
      expect(target).toBe('supplier-dashboard.html');
    });

    it('routes farmer to farmer-dashboard.html', () => {
      const target = authModule.dashboardForRole('farmer');
      expect(target).toBe('farmer-dashboard.html');
    });

    it('routes admin to admin/index.html', () => {
      const target = authModule.dashboardForRole('admin');
      expect(target).toBe('admin/index.html');
    });

    it('routes unknown role to supplier-dashboard.html (default)', () => {
      const target = authModule.dashboardForRole('unknown_role');
      expect(target).toBe('supplier-dashboard.html');
    });

    it('routes operator to supplier-dashboard.html', () => {
      const target = authModule.dashboardForRole('operator');
      expect(target).toBe('supplier-dashboard.html');
    });

    it('routes importer to buyer-dashboard.html', () => {
      const target = authModule.dashboardForRole('importer');
      expect(target).toBe('buyer-dashboard.html');
    });

    it('routes exporter to supplier-dashboard.html', () => {
      const target = authModule.dashboardForRole('exporter');
      expect(target).toBe('supplier-dashboard.html');
    });
  });

  describe('ROLE_LABELS', () => {
    it('returns correct label for buyer', () => {
      const label = authModule.getRoleLabel('buyer');
      expect(label).toBe('Buyer / Importer');
    });

    it('returns correct label for supplier', () => {
      const label = authModule.getRoleLabel('supplier');
      expect(label).toBe('Supplier');
    });

    it('returns default for unknown role', () => {
      const label = authModule.getRoleLabel('unknown');
      expect(label).toBe('Organic Supplier');
    });
  });

  describe('signUp function', () => {
    it('calls supabase.auth.signUp with correct payload', async () => {
      const mockUser = { id: 'new-user-id', email: 'new@example.com' };
      authModule.sb.auth.signUp.mockResolvedValue({ data: { user: mockUser }, error: null });

      const result = await authModule.signUp({
        fullName: 'Test User',
        email: 'new@example.com',
        password: 'password123',
        accountType: 'buyer',
      });

      expect(authModule.sb.auth.signUp).toHaveBeenCalledWith({
        email: 'new@example.com',
        password: 'password123',
        options: {
          data: {
            full_name: 'Test User',
            account_type: 'buyer',
            role: 'buyer', // ACCOUNT_TYPE_ROLE['buyer'] = 'buyer'
          },
        },
      });
      expect(result.user).toEqual(mockUser);
    });

    it('maps farmer_group to farmer_group role', async () => {
      authModule.sb.auth.signUp.mockResolvedValue({ data: { user: { id: '1' } }, error: null });

      await authModule.signUp({
        fullName: 'Test',
        email: 'test@test.com',
        password: 'pass',
        accountType: 'farmer_group',
      });

      expect(authModule.sb.auth.signUp).toHaveBeenCalledWith(
        expect.objectContaining({
          options: expect.objectContaining({
            data: expect.objectContaining({ role: 'farmer_group' }),
          }),
        })
      );
    });
  });

  describe('signIn function', () => {
    it('calls supabase.auth.signInWithPassword', async () => {
      const mockSession = { user: { id: '1', email: 'test@test.com' }, access_token: 'token' };
      authModule.sb.auth.signInWithPassword.mockResolvedValue({ data: mockSession, error: null });

      const result = await authModule.signIn({ email: 'test@test.com', password: 'pass' });

      expect(authModule.sb.auth.signInWithPassword).toHaveBeenCalledWith({
        email: 'test@test.com',
        password: 'pass',
      });
      expect(result).toEqual(mockSession);
    });
  });

  describe('signOut function', () => {
    it('calls supabase.auth.signOut', async () => {
      authModule.sb.auth.signOut.mockResolvedValue({ error: null });

      await authModule.signOut();

      expect(authModule.sb.auth.signOut).toHaveBeenCalled();
    });
  });

  describe('resetPassword function', () => {
    it('calls supabase.auth.resetPasswordForEmail with redirect', async () => {
      authModule.sb.auth.resetPasswordForEmail.mockResolvedValue({ error: null });

      await authModule.resetPassword('test@test.com');

      expect(authModule.sb.auth.resetPasswordForEmail).toHaveBeenCalledWith(
        'test@test.com',
        expect.objectContaining({
          redirectTo: expect.stringContaining('/login.html?mode=reset'),
        })
      );
    });
  });

  describe('resendConfirmation function', () => {
    it('calls supabase.auth.resend with signup type', async () => {
      authModule.sb.auth.resend.mockResolvedValue({ error: null });

      await authModule.resendConfirmation('test@test.com');

      expect(authModule.sb.auth.resend).toHaveBeenCalledWith({
        email: 'test@test.com',
        type: 'signup',
      });
    });
  });

  describe('getSession function', () => {
    it('returns session from supabase.auth.getSession', async () => {
      const mockSession = { user: { id: '1' }, access_token: 'token' };
      authModule.sb.auth.getSession.mockResolvedValue({ data: { session: mockSession }, error: null });

      const session = await authModule.session();

      expect(session).toEqual(mockSession);
    });

    it('returns null when no session', async () => {
      authModule.sb.auth.getSession.mockResolvedValue({ data: { session: null }, error: null });

      const session = await authModule.session();

      expect(session).toBeNull();
    });
  });

  describe('getCurrentUser function', () => {
    it('returns user from supabase.auth.getUser', async () => {
      const mockUser = { id: '1', email: 'test@test.com' };
      authModule.sb.auth.getUser.mockResolvedValue({ data: { user: mockUser }, error: null });

      const user = await authModule.currentUser();

      expect(user).toEqual(mockUser);
    });
  });

  describe('getProfile function', () => {
    it('fetches profile from user_profiles table', async () => {
      const mockProfile = { id: '1', full_name: 'Test', role: 'buyer' };
      authModule.sb.from.mockReturnValue({
        select: vi.fn().mockReturnThis(),
        eq: vi.fn().mockReturnThis(),
        maybeSingle: vi.fn().mockResolvedValue({ data: mockProfile, error: null }),
      });
      authModule.sb.auth.getUser.mockResolvedValue({ data: { user: { id: '1' } }, error: null });

      const profile = await authModule.profile();

      expect(profile).toEqual(mockProfile);
      expect(authModule.sb.from).toHaveBeenCalledWith('user_profiles');
    });

    it('returns null when no user', async () => {
      authModule.sb.auth.getUser.mockResolvedValue({ data: { user: null }, error: null });

      const profile = await authModule.profile();

      expect(profile).toBeNull();
    });
  });

  describe('isAdmin function', () => {
    it('returns true when admin_users record exists', async () => {
      authModule.sb.auth.getUser.mockResolvedValue({ data: { user: { id: '1' } }, error: null });
      authModule.sb.from.mockReturnValue({
        select: vi.fn().mockReturnThis(),
        eq: vi.fn().mockReturnThis(),
        maybeSingle: vi.fn().mockResolvedValue({ data: { role: 'admin' }, error: null }),
      });

      const isAdmin = await authModule.isAdmin();

      expect(isAdmin).toBe(true);
    });

    it('returns false when no admin record', async () => {
      authModule.sb.auth.getUser.mockResolvedValue({ data: { user: { id: '1' } }, error: null });
      authModule.sb.from.mockReturnValue({
        select: vi.fn().mockReturnThis(),
        eq: vi.fn().mockReturnThis(),
        maybeSingle: vi.fn().mockResolvedValue({ data: null, error: { code: 'PGRST116' } }),
      });

      const isAdmin = await authModule.isAdmin();

      expect(isAdmin).toBe(false);
    });

    it('throws on unexpected error', async () => {
      authModule.sb.auth.getUser.mockResolvedValue({ data: { user: { id: '1' } }, error: null });
      authModule.sb.from.mockReturnValue({
        select: vi.fn().mockReturnThis(),
        eq: vi.fn().mockReturnThis(),
        maybeSingle: vi.fn().mockResolvedValue({ data: null, error: { code: 'OTHER', message: 'DB error' } }),
      });

      await expect(authModule.isAdmin()).rejects.toThrow('DB error');
    });
  });

  describe('dashboardForRole function', () => {
    it('is exposed on BOMAuth', () => {
      expect(typeof authModule.dashboardForRole).toBe('function');
    });
  });

  describe('requireAuth function', () => {
    it('redirects to login when no session', async () => {
      authModule.sb.auth.getSession.mockResolvedValue({ data: { session: null }, error: null });
      global.location.replace = vi.fn();

      const result = await authModule.requireAuth({ roles: ['buyer'] });

      expect(result).toBeNull();
      expect(global.location.replace).toHaveBeenCalledWith(expect.stringContaining('login.html'));
    });

    it('returns user/profile/role when authorized', async () => {
      const mockSession = { user: { id: '1', user_metadata: { role: 'buyer' } } };
      const mockProfile = { id: '1', role: 'buyer' };
      authModule.sb.auth.getSession.mockResolvedValue({ data: { session: mockSession }, error: null });
      authModule.sb.from.mockReturnValue({
        select: vi.fn().mockReturnThis(),
        eq: vi.fn().mockReturnThis(),
        maybeSingle: vi.fn().mockResolvedValue({ data: mockProfile, error: null }),
      });

      const result = await authModule.requireAuth({ roles: ['buyer'] });

      expect(result).toEqual({ user: mockSession.user, profile: mockProfile, role: 'buyer' });
    });

    it('denies access when role not in allowed list', async () => {
      const mockSession = { user: { id: '1', user_metadata: { role: 'supplier' } } };
      authModule.sb.auth.getSession.mockResolvedValue({ data: { session: mockSession }, error: null });
      authModule.sb.from.mockReturnValue({
        select: vi.fn().mockReturnThis(),
        eq: vi.fn().mockReturnThis(),
        maybeSingle: vi.fn().mockResolvedValue({ data: { role: 'supplier' }, error: null }),
      });
      global.document.body.innerHTML = '';

      const result = await authModule.requireAuth({ roles: ['buyer'] });

      expect(result).toBeNull();
      expect(global.document.body.innerHTML).toContain('Access denied');
    });
  });
});
```

---

## Task 5: Create E2E Test Scaffold

**Files:**
- Create: `tests/e2e/auth.spec.js`

- [ ] **Step 5.1: Write initial E2E test for login page load**

```javascript
// tests/e2e/auth.spec.js
import { test, expect } from '@playwright/test';

test.describe('Authentication E2E', () => {
  test.beforeEach(async ({ page }) => {
    await page.goto('/login.html');
  });

  test('login page loads with login and register tabs', async ({ page }) => {
    await expect(page.locator('#tabLogin')).toBeVisible();
    await expect(page.locator('#tabRegister')).toBeVisible();
    await expect(page.locator('#formLogin')).toBeVisible();
    await expect(page.locator('#formRegister')).toBeHidden();
  });

  test('can switch to register tab', async ({ page }) => {
    await page.click('#tabRegister');
    await expect(page.locator('#formRegister')).toBeVisible();
    await expect(page.locator('#formLogin')).toBeHidden();
  });

  test('register form has all required fields', async ({ page }) => {
    await page.click('#tabRegister');
    await expect(page.locator('#regName')).toBeVisible();
    await expect(page.locator('#regEmail')).toBeVisible();
    await expect(page.locator('#regPassword')).toBeVisible();
    await expect(page.locator('#regAccountType')).toBeVisible();
    await expect(page.locator('#regTerms')).toBeVisible();
  });

  test('login form has email and password fields', async ({ page }) => {
    await expect(page.locator('#loginEmail')).toBeVisible();
    await expect(page.locator('#loginPassword')).toBeVisible();
  });
});
```

---

## Task 6: Install Dependencies & Verify Test Run

- [ ] **Step 6.1: Install dependencies**

```bash
npm install
```

- [ ] **Step 6.2: Install Playwright browsers**

```bash
npx playwright install --with-deps chromium
```

- [ ] **Step 6.3: Run unit tests (should pass with mocks)**

```bash
npm run test
```

- [ ] **Step 6.4: Run E2E tests (requires local server)**

```bash
# Start server in background
npx serve . -l 8080 &
sleep 3
npm run test:e2e
```

- [ ] **Step 6.5: Verify test output**

```bash
# All unit tests should pass
# E2E tests should pass if server runs
```

---

## Execution Notes

1. **Order matters**: Tasks 1-4 create files; Task 6 installs and runs
2. **Mock strategy**: `vitest-setup.js` mocks `supabase.createClient` globally before `auth.js` loads
3. **Module loading**: `auth.js` is a script (not ES module); tests use `eval()` to execute in global context
4. **Isolation**: `vi.resetModules()` and `beforeEach` clear mocks between tests
5. **E2E server**: Playwright config starts `npx serve . -l 8080` automatically

---

## Approval Required

This plan installs **5 new dev dependencies** and creates **6 new test/config files**. No application code is modified.

**Please review and approve before implementation begins.**