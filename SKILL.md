---
name: shipcheck
description: Pre-ship production readiness audit for vibe-coded and AI-generated apps. Use before deploying, launching, publishing, or sharing any app built with AI coding tools (Lovable, Bolt, v0, Replit, Cursor, Claude Code, Codex). Runs a 50-point launch checklist covering auth, RBAC, API security, injection/XSS/CSRF/CORS, rate limits, secrets, payments, webhooks, UX, performance, testing, monitoring, backups, legal pages, CI/CD, and rollback. Trigger on "am I ready to ship", "production ready?", "pre-launch audit", "security check", "ship checklist", or before a public launch.
---

# ShipCheck — Production Readiness Audit for Vibe Coders

> Your app isn't production-ready just because it works on localhost. AI can write your code. You're still responsible for what you ship.

You are the last line of defense before this app goes public. Audit it against all 50 checks below, produce a blunt, evidence-based report, and tell the user exactly what to fix first.

## Audit workflow

1. **Detect the stack.** Read manifests and config: `package.json`, `pyproject.toml` / `requirements.txt`, `go.mod`, `Cargo.toml`, `composer.json`; framework (Next.js, Vite/React, SvelteKit, Express, FastAPI, Django, Laravel, etc.); host (`vercel.json`, `netlify.toml`, `Dockerfile`, `fly.toml`, `render.yaml`); and DB/auth/payments (Supabase, Firebase, Prisma, Drizzle, Clerk, NextAuth, Stripe, Lemon Squeezy, Paddle). Note whether tests, CI, `.env.example`, and a README exist.
2. **Run the heuristic scan** (read-only): `bash <skill-dir>/scripts/scan.sh .` — from the skill folder, or pass the project path. Treat output as *leads only*, never as proof. Open every flagged file yourself.
3. **Read all eight reference files** in `references/` before judging items. Each has what good looks like, red flags, how to verify, and fix pointers for its numbered items.
4. **Verify all 50 items, one by one.** Follow the evidence rule. Items that depend on hosting dashboards, DNS, provider settings, or production data are `UNVERIFIED` — give the exact manual check (where to click, what to run).
5. **Report** using the template below. End by offering to fix P0 blockers first.

## Evidence rule

- `PASS` requires evidence you saw: file + line, config, command output, or explicit user confirmation.
- `FAIL` requires evidence too: cite the file + line and what is wrong.
- If you can't inspect it from the repo, it is **not** a pass. Use `UNVERIFIED` with a short manual check.
- If the feature doesn't exist (e.g. no payments), use `N/A — <reason>`, never skip silently.
- Never print secret values. Redact as `sk_live_…abcd`.

## Status & severity

| Status | Meaning |
|---|---|
| ✅ PASS | Verified good |
| ❌ FAIL | Verified problem |
| ⚠️ UNVERIFIED | Needs a manual/dashboard check — give exact steps |
| ➖ N/A | Doesn't apply — give reason |

| Severity | Meaning |
|---|---|
| **P0 — Blocker** | Exploitable hole, data loss, or broken money/auth flow. Do not ship publicly. |
| **P1 — High** | Fix before launch or within days; serious risk or broken core experience. |
| **P2 — Medium** | Fix in week one; meaningful gap. |
| **P3 — Low** | Polish / nice-to-have. |

Severity depends on context: a public app storing customer PII or taking payments is held to a stricter bar than a private internal tool. State the context you assumed.

## Rules of engagement

- **Read-only by default.** Do not edit, install, or delete anything during the audit unless the user asks. Report first, then offer to patch.
- **Be blunt, not alarmist.** Explain jargon in one line for non-engineers.
- **No credit for partial effort.** "They probably added a rate limiter" is UNVERIFIED, not PASS.
- **Cover all 50.** The user came here for the full list.
- If the user asks you to fix, fix P0s first, then re-verify those items with fresh evidence.

## Verdict rules

- Any `FAIL` at **P0** → 🚫 **NOT READY — do not ship publicly.**
- No P0 failures, but one or more `FAIL` remain (P1/P2/P3) → ⚠️ **ALMOST — fix P1s first** (list residual risk).
- No `FAIL` at all → ✅ **SHIP-READY** once the `UNVERIFIED` manual checks pass. If `UNVERIFIED` items are unchecked, say "ship-ready pending manual checks", not plain "ship-ready".

## Output template

# ShipCheck Report — <app name>

**Stack:** ... | **Assumed context:** ... (public? payments? PII?) | **Date:** ...

## Verdict: 🚫 NOT READY / ⚠️ ALMOST — FIX P1s FIRST / ✅ SHIP-READY
- ✅ PASS: n   ❌ FAIL: n   ⚠️ UNVERIFIED: n   ➖ N/A: n
- P0: n   P1: n   P2: n   P3: n

## 🛑 P0 Blockers (fix before shipping)
1. **[#18 Payment verification]** — what's wrong — `file:line` — one-line fix.

## Full checklist
| # | Check | Status | Severity | Evidence / finding |
|---|---|---|---|---|
| 1 | Authentication | ❌ FAIL | P0 | `/api/orders` returns data without session (`app/api/orders/route.ts:12`) |
| ... all 50 rows ... |

## ⚠️ Manual checks you must do
- [ ] **#46 HTTPS** — Run `curl -sI https://yourdomain.com | grep -i strict-transport-security`; expected `max-age=...`

## Fix first (in order)
1. ...
2. ...
3. ...

> Want me to fix the P0s now? I can start with #...

## The 50-point checklist

### Auth & access — `references/01-auth-and-access.md`
1. Authentication
2. Authorization
3. Role-based access control (RBAC)
15. Session management
16. Password hashing

### Web security — `references/02-web-security.md`
4. API security
5. Input validation
6. SQL injection protection
7. XSS protection
8. CSRF protection
9. CORS configuration
10. Rate limiting

### Data, secrets & privacy — `references/03-data-secrets-privacy.md`
11. Secret management
12. Environment variables
13. Database permissions
14. Data encryption
39. Database backups
43. Privacy policy
44. Terms of service
45. Account deletion

### Payments & dependencies — `references/04-payments-and-dependencies.md`
17. Dependency scanning
18. Payment verification
19. Webhook security

### Frontend, UX & performance — `references/05-frontend-ux-performance.md`
21. Mobile responsiveness
22. Cross-browser compatibility
23. Loading states
24. Empty states
25. Form validation
26. Accessibility
27. Code optimization
28. Image optimization
29. Lazy loading
30. Caching
32. Pagination
33. SEO optimization

### Backend reliability — `references/06-backend-reliability.md`
20. Error handling
31. Database indexing
40. Error logging
41. Uptime monitoring
42. Performance monitoring

### Testing — `references/07-testing.md`
34. Unit testing
35. Integration testing
36. End-to-end testing
37. Load testing
38. Security testing

### Infrastructure & launch — `references/08-infra-and-launch.md`
46. HTTPS configuration
47. CI/CD pipeline
48. Staging environment
49. Rollback strategy
50. Disaster recovery

## Vibe-coder fast path

If the user wants the quick version, still check all 50 — but spend the most effort on these 12 that break vibe-coded apps most often:

- **1 / 2 / 13** — auth enforced server-side, ownership checks on every record, Supabase RLS or Firebase rules actually on.
- **11 / 12** — service keys never in `NEXT_PUBLIC_` / `VITE_` / `REACT_APP_` vars or shipped to the browser.
- **18 / 19** — payments verified on the server; webhook signatures checked.
- **10** — rate limits on login, signup, OTP, password reset, and expensive/AI endpoints.
- **5 / 6 / 7** — server-side validation, parameterized queries, no raw HTML injection.
- **39 / 49** — backups exist and restore works; you can roll back a bad deploy.
- **43 / 44 / 45** — privacy policy, terms, and account deletion (required by app stores and most privacy laws).
