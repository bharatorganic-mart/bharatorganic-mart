# Bharat Organic Mart — Project Instructions

## 1. Project Overview

Bharat Organic Mart (BOM) is a certified organic B2B marketplace connecting organic farmers, FPOs, processors, suppliers, exporters, importers and wholesale buyers.

### Technology Stack
- Frontend: HTML, CSS, JavaScript, Tailwind CSS.
- Backend: Supabase.
- Database: PostgreSQL.
- Authentication: Supabase Auth.
- Version Control: Git and GitHub.

### Main Application Modules
- Homepage and navigation.
- Buyer and supplier registration.
- Buyer and supplier dashboards.
- Organic marketplace and directory listings.
- Buyer requirements (RFQ).
- Supplier responses.
- Certification and learning centre.
- Admin functionality.

## 2. Mandatory Development Workflow

Use installed Claude Code skills and Superpowers whenever relevant.

Required skills include:
- `superpowers:brainstorming` — Understand requirements and explore solutions.
- `superpowers:writing-plans` — Prepare implementation plans.
- `superpowers:systematic-debugging` — Investigate bugs and identify root causes.
- `superpowers:test-driven-development` — Follow TDD.
- `superpowers:executing-plans` — Implement approved plans.
- `superpowers:requesting-code-review` — Review significant changes.
- `superpowers:verification-before-completion` — Verify results before claiming completion.
- `design-taste-frontend` — For frontend design and UI improvements.
- `security-review` — For security reviews.

Do not skip applicable skills.

For significant features or architectural changes:
1. Understand the requirements.
2. Inspect the existing implementation.
3. Identify dependencies and risks.
4. Prepare a proposed plan.
5. Obtain approval before significant implementation.
6. Implement and verify the approved changes.

## 3. Mandatory Testing and TDD

Testing is compulsory for every significant feature and bug fix.

### 3.1 Unit Testing
- Test important functions and business logic.
- Cover positive, negative and edge cases.
- Test input validation and error handling.
- Verify role handling and business rules.

### 3.2 Integration Testing

Test interactions between:
- Frontend and Supabase.
- Authentication and user profiles.
- Buyer and supplier workflows.
- RFQ submission and database operations.
- Supplier responses.
- Dashboard access and role-based navigation.

### 3.3 Test-Driven Development

Follow the Red-Green-Refactor process:

1. Write the test first.
2. Run the test and confirm it fails for the expected reason.
3. Implement the minimum required code.
4. Run the test again.
5. Refactor without breaking existing functionality.

Never weaken, bypass or remove tests simply to achieve a passing result.

If the existing project lacks a suitable testing framework, inspect available options and propose a solution before installing new dependencies.

### 3.4 Regression Testing
- Run relevant existing tests after changes.
- Verify previously working functionality.
- Check related pages and workflows.
- Report failures honestly.

Never claim a test passed unless it was actually executed.

## 4. Security Audit and Penetration Testing

After significant feature implementation, act as an independent security auditor and penetration tester.

Attempt to identify how the feature could fail, be misused or be exploited.

### Security Checklist
- Authentication bypass.
- Broken access control.
- IDOR vulnerabilities.
- Role escalation.
- Supabase RLS weaknesses.
- XSS and injection vulnerabilities.
- Input validation failures.
- Session handling weaknesses.
- Exposed API keys and secrets.
- Insecure file uploads.
- Missing rate limiting.
- Sensitive information exposure.
- Insecure administrative routes.

### Security Reporting

For every finding, provide:
- Finding ID.
- Severity: Critical, High, Medium or Low.
- Affected file and exact line number.
- Evidence and reproduction steps.
- Potential impact.
- Recommended remediation.
- Verification method.

Discuss findings and fix them one at a time.

Use safe, non-destructive testing. Never attack production systems or access other users' private data.

Do not claim a security review is complete if it was not performed.

## 5. Performance and Load Testing

Evaluate the application's ability to handle growth.

### Performance Areas
- Database query efficiency.
- API response times.
- Database indexing.
- Pagination and caching.
- Frontend rendering.
- Authentication request frequency.
- Concurrent RFQ submissions.
- Network performance.

### Load Testing Targets

Prepare realistic load-testing scenarios for:
- 100 concurrent users.
- 500 concurrent users.
- 1,000 concurrent users.
- 5,000 concurrent users.

Use a dedicated test environment and realistic test data.

Never generate artificial traffic against production without explicit approval.

Do not claim that a load test passed unless actual testing was performed and measurable results are available.

## 6. Supabase and Production Database Protection — CRITICAL

Production Supabase protection is mandatory.

Never execute SQL or modify production Supabase without my explicit approval.

Do not independently:
- Create, delete or modify production tables.
- Change database schemas.
- Modify RLS policies.
- Execute migrations.
- Delete or modify production records.
- Change authentication settings.
- Modify production database configuration.

### Database Change Workflow

For every database-related task:

1. Inspect the existing implementation.
2. Review relevant local migration files.
3. Identify the exact database requirements.
4. Explain the proposed changes.
5. Prepare SQL separately when required.
6. Show the SQL and its expected impact.
7. Wait for my explicit approval.

I will execute approved production SQL manually.

Never assume local migrations have been applied to production.

Clearly distinguish local development changes from production database changes.

## 7. Git and File Protection

Before making any changes:

- Inspect Git status.
- Review existing uncommitted changes.
- Identify modified and untracked files.
- Understand which existing changes must be preserved.

Never:
- Discard existing changes.
- Restore files blindly.
- Delete files without approval.
- Use destructive Git commands without approval.
- Reset or overwrite uncommitted work.
- Commit or amend without approval.
- Push to GitHub without approval.
- Deploy without approval.

After implementation:
- Show the exact Git diff.
- List all modified and created files.
- Explain why each file was changed.

Modify only the files necessary for the approved task.

## 8. Authentication and Authorization

Authentication is a critical application component.

Always preserve:
- Supabase client initialization.
- Login and registration.
- Logout.
- Session persistence.
- Session restoration.
- Buyer and supplier roles.
- Other operator roles.
- Role-based navigation.
- Dashboard redirects.

Never create duplicate Supabase clients.

Never change a user's database role simply to fix a frontend navigation issue.

Frontend navigation must never replace backend authorization or Supabase RLS protection.

### Required Authentication Tests

Test:
1. Logged-out users.
2. Logged-in buyers.
3. Logged-in suppliers.
4. Other operator roles.
5. Session restoration after page refresh.
6. Login and logout.
7. Dashboard redirects.
8. Unauthorized access attempts.

Verify that users can only access resources permitted by their actual authorization.

## 9. Frontend Design and User Experience

Use the installed `design-taste-frontend` skill whenever performing UI work.

Maintain:
- Existing brand identity.
- Consistent typography and colours.
- Responsive desktop, tablet and mobile layouts.
- Accessible controls.
- Mobile usability.
- Professional B2B marketplace design.
- Consistent navigation and interactions.

Do not redesign unrelated pages.

Preserve existing:
- HTML IDs.
- JavaScript hooks.
- Data attributes.
- Supabase queries.
- Navigation destinations.
- Existing business functionality.

Do not replace working functionality merely to improve visual appearance.

## 10. Code Quality and Architecture

- Write clean, maintainable and reusable code.
- Avoid unnecessary dependencies.
- Handle errors properly.
- Validate user input.
- Avoid duplicated logic.
- Follow secure coding practices.
- Keep functions and modules focused.
- Avoid unnecessary architectural changes.
- Preserve existing working integrations.

Before introducing a new library, framework or dependency, explain why it is needed.

## 11. Required Workflow for Every Significant Feature

Follow this development lifecycle:

1. Understand the requirement.
2. Inspect relevant code and Git status.
3. Invoke applicable Superpowers skills.
4. Identify dependencies and risks.
5. Prepare an implementation plan.
6. Obtain approval where required.
7. Write test cases first.
8. Implement using TDD.
9. Run unit tests.
10. Run integration tests.
11. Conduct security and penetration testing.
12. Fix discovered issues one at a time.
13. Run regression tests.
14. Perform performance and load testing where appropriate.
15. Review the final Git diff.
16. Update project documentation.
17. Provide a completion report.

Do not mark a feature complete merely because the implementation has been written.

## 12. Final Completion Report

Every significant task must include:

- Summary of the work.
- Original problem or requirement.
- Confirmed root cause, if applicable.
- Files modified or created.
- Implementation details.
- Unit test results.
- Integration test results.
- Regression test results.
- Security findings.
- Performance findings.
- Remaining bugs and limitations.
- Final Git diff summary.
- Manual actions required.

Clearly classify every result as:

- VERIFIED
- FAILED
- NOT VERIFIED
- NOT APPLICABLE

Never invent test results or hide failures.

## 13. Communication and Working Style

- Use simple English and step-by-step explanations.
- Show actual evidence before claiming a root cause.
- Explain technical problems before proposing fixes.
- Recommend the minimum safe solution.
- Do not implement unrelated features.
- Ask for clarification when requirements are unclear.
- Avoid unnecessarily long reports.
- Prioritise correctness, security and reliability over speed.

## 14. Project History and Knowledge Management

Maintaining project history is mandatory.

The objective is to preserve important development decisions, completed work, bugs, fixes, test results and pending tasks across Claude Code sessions.

### 14.1 Maintain Project Documentation

Create and maintain the following files:

**`docs/PROJECT_HISTORY.md`**
- Chronological record of significant development work.
- Date and task description.
- Files modified.
- Problems discovered.
- Confirmed root causes.
- Solutions implemented.
- Tests performed and results.
- Remaining issues.

**`docs/PROJECT_STATUS.md`**
- Current project status.
- Completed modules.
- In-progress modules.
- Known bugs.
- Pending development tasks.
- Current technical limitations.
- Next recommended actions.

**`docs/TECHNICAL_DECISIONS.md`**
- Important architectural decisions.
- Reasons for choosing a particular implementation.
- Database and API design decisions.
- Authentication and authorization decisions.
- Alternatives considered.

**`docs/BUG_FIX_LOG.md`**
- Bug description.
- Confirmed root cause.
- Affected files.
- Fix applied.
- Regression test results.
- Date resolved.

Do not create duplicate documentation files if equivalent project documentation already exists. Inspect the existing documentation first.

### 14.2 Update History After Significant Work

After every significant completed task:

1. Record what was requested.
2. Record what was investigated.
3. Record the confirmed root cause.
4. Record the implementation.
5. List modified files.
6. Record tests actually executed.
7. Record passed and failed tests.
8. Record security findings.
9. Record pending issues.
10. Update PROJECT_STATUS.md.

Never record an unimplemented proposal as a completed fix.

Never report an unexecuted test as passed.

### 14.3 Session Continuity

At the beginning of every new Claude Code session:

1. Read CLAUDE.md.
2. Read docs/PROJECT_STATUS.md if it exists.
3. Read the latest relevant entries in docs/PROJECT_HISTORY.md.
4. Check Git status.
5. Identify unfinished tasks.
6. Review relevant technical decisions before changing existing architecture.

Do not reread the entire history unnecessarily. Retrieve only relevant information.

### 14.4 Session Handover

At the end of a significant work session, prepare a short handover containing:

- What was completed.
- What remains unfinished.
- Current errors or blockers.
- Files changed.
- Tests executed.
- Next recommended action.

Save the handover in docs/PROJECT_STATUS.md.

### 14.5 Documentation Safety

- Do not overwrite existing documentation blindly.
- Preserve historical entries.
- Append new history instead of replacing old entries.
- Do not store passwords, API keys, tokens or secrets.
- Do not store private customer information.
- Do not claim database changes occurred unless verified.
- Distinguish local changes from production changes.

### 14.6 Git History

Use Git commits as an additional source of development history.

Never commit, amend, reset or push without my approval.

Documentation history and Git history must not contradict each other.

## 15. Golden Rules

1. Writing code does not mean a feature is complete.
2. Testing must be performed before claiming completion.
3. Security must be reviewed after significant feature implementation.
4. Production Supabase changes always require my explicit approval.
5. Existing working functionality must be protected.
6. Git changes must be reviewed and approved.
7. Important development work must be documented.
8. Unverified assumptions must never be presented as facts.

**Ultimate Objective:**

Build Bharat Organic Mart into a secure, reliable, scalable and production-ready international organic B2B marketplace.

Every significant change must leave behind working code, verified test results and sufficient documentation for the next Claude Code session to continue without losing important project knowledge.