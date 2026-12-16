# 07 — Testing

Covers checklist items **34, 35, 36, 37, 38**.

Vibe-coded apps usually have **zero tests** — AI tools say "it works" because it compiled and the happy path looked fine in the preview. Judge testing honestly: a project with no test files is a FAIL on 34–36, and the right advice is to add a few high-value tests, not 100% coverage.

---

## 34. Unit testing

**What good looks like**
- A test runner is configured and `npm test` / `pytest` / `vitest` / `jest` / `bun test` runs green from a clean checkout.
- Tests exist for the **logic that matters**: pricing/tax/discount calculations, permission helpers, validation schemas, date/format utilities, business rules (quota/credit deduction), auth token helpers.
- Meaningful assertions on behavior, not snapshot-of-everything or tests that mirror the implementation.
- Critical modules have reasonable coverage; coverage tooling optional.
- Tests are deterministic (no network, time/random mocked) and fast (< a few seconds for unit suite).
- CI runs them on every push/PR (item 47).

**Red flags**
- No test files at all; no test script in `package.json`.
- Only an example `App.test.tsx` from the starter template.
- Tests for trivial getters but nothing for money/permissions.
- AI-generated tests that pass without asserting anything, or assert `expect(true).toBe(true)`; tests written after code to match buggy behavior.
- Tests that hit the real network/DB in unit layer → flaky.

**How to verify** — count test files (`*.test.*`, `*.spec.*`, `tests/`, `__tests__/`); read `package.json` scripts; read 2–3 tests to see if assertions are real; run the unit test command if dependencies are installed (or mark UNVERIFIED: "run `npm test`").

**Fix** — add Vitest/Jest/pytest; start with 5–10 tests on pricing/entitlement/permissions/validation; make `npm test` pass; wire into CI.

---

## 35. Integration testing

**What good looks like**
- Tests exercise real API route handlers/server actions against a test database (SQLite/Postgres test container, Supabase local, test schema) — not mocks everywhere.
- Auth flows tested: signup → login → protected endpoint → unauthorized request rejected.
- **Authorization tests** exist (IDOR/ownership): user A cannot read/update/delete user B's record — this is the single highest-value integration test for vibe-coded apps.
- Payment/webhook handlers tested with provider-signed test payloads (Stripe CLI fixtures / `stripe.webhooks.generateTestHeaderString`), including duplicate event idempotency and bad signature → 400.
- Validation tested: bad input → 422/400 with field errors.
- Test DB is isolated from production/dev; migrations applied in test setup; each test cleans up.
- Runs in CI with a DB service container / local Supabase.

**Red flags**
- No API-level tests; only unit tests of helpers.
- Tests mock the DB and auth entirely, so an unprotected route or wrong SQL passes.
- Webhook tests don't verify signatures; no test that an unauthenticated request is rejected.
- Integration tests point at the real dev/prod DB (dangerous — tests may wipe data).
- No fixtures/factories; test setup missing.

**How to verify** — look for `tests/integration`, `*.api.test.*`, `supertest`, `httpx`, `TestClient`, `request(app)`, `playwright.request`, test DB config, CI service containers. Read one auth test and one webhook test.

**Fix** — add route-level tests with supertest/FastAPI TestClient/Next route invocation; test unauthenticated 401 + cross-user 403/404 + validation 400 + webhook bad/good signature + idempotency.

---

## 36. End-to-end testing

**What good looks like**
- Playwright (preferred) or Cypress installed with at least one **happy-path** E2E: load home → sign up/log in → core action (create item / generate / post) → see result → logout (and checkout flow if paid, using Stripe test mode/cards).
- Tests run against a real running app (preview deployment or local server) with a dedicated test account in a non-production DB; auth state reused via storage state.
- Stable selectors (`getByRole`/`data-testid`), no arbitrary sleeps; auto-wait; retries configured for CI.
- Runs in CI on PRs or at least pre-deploy (smoke suite); failures visible.
- Mobile viewport project included if mobile matters.
- Screenshots/traces on failure for debugging.

**Red flags**
- No E2E setup; only manual clicking in the preview.
- A single Cypress test from a template pointing to `example.cypress.io`.
- E2E runs against production data with real credit cards / real emails.
- Flaky sleeps, hardcoded localhost URLs, absolute waits; tests that skip failures.
- No smoke test after deploy — regressions discovered by users.

**How to verify** — look for `playwright.config.*`, `cypress.config.*`, `e2e/`, `tests/e2e`, `.github/workflows` steps running them; read the spec to see if it covers a real core flow with assertions.

**Fix** — add Playwright + one signup→core-action→verify spec; use storage state for auth; test Stripe with `4242 4242 4242 4242` in test mode; run against preview URL in CI.

---

## 37. Load testing

**What good looks like**
- Critical endpoints load-tested with k6, Artillery, autocannon, or Locust (even a light script counts): homepage, login, main list/detail API, AI generation endpoint, checkout session creation.
- Defined expected load (e.g. 100 concurrent users, 20 req/s) and measured p95 latency + error rate; results recorded.
- Rate limits (item 10) verified under load — limits trigger as intended without breaking legitimate users.
- DB connection limits checked: serverless + pooler (item 42); connection pool exhaustion, timeouts tuned; N+1 patterns show up under load.
- External dependencies' limits understood (payment provider rate limits, LLM provider TPM/RPM quotas, email quotas, storage bandwidth).
- A simple smoke load test runs after major releases; budget/cost under expected traffic estimated (especially AI tokens).
- Load tests don't run against prod without permission/coordination.

**Red flags**
- Never tested beyond one user; "it's fast on localhost".
- No connection pooler on serverless Postgres → connection errors at low concurrency.
- LLM endpoint with no queue/timeout → provider 429s bubble up as 500s; no per-user quota.
- No timeout on external calls → requests pile up and exhaust workers.
- Upload/export endpoints synchronous and heavy, unbounded memory.
- Rate-limit counters in memory → ineffective across serverless instances under real load.

**How to verify** — look for `loadtest/`, `k6/`, `*.k6.js`, `artillery*.yml`, `locustfile.py`; if absent → FAIL/UNVERIFIED guidance: add a k6 script and run against staging. Check timeouts, pooler, and queue patterns in code. Light load tests are fine for small apps; note the expected scale in the report.

**Fix** — add k6 script for 2–3 key flows with thresholds (`http_req_duration p95 < 800ms`, error rate < 1%); fix pooler/timeouts/429 handling; add provider quota monitoring.

---

## 38. Security testing

**What good looks like**
- Automated scanning configured and run: dependency audit (item 17), static analysis (Semgrep, CodeQL, Snyk Code, SonarQube — free tiers exist), secret scanning (GitHub secret scanning + push protection, gitleaks/trufflehog), and optionally OWASP ZAP baseline against staging.
- Authorization tests in the suite (cross-user access attempts, role escalation attempts) — security regression tests, not just one-off review.
- This 50-point audit done and P0s fixed; an independent review/pentest before handling real money/PII at scale (at minimum a second pair of eyes or an automated scanner + manual authz checks).
- Findings tracked and fixed; `.github/dependabot.yml` + CodeQL workflow in repo (free for public repos).
- No test/scan results ignored; vuln disclosure contact minimally documented (security.txt optional).
- Auth logic edge cases covered: expired token, tampered JWT, missing session, role change.

**Red flags**
- No security tooling in CI; only manual "it seems fine".
- Secrets in git history never scanned; `npm audit` never run.
- No tests that an unauthenticated/cross-tenant request fails.
- Intrusive scanners run against production without permission (causes bans/outages) — do it on staging.
- AI-generated auth code never reviewed by anyone; "security through obscurity" (hidden admin URL, unguessable ID).
- Security headers/CSP absent (item 7/46 related).

**How to verify** — check `.github/workflows` for CodeQL/Semgrep/Snyk/audit/zap steps; grep for authz tests (401/403/cross-user cases); check Dependabot config; note which security tests are manual. Running a baseline ZAP against a local/staging preview is optional (ask user first; never against prod without permission).

**Fix** — add GitHub CodeQL + Dependabot (free) and `npm audit --omit=dev` in CI; add gitleaks; write authz integration tests; schedule a ZAP baseline on staging; fix P0/P1 findings before launch.
