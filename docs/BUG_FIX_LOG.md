# Bharat Organic Mart — Bug Fix Log

**Tracking Bug Descriptions, Root Causes, Fixes, and Regression Test Results**

> **Verification Standard:** Only bugs with confirmed root causes and verified fixes are recorded here. Suspected issues without reproduction steps are tracked in `PROJECT_STATUS.md` under "Known Issues."

---

## Template for Future Entries

When a bug is confirmed and fixed, add an entry using this format:

```markdown
### BUG-YYYYMMDD-XXX: [Short Descriptive Title]

**Date Reported:** YYYY-MM-DD  
**Date Resolved:** YYYY-MM-DD  
**Severity:** Critical / High / Medium / Low  
**Status:** FIXED / VERIFIED / REGRESSION

**Description:**
[Clear description of the bug behavior]

**Confirmed Root Cause:**
[Exact technical cause identified through debugging]

**Affected Files:**
- `path/to/file1.html:line-range`
- `path/to/file2.js:line-range`

**Fix Applied:**
[Summary of the fix with reference to specific lines changed]

**Regression Test:**
- Test case: [Description]
- Command: [Test command run]
- Result: PASS / FAIL
- Date: YYYY-MM-DD

**Verification Method:**
[How the fix was verified — unit test, integration test, manual steps, security scan]

---

```

---

## Current Entries

*No confirmed bug fixes recorded yet. This log will be populated as bugs are discovered, diagnosed, and fixed through the mandatory TDD and security review processes.*

---

## Suspected Issues (Not Yet Confirmed — From PROJECT_STATUS.md)

The following items are **suspected issues** that require investigation before they can be logged as confirmed bugs:

| ID | Area | Suspected Issue | Verification Needed |
|----|------|-----------------|---------------------|
| S-001 | Auth | Session restoration fails after token expiry / network loss | Write integration test for token refresh flow |
| S-002 | Auth | `user_metadata.role` could be tampered by user (client-side) | Verify server-side role enforcement via RLS / `user_profiles` |
| S-003 | Security | XSS possible on RFQ form inputs (title, description) | Penetration test with payload injection |
| S-004 | Security | IDOR on listing detail / RFQ detail pages | Test cross-user data access with different auth tokens |
| S-005 | Security | Role escalation via manipulated `user_metadata` | Attempt to access admin dashboard with buyer token |
| S-006 | Data | RFQ submission lacks server-side validation | Test malformed payloads directly against Supabase |
| S-007 | UI | Mobile navigation toggle (`toggleMobileNav`) not defined in all pages | Audit all pages for missing function |
| S-008 | Performance | No pagination on directory / RFQ listings | Load test with 500+ records |

---

## Investigation Queue

*Items to investigate in priority order (per Phase 2+ roadmap):*

1. **Authentication Edge Cases** — Token refresh, logout, session restore, password reset
2. **Supabase RLS Policy Verification** — Every user-data table must be tested for cross-role access
3. **Input Validation & Sanitization** — All forms (RFQ, profile, listing, certification)
4. **Role-Based Access Control** — Client guards + server RLS alignment
5. **RFQ Lifecycle** — Post → View → Respond → Notify → Order flow

---

## Regression Test Results Log

*To be populated after testing infrastructure is established (Phase 2).*

| Test Suite | Date | Total Tests | Passed | Failed | Notes |
|------------|------|-------------|--------|--------|-------|
| — | — | — | — | — | No test framework installed yet |

---

## Notes for Future Sessions

1. **Always reproduce before logging** — Do not log a bug without a confirmed reproduction path.
2. **TDD for fixes** — Write a failing test first, then fix, then verify green.
3. **Security issues get priority** — Any auth bypass, IDOR, or RLS failure is Critical severity.
4. **Link to PROJECT_HISTORY.md** — Reference the session where the fix was implemented.
5. **Never weaken tests** — If a test is flaky, fix the code, not the test.