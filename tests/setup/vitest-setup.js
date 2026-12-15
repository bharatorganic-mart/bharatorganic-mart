// tests/setup/vitest-setup.js
import { vi, beforeEach, afterEach } from 'vitest';

/**
 * Vitest Setup for Bharat Organic Mart Authentication Testing
 *
 * This setup file runs BEFORE each test file and establishes:
 * 1. Global Supabase mock (since js/auth.js loads supabase from CDN)
 * 2. Browser environment (window, document, localStorage, sessionStorage)
 * 3. Navigation/location mocks for redirect testing
 * 4. Helper functions for creating mock responses
 *
 * IMPORTANT: js/auth.js executes immediately on load (it's a <script>, not a module).
 * It calls `supabase.createClient()` at module level and assigns to `window.BOMAuth`.
 * Our mock MUST be in place before auth.js is evaluated.
 */

// ============================================================================
// 1. MOCK SUPABASE CLIENT
// ============================================================================
const createMockSupabaseClient = () => {
  const mockFrom = vi.fn(() => ({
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
  }));

  return {
    auth: {
      signUp: vi.fn(),
      signInWithPassword: vi.fn(),
      signOut: vi.fn(),
      resetPasswordForEmail: vi.fn(),
      resend: vi.fn(),
      getUser: vi.fn(),
      getSession: vi.fn(),
      onAuthStateChange: vi.fn(() => ({
        data: { subscription: { unsubscribe: vi.fn() } }
      })),
      updateUser: vi.fn(),
    },
    from: mockFrom,
    rpc: vi.fn(),
    storage: {
      from: vi.fn(() => ({
        upload: vi.fn(),
        download: vi.fn(),
        remove: vi.fn(),
        list: vi.fn(),
        getPublicUrl: vi.fn(),
      })),
    },
    realtime: {
      channel: vi.fn(() => ({
        on: vi.fn().mockReturnThis(),
        subscribe: vi.fn(),
        unsubscribe: vi.fn(),
      })),
    },
    functions: {
      invoke: vi.fn(),
    },
  };
};

// Create the mock client instance
const mockSb = createMockSupabaseClient();

// Mock global supabase (as loaded from CDN in browser)
global.supabase = {
  createClient: vi.fn(() => mockSb),
};

// ============================================================================
// 2. BROWSER ENVIRONMENT MOCKS
// ============================================================================

// Window object (minimal for auth.js needs)
global.window = global.window || {
  location: {
    href: 'http://localhost/',
    origin: 'http://localhost',
    pathname: '/',
    search: '',
    hash: '',
    replace: vi.fn(),
    assign: vi.fn(),
    reload: vi.fn(),
  },
  localStorage: null, // Will be set below
  sessionStorage: null, // Will be set below
  addEventListener: vi.fn(),
  removeEventListener: vi.fn(),
  BOMAuth: undefined, // Will be populated by auth.js
  console: console,
};

// Document object (minimal for auth.js DOM interactions)
global.document = global.document || {
  getElementById: vi.fn((id) => {
    // Return mock elements for common IDs used by auth.js
    const mockElement = {
      id,
      classList: { add: vi.fn(), remove: vi.fn(), toggle: vi.fn(), contains: vi.fn() },
      setAttribute: vi.fn(),
      getAttribute: vi.fn(),
      appendChild: vi.fn(),
      prepend: vi.fn(),
      remove: vi.fn(),
      style: {},
      innerHTML: '',
      outerHTML: '',
      querySelector: vi.fn(),
      querySelectorAll: vi.fn(() => []),
      addEventListener: vi.fn(),
      click: vi.fn(),
      focus: vi.fn(),
      blur: vi.fn(),
      value: '',
      disabled: false,
      className: '',
      tagName: 'DIV',
    };
    return mockElement;
  }),
  querySelector: vi.fn((selector) => {
    if (selector === 'body') {
      return {
        innerHTML: '',
        prepend: vi.fn(),
        querySelector: vi.fn(),
        classList: { add: vi.fn(), remove: vi.fn(), contains: vi.fn() },
      };
    }
    return null;
  }),
  querySelectorAll: vi.fn(() => []),
  createElement: vi.fn((tag) => ({
    tagName: tag.toUpperCase(),
    classList: { add: vi.fn(), remove: vi.fn(), toggle: vi.fn(), contains: vi.fn() },
    setAttribute: vi.fn(),
    getAttribute: vi.fn(),
    appendChild: vi.fn(),
    prepend: vi.fn(),
    remove: vi.fn(),
    style: {},
    innerHTML: '',
    outerHTML: '',
    querySelector: vi.fn(),
    querySelectorAll: vi.fn(() => []),
    addEventListener: vi.fn(),
    click: vi.fn(),
    focus: vi.fn(),
    blur: vi.fn(),
    value: '',
    disabled: false,
    className: '',
  })),
  addEventListener: vi.fn(),
  body: {
    innerHTML: '',
    prepend: vi.fn(),
    querySelector: vi.fn(),
    classList: { add: vi.fn(), remove: vi.fn(), contains: vi.fn() },
    appendChild: vi.fn(),
  },
  head: {
    appendChild: vi.fn(),
    querySelector: vi.fn(),
  },
};

// localStorage mock (used by Supabase for session persistence)
const createStorageMock = () => ({
  store: {},
  getItem(key) { return this.store[key] || null; },
  setItem(key, value) { this.store[key] = String(value); },
  removeItem(key) { delete this.store[key]; },
  clear() { this.store = {}; },
  get length() { return Object.keys(this.store).length; },
  key(index) { return Object.keys(this.store)[index] || null; },
});

global.localStorage = createStorageMock();
global.sessionStorage = createStorageMock();

// Assign to window as well (auth.js accesses both)
global.window.localStorage = global.localStorage;
global.window.sessionStorage = global.sessionStorage;

// Navigator mock
global.navigator = {
  userAgent: 'Mozilla/5.0 (Vitest)',
  onLine: true,
};

// Fetch mock (for any direct fetch calls)
global.fetch = vi.fn();

// ============================================================================
// 3. HELPER FUNCTIONS (available globally in tests)
// ============================================================================

/**
 * Create a standardized Supabase response object
 * @param {*} data - Response data
 * @param {Error|null} error - Error object or null
 */
global.createMockResponse = (data, error = null) => ({ data, error });

/**
 * Create a mock Supabase session object
 * @param {Object} user - User object (default: buyer role)
 * @param {string} user.id
 * @param {string} user.email
 * @param {Object} user.user_metadata
 */
global.createMockSession = (user = {
  id: 'test-user-id',
  email: 'test@example.com',
  user_metadata: { role: 'buyer', full_name: 'Test User' }
}) => ({
  user,
  access_token: 'mock-access-token-' + Date.now(),
  refresh_token: 'mock-refresh-token-' + Date.now(),
  expires_at: Math.floor(Date.now() / 1000) + 3600,
  token_type: 'bearer',
});

/**
 * Create a mock user profile (user_profiles table row)
 */
global.createMockProfile = (overrides = {}) => ({
  id: 'test-user-id',
  email: 'test@example.com',
  full_name: 'Test User',
  role: 'buyer',
  account_type: 'buyer',
  phone: null,
  company_name: null,
  address: null,
  city: null,
  state: null,
  country: 'India',
  business_description: null,
  products: null,
  certification_details: null,
  verification_status: 'verified',
  created_at: new Date().toISOString(),
  updated_at: new Date().toISOString(),
  ...overrides,
});

/**
 * Reset all mocks and storage between tests
 */
global.resetTestEnvironment = () => {
  vi.clearAllMocks();
  global.localStorage.clear();
  global.sessionStorage.clear();
  global.window.location.href = 'http://localhost/';
  global.window.location.pathname = '/';
  global.window.location.search = '';
  global.window.location.hash = '';
  global.window.BOMAuth = undefined;
  global.document.body.innerHTML = '';
  // Reset mockSb methods
  Object.values(mockSb.auth).forEach(fn => fn?.mockClear?.());
  mockSb.from.mockClear();
  mockSb.rpc.mockClear();
};

// ============================================================================
// 4. TEST LIFECYCLE HOOKS
// ============================================================================

beforeEach(() => {
  global.resetTestEnvironment();
});

afterEach(() => {
  // Additional cleanup if needed
});

// Make mockSb accessible for advanced test scenarios
global.__mockSb = mockSb;

console.log('[Vitest Setup] Test environment initialized with Supabase mocks');
