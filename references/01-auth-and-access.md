# 01 — Auth & Access

Covers checklist items **1, 2, 3, 15, 16**.

The #1 source of vibe-coded data breaches: a public API key (Supabase anon key, Firebase config) with RLS/rules turned off, or an API route that trusts a `userId` sent by the client. Judge by what the **server** enforces, never by what the UI hides.

---

## 1. Authentication

**What good looks like**
- Every non-public page, API route and server action requires a valid session — enforced on the server (middleware, guard, decorator, `requireUser()`), not just by redirecting in the UI.
- Login, signup, password reset and OAuth are real flows. No mock/dev login, default credentials, or "skip auth" flag left in production.
- Password reset tokens are random, single-use, short-lived (≤ 1 hour), and invalidated after use.
- OAuth uses PKCE and validates `state`; redirect URIs are allowlisted.
- Admin accounts have MFA or SSO.

**Red flags**
- `if (!user) router.push('/login')` is the only protection — the API still returns data with no session.
- `GET /api/users`, `/api/orders` return rows unauthenticated.
- Backdoors: `?dev=true`, hardcoded admin password, seeded test account with a known password in prod.
- The server trusts a `userId` supplied in the request body or query.

**How to verify**
- Enumerate every API route/server action: Next.js `app/api/**/route.ts`, server actions, `middleware.ts`; Express routers; FastAPI dependencies; Laravel routes + middleware.
- Call a protected endpoint without credentials: `curl -i https://app.example.com/api/admin/users`. A `200` unauthenticated is a **P0**.
- Confirm the middleware matcher includes API routes, not just pages.

**Fix** — one central auth guard that denies by default; explicitly allowlist public routes (`/`, `/login`, `/signup`, `/api/webhooks/*`, health check).

---

## 2. Authorization

**What good looks like**
- Every read/write of a record checks ownership or tenant membership on the server: `WHERE id = $1 AND user_id = $sessionUser`.
- The server derives user/tenant from the session — never from body/query params.
- List endpoints filter to the session user's/tenant's rows.
- Admin actions re-check role on each request server-side.

**Red flags (IDOR)**
- `prisma.invoice.findUnique({ where: { id: req.params.id } })` with no owner check.
- Update/delete by id with no ownership check.
- Client sends `user_id`, `organization_id`, `role`, or `isAdmin` and the server applies it.
- Sequential integer IDs with no scoping — guessable and enumerable.

**How to verify**
- Grep lookups by id: `findUnique`, `findById`, `get_object_or_404`, `.where('id'`, `SELECT ... WHERE id =`.
- Trace whether the session user/tenant appears in the `WHERE` clause or a following ownership assert.
- Check every mutating endpoint for mass assignment: `...req.body`, `Object.assign(record, body)`, `update(req.body)`.

**Fix** — scope every query by session user/tenant; allowlist updatable fields (never spread `req.body` into the DB).

---

## 3. Role-based access control (RBAC)

**What good looks like**
- Roles/permissions defined in code or DB and checked server-side per action/route (`requireRole('admin')`).
- Signup always assigns the lowest-privilege role; users can't set their own role.
- Role changes are admin-only and logged.
- Least privilege: a member cannot delete the org or invite admins; a viewer cannot mutate.

**Red flags**
- `role: req.body.role`, `isAdmin: true` accepted at signup or profile update.
- Role lives only in localStorage/JWT and is trusted without checking the DB.
- UI hides the admin button, but `/api/admin/*` works for any logged-in user.
- A single `isAdmin` boolean used for things that should be per-resource permissions.

**How to verify** — grep `role`, `isAdmin`, `admin`, `permission`, `can(`; trace every read and whether enforcement is server-side. For each role, ask what the API actually allows.

**Fix** — a central `requireRole(...)` / policy check on every privileged route; reject privilege fields from user input.

---

## 15. Session management

**What good looks like**
- Session cookie: `HttpOnly`, `Secure`, `SameSite=Lax` or `Strict` (or tokens in memory + refresh cookie).
- Sessions expire (idle + absolute); session/token rotates on login and privilege change.
- Logout invalidates the session server-side (or uses very short-lived access tokens + refresh rotation).
- Tokens never appear in URLs, logs, or `Referer` headers.
- Cookie-based sessions have CSRF protection (see item 8).

**Red flags**
- `localStorage.setItem('token', ...)` — any XSS steals the session (see item 7).
- JWT with a 30-day expiry and no revocation path; logout only deletes localStorage.
- Cookie missing `HttpOnly`/`Secure`/`SameSite`.
- `jwt.decode()` (no signature check) or accepting `alg: none`.
- Session id in a query string.

**How to verify** — inspect `Set-Cookie` on the login route (curl it); read JWT sign options (`expiresIn`), verify options (`algorithms`), cookie options in code.

**Fix** — HttpOnly Secure SameSite cookie, short access token + rotating refresh token, server-side session table or revocation list if instant logout matters.

---

## 16. Password hashing

**What good looks like**
- Passwords hashed with **bcrypt (cost ≥ 10, prefer 12)**, **scrypt**, or **argon2id**.
- Unique salt per password (handled by the library); constant-time comparison.
- Passwords never logged, emailed, put in URLs, or returned in API responses (even hashed).
- Login is rate-limited (see item 10).

**Red flags**
- `crypto.createHash('md5' | 'sha1' | 'sha256')` for passwords, or plaintext.
- "Encrypting" passwords with reversible AES — that's not hashing.
- bcrypt cost ≤ 8; custom hand-rolled hashing.
- API response includes the `password_hash` column because the ORM returned the whole row.

**How to verify** — grep `password`, `bcrypt`, `argon`, `createHash`, `md5`, `sha256`, `scrypt`. Check user queries use `select` allowlists (not `SELECT *` returned to client).

**Fix** — `bcrypt.hash(password, 12)` or argon2id; never roll your own. If replacing weak hashes, rehash on next successful login. If using Clerk/Supabase/Firebase Auth, mark PASS (provider-managed) — but make sure there is no duplicate custom password table with weaker hashing.

---

## Stack traps (check these first)

### Supabase
- The **anon key is public by design** — security comes entirely from **Row Level Security**. With RLS disabled on a table, *anyone* with the anon key can read/write it. Check `supabase/migrations` or the dashboard for `ALTER TABLE ... ENABLE ROW LEVEL SECURITY` on **every** table, plus `CREATE POLICY` for select/insert/update/delete.
- Policies like `USING (true)` or missing `WITH CHECK` on insert/update are equivalent to no protection.
- The **`service_role` key bypasses RLS** — it must only ever appear in server environments (never `NEXT_PUBLIC_*`, never in client bundles, never in an Expo app).
- Storage buckets need their own policies; a public bucket leaks user uploads.
- RPC functions marked `SECURITY DEFINER` run with elevated rights — verify they scope by `auth.uid()`.
- Test from outside: use the anon key + `curl` or a small `supabase-js` script unauthenticated to confirm the table returns nothing.

### Firebase
- `firebase.json` → `firestore.rules` / `storage.rules`: look for `allow read, write: if true` or `if request.auth != null` without ownership (`request.auth.uid == resource.data.userId`). "Any logged-in user" is not authorization.
- Security rules are **not filters**: a client query that isn't scoped to the user's own docs fails closed only if the rules are right — verify both rules and queries.
- Don't rely on client-side `if (user.uid === ...)`; rules must enforce it.

### NextAuth / Clerk / Auth.js / Supabase Auth
- `useSession()` is client-side only. Check server routes with `auth()` / `getServerSession()` / Clerk `auth()`.
- Verify `middleware.ts` matcher actually covers your API paths; many templates only protect page routes.
- Check public/optional routes aren't unintentionally open.

### Custom JWT
- `jwt.verify(token, secret, { algorithms: ['HS256'] })` — pin the algorithm, check expiry, reject anything missing/invalid.
- A JWT being valid ≠ user still exists/active — check DB for bans/deletions if applicable.
