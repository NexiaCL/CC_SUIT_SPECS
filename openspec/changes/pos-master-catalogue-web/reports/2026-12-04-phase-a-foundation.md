# Phase A foundation report (tasks 0.1 to 4.7)

Job 025, worktree `.factory-worktrees/025-pos-master-catalogue-web/CC_SUIT_MAESTRA`, branch `factory/025-pos-master-catalogue-web`.
Plan: `factory/jobs/025-pos-master-catalogue-web/parallel-plan.md` (phase A serial, then the three lanes of phase B).

## Spec updates made before code (AGENTS.md section 7)

- OQ-CW1 resolved: `design.md` (API map gaps, risks, open questions, D10), `proposal.md` (impact, out of scope),
  `specs/catalogue-session/spec.md` (Manager scenario adds `tenant_admin`; the first-administrator scenario now says the
  master maps the role; the 403 scenario uses a `cashier` token) and `tasks.md` (new task 3.0, wording of 3.1, 12.5, 16.5,
  17.4, 18.5). Mapping: `tenant_admin` gets `catalogue:read` and `catalogue:write` only, no barcode, price, cost, audit or feed permission.
- `tasks.md` 4.7 / 11.1 were changed by the orchestrator (ListController in phase A, 11.1 a source scan).

## Group 0 checks (real output)

- 0.2 baseline root `npm run verify` on `main` (before any change): **red at `check-shared-drift`**:
  `test-support/SHARED_MANIFEST.sha256 is stale for these files: eslint.config.mjs`. The worktree's `eslint.config.mjs`
  (sha256 `e7321929…`) differs from `CC_SUIT_ADMIN` and `CC_SUIT_TENANT_ADMIN` (`0edbae7a…`). Pre-existing on `main`, not
  touched by this change (shared file, must be fixed in all three repos). The steps after the drift check were run by hand:
  `jest --selectProjects unit`: 108 suites passed, 1 skipped; 1431 passed, 37 skipped. `npm run test:db`: 65 suites, 767 passed.
- 0.3 every route the UI uses is in `src/http` (grep count per route): units 6/2/1, categories 13/2/1, products 12/2/1,
  variants list 2, `PATCH /v1/variants/:id` 1, `POST /v1/variants/:id/presentations` 1, presentations 2/1, base-quantity 1,
  tax-assignments 2, tax 1, attribute-definitions 5/1/1, stores 14. None missing.
- 0.4 Node v22.22.3 (`.nvmrc` 22.22.3 in root and `web/`), Playwright 1.65.2, Chromium installed. Playwright MCP tools:
  not available to this agent (relevant to 17.3/17.4, phase C).
- 0.5 CORS preflight against the harness (`node dist-dev/scripts/dev-server.js`, PORT 3000):

```
HTTP/1.1 204 No Content
access-control-allow-origin: http://localhost:4202
access-control-allow-methods: GET,POST,PATCH,PUT
access-control-allow-headers: authorization,content-type,if-match,x-correlation-id
access-control-max-age: 600
vary: origin
```

  An `Origin: http://evil.example` preflight answers 204 without `access-control-allow-origin`.

## What phase A delivers

- Root: `scripts/check-web-isolation.mjs` + `tests/scaffold/check-web-isolation.test.ts` (12 tests), root `lint` names folders,
  `check:web-isolation` in `verify`, `web:verify`, `.prettierignore` `web`, `.gitignore` web outputs. `src/auth/permissions.ts`
  maps `tenant_admin` (OQ-CW1) with `src/auth/permissions.test.ts` (15 tests).
- `web/`: copied from `CC_SUIT_TENANT_ADMIN/web` on `main` (Angular 21.2, Tailwind 4, Vitest ~4.0.18, Playwright, CSP at
  build through `scripts/apply-csp.mjs`, tokens in memory only). `core/` and `shared/ui/` are byte-identical:
  `node scripts/check-core-drift.mjs` exit 0 against `CC_SUIT_TENANT_ADMIN/web` (the check now finds the canonical sibling from a
  plain checkout and from a factory worktree; the admin console is not compared). `core/auth/auth.service.ts` copied unchanged
  (same tenant sign-in).
- App-specific: `auth/catalogue-access.ts` (write roles `catalogue-manager`, `tenant-owner`, `tenant_admin`; read-only note for
  `catalogue-reader`), `auth/catalogue.guards.ts` (guest guard to `/products`, write guard), shell with Units, Categories,
  Products, Attributes and the disabled Barcodes / Prices entries (`aria-disabled`, not links), `/barcodes` and `/prices` explanation page.
- Extension points for the lanes: `src/app/features/{units,categories,attributes,products,tax}/<name>.routes.ts` stubs wired once in
  `app.routes.ts`; i18n keys of the feature namespaces are left out of the catalogues (JSON cannot hold an empty namespace; each
  lane adds only its own `<name>.*` keys). `catalogue/` holds the shared base: `models.ts` (DecimalText and envelopes),
  `resource.api.ts` (list/get/create/update/retire with `If-Match`), `list-controller.ts` (4.7), `form-submit.ts`, `api-details.ts`
  (`details.issues[]`, attribute violations), `all-pages.ts`, `field-error.ts`, `text-rules.ts`, and `catalogue/ui/`
  (select field, check field, list toolbar, retire dialog). These were not put in `shared/ui/` because that folder is drift-checked
  against the canonical copy.
- Domain library (group 4): alias `@cc-suit/pos-domain` and `@cc-suit/pos-domain-conformance/*` in `web/tsconfig.json`.
  **Deviation**: the shared `scripts/check-secrets.sh` refuses `../` in configuration files, so the alias points at
  `./src/domain-lib/…`, a git symlink `web/src/domain-lib -> ../../packages/domain` (inside the same repository,
  `packages/domain` not edited). `preserveSymlinks: true` so the build type-checks the library (no "not in compilation"
  warnings); the library's own `*.test.ts` and scripts are excluded; the Vitest include is `src/app/**/*.spec.ts`.
  4.3 fallback not needed. `domain-library.spec.ts` runs every vector of `unit-conversion.v1.json` (imported as JSON through the
  alias) and the mandatory ones are present.
- Source scans (`scripts/check-sources.mjs`, 4.5 / 3.3 / D5): URL literals, console calls, storage owners, imports only through
  the alias (no path into `packages` or `domain-lib`), no `parseFloat`, `Number(` or unary `+` on `*quantity*`/`*factor*`/`*increment*`,
  no service file named `*barcode*`/`*price*`, no `http.delete`.
- Ports: console 4202 (`angular.json`, CORS allow list), API 3000 (harness default), issuer 3100. `public/config.json` and the CSP
  connect origins are `http://localhost:3100 http://localhost:3000`.

## Test runs (real output)

- `npm --prefix web run verify`: exit 0. Script tests `# pass 31 # fail 0`; Vitest `Test Files 21 passed (21)`,
  `Tests 181 passed (181)`; `check-i18n: catalogues and templates are consistent`; `check-core-drift` exit 0; production build OK;
  `check-build: ok, initial bundle 92.6 kB transferred (gzip)`.
- Root: `check-secrets: ok`, `check-web-isolation: ok`, `lint:domain` clean, unit 1431 passed / 37 skipped, db 767 passed.
  Root `npm run verify` as a whole stays red only at the pre-existing shared-drift finding above.

## Notes for phase B

- A branch `factory/025-wip-lane-head-start` (local, not for merge) holds code written for groups 5 to 10 before the phase split:
  units, categories, attributes and the values editor, product list, stepper, detail, presentation form with the server comparison,
  tax page, `rateToPercent`, and their Vitest specs (about 420 tests green at that point). Lanes may reuse it; it uses
  `src/app/<name>/` paths, which the lanes move to `src/app/features/<name>/`.
- Barcodes and prices stay disabled entries (their APIs exist on `main` now); no client was written.
