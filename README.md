# 🚀 ShipCheck — Production Readiness Audit for Vibe Coders

> **Your app isn't production-ready just because it works on localhost.**
> AI can write your code. You're still responsible for what you ship.

ShipCheck is an agent skill (works with Claude Code, Codex, Cursor, OpenCode, and 70+ other agents via the [skills CLI](https://skills.sh)) that audits your AI-built app against a **50-point pre-ship checklist** and returns a prioritized, evidence-based report with blockers, fixes, and manual checks.

Built for apps made with **Lovable, Bolt, v0, Replit, Cursor, Claude Code, Codex, Windsurf** — or any stack you vibe-coded.

---

## Why

Vibe coding gets you to "it works on localhost" fast. The last 10% is what separates a demo from a product:

- An exposed Supabase `service_role` key or a table with RLS turned off
- Payment marked successful by the browser instead of the server
- No rate limit on login; no ownership check on `/api/invoices/:id`
- No privacy policy, no account deletion, no backups you've ever restored
- Deploys straight to production with no rollback plan

ShipCheck walks your codebase against all 50 and tells you **what's broken, how bad it is, and what to fix first**.

---

## What it checks

| Phase | Points |
|---|---|
| **Auth & access** | Authentication, Authorization, RBAC, Session management, Password hashing |
| **Web security** | API security, Input validation, SQL injection, XSS, CSRF, CORS, Rate limiting |
| **Data, secrets & privacy** | Secret management, Environment variables, Database permissions, Encryption, Backups, Privacy policy, Terms of service, Account deletion |
| **Payments & dependencies** | Dependency scanning, Payment verification, Webhook security |
| **Frontend, UX & performance** | Mobile responsiveness, Cross-browser, Loading states, Empty states, Form validation, Accessibility, Code optimization, Image optimization, Lazy loading, Caching, Pagination, SEO |
| **Backend reliability** | Error handling, Database indexing, Error logging, Uptime monitoring, Performance monitoring |
| **Testing** | Unit, Integration, End-to-end, Load, Security testing |
| **Infrastructure & launch** | HTTPS, CI/CD, Staging environment, Rollback strategy, Disaster recovery |

Every item is graded ✅ PASS / ❌ FAIL / ⚠️ UNVERIFIED / ➖ N/A and ranked **P0 Blocker → P3 Low**.

---

## Install

### Option 1 — skills CLI (recommended, works across agents)

```bash
npx skills add <your-github-username>/shipcheck
```

### Option 2 — manual (Claude Code)

```bash
git clone https://github.com/<your-github-username>/shipcheck.git
cp -r shipcheck ~/.claude/skills/shipcheck        # all projects
# or: cp -r shipcheck .claude/skills/shipcheck    # one project
```

Restart your agent and ask a question below.

### Option 3 — copy `SKILL.md` + `references/` into your agent's skills folder

Any agent that reads `SKILL.md` skills can use it. The `references/` folder gives deeper per-check guidance (progressive disclosure).

---

## Usage

Just talk to your agent like a human:

- *"Am I ready to ship this app?"*
- *"Run a pre-launch audit on my project."*
- *"Check my security before I deploy to production."*
- *"Is my Supabase app production-ready?"*
- *"Review this codebase before I make it public."*

### Example report output

```
# ShipCheck Report — InvoicePilot

Stack: Next.js 15 · Supabase · Stripe · Vercel | Assumed context: public SaaS, payments, customer PII

## Verdict: 🚫 NOT READY
- ✅ PASS: 31   ❌ FAIL: 9   ⚠️ UNVERIFIED: 8   ➖ N/A: 2
- P0: 3   P1: 4   P2: 2

## 🛑 P0 Blockers
1. [#13 Database permissions] — RLS is disabled on `invoices`; anon key can read all rows — supabase/migrations/0001_init.sql:22
2. [#18 Payment verification] — checkout success is granted from client state without server verification — app/api/checkout/route.ts:41
3. [#2 Authorization] — GET /api/invoices/[id] fetches by id only, any user can read any invoice — app/api/invoices/[id]/route.ts:9
```

---

## How it works

```
shipcheck/
├── SKILL.md                         # Main skill: workflow, rules, 50-point index, report template
├── README.md
├── LICENSE
├── scripts/
│   └── scan.sh                      # Read-only heuristic scan: secrets, CORS, XSS sinks, env hygiene
└── references/
    ├── 01-auth-and-access.md        # 1, 2, 3, 15, 16  (+ Supabase / Firebase / NextAuth traps)
    ├── 02-web-security.md           # 4–10
    ├── 03-data-secrets-privacy.md   # 11–14, 39, 43–45
    ├── 04-payments-and-dependencies.md # 17–19
    ├── 05-frontend-ux-performance.md   # 21–30, 32, 33
    ├── 06-backend-reliability.md    # 20, 31, 40–42
    ├── 07-testing.md                # 34–38
    └── 08-infra-and-launch.md       # 46–50
```

ShipCheck's design principles:

1. **Evidence or UNVERIFIED** — never guesses a pass.
2. **Read-only by default** — audits first, doesn't silently change code.
3. **All 50, every time** — no quietly skipped items.
4. **Stack-aware** — calls out the classic Supabase / Firebase / Vercel / Stripe traps.
5. **Plain language** — written for vibe coders, not security researchers.

---

## Limitations (honest ones)

- ShipCheck is a **static review + heuristic scan**, not a penetration test.
- Things like TLS, HSTS, uptime monitors, backups, and env vars on your host often can't be verified from a repo. Those come back as **⚠️ UNVERIFIED with exact manual steps** — don't treat the app as safe until you do them.
- It isn't legal advice; privacy policy / terms items are practical baselines.
- The quick scan is heuristic: false positives and misses are expected. The agent must verify every lead.

---

## Contributing

PRs welcome — better stack traps, sharper fix examples, more reference checks. Keep items numbered 1–50 and keep the evidence rule intact.

## License

MIT — see [LICENSE](LICENSE).
