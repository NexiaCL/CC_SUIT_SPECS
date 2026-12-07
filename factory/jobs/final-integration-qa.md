VERDICT: CHANGES

Final integration QA of the POS platform build (jobs 004-026). Branch under test: `factory/026-shared-eslint` in each repo (main plus one commit, `build(lint): align the shared eslint config ...`), cloned from the local repos into `/tmp/final/CC_SUIT_{ADMIN,TENANT_ADMIN,MAESTRA}` (side by side, so the sibling checks ran against real siblings). No repo or primary checkout was modified (`git status` is clean on main in all four repos).

Two `npm run verify` blockers decide the verdict, both in the web drift check (see "Required fixes"). Everything else passed.

## Environment

- Node v22.22.3 (npm 10.9.8); Docker 27 with 6.2 GB; one repo's database at a time, `COMPOSE_PROJECT_NAME=final-admin | final-tenant-admin | final-maestra`, default ports 55432 / 55434 / 55433 (all free before the run). Ports 3100, 3200, 4201, 4202 were free before the e2e runs.
- Root verify ran with the repo's own jest defaults (`npm run verify` runs `jest --selectProjects unit` without `--maxWorkers`, and `db` with `--runInBand`). It did not run out of memory, so I did not override it.
- `npm ci` in the root of each repo and `npm ci` in `web/` for TENANT_ADMIN and MAESTRA. ADMIN `web/README.md` says `npm install` fails on npm 10.9 and to use `npx npm@11 install`; I used that (421 packages, no lockfile change).
- No AWS credentials: `serverless package` ran with `HOME=/tmp/final/nohome` (no `~/.aws`), telemetry off, and no `AWS_*` credential variable in the environment (only `AWS_SDK_UA_APP_ID`, which is not a credential).
- Chromium for Playwright was already installable with `npx playwright install chromium` (no error).

## CC_SUIT_ADMIN (ports 55432 DB, 3100 backend, 4201 web)

| Command | Result | Summary output |
|---|---|---|
| `npm ci` (root) / `npx npm@11 install` (web) | PASS | root `added 883 packages`; web 421 packages |
| `npm run verify` (root) | PASS (exit 0) | typecheck, lint, check:secrets, check:changelog, check:web-isolation `ok`; `check-shared-drift: identical to ../CC_SUIT_MAESTRA` and `identical to ../CC_SUIT_TENANT_ADMIN`; unit `Test Suites: 1 skipped, 53 passed, 53 of 54 total; Tests: 4 skipped, 609 passed, 613 total`; db `Test Suites: 40 passed, 40 total; Tests: 457 passed, 457 total` |
| `npm --prefix web run verify` | **FAIL** (exit 1) | lint OK; `test:scripts` ok; `ng test` `Test Files 36 passed (36), Tests 272 passed (272)`; `check-i18n: ok (207 keys)`; **`check-core-drift` reports 42 problems against `../CC_SUIT_TENANT_ADMIN/web` and 42 against `../CC_SUIT_MAESTRA/web`**, e.g. `src/app/core/auth/auth.guard.ts differs from sibling ...`, `src/app/core/i18n/format-time.pipe.ts exists in sibling ... only` |
| `npm --prefix web run build` + `check-build` (run separately because verify stopped at the drift step) | PASS | `check-build: initial transfer (gzip) 97.3 kB, budget 500 kB`, `check-build: ok` |
| `npx serverless package --stage local` | PASS (exit 0) | `Framework Core: 3.40.0`, `Packaging cc-suit-admin for stage local`, `Service packaged (14s)`; zip with 969 files; 2 functions, 24 events. `frameworkVersion: '3'`, `serverless ^3.40.0` confirmed. Warning: see Required fix 3 |
| `npm --prefix web run e2e` (backend `npm run dev` on 3100, `npm start` on 4201, `bootstrap:platform-user`, `e2e:seed` with random passwords) | PASS | `18 passed (26.4s)` (a11y 3, errors 6, lifecycle 2, main-flow 2, session 5) |
| `e2e:teardown`, `docker compose down -v` | done | volume and network `final-admin_*` removed |

## CC_SUIT_TENANT_ADMIN (ports 55434 DB / 56434 pooler, 3100 issuer, 3200 harness)

| Command | Result | Summary output |
|---|---|---|
| `npm ci` (root and web) | PASS | root `added 883 packages`; web `added 619 packages` |
| `npm run verify` (root) | PASS (exit 0) | `check-shared-drift: identical to ../CC_SUIT_ADMIN` and `identical to ../CC_SUIT_MAESTRA`; unit `Test Suites: 1 skipped, 107 passed, 107 of 108 total; Tests: 18 skipped, 1381 passed, 1399 total`; db `Test Suites: 73 passed, 73 total; Tests: 822 passed, 822 total` |
| `npm --prefix web run verify` | **FAIL** (exit 1) | lint OK; `test:scripts` `# pass 33 # fail 0`; `ng test` `Test Files 26 passed (26), Tests 233 passed (233)`; `check-i18n: catalogues and templates are consistent`; **`check-core-drift: sibling drift: /private/tmp/final/CC_SUIT_ADMIN/web has another core-manifest.sha256`** |
| `npm --prefix web run build` + `check:build` (run separately) | PASS | `check-build: ok, initial bundle 96.6 kB transferred (gzip)` |
| `npx serverless package --stage local` | PASS (exit 0) | `Framework Core: 3.40.0`, `Service packaged (20s)`; 4 functions, 27 events; `frameworkVersion: '3'`, `serverless ^3.40.0`. Same runtime warning (Required fix 3) |
| `npm --prefix web run e2e` (starts DB-backed harness, fake issuer, K9 simulator itself) | PASS | `23 passed (1.6m)` (a11y 4, errors 6, main-flow 1, fleet 5, session 6, resilience 1) |
| `e2e:teardown`, `docker compose down -v` | done | `final-tenant-admin_*` volume and network removed |

## CC_SUIT_MAESTRA (ports 55433 DB / 56433 pooler, 3100 issuer, 3200 API harness, 4202 web)

| Command | Result | Summary output |
|---|---|---|
| `npm ci` (root and web) | PASS | root `added 883 packages`; web `added 619 packages` |
| `npm run verify` (root) | PASS (exit 0) | `conformance vectors compatible with the frozen baseline (package version 0.1.0)`; `check-shared-drift: identical to ../CC_SUIT_ADMIN` and `identical to ../CC_SUIT_TENANT_ADMIN`; unit `Test Suites: 1 skipped, 108 passed, 108 of 109 total; Tests: 23 skipped, 1445 passed, 1468 total`; db `Test Suites: 65 passed, 65 total; Tests: 767 passed, 767 total` |
| `npm --prefix web run verify` | PASS (exit 0) | `test:scripts` `# pass 79 # fail 0`; `ng test` `Test Files 61 passed (61), Tests 564 passed (564)`; `check-i18n: catalogues and templates are consistent`; `check:core-drift` no output (passes; its script compares only with `CC_SUIT_TENANT_ADMIN`); `check-build: ok, initial bundle 104.1 kB transferred (gzip)` |
| `npx serverless package --stage local` | PASS (exit 0) | `Framework Core: 3.40.0`, `Service packaged (19s)`; 4 functions, 88 events; `frameworkVersion: '3'`, `serverless ^3.40.0`. |
| `npm --prefix web run e2e` | PASS | `21 passed (42.4s)` (a11y 8, main-flow 1, rules 5, session 7) |
| `e2e:teardown`, `docker compose down -v` | done | `final-maestra_*` volume and network removed |

## OpenSpec

- `openspec validate <name> --strict` for each of the 17 `pos-*` changes: all `Change '<name>' is valid`. `openspec validate --changes --strict`: `Totals: 27 passed, 0 failed (27 items)` (the other 10 are not `pos-*`).
- Archived: `archive/2026-12-03-pos-punto-de-venta` (not validated, out of scope).

### Unticked tasks (pos-* only; the other 13 changes have none)

| Change | Task | Note |
|---|---|---|
| pos-master-catalogue-web | 17.3 Playwright MCP walk-through | BLOCKED: MCP tools were not available to the builder; scripted specs of group 12 ran instead |
| pos-master-catalogue-web | 17.4 Error scenarios through MCP | Same block |
| pos-tenant-admin-console-web | 14.3 Playwright MCP walk-through | BLOCKED: MCP tools not available; scripted specs cover all but the MCP reading |
| pos-master-costs | 11.4 If `corrects_event_id` or a rule changed Document 4, raise a spec update | Conditional; ticked only if a change occurred. Needs a human decision (tick as "not needed" or record the update) |
| pos-serverless-v3-alignment | X0.1 Confirm the three package reports show exit 0 | Done in this run (see tables); not ticked |
| pos-serverless-v3-alignment | X0.2 Write `reports/YYYY-MM-DD-summary.md` (route counts, functions, test totals, OQ-SA8 answer) | Not written |
| pos-serverless-v3-alignment | X0.3 `check-shared-drift.sh` exit 0 in each repo | Done in this run (all three `identical`); not ticked |
| pos-serverless-v3-alignment | X0.4 `openspec validate --strict` for every `pos-*` change, record output | Done in this run; not ticked |
| pos-serverless-v3-alignment | X0.5 Hand OQ-SA1 to OQ-SA9 to the user | Pending |

## Architecture checks

- Front ends: the three consoles (`CC_SUIT_ADMIN/web`, `CC_SUIT_TENANT_ADMIN/web`, `CC_SUIT_MAESTRA/web`) each have `angular.json`, `@angular/core ^21.2.0` and `@angular/cli ^21.2.31`; the backend root has no UI code (`check:web-isolation: ok` in all three). `CC_SUIT_POS` contains only `README.md`, so it has neither a front end nor a backend yet.
- Backends: all three have `frameworkVersion: '3'`, `serverless ^3.40.0` (resolved `Framework Core: 3.40.0`), and `serverless package --stage local` succeeded without credentials.

## Required fixes

1. **ADMIN `web` `check-core-drift` fails against both siblings; TENANT_ADMIN `web` `check-core-drift` fails against ADMIN (blocker).** With the three repos next to each other, `npm --prefix web run verify` fails in CC_SUIT_ADMIN (84 problems) and CC_SUIT_TENANT_ADMIN. The ADMIN console's `core/` and `shared/ui/` are a different codebase (20 manifest lines against 29 in the other two, and the files differ). The three scripts disagree on the policy: `CC_SUIT_MAESTRA/web/scripts/check-core-drift.mjs` says "The admin console diverged and is not compared" and only checks `CC_SUIT_TENANT_ADMIN`; `CC_SUIT_ADMIN/web/scripts/check-core-drift.mjs` and `CC_SUIT_TENANT_ADMIN/web/scripts/check-core-drift.mjs` still compare with each other and with MAESTRA, and `CC_SUIT_ADMIN/web/README.md` still says "the same in the three consoles (design W10)". Pick one policy and apply it to all three scripts and READMEs: either drop ADMIN from the comparison (the MAESTRA behaviour; update the ADMIN script so it does not compare with the other two, TENANT_ADMIN's sibling list to `../../CC_SUIT_MAESTRA/web` only, and the ADMIN README), or realign the ADMIN console to the canonical core. The checks only fail when the siblings sit side by side, so they pass on a single checkout and in the current worktrees, which is why earlier jobs did not see it.
2. Same cause, second effect: until fix 1 is made, `npm --prefix web run verify` stops at `check-core-drift`, so the web `build` and `check-build` steps do not run through the verify chain. I ran them separately (both pass).
3. **Serverless v3 schema warning for `nodejs22.x` (not a failure):** all three `serverless package` runs print `Warning: Invalid configuration encountered at 'provider.runtime': must be equal to one of the allowed values [... nodejs20.x, ...]`. Serverless 3.40 does not list `nodejs22.x` in its schema, though packaging succeeds and AWS Lambda supports the runtime. Decide before the first real deploy: keep `nodejs22.x` and accept the warning (or verify with `serverless deploy` in a sandbox account), or use `nodejs20.x`. Record the decision in `pos-serverless-v3-alignment` (and as part of X0.2).
4. **OpenSpec bookkeeping:** tick or close `pos-serverless-v3-alignment` X0.1 to X0.5 (X0.1, X0.3, X0.4 are satisfied by this run; X0.2 summary report and X0.5 hand-off remain), resolve `pos-master-costs` 11.4, and decide whether the three BLOCKED Playwright MCP walk-throughs (`pos-master-catalogue-web` 17.3 and 17.4, `pos-tenant-admin-console-web` 14.3) stay as a manual step for a human with the MCP tools.

## Observations

- Root `verify` took 3.5 to 6 min per repo with the repo's default jest worker count; no memory problem on the 6 GB Docker VM.
- A container `maestra-016-pos-master-terminal-feed-db-1` (status `Created`, never started) exists on the machine. It belongs to job 016, not to this run, and I left it alone.

## Cleanup

`docker compose ... down -v` run for each stack (`final-admin`, `final-tenant-admin`, `final-maestra`); no `final-*` containers or volumes remain, and the dev servers (3100, 4201) were stopped. `/tmp/final` is removed after this report was written.
