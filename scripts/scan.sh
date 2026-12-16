#!/usr/bin/env bash
# ShipCheck heuristic scan (read-only).
#
# Usage:  bash scripts/scan.sh [project-dir]
#
# Prints CANDIDATE LEADS only. Every hit must be opened and verified by a human
# or the agent. False positives are expected. This script never modifies files
# and never prints matched secret values (only file:line).

set -u

ROOT="${1:-.}"
if [ ! -d "$ROOT" ]; then
  echo "Not a directory: $ROOT" >&2
  exit 1
fi
cd "$ROOT" || exit 1

EXCLUDES=(
  --exclude-dir=node_modules --exclude-dir=.git --exclude-dir=.next --exclude-dir=.nuxt
  --exclude-dir=dist --exclude-dir=build --exclude-dir=out --exclude-dir=coverage
  --exclude-dir=vendor --exclude-dir=venv --exclude-dir=.venv --exclude-dir=__pycache__
  --exclude-dir=target --exclude-dir=.turbo --exclude-dir=.svelte-kit --exclude-dir=.output
  --exclude-dir=.claude --exclude-dir=.idea --exclude-dir=.vscode
  --exclude=package-lock.json --exclude=pnpm-lock.yaml --exclude=yarn.lock
  --exclude='*.min.js' --exclude='*.map' --exclude='*.lock'
)

line() { printf '\n\033[1m== %s ==\033[0m\n' "$1"; }
note() { printf '  %s\n' "$1"; }

# leads <label> <case-insensitive ERE> [extra grep args...]
# Prints matching file:line only (never the line content).
leads() {
  local label="$1" pattern="$2"; shift 2
  local out count
  out="$(grep -r -I -n -i -E "${EXCLUDES[@]}" "$@" -e "$pattern" . 2>/dev/null \
        | sed -E 's/^\.\/([^:]+:[0-9]+):.*/\1/' | sort -u | head -n 40)" || true
  if [ -n "$out" ]; then
    count="$(printf '%s\n' "$out" | wc -l | tr -d ' ')"
    note "LEAD: $label ($count hit(s))"
    printf '%s\n' "$out" | sed 's/^/    /'
  else
    note "clear: $label"
  fi
}

# ---------------------------------------------------------------------------
line "0. Project overview"
note "root: $(pwd)"
for f in package.json pyproject.toml requirements.txt go.mod Cargo.toml composer.json \
         next.config.js next.config.mjs next.config.ts vite.config.ts svelte.config.js \
         supabase/config.toml firebase.json vercel.json netlify.toml Dockerfile fly.toml \
         render.yaml docker-compose.yml middleware.ts src/middleware.ts \
         .env.example .env.sample .env.template; do
  [ -f "$f" ] && note "found: $f"
done
for d in .github/workflows prisma migrations supabase/migrations drizzle tests __tests__ cypress playwright e2e; do
  [ -d "$d" ] && note "found dir: $d/"
done

# ---------------------------------------------------------------------------
line "1. Git & env hygiene"
if git rev-parse --is-inside-work-tree >/dev/null 2>&1; then
  note "git repo: yes"
  tracked_env="$(git ls-files 2>/dev/null | grep -E '(^|/)\.env($|\.)' | grep -vE '\.env\.(example|sample|template)$' || true)"
  if [ -n "$tracked_env" ]; then
    note "FAIL candidate: env files tracked by git:"
    printf '%s\n' "$tracked_env" | sed 's/^/    /'
  else
    note "ok: no .env files tracked by git"
  fi
  hist_env="$(git log --all --name-only --pretty=format: 2>/dev/null | grep -E '(^|/)\.env($|\.)' | grep -vE '\.env\.(example|sample|template)$' | sort -u | head -n 10 || true)"
  if [ -n "$hist_env" ]; then
    note "LEAD: .env files appear in git history — if real secrets were ever pushed, rotate them:"
    printf '%s\n' "$hist_env" | sed 's/^/    /'
  fi
else
  note "git repo: no"
fi
if [ -f .gitignore ] && grep -qE '(^|/)\.env' .gitignore; then
  note "ok: .gitignore mentions .env"
else
  note "LEAD: .gitignore missing or does not ignore .env"
fi
if [ -f .env ]; then
  note "LEAD: local .env exists — confirm it is git-ignored and never shipped to the client"
fi
if [ -f .env.example ] || [ -f .env.sample ] || [ -f .env.template ]; then
  note "ok: env template exists"
else
  note "LEAD: no .env.example — required env vars are undocumented"
fi

# ---------------------------------------------------------------------------
line "2. Hardcoded secret candidates (verify; never commit real ones)"
leads "secret-like pattern in source" \
  '(sk_live_[A-Za-z0-9]{10,}|rk_live_[A-Za-z0-9]{10,}|sk-ant-[A-Za-z0-9_-]{10,}|ghp_[A-Za-z0-9]{20,}|github_pat_[A-Za-z0-9_]{20,}|xox[baprs]-[A-Za-z0-9-]{10,}|AKIA[0-9A-Z]{16}|AIza[0-9A-Za-z_-]{30,}|-----BEGIN [A-Z ]*PRIVATE KEY-----|postgres(ql)?://[^:[:space:]]+:[^@[:space:]]+@|service_role)'
leads "sk- style key candidate" '(^|[^A-Za-z0-9_-])sk-[A-Za-z0-9_-]{20,}'

# ---------------------------------------------------------------------------
line "3. Client-exposed env vars with sensitive-looking names"
leads "public env prefix + secret-ish name" \
  '(NEXT_PUBLIC|VITE|REACT_APP|NUXT_PUBLIC|PUBLIC|EXPO_PUBLIC|GATSBY)_[A-Z0-9_]*(SECRET|PRIVATE|SERVICE_ROLE|PASSWORD|PASSWD|TOKEN|API_KEY|ACCESS_KEY)'

# ---------------------------------------------------------------------------
line "4. XSS / code-injection sinks"
leads "DOM / HTML injection sink" \
  '(dangerouslySetInnerHTML|\.innerHTML[[:space:]]*=|v-html=|new Function\(|\beval\(|document\.write\()'

# ---------------------------------------------------------------------------
line "5. CORS candidates"
leads "permissive CORS pattern" \
  '(Access-Control-Allow-Origin[^A-Za-z0-9]{1,6}\*|origin[[:space:]]*:[[:space:]]*.{0,1}\*.{0,1}[,}]|origin[[:space:]]*:[[:space:]]*true\b|cors\([[:space:]]*\))'

# ---------------------------------------------------------------------------
line "6. Possible raw SQL / interpolation"
leads "unsafe raw query candidate" \
  '(\$queryRawUnsafe|\$executeRawUnsafe|knex\.raw\(|sequelize\.query\(|(SELECT|INSERT|UPDATE|DELETE)[^\n]{0,120}\$\{)'

# ---------------------------------------------------------------------------
line "7. Weak password hashing / client token storage"
leads "weak hash candidate (md5/sha1/sha256)" \
  '(createHash\([[:space:]]*.{0,1}(md5|sha1|sha256).{0,1}[[:space:]]*\)|(^|[^A-Za-z0-9_])(md5|sha1)\(|crypto\.createHash)'
leads "auth token stored in localStorage/sessionStorage" \
  '(localStorage|sessionStorage)\.(getItem|setItem|removeItem)\([[:space:]]*.{0,1}(token|access_token|id_token|jwt|auth|session)'

# ---------------------------------------------------------------------------
line "8. Security headers & auth middleware (info)"
leads "security header config present" \
  '(Strict-Transport-Security|Content-Security-Policy|X-Frame-Options|X-Content-Type-Options|Referrer-Policy|Permissions-Policy)'
leads "rate limit references" '(rate[_-]?limit|ratelimit|@upstash/ratelimit|express-rate-limit|slowapi|throttl)'
if [ -f middleware.ts ] || [ -f src/middleware.ts ] || [ -f app/middleware.ts ]; then
  note "middleware file found — confirm it covers API routes, not only pages"
else
  note "no middleware.ts found — check auth guards exist per route"
fi

# ---------------------------------------------------------------------------
line "9. Payments & webhooks (info)"
if grep -r -I -q -i -E "${EXCLUDES[@]}" -e 'stripe' . 2>/dev/null; then
  construct="$(grep -r -I -l -E "${EXCLUDES[@]}" -e 'constructEvent' . 2>/dev/null | wc -l | tr -d ' ')"
  note "stripe referenced; files using constructEvent (webhook signature verify): $construct"
  note "confirm: webhook route verifies signature before trusting payload, and access is granted from webhook/server, not client state"
else
  note "no stripe reference found (ignore if using another payment provider)"
fi
leads "webhook handlers" '(webhooks?[/._-]|/webhook)'

# ---------------------------------------------------------------------------
line "10. Tests & CI (info)"
note "test-like files (sample up to 10):"
find . \( -path ./node_modules -o -path ./.git -o -path ./.next -o -path ./dist -o -path ./build \
       -o -path ./coverage -o -path ./vendor -o -path ./.venv -o -path ./venv \) -prune -o \
     -type f \( -name '*.test.*' -o -name '*.spec.*' -o -name '*_test.*' -o -name 'test_*.py' \) -print 2>/dev/null \
     | head -n 10 | sed 's/^/    /'
if [ -d .github/workflows ] && [ -n "$(ls -A .github/workflows 2>/dev/null)" ]; then
  note "CI workflows: $(ls .github/workflows | tr '\n' ' ')"
elif [ -f .gitlab-ci.yml ]; then
  note "CI: .gitlab-ci.yml found"
elif [ -f .circleci/config.yml ]; then
  note "CI: CircleCI config found"
else
  note "LEAD: no CI config found (.github/workflows, .gitlab-ci.yml, .circleci) — verify platform auto-deploy checks"
fi

# ---------------------------------------------------------------------------
printf '\n\033[1mScan complete.\033[0m These are heuristic leads, not verdicts. Verify every hit manually.\n'
printf 'Hosting, DNS, TLS, backups, monitors, and provider dashboard settings still need manual checks.\n'
