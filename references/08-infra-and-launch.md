# 08 — Infrastructure & Launch

Covers checklist items **46, 47, 48, 49, 50**.

Most of these live in dashboards and provider settings, so many will be **⚠️ UNVERIFIED** — the audit should still inspect repo config files and tell the user the exact place to click.

---

## 46. HTTPS configuration

**What good looks like**
- HTTPS on **all** domains/subdomains used by the app (apex, `www`, `app.`, API, preview/prod) with a valid, auto-renewing certificate (Let's Encrypt via host, Vercel/Netlify/Cloudflare managed, ACM).
- HTTP → HTTPS redirect (301) enforced at the edge; `www` ↔ apex canonical redirect chosen and consistent.
- HSTS header: `Strict-Transport-Security: max-age=31536000; includeSubDomains` (add `preload` only when sure all subdomains are HTTPS forever).
- No mixed content: no `http://` scripts/images/iframes/fonts/API calls in the app; internal service calls use TLS.
- Secure cookies (`Secure` attribute) only sent over HTTPS; DB connections require SSL (`sslmode=require`); mobile app uses `https`/ATS/cleartext disabled.
- Certificate expiry monitored (item 41); no self-signed certs or TLS verification disabled (`NODE_TLS_REJECT_UNAUTHORIZED=0`, `rejectUnauthorized: false`).
- Email sending domain has SPF/DKIM/DMARC (if app sends email — deliverability + spoofing protection).

**Red flags**
- App still reachable over `http://` (no redirect); certificate mismatch/provisioning error on a custom domain.
- `NODE_TLS_REJECT_UNAUTHORIZED=0` or `rejectUnauthorized: false` in code (common AI-generated fix for DB/SSL errors — a P1 security issue).
- Mixed content warnings in console; hardcoded `http://localhost` or `http://` API URLs in the production client bundle.
- HSTS never set; HTTPS only on the platform subdomain, not the custom domain; preview URLs unencrypted (rare, hosts do TLS by default).
- No SSL expiry alert; DNS pointed at an old host.

**How to verify** — inspect code/config for `NODE_TLS_REJECT_UNAUTHORIZED`, `rejectUnauthorized`, `http://` in client code, `Strict-Transport-Security` in headers config (`next.config` headers, middleware, `vercel.json`, `netlify.toml`, `_headers`, nginx config). For live sites run (or give the user): `curl -sI http://yourdomain.com` (expect 301 to https), `curl -sI https://yourdomain.com | grep -i strict-transport-security`, `curl -sI https://www.yourdomain.com`. DNS/cert only visible from outside → UNVERIFIED with these commands.

**Fix** — enable forced HTTPS redirect in host settings (Vercel "Redirect to HTTPS" / Cloudflare "Always Use HTTPS"), set HSTS header, remove TLS-verification bypass, configure DB SSL properly, add SPF/DKIM/DMARC in DNS.

---

## 47. CI/CD pipeline

**What good looks like**
- Automated pipeline on every push/PR: install (with lockfile), lint, typecheck, unit/integration tests, build; optionally E2E on preview.
- Deploy is automated and gated: production deploy only from `main` after checks pass; PRs get preview deployments.
- Protected `main` branch (no direct push or at least no force-push; required checks if team); branch protection in place.
- Secrets in CI/CD platform secret store (GitHub Actions secrets, Vercel env, etc.), never in workflow files; least-privilege tokens/pull_request_target safe.
- Database migrations run as an explicit pipeline step with backups taken first (or reviewed manually).
- Actions pinned to versions (SHA for third-party), minimal permissions (`permissions: contents: read`), Dependabot for Actions.
- Pipeline is fast enough to actually be used (< ~10 min) and failures notify someone.
- If deploy is handled by the host's Git integration (Vercel/Netlify/Railway auto-deploy from `main`), the required piece is at least build checks + tests running before merge — not necessarily a custom workflow.

**Red flags**
- No pipeline/workflow: every change goes straight to production on push to main with no checks.
- Workflow exists only to deploy, never runs tests/typecheck; deploy job doesn't depend on test job.
- `continue-on-error: true` everywhere; failing tests ignored.
- CI secrets echoed in logs (`set -x`, `echo $SECRET`); `permissions: write-all`; unpinned third-party actions (`@master`).
- Manual FTP/drag-and-drop deploys or "it deploys from my laptop"; no reproducibility (lockfile missing).
- Migrations applied by hand to prod, never recorded; no preview envs.
- AI tool's "publish" button pushes straight to prod with zero checks.

**How to verify** — inspect `.github/workflows/*.yml`, `.gitlab-ci.yml`, `vercel.json`, `netlify.toml`, `railway.json`, `render.yaml`, `fly.toml`; check what jobs run, whether deploy `needs:` tests, whether triggers include PRs. Branch protection needs GitHub API/dashboard → UNVERIFIED with instructions ("Settings → Branches → protect main, require status checks").

**Fix** — add a workflow with lint/typecheck/test/build on push + PR; make deploy depend on it; limit workflow permissions; move secrets to repo secrets; enable preview deploys; protect main branch.

---

## 48. Staging environment

**What good looks like**
- A non-production environment exists (preview deployment per PR counts on Vercel/Netlify; a persistent `staging` domain is better for bigger apps) with its **own** database, storage bucket, API keys (test-mode Stripe/etc.), and env vars — **never** pointing at the production DB.
- Production deploy happens after staging/preview verification (smoke test: login, core action, checkout in test mode).
- Migrations tested in staging first; destructive/destructive-ish changes rehearsed.
- Staging is access-restricted or `noindex` (robots + auth) so it isn't indexed/confused with prod; demo data seeded; test accounts documented.
- Prod credentials inaccessible to staging code; separate Supabase/Firebase projects or separate schemas/tables if budget constrained.
- Stripe test mode vs live mode explicitly separated per environment; webhook endpoints point to the right env with the right signing secret.
- Emails from staging don't go to real customers (test inbox/Resend test domain or guarded).

**Red flags**
- No staging at all — "we test in prod"; production DB used by local dev/preview (very common with Supabase: all previews hitting the same prod project → real data leaked/corrupted by tests, RLS experiments, and AI agents).
- Same env keys copied to preview and prod (previews can trigger real charges/emails — e.g. Stripe live key in a Vercel preview env).
- Preview URLs indexable; no auth on admin staging; staging sends real emails/texts.
- Migrations only ever run in prod; no rollback rehearsal.
- Vercel preview env vars left unset → falls back to production values (or crashes); note the "Preview" scope in Vercel settings.

**How to verify** — check for `.env.staging`/`.env.production` docs, host config (`vercel.json` env sections, `fly.toml` environments, `render.yaml` services, docker-compose), README deployment section, Supabase config (`supabase/config.toml` project_id, migrations); whether preview deploys are configured with separate env (dashboard → UNVERIFIED). Look for evidence tests/fixtures target prod.

**Fix** — create a staging/preview env with a separate DB project and test-mode keys (Stripe test keys, separate webhook secret); require staging check before prod; restrict/noindex staging; seed fake data.

---

## 49. Rollback strategy

**What good looks like**
- Code: instant rollback available and known — host's promote/rollback (Vercel "Instant Rollback"/promote previous deployment, Netlify deploys → publish previous, Railway/Fly `releases` rollback, Render rollback), or git revert + redeploy; the team knows the exact command/steps.
- Database migrations: backward-compatible expand/contract pattern (add column → deploy code → backfill → drop later) so previous app version still works with the new schema; a tested down migration or restore procedure for destructive changes; backup before migrate.
- Risky features behind feature flags/gradual rollout (Vercel flags, LaunchDarkly, PostHog, env toggle) so they can be disabled without redeploy.
- Rollback triggers defined: error-rate spike, checkout failure, data corruption → who decides and how fast.
- Third-party config changes (webhook endpoints, env vars, DNS) are reversible and versioned; env var changes noted/rolled back too.
- Documented runbook in repo (even 10 lines in README/RUNBOOK.md) with commands.

**Red flags**
- No rollback path documented; deploy only from someone's laptop; force-push to prod branch rewriting history.
- Destructive migration (`DROP COLUMN`, type change, `TRUNCATE`) shipped with no backup and no plan — rolling back code then breaks because old column is gone.
- No feature flags for a big rewrite ("big bang" release).
- Rollback would need DB restore but backups untested (items 39/50).
- Env var change/toggle done in dashboard with no record; domain/DNS moved with no plan.

**How to verify** — look for `RUNBOOK.md`, rollback docs in README, feature flag usage (`flags`, `posthog`, `launchdarkly`, `unleash`, `vercel/flags`, `NEXT_PUBLIC_FEATURE_`), migration expand-contract pattern in `migrations/`; host capabilities → note exact command for their platform (e.g. `vercel rollback` / dashboard → Deployments → Promote) and mark UNVERIFIED whether they've rehearsed it.

**Fix** — write a short rollback section in README (how to roll back code + migrations + env); use expand/contract migrations; add a flag for risky launches; keep previous deploy promotable; take a backup before destructive migrations.

---

## 50. Disaster recovery

**What good looks like**
- A written, short DR plan: what counts as disaster (DB deleted/corrupted, provider outage, leaked secrets, domain/hosting account lost), who does what, how to contact, RTO/RPO targets (even rough: "restore within 2 hours, lose ≤ 24h data").
- Backups from item 39 cover the plan; a restore **has been tested** and the steps are documented (`pg_restore` command, Supabase restore procedure); offsite copy exists (not only same provider/region).
- Provider outage fallback understood: static status/maintenance page where users can be informed (even a simple external status page/social post); read-only mode or maintenance mode toggle; dependencies' status pages bookmarked (Vercel/Supabase/Stripe).
- Credential-leak runbook: rotate keys (DB, Stripe, service role, JWT secret), revoke sessions, check logs, notify users if PII involved, report where legally required.
- Account recovery for critical services: DNS registrar, hosting, GitHub, DB, payment provider, domain email — MFA enabled, recovery codes/extra owner stored, billing current (expired card can suspend DB/site).
- Code is backed up outside the laptop (GitHub/GitLab remote, more than one admin); critical env vars documented in a password manager/secret vault so a lost laptop doesn't lose the app.
- Database/storage conventions known: where uploads live, what's non-reproducible (user data) vs reproducible (derived caches).
- Optional: incident log template; legal/insurance considerations for larger apps; data-processing agreements (DPA) with providers handling PII.

**Red flags**
- No DR plan at all; only backups exist (untested) or nothing.
- Single region + single provider everything with no offsite backup; free-tier DB paused/deleted on inactivity with no copy.
- Only copy of env vars is on the developer's laptop; GitHub repo owned by one personal account with no recovery; payment card on file expired → services suspended silently.
- No idea which provider holds PII/which sub-processors exist (needed for privacy policy + incident obligations).
- Never rehearsed any restore or key rotation; leaked key response would be "delete the file".
- No status/maintenance page to tell users anything during an outage.

**How to verify** — look for `DISASTER_RECOVERY.md`, `RUNBOOK.md`, `docs/runbook*`, `incident*`; check remote (`git remote -v`), backups config (item 39), status page links in README, `.env.example` completeness as env documentation; everything else → UNVERIFIED with a manual checklist and offer to draft the runbook.

**Fix** — write a 1-page DR/runbook: restore steps, key rotation list, payment/DB provider status pages, contacts, RTO/RPO; test restore once; keep offsite encrypted backup + vault with env vars; enable MFA/recovery on all critical accounts; set billing alerts; add a static maintenance/status page.
