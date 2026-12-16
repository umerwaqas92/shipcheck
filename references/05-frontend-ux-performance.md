# 05 — Frontend, UX & Performance

Covers checklist items **21, 22, 23, 24, 25, 26, 27, 28, 29, 30, 32, 33**.

---

## 21. Mobile responsiveness

**What good looks like**
- `<meta name="viewport" content="width=device-width, initial-scale=1">` present.
- Layout works at 360px, 390px, 768px: no horizontal scroll/overflow, no clipped buttons, readable text (≥16px body on mobile), tap targets ≥ 44px.
- Mobile nav works (hamburger/drawer or bottom nav); tables scroll or reflow into cards; modals fit the viewport.
- Images and media scale (`max-width: 100%`, `next/image` responsive).
- Safe-area insets respected on notched phones (`env(safe-area-inset-*)`); inputs not zooming on focus (font-size ≥ 16px on inputs on iOS).
- Tested in a real browser device emulation — not just "looks fine on my 27-inch monitor".

**Red flags**
- Fixed pixel widths (`w-[1200px]`), `min-w-[...]` on containers, `overflow-x-hidden` hiding broken layout.
- Grid with fixed columns (`grid-cols-3` everywhere) collapsing on mobile.
- Hover-only actions (menus, delete buttons) unusable on touch.
- Font size < 16px on inputs (iOS zoom) or tiny 12px body.
- Hidden mobile menu that doesn't close/scroll-lock properly.

**How to verify** — inspect layouts with responsive classes (`sm:`, `md:`); check viewport meta; look for fixed widths, `overflow-x`; optionally open preview in browser at mobile width.

**Fix** — mobile-first layout, responsive grids, drawer nav, `overflow-x-auto` for tables, tap target padding.

---

## 22. Cross-browser compatibility

**What good looks like**
- Works in current Chrome, Safari (macOS + iOS), Firefox, Edge.
- Modern JS/CSS APIs used only where baseline support exists, or guarded/polyfilled; `@supports` for newer CSS.
- No unguarded bleeding-edge APIs (`showPicker`, `Popover` without fallback, `View Transitions`, CSS `anchor-position`, `:has()` is fine now mostly).
- Safari quirks addressed: `100vh` mobile (use `100dvh`/`svh`), date/time inputs, `-webkit-` prefixes where needed, `backdrop-filter`, `position: sticky`, `aspect-ratio`.
- Build targets configured sensibly (browserslist / Next.js defaults, Vite `build.target`).
- Testing story exists: at least mention Safari; Playwright can run WebKit.

**Red flags**
- Untested Safari-only breakage: date pickers, `100vh` jump (bottom nav cut off), `overflow: hidden` + `border-radius` artifacts.
- File input `accept` relying on MIME (Safari uses extensions sometimes).
- Browser-specific APIs in main path (`window.chrome`, `webkitRequestFileSystem`).
- `browserslist` targeting IE11 or extremely old browsers that break builds.
- Third-party widgets that fail in Safari's ITP (cookies blocked).

**How to verify** — grep for risky APIs (`100vh`, `showPicker`, `navigator.clipboard`, `structuredClone`, `Array.prototype.toSorted`); check `browserslist`/build target; run Playwright with webkit if available. If truly untested, note "Safari untested — verify manually" rather than PASS blindly.

**Fix** — use `dvh`, add fallbacks/progressive enhancement, run Playwright on chromium + webkit + firefox, test on a real iPhone Safari.

---

## 23. Loading states

**What good looks like**
- Every async action shows a loading indicator: route-level `loading.tsx`/suspense/skeleton, list spinners/skeletons, button spinners.
- Submit buttons disable while pending to prevent double-submits (and server is idempotent for critical ones like payments).
- No flash of "empty" state while data is loading; no layout jump when content arrives (skeletons sized to content).
- Errors have their own state (error boundary, retry button) — not endless spinner.
- Slow networks handled: timeouts on fetches, graceful retry; optimistic updates either reconcile or revert.
- Auth loading isn't treated as logged-out (avoid login flash on refresh).

**Red flags**
- `useEffect(() => { fetch... }, [])` with no `loading` state; list renders empty ("No items") while loading.
- Double-click creates two rows/charges (no `disabled={isLoading}`).
- No Suspense/loading boundaries; full-page blank during navigation.
- `finally` missing so loading state never resets on error (button stuck forever).
- No error boundary — a component throw blanks the whole app.

**How to verify** — grep `isLoading|loading|pending|isPending|Suspense|loading.tsx|error.tsx|skeleton`; click through key flows (login, list, save, checkout) and watch states; check submit handlers disable during pending.

**Fix** — explicit loading state in hooks/React Query (`isPending`), skeletons, disabled buttons, error boundaries, `useTransition`/`useFormStatus` in Next.js.

---

## 24. Empty states

**What good looks like**
- Distinct, helpful UI when there is no data yet (first run) with a primary action ("Create your first project").
- Different copy for "no results for this search" vs "nothing yet" (suggest clearing filters).
- Empty states distinguish "no data" from "failed to load" (error state).
- Lists/tables/dashboards don't render a bare blank box or "undefined"/"NaN"/"0 rows" raw text.
- Illustrations/icons optional but consistent; text in user's language.
- After deleting the last item, the empty state returns.

**Red flags**
- `data.length === 0 ? null : ...` or nothing; blank screen on fresh accounts.
- `items.map(...)` with nothing when array is empty; `undefined` rendered; `No data` in English in an Urdu/Arabic UI.
- Dashboards showing charts with zero data and broken axes.
- Search with no results looks identical to a crash.

**How to verify** — trace render branches for list/dashboard components when arrays are empty or undefined; check search results component; test by deleting all items / fresh account.

**Fix** — explicit `if (isLoading) ...; if (error) ...; if (!items.length) return <EmptyState .../>`; shared `<EmptyState>` component with icon, title, description, CTA.

---

## 25. Form validation

**What good looks like**
- Client-side validation for instant feedback (required, email format, min/max length, password strength/confirm match) with inline errors next to fields.
- Server validates independently (item 5) and returns field-level errors (`422`/`400` with field map) that the form displays mapped to the right inputs.
- Validation timing sane: validate on blur/submit, re-validate on change after first error; not screaming errors before typing.
- Submit button disabled/loading only appropriately; form preserves entered values after an error (except password).
- Accessible errors: `aria-invalid`, `aria-describedby`, error summary focus on submit failure.
- Success feedback (toast/inline/redirect); no full page reload losing state.
- Edge cases: whitespace-only names, leading/trailing spaces trimmed, password paste allowed, autofill-friendly `name`/`autocomplete` attributes.

**Red flags**
- Only HTML `required` (bypassable) and server accepts empty strings.
- Generic "Something went wrong" for a field error; server error not shown or shown as toast that disappears while user fixes fields.
- Error resets on next keystroke before field is valid; disabled submit with no explanation why.
- Form state lost on validation error; password field cleared on failed login (ok) but email cleared too (annoying).
- No `zodResolver`/equivalent; validation duplicated inconsistently.

**How to verify** — submit empty/invalid/very long/whitespace values; check error display, mapping, preserved values; check server responses for field errors.

**Fix** — shared zod schema via react-hook-form resolver + server; show inline errors from server; accessible attributes; trim/coerce inputs; add success state.

---

## 26. Accessibility

**What good looks like**
- Semantic HTML: `header/nav/main/footer`, one `h1`, ordered heading levels, `button` for actions (`<button>` not clickable `div`), `a` for navigation.
- Every input has a programmatically associated `<label>` (or `aria-label`); placeholders are not labels.
- All images meaningful `alt`; decorative images `alt=""`; icon-only buttons have `aria-label`.
- Full keyboard operability: tab order logical, visible focus ring (not `outline: none` without replacement), modals trap focus + Esc closes + return focus, no keyboard traps.
- Color contrast ≥ 4.5:1 for text (3:1 large); color not the only indicator; focus/hover states visible.
- Dynamic content announced (`role="status"` / `aria-live` for toasts and async results); form errors linked via `aria-describedby`/`aria-invalid`.
- `prefers-reduced-motion` respected for animations; no autoplay video with sound; video captions if content.
- Target size ≥ 44×44 px; zoom not disabled (`maximum-scale=1` / `user-scalable=no` is a fail).
- Quick automated check (Lighthouse / axe) run and issues fixed.

**Red flags**
- `div onClick` used as button everywhere; missing labels; `placeholder` only.
- `outline: none` globally; `user-scalable=no`; low-contrast gray text (`text-gray-400` on white).
- Modals without focus management; dropdowns not Esc-closeable.
- Toast-only error messages never announced to screen readers; icon buttons with no accessible name.
- Missing `lang` attribute on `<html>`.

**How to verify** — grep `outline:\s*none|outline-none` (with no focus-visible replacement), `user-scalable=no|maximum-scale`, `onClick` on non-interactive elements, `<img` without alt; check `<html lang>`; run axe/Lighthouse if browser available. Then manually tab through login/signup/main form.

**Fix** — semantic elements, labels, focus-visible styles, modal focus trap (Radix/Headless UI/shadcn handle this), aria-live toasts, contrast fixes, remove zoom block, run axe.

---

## 27. Code optimization

**What good looks like**
- Reasonable bundle size: route-level code splitting, dynamic imports for heavy libs (charts, editors, maps, PDF, date libs, markdown highlighters) — not in the initial bundle.
- No accidental full-library imports (`import _ from 'lodash'` → `lodash-es`/per-method); tree-shaking works; icons imported individually.
- No obvious wasted work: expensive loops/filtering in render without memo for large lists; tools only where measured (React DevTools Profiler) — no premature `memo` everywhere.
- Lists large → virtualization (`react-window`/`@tanstack/virtual`) or pagination (item 32).
- Images/fonts not blocking; fonts `display=swap`, preloaded only for critical.
- No unused dependencies/bloat from old templates; dead code removed; no duplicate copies of packages (check bundle analyzer).
- Server components/data fetching not duplicated client+server; no waterfalls (fetch in parallel/`Promise.all` or server-side).

**Red flags**
- 2–5 MB JS bundle (`moment`, `lodash`, `chart.js`, full icon packs, all locales); a heavy admin SDK in the public landing page.
- `useEffect` fetch chains (waterfall: fetch user → then org → then data).
- Context provider wrapping the entire app causing whole-app re-renders on any state change.
- N+1 fetching in loops on client.
- `key={Math.random()}` causing remounts.
- AI-generated duplicated utility functions / entire libraries for one function.

**How to verify** — read `package.json` for heavy deps; check for `dynamic()`/`lazy`/`React.lazy`; check bundle analyzer if available, else note UNVERIFIED; look at data-fetching patterns and `useEffect` chains.

**Fix** — dynamic import heavy components, per-icon imports, `Promise.all`/server fetch, split providers, add `@next/bundle-analyzer` or `rollup-plugin-visualizer`, remove unused deps.

---

## 28. Image optimization

**What good looks like**
- Modern formats (WebP/AVIF) or framework image components (`next/image`, `@unpic`, Astro `<Image>`, Cloudinary/imgix transformations) producing responsive `srcset`/`sizes`.
- Explicit width/height or aspect-ratio to prevent layout shift (CLS).
- Proper compression and appropriate dimensions — no 4000px hero JPEG sent to a 390px phone; hero/above-the-fold image prioritized (`priority`/`fetchpriority="high"`), not lazy-loaded.
- CDN image delivery where available; SVG for icons/logos (optimized, no embedded raster).
- Alt text on meaningful images (ties to item 26).
- User-uploaded images resized/compressed server-side before storage/serving.

**Red flags**
- Raw `<img src="/huge-banner.png">` 3–8 MB PNGs; `next.config` missing `images.remotePatterns` so people disable optimization (`unoptimized`).
- Background images via CSS `url()` unoptimized; `hero.png` lazy-loaded while LCP.
- Missing width/height → layout jumps; user avatars served at original resolution.
- GIFs where video/WebP would be smaller; base64 images inline bloating the bundle.

**How to verify** — grep `<img`, `next/image`, `aspect-`, image files in `public/` with sizes (`du -sh` / `ls -lh`), check `unoptimized`, check `srcset`; look at uploads handling.

**Fix** — use framework image component or CDN transforms; compress; add width/height/aspect-ratio; priority for LCP; server-side resize on upload.

---

## 29. Lazy loading

**What good looks like**
- Below-the-fold images `loading="lazy"` (plus `decoding="async"`), iframes/videos lazy.
- Route-based code splitting (automatic in Next.js App Router / Vite); heavy widgets (`dynamic(() => import(...), { ssr: false })`) load on interaction/visibility.
- Third-party scripts (`analytics`, `chat widgets`, `map`) deferred/async or loaded on consent/intersection; not blocking first paint.
- Modals/drawers/charts/PDF viewers/editors only loaded when opened.
- Prefetch on hover/viewport for likely navigation (Next `<Link>` does this) — without over-fetching everything.
- Lazy loading doesn't harm LCP: above-the-fold hero stays eager.

**Red flags**
- Every component/dep statically imported into the landing page; `import { PdfViewer } from 'huge-lib'` in main bundle.
- Google Maps/Stripe/chat script tags in `<head>` with no `async`/`defer`; analytics blocking render.
- Lazy-loading the hero image (hurts LCP), or loading an entire admin bundle on `/`.
- No `Suspense` fallback while lazy chunk loads (blank flash).
- Lazy loading used to hide a real N+1/performance bug.

**How to verify** — grep `loading="lazy"`, `dynamic(`, `React.lazy`, `Suspense`, script tags with `defer`/`async` or `next/script` strategies; inspect routes for heavy dependencies.

**Fix** — `dynamic()` heavy components with skeleton fallback; `next/script` `strategy="lazyOnload"`/`afterInteractive`; `loading="lazy"` below fold; keep LCP eager.

---

## 30. Caching

**What good looks like**
- Static assets fingerprinted and cached long: `Cache-Control: public, max-age=31536000, immutable`; HTML short/no-cache so deploys show up.
- CDN in front of static + public responses (Vercel/Cloudflare/Netlify defaults); API responses cacheable where safe with appropriate headers (`s-maxage`, `stale-while-revalidate`).
- Client data fetching library with sensible staleness (React Query/SWR `staleTime`, no refetch-on-every-focus storms for heavy endpoints).
- Cache keys scoped so **no authenticated/personal data is cached at a shared CDN**; `Vary` headers where needed; `private, no-store` on sensitive endpoints.
- Server-side caching only where measured (e.g. expensive query/LLM response) with an invalidation path on writes.
- No stale-data bugs: mutations invalidate/refetch affected lists; logout clears cached user data (query cache reset).
- Service worker (if any) has versioning + doesn't serve stale auth content.

**Red flags**
- `Cache-Control: public, max-age=3600` on `/api/me` or user dashboards (cache poisoning/shared data leaks); `fetch` caching user-specific API responses.
- `cache: 'force-cache'` on personalized data.
- No invalidation after mutation (create item doesn't show until hard refresh).
- Client cache leaks previous user's data after logout/account switch (React Query not cleared).
- Missing immutable hashing / weird cache headers making every deploy serve old JS.
- Next.js: `fetch(..., { cache: 'no-store' })` everywhere (no caching) or `force-cache` everywhere (stale).

**How to verify** — grep `Cache-Control`, `revalidate`, `staleTime`, `cache:`, `no-store`, `force-cache`; check middleware/next.config headers; test a mutation shows updated data; check sensitive API route response headers.

**Fix** — set static asset headers via framework defaults/host; `private, no-store` for user-specific API; React Query invalidation (`queryClient.invalidateQueries`) and `queryClient.clear()` on logout; tune `staleTime`; server cache with explicit invalidation.

---

## 32. Pagination

**What good looks like**
- Every list endpoint accepts and enforces pagination (`limit` capped ≤ 100, cursor or offset); default page size sane; total/hasMore returned.
- UI: numbered pages or "Load more"/infinite scroll with explicit end state; search/filter results paginated too.
- Client-side list rendering of bounded size (plus virtualization for very long lists).
- Cursor pagination for large/real-time datasets, offset for small admin tables.

**Red flags**
- `prisma.post.findMany()` with no `take`, `SELECT * FROM posts` returned whole table to browser.
- Client sends `limit=100000` and the server obeys; unbounded `include` of relations.
- Exports/reports fetching all rows in a loop.
- Infinite scroll with no dedupe/terminal state, refetching page 1 repeatedly.
- Pagination implemented only client-side after downloading everything.

**How to verify** — grep queries without `take`/`limit` on list endpoints; check list handlers parse and clamp `limit`/`page`; check UI list components for pagination controls.

**Fix** — schema `z.coerce.number().int().min(1).max(100).default(20)`; Prisma `take`/`skip` or `cursor`; return `nextCursor`; wire UI to it.

---

## 33. SEO optimization

*(If the whole app is a private, logged-in dashboard or mobile app → N/A with reason. Applies to public marketing pages, blogs, landing pages, e-commerce.)*

**What good looks like**
- Unique `<title>` and meta description per public page; template titles (`%s | Brand`).
- Open Graph + Twitter card tags with a proper 1200×630 image; canonical URLs; `metadataBase` (Next.js).
- `sitemap.xml` and `robots.txt` (disallow `/api`, `/admin`, private routes; allow public); sitemap submitted or auto-discovered.
- Public content server-rendered / statically generated (SSR/SSG) so crawlers get HTML — not a blank SPA shell. Next.js App Router handles this by default for server components.
- Clean URLs, semantic headings, internal links, descriptive link text; meaningful 404 page; redirects for renamed pages (301s).
- Fast LCP/Core Web Vitals (items 28–29); mobile-friendly (item 21).
- Structured data (JSON-LD) where relevant (Product, Article, FAQ, Organization).
- Auth-protected routes return proper 401/redirect for crawlers (not indexable); `noindex` on staging, thank-you, account pages.

**Red flags**
- Everything client-rendered (`useEffect` fetch → empty HTML for crawlers); missing metadata export in Next.js App Router (`export const metadata`).
- Same default "Create Next App" / "Vite + React" title on every page; no OG image (link previews blank).
- `robots.txt` missing or `Disallow: /` accidentally in production; staging indexable.
- All pages share canonical to home; sitemap lists private routes or is absent.
- Hash routing (`/#/pricing`) for public pages.
- No `lang` attribute (item 26).

**How to verify** — grep `metadata`, `<title`, `og:`, `sitemap`, `robots`, `next-seo`, `react-helmet`; check `app/layout.tsx` metadata and per-page files; look in `public/` for robots.txt/sitemap; see whether public pages fetch content client-side only.

**Fix** — Next.js `generateMetadata` per route + `sitemap.ts`/`robots.ts` or framework equivalents; static-render public pages; add OG images; add `noindex` on staging/private.
