# 03 — Data, Secrets & Privacy

Covers checklist items **11, 12, 13, 14, 39, 43, 44, 45**.

---

## 11. Secret management

**What good looks like**
- Every secret (DB URL/password, API keys, JWT signing secret, webhook signing secrets, service-role keys, SMTP, OAuth client secrets) lives in environment variables or a secret manager — never in source, never in the client bundle.
- Only publishable/public keys carry a public prefix (`NEXT_PUBLIC_*`, `VITE_*`, `EXPO_PUBLIC_*`, `REACT_APP_*`).
- Separate keys per environment (dev/staging/prod) — test keys in dev, live keys only in prod.
- `.env` is git-ignored; if a real secret was ever committed, it was **rotated**, not just deleted.
- Access to production secrets limited; CI uses encrypted secrets, not plaintext files.

**Red flags**
- `sk_live_…`, `sk_test_…`, `service_role`, private keys, DB connection strings in any tracked file — including old commits, notebooks, README examples, test fixtures, mobile app bundles, and client components.
- Secrets in `NEXT_PUBLIC_*` / `VITE_*` / `REACT_APP_*` / `EXPO_PUBLIC_*`, or in an `app.json`/`eas.json` shipped to mobile.
- Hardcoded fallback: `process.env.STRIPE_SECRET || 'sk_live_...'`.
- `.env` committed; `.env` in a public Docker image; secrets in `docker-compose.yml` committed.
- AI API keys in the browser (very common in vibe-coded chat apps — users can read them from the network tab).

**How to verify** — `bash scripts/scan.sh`; inspect every hit. Check the client bundle/env prefixes. If git history shows `.env` or a key: treat it as leaked and rotate.

**Fix** — move to env vars / host secret store (Vercel Env, Supabase secrets, AWS Secrets Manager, Doppler); rotate anything exposed; move server-only calls behind an API route/server action.

---

## 12. Environment variables

**What good looks like**
- `.env.example` documents every required variable (names only, placeholder values).
- Env vars validated at boot (fail fast if required ones missing) — zod/envsafe/`assert`/pydantic Settings.
- Clear split: public (client-safe) vs private; `NEXT_PUBLIC_`/`VITE_` prefixed only for non-secrets.
- Production values aren't used in dev; dev values aren't silently pointing at a prod DB.
- Local `.env` git-ignored; `.env.local`, `.env.production` handled.

**Red flags**
- `NEXT_PUBLIC_SUPABASE_SERVICE_ROLE_KEY`, `VITE_STRIPE_SECRET_KEY`, `REACT_APP_OPENAI_API_KEY` — any secret with a public prefix.
- Missing `.env.example`, so deploys fail or silently run without features.
- `process.env.X!` non-null assertions hiding missing config.
- Hardcoded localhost URLs or dev keys in production code (`http://localhost:3000` in API calls, test Stripe keys).
- Fallback to a dev default in production (`|| 'dev-secret'`).

**How to verify** — read `.env.example` and compare to `process.env.` / `import.meta.env.` usage; grep public prefixes; check code for hardcoded `localhost`, `127.0.0.1`, `sk_test_`, fallback secrets.

**Fix** — create `.env.example`; add a boot-time env schema; rename mis-prefixed vars and move their usage server-side; fail on missing vars in production.

---

## 13. Database permissions

**What good looks like**
- App's DB user is least privilege: DML only (SELECT/INSERT/UPDATE/DELETE) on its own schema — no `SUPERUSER`, no `CREATEDB`, no unrestricted DDL in production. Migrations run with a separate role.
- Database is not publicly reachable (private network / IP allowlist / SSL required); no `0.0.0.0/0` security group; connection uses SSL.
- Row-level security enabled where offered (Supabase) with real per-user policies; default deny.
- Supabase: RLS on every table; storage buckets have policies; `service_role` used only server-side; `SECURITY DEFINER` functions scope by `auth.uid()`.
- Firebase: rules enforce per-user/per-role ownership; not `if request.auth != null` globally; not `allow read, write: true`.
- Supabase anon key is public by design — its safety depends entirely on RLS.

**Red flags**
- Supabase tables without RLS (especially new tables created from the dashboard or an AI migration) — anyone with the anon key can dump or wipe them.
- Policies `USING (true)` or `FOR ALL` with no `auth.uid()` check; only SELECT policy added, leaving INSERT/UPDATE/DELETE open or accidentally exposed.
- `service_role` key embedded in client code / mobile app / browser env.
- Firebase rules deployed from the console only, or `allow read, write: if true` (test mode left on).
- DB user is `postgres`/`root`/`admin` with full rights; DB port open to the internet; dev database reused as prod.
- Public "schema" or "migrations" endpoints exposing table structure.

**How to verify** — for Supabase: inspect `supabase/migrations/*.sql` for `ENABLE ROW LEVEL SECURITY`, `CREATE POLICY`, and check every table created anywhere (grep `create table`). If unsure, test with the anon key from outside. For Firebase: read `firestore.rules` / `storage.rules`. Otherwise check DB connection user/permissions and network config (may be UNVERIFIED if only in the provider dashboard — give exact steps).

**Fix** — enable RLS with per-operation policies on every table; default deny; separate migration role; private networking; rotate any exposed service-role key.

---

## 14. Data encryption

**What good looks like**
- In transit: HTTPS everywhere (item 46), TLS for DB connections, signed URLs for storage.
- At rest: managed DB storage encryption (on by default with major hosts/DBs — verify it's a managed encrypted instance).
- Sensitive fields (access tokens, OAuth refresh tokens, payment provider IDs, government IDs, secrets you must store) encrypted at the app level or with KMS/Vault — or better, not stored at all.
- Search/lookup tokens (e.g. password-reset, API keys, invite tokens) stored **hashed**, not plaintext.
- Encryption keys in a secret manager, never in code; key rotation possible.
- PII never in logs, URLs, analytics, or error reports.

**Red flags**
- API keys / OAuth tokens / reset tokens stored plaintext in the DB (any DB leak compromises users).
- Sensitive fields in analytics/event payloads or error tracking (Sentry events including email/body).
- Custom crypto: AES with hardcoded key, ECB mode, `btoa()` "encryption", crypto-js with static IV.
- DB snapshots/exports unencrypted in a public bucket; storage bucket public when it holds user uploads.
- No statement about encryption anywhere and unmanaged self-hosted DB.

**How to verify** — grep column names like `token`, `secret`, `key`, `ssn`, `card`, `iban`, `reset_token`, `api_key` in schema and code; check how each is stored. Check bucket visibility. Check host's encryption defaults (UNVERIFIED if dashboard-only — tell user where to look).

**Fix** — store only hashes for tokens; encrypt sensitive columns with a KMS/libsodium/Web Crypto helper; rotate keys; private buckets + signed URLs; scrub PII from logs/telemetry.

---

## 39. Database backups

**What good looks like**
- Automated scheduled backups (daily or better) for production DB — via the provider's built-in backups (Supabase Pro, Neon, RDS, PlanetScale, Railway, etc.) or a cron script.
- Point-in-time recovery (PITR) enabled where the provider supports it (may be paid tier — flag the cost to the user rather than assuming).
- Restore has been **tested** at least once into a scratch DB — "backups exist" without a restore test is UNVERIFIED.
- Retention + offsite/separate region copy if data is critical.
- User-uploaded files/storage are covered by a backup or versioning too.
- RPO/RTO understood: how much data can be lost, how long to recover.
- Automated backup for a free-tier DB that pauses/expires — check tier limitations.

**Red flags**
- No backups at all (free tier DBs often have none or very short retention); backups only on the same host/disc.
- A backup script that was never run / never verified; no cron/scheduled job.
- Only code is on GitHub; DB has zero backups.
- Backups that include secrets dumped to unencrypted storage/public bucket.
- User uploads in S3/Supabase Storage without versioning or lifecycle backup.

**How to verify** — look for backup config/scripts/cron in repo and host config; check `.github/workflows` for a backup job; otherwise mark UNVERIFIED with exact manual steps (provider dashboard → Backups, or run a test dump + restore).

**Fix** — enable provider automated backups + PITR; add a scheduled `pg_dump` to separate encrypted storage as a belt-and-braces fallback for free tiers; document restore command; do one real restore test.

---

## 43. Privacy policy

**What good looks like**
- A public page (e.g. `/privacy`) linked in the footer, signup flow, and app stores.
- Describes: what data is collected (account, usage, cookies, analytics, payments), why (purpose/legal basis), who it's shared with (Stripe, Supabase, analytics, AI providers, email), retention period, user rights (access/delete/portability), security approach, contact email.
- Matches what the app **actually does**: if you use Google Analytics, Sentry, OpenAI, PostHog, cookies, you must say so.
- Covers children's data if applicable; international transfers if applicable (GDPR).
- Not a lorem-ipsum or copied template that names the wrong company/stack.

**Red flags**
- No privacy page, or link only in a hidden place.
- Policy copied from another product and still names their data/processors/contact.
- Analytics/AI calls added in code but not disclosed.
- Contact email is `support@yourdomain.com` that doesn't exist / no way to exercise rights.
- App stores (Apple/Google) will reject missing privacy policy + data disclosure.

**How to verify** — check routes for `privacy`, footer links; read the page; cross-check against `package.json` / code for analytics/Sentry/AI providers. This is a docs item, not purely code.

**Fix** — write from the actual data map (you can draft it from the code), host at `/privacy`, link in footer & signup; list real processors.

---

## 44. Terms of service

**What good looks like**
- Public `/terms` page linked in footer, signup ("By creating an account you agree to…"), and checkout.
- Covers: eligibility, account responsibilities, acceptable use, content ownership/license, payments/subscriptions/refunds/cancellation (if paid), termination, disclaimers, limitation of liability, changes to terms, governing law, contact.
- Consistent with the actual product (e.g. don't promise refunds you don't offer; if you use Stripe billing, state renewal/cancellation).
- Checkout shows price, currency, renewal terms, and links to terms + privacy before payment (required in many jurisdictions).

**Red flags**
- No terms page or broken link.
- Terms mention a different company/product or placeholder `[Company Name]`.
- Paid app with no refund/cancellation terms.
- Signup has no agreement acceptance at all.

**How to verify** — check routes/links, read content, verify placeholders removed, check checkout for terms links.

**Fix** — write/ship terms matching the product; link at signup and checkout; fill in entity name, jurisdiction, contact.

---

## 45. Account deletion

**What good looks like**
- A real in-app path to delete the account (Settings → Delete account), or at minimum a documented, working request route (email/form) with the process described in the privacy policy.
- Confirmation step + clear explanation of what's deleted (and what's retained, e.g. invoices for tax).
- Server-side deletion cascade: auth provider user **and** all app tables (profiles, posts, files, messages, tokens, subscriptions), storage objects, and cached/auth sessions.
- Active Stripe subscriptions are **canceled** on deletion (otherwise the user keeps getting billed — very common vibe-coding bug).
- Works for OAuth-only users and email/password users; deleted account can't log back in; no orphan rows.
- Deletion is verified (e.g. user row gone, files gone); optionally a grace period/export.
- Apple App Store requires in-app account deletion if the app supports account creation; Google Play similar.

**Red flags**
- No delete button; "contact us to delete" with an email nobody reads.
- Delete only removes the auth user, leaving `profiles`, `posts`, `storage` rows orphaned with the user's PII.
- Only frontend state deleted — server still has everything.
- Subscriptions/billing not canceled; Stripe customer left active.
- `ON DELETE` missing on FK constraints so deletion errors out silently or leaves orphans.
- Delete endpoint takes a user id from the client without verifying the session is that user (also item 2!).

**How to verify** — grep `delete.*user`, `deleteAccount`, `DELETE /api/user`, auth provider admin delete calls; trace every table referencing the user id; check storage cleanup; check billing cancel call; check FKs (`ON DELETE CASCADE` or explicit cleanup). If deletion path missing → FAIL.

**Fix** — server endpoint that verifies the session, cancels billing, deletes storage objects, deletes user rows (cascade or transaction), deletes auth user (Supabase admin `deleteUser` / Clerk `deleteUser` / Firebase `deleteUser` — latter only deletes auth record, still clean data), signs out, and confirms.
