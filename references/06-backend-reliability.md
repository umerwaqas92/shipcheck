# 06 — Backend Reliability

Covers checklist items **20, 31, 40, 41, 42**.

---

## 20. Error handling

**What good looks like**
- Every API route/server action/async handler has try/catch or a central error middleware that catches and formats errors — no unhandled promise rejections crashing serverless functions mid-request.
- Responses use correct status codes: `400` malformed, `401` unauthenticated, `403` forbidden, `404` not found, `409` conflict, `422` validation, `429` rate limited, `500` server error.
- The client gets a safe, human message; details stay in server logs. **No stack traces, SQL errors, file paths, or env values to the user.**
- Expected failures are handled as flow, not exceptions: missing record → 404, duplicate email → 409, invalid token → 401, payment declined → message.
- Third-party calls (Stripe, Supabase, OpenAI, email) wrapped with timeout + catch — one provider outage shows a graceful error, not a hung request or 500 with no message.
- Frontend: error boundaries (`error.tsx`), error UI with retry, failed fetch states, offline/timeout handled; no infinite loading on rejected promises.
- Background jobs/webhooks failures are caught and retried/logged, not silently swallowed.

**Red flags**
- Bare `await` without try/catch in route handlers (an exception → generic platform 500 page/HTML, or process crash).
- `catch (e) {}` swallowing errors and returning success (double-charge or silent data loss).
- `res.status(200).json({ error: ... })` — error with 200 status; everything returns 200.
- `catch (e) { res.json({ message: e.message, stack: e.stack }) }`.
- Missing error boundary — one undefined field blanks the whole SPA.
- Unhandled rejection on `fetch` in client (`await res.json()` without checking `res.ok`), treating error JSON as data.
- Webhook/queue worker throwing after the 2xx — provider won't retry, work lost.

**How to verify** — read 3–5 route handlers and one server action for error paths; grep `catch`, `res.status`, `NextResponse.json`, `HttpResponse`, `ErrorBoundary`, `error.tsx`; look for `e.message`/`e.stack` returned to clients; check fetch wrappers check `res.ok`.

**Fix** — shared `handleError`/`withErrorHandler` wrapper mapping known errors to status codes; generic 500 message; log full error server-side; client fetch wrapper that throws on `!res.ok`; `error.tsx`/ErrorBoundary per route group.

---

## 31. Database indexing

**What good looks like**
- Indexes on foreign key columns (`user_id`, `order_id`, `post_id`) and columns used in hot `WHERE` / `ORDER BY` / `JOIN` / unique lookups (`email`, `slug`, `stripe_customer_id`).
- Unique constraints where business rules require uniqueness (email, username, (user_id, slug)) — enforced by the DB, not just app checks (prevents races).
- Composite indexes ordered correctly (equality columns first, range/sort last) where multi-column filters are hot.
- Query plans checked with `EXPLAIN ANALYZE` on the slowest queries.
- No over-indexing: indexes not added blindly to every column (write cost, storage).
- N+1 queries fixed (Prisma `include`/`select` or join) — indices won't save an N+1 loop.
- Slow query log/pg_stat_statements reviewed once traffic exists.

**Red flags**
- Schema with no indexes except primary keys on a table that clearly queries by `user_id` / `email` / `created_at`.
- Prisma schema without `@@index`/`@index` on relations; Supabase tables created in SQL with no indexes on FKs (Postgres doesn't auto-index referencing side).
- Queries filtering/ordering on unindexed `created_at` on large tables.
- Unique check done only via `findFirst` then `create` (race condition → duplicate rows).
- `SELECT *` with deep includes; sorting in JS after fetching all rows.
- Unbounded sequential scans on a table expected to grow (messages, events, logs).

**How to verify** — read schema/migrations (`@@index`, `CREATE INDEX`, `.index(`); list query filters in hot routes and match to indexes; run `EXPLAIN` if a DB is available (else reason from schema). Flag missing indexes on FK/filter columns as leads.

**Fix** — add indexes via migration (`CREATE INDEX CONCURRENTLY` on big prod tables); add unique constraints; fix N+1; measure with `EXPLAIN ANALYZE`.

---

## 40. Error logging

**What good looks like**
- Server errors are logged in a structured way (JSON or logger: pino/winston/structlog/console with context) including timestamp, route, request/method, user id (not PII), error message, stack (server-only), and a request/correlation id.
- An error tracking service is connected in production (Sentry, Highlight, Axiom, BetterStack, Datadog, Logtail, etc.) for both server and client errors (source maps configured); alerts on new/spiking errors.
- Logs never include passwords, tokens, API keys, full card numbers, cookies, or unnecessary PII; request bodies/headers redacted.
- Log retention configured; logs accessible to the owner (not only ephemeral console output lost after request).
- Unhandled rejections/uncaught exceptions are caught and reported; frontend error boundary reports to tracker.
- Logging is not noisy with `console.log` of every request body in production (cost + PII risk).

**Red flags**
- Only `console.log` scattered, or only `console.error(err)` with no context; nothing collected centrally (platform logs expire in hours/days).
- Client errors never reported — users hit blank screen silently.
- Sentry/analytics not initialized in production; DSN missing; source maps not uploaded (minified stack useless).
- Logging fetch bodies/auth headers/cookies; `console.log(user)` dumping emails/password hashes.
- Secrets in error reports (e.g. Stripe keys in error context or AI prompts/completions).
- Alert fatigue: every 404 paged as error, or no alerts at all.

**How to verify** — grep `console.log|console.error|logger|pino|winston|Sentry|@sentry|captureException|logtail|axiom|datadog`; check instrumentation files (`instrumentation.ts`, `sentry.*.config.*`); look whether PII is passed into logs/reports; check alert config (mark UNVERIFIED if dashboard-only).

**Fix** — add Sentry (or host-provided logging) for server + client with source maps; structured logger with request id; scrub PII/secrets via beforeSend/redaction; alert on error rate, not individual 404s.

---

## 41. Uptime monitoring

**What good looks like**
- External synthetic monitor hitting a lightweight health endpoint (`/api/health` or `/healthz`) or the homepage from at least 2 regions, every 1–5 minutes (UptimeRobot, Better Stack, Checkly, Pingdom, Vercel/Cloudflare monitors, Better Uptime, etc.).
- Alerting to a channel the owner actually reads (email + Slack/Telegram/SMS/webhook); separate alerts for downtime, SSL certificate expiry, and slow responses.
- Health endpoint checks dependencies appropriately (DB reachable, maybe auth provider) but stays fast and does not leak internals or require auth (or is protected by a token); returns 200 only when healthy.
- Critical business flows monitored where possible (login page loads, checkout redirect works, API 200) — not just homepage.
- A public or internal status page optional; incident runbook exists (who to notify, how to roll back — item 49).
- Monitoring covers the API/backend too if separate from the site.

**Red flags**
- No monitoring service at all; "I'll notice if it's down" (you won't).
- Monitor only checks homepage 200 while `/api/checkout` is broken; monitor configured but alerts go to an unread inbox / disabled.
- Health endpoint returns 200 even when DB is down (false green), or `/api/health` leaks env/DB info publicly.
- No SSL-expiry alert; domain auto-renew off; no DNS expiry tracking.
- Free-tier host that sleeps/pauses apps — monitor should detect cold starts vs real downtime.

**How to verify** — look for health route in code; anything external (UptimeRobot etc.) can't be seen in repo → UNVERIFIED with explicit check: "Confirm a monitor exists in <provider>, alerting to <email/Slack>, checking every ≤5 min from ≥2 regions, plus SSL expiry." Check deployment platform's built-in monitoring config files if any.

**Fix** — add `/api/health` route returning `{ ok: true }` (with a DB ping); set up UptimeRobot/Better Stack; alerts to email + chat; enable SSL expiry alerts; add checkout/login synthetic checks.

---

## 42. Performance monitoring

**What good looks like**
- Real-user monitoring (RUM) for web vitals: Vercel Speed Insights/Analytics, Cloudflare Web Analytics, Sentry Performance, PostHog, Google Analytics 4 with vitals, Plausible+plugin — with Core Web Vitals (LCP, INP, CLS) tracked in production.
- Backend APM/observability: request latency, error rate, throughput, slow queries (Sentry Tracing, Axiom, Datadog, New Relic, OpenTelemetry, host-provided logs/metrics, Supabase/Neon query insights).
- A baseline exists: owner knows typical p95 latency/response time and what "slow" looks like; alerts on latency/error spikes, not just downtime.
- Slow query logging enabled for the DB; serverless function duration/cold starts checked (limits, region matching DB region); DB connection pooling (pooler for serverless — e.g. Supabase transaction pooler / Prisma Accelerate / Neon pooler) — serverless + direct Postgres connections is a classic failure under load.
- Load-test/lighthouse baseline captured before launch (item 37) so regressions are visible.
- Costs watched: AI token usage, egress, DB usage alerts so a bug/abuse doesn't run up a bill.

**Red flags**
- Zero analytics/telemetry — can't tell if the app is slow or broken for users.
- Only Google Analytics pageviews; no vitals or server timing.
- Serverless functions in a different region than the DB (every query crosses an ocean); no connection pooling → "too many connections" at ~50 users.
- No LLM token/cost tracking or budget alert on an AI app.
- No slow-query visibility; logs discarded; no latency alerting.

**How to verify** — grep `SpeedInsights`, `Analytics`, `Sentry`, `posthog`, `web-vitals`, `datadog`, `newrelic`, `opentelemetry`, `instrumentation`; check `vercel.json`/Dockerfile region config; look for connection pooler in DB URL (`pooler.supabase.com:6543`, `pgbouncer=true`, Neon pooler) vs direct 5432 in serverless. Dashboard-only → UNVERIFIED with steps.

**Fix** — add web-vitals RUM + Sentry/host APM; enable DB slow-query logs; use a pooler on serverless and co-locate regions; set budget/usage alerts (Vercel spend management, OpenAI/Anthropic limits, Supabase/Neon usage).
