# 02 — Web Security

Covers checklist items **4, 5, 6, 7, 8, 9, 10**.

---

## 4. API security

**What good looks like**
- Every endpoint has an auth check (item 1) and ownership/role check (items 2–3).
- Request bodies/queries/params are validated against a schema; unknown fields are stripped or rejected.
- Only intended HTTP methods exist (`GET` doesn't mutate state).
- Consistent error responses without stack traces, SQL errors, or internal paths.
- No debug/test endpoints in production (`/api/debug`, `/api/seed`, `/api/admin/run`).
- Third-party keys are used server-side only; GraphQL APIs have depth/complexity limits if public.
- Service-to-service endpoints require a shared secret/signature, not just an unguessable URL.

**Red flags**
- `GET /api/data?table=anything` — client-controlled resource/table/query.
- `try { ... } catch (e) { res.json(e) }` leaking stack traces or DB errors.
- Route accepts `...req.body` straight into a DB write.
- Publicly writable upload endpoint with no size/type limits.
- An AI endpoint that lets users set the model, system prompt, or max tokens freely (cost abuse → see item 10).

**How to verify** — list all routes/services/actions, map each to its auth + validation, curl one unauthenticated and one with a tampered body. Check for `console.log(process.env)`-style debug routes.

**Fix** — shared validation middleware (zod / joi / pydantic / Laravel FormRequest), error handler that maps to generic messages, delete debug routes.

---

## 5. Input validation

**What good looks like**
- Server-side schema validation on body, query, path params and headers for every write and every query filter.
- Allowlists (enum, type, max length) rather than denylists; explicit size limits on strings, arrays, pagination size (item 32), and file uploads (type, extension, size, content sniffing).
- Unknown fields rejected or stripped — no mass assignment (items 2–3).
- Numbers/enums coerced and range-checked; IDs validated as UUIDs where applicable.
- Client-side validation exists for UX but is **not** trusted.

**Red flags**
- `parseInt` without bounds; `limit`/`offset` taken from the client unbounded.
- Validation only in the React form / frontend; the API accepts anything.
- `req.body` used directly; `Object.assign`; GraphQL input with no schema limits.
- Zod schema missing or only typing the response, not the input.
- File upload trusting `Content-Type` header or original filename; path traversal via filename (`../../`).

**How to verify** — pick 3–5 endpoints and check each input path for a schema; grep for `parseInt`, `Number(`, `limit`, `where: req.query`.

**Fix** — one schema per endpoint (zod / yup / pydantic / valibot / Laravel FormRequest); reject unknown keys; cap lengths; validate file uploads (type, size, storage with random name, serve from non-executable bucket).

---

## 6. SQL injection protection

**What good looks like**
- Parameterized queries or ORM query builders everywhere — values bound, never concatenated.
- Raw SQL only with placeholders (`$1`, `?`) and static query text; no template-literal SQL with user input.
- The app's DB role is least privilege (no `SUPERUSER`, no DDL in prod — see item 13).
- User-controlled sort/column names checked against an allowlist, not interpolated.

**Red flags**
- `` db.query(`SELECT * FROM users WHERE email = '${email}'`) ``
- `prisma.$queryRawUnsafe(...)`, `knex.raw` with template interpolation, `sequelize.query` with string concatenation, `cursor.execute(f"...{x}")`.
- `ORDER BY ${req.query.sort}` with no allowlist.
- Supabase `.rpc()` calling a `SECURITY DEFINER` function that builds dynamic SQL — check the SQL function body.
- NoSQL (MongoDB): `req.body` passed straight to `find()` (operator injection like `{"$ne": null}`), or `{$where: ...}`.

**How to verify** — grep `queryRaw`, `queryRawUnsafe`, `executeRaw`, `.raw(`, `sequelize.query`, `cursor.execute`, `f"SELECT`, `format!(` (Rust), string concat near `SELECT|INSERT|UPDATE|DELETE`. Inspect each hit.

**Fix** — always parameterized: Prisma tagged `$queryRaw` with `Prisma.sql`, `knex.raw('... WHERE id = ?', [id])`, `cursor.execute('... %s', (val,))`, Supabase query builder (`.eq('id', id)`). Validate sort/filter columns against a fixed allowlist.

---

## 7. XSS protection

**What good looks like**
- Framework escaping by default (React/JSX, Vue, Svelte, Angular templates) and no raw injection sinks.
- Any HTML rendered from user content (markdown, rich text, notes, comments) sanitized with a maintained library (DOMPurify / sanitize-html / bleach) — ideally server-side before storage or render.
- A Content-Security-Policy header is set (at least for public apps).
- Session cookies `HttpOnly` so XSS can't read them (item 15).
- User-generated links/URLs validated (`javascript:` and `data:` blocked).

**Red flags**
- `dangerouslySetInnerHTML`, `innerHTML =`, `v-html`, `document.write`, `outerHTML` with any user-reachable data.
- Markdown rendered with `marked`/`react-markdown` + `rehype-raw` without sanitization.
- `href={user.url}` without protocol check (`javascript:alert(1)`).
- `eval()` / `new Function()` on API/user content; `postMessage` wildcard.
- No CSP at all where the app renders user content.

**How to verify** — grep the sinks listed in item 4 of the scan; trace whether the value can come from a user, URL param, or API response. Check how markdown/rich text is rendered.

**Fix** — avoid raw HTML; if needed sanitize with DOMPurify (client) or sanitize-html/bleach (server) with a strict allowlist; validate link protocols; add CSP (`default-src 'self'`, adjust for your host) — mobile/desktop apps: check WebView injection equivalents.

---

## 8. CSRF protection

**What good looks like**
- If auth uses **cookies**, state-changing requests require a CSRF defense: SameSite=Lax/Strict cookies **plus** a CSRF token or Origin/Referer check (`next-auth` has built-in CSRF; Django/Laravel/Rails have built-ins).
- If auth uses `Authorization: Bearer` headers (no cookies), CSRF is largely N/A — say so in the report.
- State-changing endpoints are not `GET`.
- OAuth flows validate `state`.

**Red flags**
- Cookie session with `SameSite=None` and no CSRF token/Origin check.
- Framework CSRF middleware disabled (`csrf_exempt`, `csrf: false`).
- APIs that accept both cookie and header auth but skip Origin checks.
- Cookie `SameSite` unset and cross-site POSTs work (`fetch` with `credentials: 'include'` from any origin).

**How to verify** — determine auth mechanism first (cookie vs bearer). If cookie: check cookie `SameSite`; find CSRF middleware/config; test a POST from a different origin or inspect whether an Origin check exists.

**Fix** — `SameSite=Lax` or `Strict` + framework CSRF token (or server-side Origin allowlist check on mutating requests).

---

## 9. CORS configuration

**What good looks like**
- Explicit allowlist of origins (`https://app.example.com`, preview deployments if needed); dev origins only in dev.
- Credentials allowed only for trusted origins; wildcard `*` never combined with credentials.
- Only needed methods/headers allowed.
- Requests with no `Origin` (curl, server-to-server) handled intentionally.

**Red flags**
- `origin: '*'` or `cors()` with no options on an API that has auth data.
- `origin: true` (reflects any origin) or `origin: req.headers.origin` with `credentials: true` — that's effectively "any site can make authenticated requests" (and worse than `*` because credentials work).
- `Access-Control-Allow-Origin` echoed from request without allowlist.
- `allowedHeaders: ['*']`, `methods: ['*']` unnecessary.
- Old Lovable/Bolt templates with `Access-Control-Allow-Origin: *` in a serverless function.

**How to verify** — grep CORS config; send `curl -i -H "Origin: https://evil.example" https://api...` and inspect `Access-Control-Allow-Origin` / `-Credentials` in the response.

**Fix** — array allowlist driven by env; reject unknown origins; never combine wildcard/reflection with credentials.

---

## 10. Rate limiting

**What good looks like**
- Rate limits on: login, signup, password reset / OTP (per IP **and** per account), contact forms, any expensive endpoint (AI/LLM, image generation, exports, email/SMS), and public search/read APIs.
- Limits return `429` with `Retry-After`; login has progressive backoff or lockout after repeated failures.
- Implemented at the edge/platform where possible (Vercel Firewall / Cloudflare / API gateway) or with Redis/Upstash/DB counter — not in-memory only if serverless (in-memory resets per cold start and doesn't work across instances).
- AI endpoints also have usage quotas/billing caps per user/key so a single account can't burn your budget.

**Red flags**
- No rate-limit middleware anywhere (`express-rate-limit`, `@upstash/ratelimit`, `slowapi`, Laravel `throttle`, Vercel/Cloudflare rules).
- In-memory `Map` counters in serverless functions.
- Unlimited AI calls with your API key and no per-user cap; client-side-only throttling.
- Password reset / OTP endpoint without limits (SMS bombing, email bombing, brute force).
- No `max_tokens` cap on LLM calls.

**How to verify** — grep `ratelimit`, `rate_limit`, `throttle`, `429`; check host config files (`vercel.json`, `wrangler.toml`, firewall rules) — if only in the provider dashboard, mark UNVERIFIED with a manual check. For AI apps, look at token/usage caps.

**Fix** — platform firewall + app-level limiter keyed by IP/user/route; stricter bucket for auth routes (e.g. 5–10 login attempts / 15 min); quotas + `max_tokens` for AI.
