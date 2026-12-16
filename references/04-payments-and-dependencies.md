# 04 — Payments & Dependencies

Covers checklist items **17, 18, 19**.

---

## 17. Dependency scanning

**What good looks like**
- A lockfile is committed (`package-lock.json`, `pnpm-lock.yaml`, `yarn.lock`, `uv.lock`, `poetry.lock`, etc.).
- Regular scanning: `npm audit` / `pnpm audit` / `pip-audit` / `bundler-audit` locally and in CI; Dependabot or Renovate enabled on the repo; optionally Snyk/CodeQL.
- Critical/high vulnerabilities in runtime dependencies are triaged and fixed.
- No `latest`/`*`/`next` unpinned dependencies in production; major frameworks reasonably current.
- Abandoned packages replaced; no typosquatted look-alike package names.
- CI fails or warns on new critical vulns.

**Red flags**
- No lockfile; `"dependencies": {"x": "latest"}`; `npm install --force` / `--legacy-peer-deps` hacks hiding conflicts.
- `npm audit` shows high/critical in production deps and nobody looked.
- Build tool versions years old; known-vulnerable Next.js/Express/Lodash etc.
- Postinstall scripts from unknown packages; broadly-scoped packages (`*`) in skills/plugins/MCP servers (supply-chain risk).
- AI-generated package names that don't exist (slopsquatting) — verify any odd dependency actually exists and is the intended package.

**How to verify** — locate lockfile; run (read-only) `npm audit --omit=dev` or `pnpm audit --prod` or `pip-audit`; check for `.github/dependabot.yml` / `renovate.json`. Report the actual count of critical/high, not a guess. Note: audit noise is high — prioritize critical/high that are reachable at runtime; don't recommend `npm audit fix --force` blindly.

**Fix** — commit lockfile, run audit, upgrade critical/high runtime deps one at a time with tests, enable Dependabot/Renovate, pin versions.

---

## 18. Payment verification

**What good looks like**
- **Entitlement is granted server-side only** — from a verified payment provider event (Stripe webhook, or server-side checkout session / payment intent retrieval) — never from a frontend "success" page, query param, or client-side state.
- Prices/amounts come from server-side price IDs (env or constants) — the client can't send the amount, currency, or product.
- Subscription status is checked server-side (DB updated by webhook, or fetched from provider) before serving paid content/API.
- Checkout session creation is server-side, tied to the authenticated user; `customer_email`/`client_reference_id` mapped to the user; success/cancel URLs are just redirects and are not trusted.
- Amount/currency consistent across checkout, DB, and receipts; coupons/discounts validated server-side.
- Test vs live keys separated by env; `sk_live` never in the client; test mode never accidentally live.
- Failed payments, refunds, chargebacks, cancellations update entitlement.
- Payment provider customer portal for managing/canceling subscriptions; billing emails from provider.

**Red flags**
- Frontend does `if (paymentSuccess) { grantAccess(user) }`, or `/success?paid=true` unlocks the product; `localStorage.setItem('isPro', 'true')`.
- The "upgrade" endpoint sets `plan = 'pro'` without contacting or verifying with the payment provider.
- `price`/`amount` sent from the client to `stripe.checkout.sessions.create`.
- Entitlement only in client state/React context; paid API routes don't check entitlement server-side.
- Success page grants access before the webhook confirms (user can close tab / fake URL).
- Stripe secret key in client env; `pk_live_` vs `sk_live_` confusion; test-mode customer IDs in prod DB.
- Subscription status never checked again — a canceled card keeps Pro forever.

**How to verify** — find all uses of the payment SDK (`stripe`, `lemonSqueezy`, `paddle`, `paypal`, `razorpay`); identify where a user's plan/entitlement flips to paid and trace the trigger back to a verified provider event. Check every paid route/gate for a server-side entitlement check. Check client components for keys/amounts.

**Fix** — server webhook updates DB (`subscriptions`/`entitlements` table keyed by user + provider customer/subscription id); gate paid features by reading that DB row server-side; handle `checkout.session.completed`, `customer.subscription.updated/deleted`, `invoice.payment_failed`; remove client-side grant logic.

---

## 19. Webhook security

**What good looks like**
- **Signature verification** on every webhook request, using the raw request body (not re-serialized JSON):
  - Stripe: `stripe.webhooks.constructEvent(rawBody, sigHeader, endpointSecret)` — Next.js App Router: `await req.text()`, not `await req.json()`.
  - GitHub: HMAC-SHA256 of raw body compared constant-time.
  - Clerk/Svix, Lemon Squeezy, Paddle, PayPal, Slack — same idea with their signing secret.
- Endpoint secret in env/secret manager, not in code; separate webhook endpoints/secrets for dev/live.
- Invalid/missing signature → reject 400, and the handler returns before doing anything.
- **Idempotency**: event id stored/checked so retries and duplicate deliveries don't double-process (double-credit, duplicate email, double subscription extend).
- Fast 2xx response (provider retries otherwise); slow work queued or done after acknowledging.
- Replay protection: timestamp tolerance built into the library; don't accept old signatures.
- Handler tolerates out-of-order/unknown events gracefully (log and 200), and doesn't assume every event has the same shape.
- Webhook URL is HTTPS, path is not relying on secrecy (secret in query string / unguessable URL is not security).

**Red flags**
- Any `JSON.parse(body)` + `body.type === 'checkout.session.completed'` → grant access **without** verification.
- Signature header ignored; `constructEvent` missing; try/catch swallows signature errors and continues.
- Body-parser middleware consumed the raw body before Stripe verification (express `express.json()` globally) causing broken raw body OR (worse) verification removed to "make it work".
- No idempotency — duplicate Stripe deliveries ("Stripe retries" is normal) extend subscription twice or send duplicate emails.
- Webhook secret committed; one webhook secret used for all environments; handler doing heavy/slow work synchronously past provider timeout.
- Webhook endpoint also accepts GET or returns 200 on invalid signature "to stop retries".

**How to verify** — find webhook route(s) (`stripe`, `webhook` in paths); read handler top to bottom: raw body handling → verify signature → idempotency storage → business logic → response. Grep `constructEvent`, `constructEventAsync`, `webhooks`, `raw(`/`bodyParser`, `verify(` / `hmac`. Check for an events/processed table or unique constraint on event id.

**Fix** — verify with official SDK using raw body; store processed event ids (DB unique index) for idempotency; return `400` on bad signature, `200` quickly after processing; move side effects after verification; retry-safe logic (upsert rather than increment).
