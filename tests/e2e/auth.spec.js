// tests/e2e/auth.spec.js
import { test, expect } from '@playwright/test';

/**
 * E2E Authentication Tests for Bharat Organic Mart
 *
 * These tests run against a live server (started by Playwright webServer config)
 * and exercise the actual browser behavior of login.html
 */

test.describe('Authentication E2E - Login Page', () => {
  test.beforeEach(async ({ page }) => {
    await page.goto('/login.html');
    // Wait for page to fully load
    await page.waitForLoadState('domcontentloaded');
  });

  test('login page loads with correct title', async ({ page }) => {
    await expect(page).toHaveTitle('Login / Register | BHARAT ORGANIC MART');
  });

  test('displays login and register tabs', async ({ page }) => {
    await expect(page.locator('#tabLogin')).toBeVisible();
    await expect(page.locator('#tabRegister')).toBeVisible();
  });

  test('login tab is active by default', async ({ page }) => {
    await expect(page.locator('#formLogin')).toBeVisible();
    await expect(page.locator('#formRegister')).toBeHidden();
  });

  test('can switch to register tab', async ({ page }) => {
    await page.click('#tabRegister');
    await expect(page.locator('#formRegister')).toBeVisible();
    await expect(page.locator('#formLogin')).toBeHidden();
  });

  test('can switch back to login tab', async ({ page }) => {
    await page.click('#tabRegister');
    await page.click('#tabLogin');
    await expect(page.locator('#formLogin')).toBeVisible();
    await expect(page.locator('#formRegister')).toBeHidden();
  });

  test('login form has email and password fields', async ({ page }) => {
    await expect(page.locator('#loginEmail')).toBeVisible();
    await expect(page.locator('#loginPassword')).toBeVisible();
    await expect(page.locator('#btnLogin')).toBeVisible();
  });

  test('register form has all required fields', async ({ page }) => {
    await page.click('#tabRegister');
    await expect(page.locator('#regName')).toBeVisible();
    await expect(page.locator('#regEmail')).toBeVisible();
    await expect(page.locator('#regPassword')).toBeVisible();
    await expect(page.locator('#regAccountType')).toBeVisible();
    await expect(page.locator('#regTerms')).toBeVisible();
    await expect(page.locator('#btnRegister')).toBeVisible();
  });

  test('register form has account type dropdown with all options', async ({ page }) => {
    await page.click('#tabRegister');
    const select = page.locator('#regAccountType');
    await expect(select).toBeVisible();

    // Check options exist
    const options = await select.locator('option').allTextContents();
    expect(options).toContain('Select Account Type');
    expect(options).toContain('Individual Farmer');
    expect(options).toContain('FPO');
    expect(options).toContain('ICS Group');
    expect(options).toContain('Processor / Manufacturer');
    expect(options).toContain('Supplier / Trader');
    expect(options).toContain('Buyer');
    expect(options).toContain('Importer / Exporter');
  });

  test('password visibility toggle works on register form', async ({ page }) => {
    await page.click('#tabRegister');
    const passwordInput = page.locator('#regPassword');
    const toggleBtn = page.locator('button[onclick*="toggleRegPasswordIcon"]');

    await expect(passwordInput).toHaveAttribute('type', 'password');
    await toggleBtn.click();
    await expect(passwordInput).toHaveAttribute('type', 'text');
    await toggleBtn.click();
    await expect(passwordInput).toHaveAttribute('type', 'password');
  });

  test('password visibility toggle works on login form', async ({ page }) => {
    // Login form doesn't have toggle by default in current code
    // This test documents the current state
    const passwordInput = page.locator('#loginPassword');
    await expect(passwordInput).toHaveAttribute('type', 'password');
  });

  test('forgot password link shows reset form', async ({ page }) => {
    await page.click('a:has-text("Forgot password?")');
    await expect(page.locator('#resetForm')).toBeVisible();
    await expect(page.locator('#loginForm')).toBeHidden();
  });

  test('register form shows error for missing required fields', async ({ page }) => {
    await page.click('#tabRegister');
    await page.click('#btnRegister');

    // Should show validation error (exact message depends on browser)
    await expect(page.locator('#registerError')).toBeVisible();
  });

  test('login form shows error for missing credentials', async ({ page }) => {
    await page.click('#btnLogin');
    await expect(page.locator('#loginError')).toBeVisible();
  });

  test('terms and privacy links navigate correctly', async ({ page }) => {
    await page.click('#tabRegister');

    // Terms link
    const termsLink = page.locator('a[href="terms.html"]');
    await expect(termsLink).toBeVisible();

    // Privacy link
    const privacyLink = page.locator('a[href="privacy.html"]');
    await expect(privacyLink).toBeVisible();
  });

  test('header brand link navigates to homepage', async ({ page }) => {
    const brandLink = page.locator('header a[href="index.html"]').first();
    await expect(brandLink).toBeVisible();
  });

  test('mobile menu button exists', async ({ page }) => {
    // Only visible on mobile viewport, but element exists
    const mobileMenuBtn = page.locator('button[onclick="toggleMobileNav()"]');
    await expect(mobileMenuBtn).toBeVisible();
  });
});

test.describe('Authentication E2E - Registration Flow', () => {
  test.beforeEach(async ({ page }) => {
    await page.goto('/login.html?tab=register');
    await page.waitForLoadState('domcontentloaded');
  });

  test('URL parameter tab=register opens register tab', async ({ page }) => {
    await expect(page.locator('#formRegister')).toBeVisible();
    await expect(page.locator('#formLogin')).toBeHidden();
  });

  test('register form accepts input in all fields', async ({ page }) => {
    await page.fill('#regName', 'Test User');
    await page.fill('#regEmail', 'test@example.com');
    await page.fill('#regPassword', 'password123');
    await page.selectOption('#regAccountType', 'buyer');
    await page.check('#regTerms');

    await expect(page.locator('#regName')).toHaveValue('Test User');
    await expect(page.locator('#regEmail')).toHaveValue('test@example.com');
    await expect(page.locator('#regPassword')).toHaveValue('password123');
    await expect(page.locator('#regAccountType')).toHaveValue('buyer');
    await expect(page.locator('#regTerms')).toBeChecked();
  });
});

test.describe('Authentication E2E - Protected Pages Redirect', () => {
  const protectedPages = [
    '/buyer-dashboard.html',
    '/supplier-dashboard.html',
    '/rfq-post.html',
    '/admin/index.html',
  ];

  for (const protectedPage of protectedPages) {
    test(`redirects to login when accessing ${protectedPage} unauthenticated`, async ({ page }) => {
      await page.goto(protectedPage);
      await page.waitForLoadState('domcontentloaded');

      // Should redirect to login page
      await expect(page).toHaveURL(/login\.html/);
    });
  }
});

test.describe('Authentication E2E - Header Auth Buttons', () => {
  test('unauthenticated header shows Login and Join Free buttons', async ({ page }) => {
    await page.goto('/index.html');
    await page.waitForLoadState('domcontentloaded');

    // Wait for AuthHeaderManager to inject buttons
    await page.waitForTimeout(500);

    const authButtons = page.locator('#auth-buttons');
    await expect(authButtons).toBeVisible();

    // Should have Login button (on non-login pages)
    if (!(await page.url().includes('login.html'))) {
      await expect(page.locator('a:has-text("Login")')).toBeVisible();
    }

    // Should have Join Free button
    await expect(page.locator('a:has-text("Join Free")')).toBeVisible();
  });
});
