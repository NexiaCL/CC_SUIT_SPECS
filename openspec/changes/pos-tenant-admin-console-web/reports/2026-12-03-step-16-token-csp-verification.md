# Step 16: token storage, CSP and test artefacts

Job: 023-security-fixes-tenant-admin. Worktree `.factory-worktrees/023-security-fixes-tenant-admin/CC_SUIT_TENANT_ADMIN`, branch `factory/023-security-fixes-tenant-admin`. Node 22.22.3, Postgres 16 (Docker, `COMPOSE_PROJECT_NAME=job023-tadmin`, `TADMIN_DB_PORT=55434`, `TADMIN_PGBOUNCER_PORT=56434`), jest `--maxWorkers=2` for unit and `--runInBand` for db. The run was resumed after an interruption (network loss, Docker crash): the leftover containers and volume were removed and the database was created again from the changelog (27 changesets, 24 applied in the default contexts).

## Result
Both tokens live in memory only, `index.html` carries a CSP (`web/scripts/csp.mjs`, applied per stage by `scripts/apply-csp.mjs`), Playwright keeps no trace, screenshot or video (commit 638d796).

## Commands and real output
- `npm --prefix web run verify` (lint, 26 script/Vitest files, build, check:build): exit 0. **Test Files 26 passed (26), Tests 233 passed (233)**; `check-build: ok, initial bundle 96.6 kB transferred (gzip)`.
- `npm --prefix web run e2e` (backend and fake issuer started by the script): **23 passed (1.7m)**. Two new specs: no token in `sessionStorage`/`localStorage` and a reload asks for sign-in; no CSP violation while the console is used.
- Spec edits needed because a reload no longer keeps the session: `errors.spec.ts` follows the link instead of `goto`; `a11y.spec.ts` no longer reloads. Its skip-link check now puts the focus on `document.body` before pressing Tab (the app moves focus to `main` on each navigation; a first attempt with `blur()` failed and was replaced).
- `web/test-results` is empty and `playwright-report` is git-ignored.

## Not done here
The `frame-ancestors`, `nosniff` and `Referrer-Policy` headers need the static host (a meta element cannot set `frame-ancestors`). Documented in `web/README.md`. Refresh-token reuse detection is on the identity unit (job 024).
