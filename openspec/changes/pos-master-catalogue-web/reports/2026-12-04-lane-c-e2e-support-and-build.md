# Lane C report (tasks 12.1, 12.4, 13.1 to 13.4)

Worktree `.factory-worktrees/025-lane-c/CC_SUIT_MAESTRA`, branch `factory/025-lane-c`, from Phase A commit `8feff0c9`.

## Commits

- `9935e0ef` test(web): E2E seed, fake issuer and teardown with safety checks
- `c9b5fa8e` test(web): E2E static host, API harness wiring and global setup
- `34087b5a` test(web): seed the E2E profile with the IVA and EXENTO categories and wire the issuer key set
- `459c0a39` test(web): axe accessibility spec skeleton and shared E2E session helpers
- `fbb4c8bd` docs(web): console README

## 12.1 seed, fake issuer, teardown (real run)

Own Compose project `job025c-maestra`, ports 55463 and 56463, database `cc_maestra` of that project (removed with `down -v`).
Mode used: **fake** (`E2E_ISSUER` unset). Mode `real` is implemented (needs `E2E_TENANT_ID`, skips the simulated tenant) and was not run.

```
teardown: local database reset and seed state removed
seed: tenant da0948cc-a977-44e5-be0a-799895fdcb64 (mode fake)
seed: country profile CL loaded (categories IVA and EXENTO)
seed: seeded 0 unit(s) for tenant da0948cc-...      (the tenant activation already seeds the 5 template units)
second seed on the same database: exit 0 (idempotent)
```

D10 chain, checked with curl: fake issuer (`:3163`) -> real `api` handler through the harness (`:3263`, `K2_JWKS_URL` at the issuer) -> database.

| user | GET /v1/units | POST /v1/units |
|---|---|---|
| manager (`catalogue-manager`) | 200 | passes authorization (400 for my invalid sample body) |
| admin (`tenant_admin` only) | 200 | passes authorization (400 for the same body) |
| reader | 200 | 403 |
| cashier | 403 | 403 |

Script tests: `node --test "e2e/**/*.test.mjs"` 41 pass, 0 fail (guard 8, seed 11, fake issuer 9, teardown 3, static host 7, harness env 3).
Safety checks tested: refuses a non-local `DB_HOST`, `STAGE`, `DB_NAME`, `E2E_*_URL`, non-local bind host; output goes through `redact` (tokens, URL credentials, secret-like assignments); the key and sign-in text are never logged.

### Findings that need a decision (phase C or orchestrator)

1. **`npm run dev` cannot serve the E2E.** `scripts/dev-server.ts` verifies tokens against an in-memory `TestIssuer` and ignores `K2_JWKS_URL`. Design D10 assumed the harness over the `api` Lambda handler. `web/e2e/support/api-harness.mjs` does that (it requires `dist/src/handlers/api.js`, `dist/src/http/server.js`; no backend file changed). `web/playwright.config.ts` still starts `npm run dev`: change that webServer to `command: 'node web/e2e/support/api-harness.mjs'` with `cwd: '..'` dropped (or `node e2e/support/api-harness.mjs` from `web/`), and keep the `url` and `env`.
2. **`playwright.config.ts` default `BASE_URL` is `http://localhost:4200`**, but the master's CORS policy allows only `http://localhost:4202`, and `serve.mjs` defaults to 4202. Set the default to 4202.
3. **Codes in the spec scenarios differ from what the master seeds.** Template units are lower case: `g`, `kg`, `l`, `ml`, `unit`. Tasks 12.2 and the units spec use `UN`, `G`, `KG`, `L`. The API is case sensitive (I created `UN` and `L` by POST, both 201), so a spec can create `UN` itself the way 12.2 creates `L`; the seed does not, because it has no token. Tax categories: the sample profile has `STANDARD` and `EXEMPT`, the scenarios use `IVA` and `EXENTO`. The seed therefore loads the sample with those two codes renamed (`e2eProfileText`, tested). This departs from "the repo's sample file" in D10 and is recorded here.
4. `GET /v1/tax-categories` does not exist (404), as OQ-CW2 says.

## 12.4 a11y spec

`web/e2e/a11y.spec.ts` written (5 tests, listed by `npx playwright test --list`; not run). Sign-in, units, product list and attributes are final. The product-detail-with-dialog test has its API set-up and axe call written but starts with `test.fixme(true, ...)` until the Phase C page exists; the button name `/agregar presentación/i` is a guess to confirm. Shared helpers are in `web/e2e/support/session.ts` (`signIn`, `accessToken`, `controlIssuer`, `seedState`).
`tsc -p tsconfig.e2e.json` and `eslint e2e` clean.

## 13 build and static artifact

- 13.1 `scripts/check-build.test.mjs` (Phase A) covers the listed rules: 7 tests pass.
- 13.2 `npm run build` then `check-build`: `check-build: ok, initial bundle 92.6 kB transferred (gzip)` (budget 500 kB). Angular reports initial total 307.65 kB raw, 83.94 kB estimated transfer. Files: styles 3.9 kB, main 4.2 kB, chunks 81.9, 2.3, 0.3 kB.
- 13.3 `npx http-server dist/web/browser -p 4263 -P "http://localhost:4263?"` (port 4263 instead of 4202 to avoid a clash with the other lanes): `/`, `/units`, `/products/abc/edit` answer 200 `text/html` with `<app-root>`; `/config.json` 200 JSON. Note: `http-server` also answers a missing `/missing.js` with 200 HTML; the E2E host `serve.mjs` answers 404 for it. `serve.mjs` was also run on the build: `/units` 200, `/config.json` rewritten with the run's origins, `connect-src 'self' http://localhost:3163 http://localhost:3263`.
- 13.4 `web/README.md` written.

## Final check

`npm --prefix web run verify`: exit 0. Script tests 72 pass; Vitest 21 files, 181 tests pass; `check-i18n` and `check-core-drift` ok; build and `check-build` ok.
Each commit also ran the root pre-commit hook (check-secrets ok, 108 unit suites, 1431 tests pass). Hook note: it needs Node 22 on `PATH`; with Node 18, `check-node-major` fails.

## Cleanup

`docker compose down -v` for `job025c-maestra`: containers, volume and network removed; ports 55463, 56463, 3163, 3263, 4263, 4264 free. `.local/e2e` removed.
