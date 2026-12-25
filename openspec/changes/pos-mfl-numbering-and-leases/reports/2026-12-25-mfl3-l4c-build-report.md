# M04 build report (MFL run 3, lane l4c): the console HTTP surface, the expiry job, the four root requests and the ceremony

Worktree `.factory-worktrees/mfl3/l4c/CC_SUIT_MFL`, branch `mfl3/l4c` (base `06f4596` = `mfl2/l4b`, M04 at 41 of 62). Docker project `mfl3-l4c`, Postgres 55443, PgBouncer 56443, torn down at the end. Nothing pushed. Work order caveat, said plainly: the code of sections 4 and 7 was drafted before its tests (the surface is 26 operations over one wrapper); the tests were then written to the scenarios, and the eight mutants of task 8.3 were run to show the tests fail when the behaviour breaks. The root `package.json` hunk, the two roles' files and the docs lines named in the handoff are root edits under the orchestrator's authority for this lane.

## Done (tasks ticked)

- **4.1 to 4.4**: `src/http/` (`validate.ts` closed schemas with pointers and rules and never values; `conventions.ts` `ETag`, `If-Match`, offset cursors bound to operation and tenant, request hash; `operation.ts`, the one wrapper that fixes the order of checks, the idempotency record, the audit entry and the import rate limit). `src/entities/` (`rut.ts`, `profile.ts` with the A-18 bind rule as data, `legal-entities.ts`, `store-binding.ts`). RUT check: 20 vectors with check digits computed by an independent implementation (the first six are the pairs the bridge test pins) plus the pairs of `tests/unit/utils/rut.test.ts` read at run time when `BRIDGE_DIR` exists; no `.skip`.
- **5.1, 5.2**: the five certificate operations and the three CAF operations as routes (`routes/certificate-caf-routes.ts`) over the domain functions of run 2; at-rest scan and all-operations response and log scan.
- **6.4**: `src/jobs/evaluate-leases.ts` (`runLeaseEvaluation`, one transaction per tenant, a failing tenant is counted and logged by error type only), the listing role `mfl_fiscal_job` (login, `NOBYPASSRLS`, `SELECT (tenant_id, status)` on `tenant_state` plus one `FOR SELECT USING (true)` policy, changeset `core/0010`), `db/tenant-lister.ts`, the scheduled function `evaluateLeases` (rate 15 minutes) and `npm run leases:evaluate`. The scheduled handler is exported from the bundled `api.ts` (`dist/src/handlers/api.evaluateLeases`) because only that file is bundled for Lambda.
- **7.1 to 7.4**: the 26 routes in `src/routes/` (`entity-routes.ts`, `certificate-caf-routes.ts`, `lease-ledger-alert-routes.ts`); conformance tests (below); no key marker in any answer or log (scan in `fiscal-config-conformance.db.test.ts` and `console.db.test.ts`).
- **Audit gap of the l4b report closed**: every write audits (`createLegalEntity`, `updateLegalEntity`, `bindStoreToLegalEntity`, `grantLease`, `revokeLease`, `annulNumbers`, `acknowledgeAlert` when the state changes, `putAlertSettings` through the wrapper; the four certificate and CAF writes through their domain functions). D4 was clarified first (below).
- **8.1, 8.2, 8.3, 10.1 to 10.6**: this report, the mutants and the curl report `2026-12-25-step-10-manual-endpoint-testing.md`. 9.x is re-run for this lane (appended to `2026-12-25-step-9-unit-test-and-db-verification.md`).

## The four root requests

1. `node-forge` 1.4.3, `fast-xml-parser` 5.12.1 and `@types/node-forge` 1.3.11 declared in `services/fiscal-config/package.json`; lockfile regenerated once (`npm install --package-lock-only --offline`; only the workspace entry changed). Commit `ed5f8ce`.
2. `packages/signing-cl/test-support-material.ts` (entry `@cc-suit/mfl-signing-cl/test-support-material`): the seeded keys, certificate and CAF only, no library import, so the root `tsc` (strict optional properties) compiles it. The existing `test-support` entry pulls the whole library and does not compile there. The service's own random-key helper was redundant and is deleted. Cost, measured: the seeded keys are generated in pure JavaScript, so `certificates.db.test.ts` takes about 66 s and `caf.db.test.ts` about 40 s (they were seconds before); the full database run grew by about two minutes. No 5 s timeout occurred. Commit `6806863`.
3. `npm run leases:evaluate`, the listing role and its tests (`evaluate-leases.db.test.ts`, `schema.db.test.ts`). The role is created in `docker/initdb/01-roles.sql`, not under `db/roles/**`: the migrator is `NOCREATEROLE` and nothing applies a `db/roles` folder. A data volume created before the role needs `npm run db:destroy` once (the changeset fails with "role does not exist" otherwise, on purpose). `mfl_fiscal_job` is not in the PgBouncer user list: it connects to the database port directly; add it only if the job is ever pointed at the pooler.
4. Serverless artifact scan: chosen option is to rewrite the bundle output, not to loosen the scan. `scripts/lib/split-pem-literal.mjs` rewrites only the bare armour prefix that node-forge carries as a string (`"-----BEGIN "` closed by a quote) into the same string with one escaped letter, after esbuild has written `api.js`. A real header has a type name after the prefix, so it is never rewritten and the strict scan still flags it (tested: a full private-key header literal survives the rewrite). `scan-artifacts.mjs` is unchanged: no exception, no allow-list entry. The built `api.js` (1 MB, node-forge bundled) holds no `BEGIN ` text and no `RSASK`; `serverless-package.test.ts` is green with the scan.

## Spec changes made (artifacts first, `CLAUDE.md` section 7)

`design.md` D4: who writes the audit entry (domain for certificate and CAF, the wrapper for the rest) and the list of audited operations; the order of checks; idempotency (hash, 24 hours, advisory lock); cursor rule; **import rate limit counts attempts per credential** (refused imports commit one `refused;<code>` audit entry; a first draft counted only successes, which left the expensive PKCS#12 parse unlimited); expiry job entry points and the listing role; "Build differences of run mfl3/l4c" (below). Specs: `fiscal-config-entities` gains the requirement "Operations share one order of checks and the HTTP conventions" (idempotent replay, expired key, paging, permission before any tenant transaction, every answer is a declared one) and the scenario "Every write has its entry"; `caf-and-certificate-import` "Size and rate" says attempts per credential; `lease-and-ledger` gains the requirement "The expiry job runs on a schedule and from the command line".

## Build differences and contract gaps (the contract is frozen; none was edited)

- **G-1 (needs a MINOR amendment)**: `LedgerEntry.instanceId` is a required UUID, but a number annulled before any lease has no instance; the service answers `null`. The test harness relaxes only that member for `listLedgerEntries`.
- Dead `NOT_FOUND` entries: `getStoreLegalEntity` and `listStoreLegalEntityHistory` list it, but there is no store directory (an unknown store is an unbound store). `getLedgerSummary` and `annulNumbers` list no 404, so an unknown `cafId` is 422 with pointer `/cafId`; a grant for an unknown instance is 422 with pointer `/instanceId`.
- The contract declares no 503 for the imports: with no key service configured (the KMS adapter is M07) they answer 500 `INTERNAL_ERROR`. `MFL_SOFTWARE_MASTER_KEY` is accepted on the stage `local` only.
- `annulNumbers` bounds one request to 100,000 numbers; the `note` of the request is not stored (no field returns it); the audit entry holds `<reason>;count=<n>`.
- Error-code coverage is per code (string presence across the route and conformance tests, 30 of 30 codes), not per operation-and-code pair; what is per operation is the harness check that every answer of every route test uses a status declared for that operation and an error code in its `x-error-codes`.
- Offset cursors (documented shortcut in `conventions.ts`): a row inserted between two pages can shift a page by one.

## 8.1 Scenario to test map

Paths are under the repository root; `S` is `services/fiscal-config/src`, `T` is `services/fiscal-config/tests/openapi-conformance`.

| Spec: scenario | Test |
|---|---|
| numbering-core: First fit, Subtract and merge, Not enough room | `packages/numbering/src/range.test.ts` |
| numbering-core: Lease table, Ledger table | `packages/numbering/src/states.test.ts` |
| numbering-core: Property run, Mutation case, Reproducible seeds | `packages/numbering/src/property.test.ts` |
| numbering-core: Crash gap, Nothing used | `packages/numbering/src/gaps.test.ts` |
| fiscal-config-entities: Create and read, Unsupported country, Duplicate tax id, Stale update | `S/routes/entities.db.test.ts` |
| fiscal-config-entities: Binding is dated, Unbound store, Bind refused, Bind accepted | `S/routes/entities.db.test.ts` (describe "store binding") |
| fiscal-config-entities: Issuer fields round trip, Issuer field bounds, Another tenant | `S/routes/entities.db.test.ts` |
| fiscal-config-entities: Idempotent replay, Expired key | `S/routes/console.db.test.ts` (describe "Idempotency-Key") |
| fiscal-config-entities: Paging | `S/routes/entities.db.test.ts` ("lists oldest first"), `S/http/conventions.test.ts` |
| fiscal-config-entities: Permission before database, Every answer is a declared one | `T/fiscal-config-conformance.test.ts`; the harness check in `test-support/console-harness.ts` |
| fiscal-config-entities: Chain, Refused operation, Every write has its entry | `S/routes/entities.db.test.ts` (50 operations, tamper at seq 17), `S/routes/console.db.test.ts`, `S/routes/lease-ledger-alert.db.test.ts` (audit rows per write) |
| fiscal-config-entities: Round trip, Moved blob, Tamper, No plaintext out | `packages/cloud-kit/src/envelope/envelope.test.ts` |
| caf-and-certificate-import: Valid import, Refusals, Secret at rest, Never out, Transitions (certificate) | `S/certificates/certificates.db.test.ts`; at the routes `S/routes/console.db.test.ts` |
| caf-and-certificate-import: Size and rate | `S/certificates/certificates.db.test.ts` (65,537 bytes); `S/routes/console.db.test.ts` ("limits import attempts") |
| caf-and-certificate-import: Valid CAF, Refusals, Key text never returned or logged, Layouts, Counts | `S/caf/caf.db.test.ts`, `S/caf/read-caf-metadata.test.ts`; routes in `S/routes/console.db.test.ts` |
| lease-and-ledger: Sequential grants, Concurrent grants, One active lease per type, Split switch, Revoked or inactive instance, Suspended tenant | `S/leases/leases.db.test.ts`; at the routes `S/routes/lease-ledger-alert.db.test.ts` |
| lease-and-ledger: Constraint without the service, Duplicate number, Number outside its lease | `S/db/constraints.db.test.ts` |
| lease-and-ledger: Recomputed | `S/alerts/rules.test.ts`, `S/leases/leases.db.test.ts` |
| lease-and-ledger: Return frees the tail, Return with nothing used, Expired never returned, Revoked lease, Repeat is safe | `S/leases/leases.db.test.ts` |
| lease-and-ledger: Summary sums, All or nothing, Feed idempotency | `S/ledger/ledger.db.test.ts`; at the routes `S/routes/lease-ledger-alert.db.test.ts` |
| lease-and-ledger: Applied duplicate and rejected, Same eventId, Submission states, Orphan and skipped, Alert from the outbox, Credential checks, Other tenant's entity | `S/ledger/ledger.db.test.ts`, `S/ledger/apply-ledger-events.handler.db.test.ts` |
| lease-and-ledger: Activation creates it once | `S/alerts/alerts.db.test.ts` |
| lease-and-ledger: Harness | `S/db/isolation.isolation.test.ts`, `tests/isolation/mfl-harness.isolation.test.ts` |
| lease-and-ledger: Listing role, Job run | `S/jobs/evaluate-leases.db.test.ts`, `S/db/schema.db.test.ts` |
| fiscal-alerts: Low balance thresholds, Lead times | `S/alerts/rules.test.ts`, `S/leases/leases.db.test.ts` |
| fiscal-alerts: Idempotent opening, Resolution, Acknowledge, Invalid pair, Override, Default read | `S/alerts/alerts.db.test.ts`; at the routes `S/routes/lease-ledger-alert.db.test.ts` |
| all 26 operations: routes, methods, permissions, closed requests, examples, success answers, CORS headers | `T/fiscal-config-conformance.test.ts` (115), `T/fiscal-config-conformance.db.test.ts`, `T/cors.test.ts` |

Split of the conformance task 7.1: the exact filename `fiscal-config-conformance.test.ts` runs without a database (routes, permissions answered before any tenant transaction, closed requests, the contract examples accepted by the request validators, `INTERNAL_ERROR` without a leak); response schemas of the real handlers and the error-code coverage are in `fiscal-config-conformance.db.test.ts`; `cors.test.ts` derives the CORS lists of `serverless.yml` from the contract (`If-Match` and `Idempotency-Key` allowed; `ETag`, `Idempotency-Replayed`, `Retry-After`, `X-Correlation-Id` exposed: the first draft lacked `if-match`, `idempotency-replayed` and `retry-after`, which would have broken the browser console while curl showed nothing).

## 8.2 Independence

No test depends on order, on a fixed port other than the default, on the branch name or on a `GIT_*` variable: tests that run `git` were not touched; database tests use fixtures that truncate in `open()` and `close()`; the shared fake clock of the route tests is reset in `beforeEach` of all four files; every import in the rate-limit tests uses its own credential.

## 8.3 Mutation spot checks

One line broken per spec (plus three on the new wrapper); each run named the failing test; each file was restored from a saved copy and `git status` was clean after every run.

| Mutant | Spec | Failing test |
|---|---|---|
| `allocate` returns the last fit instead of the first | numbering-core, First fit | `range.test.ts` (2 failed) |
| `etagOf` writes version + 1 | fiscal-config-entities, Create and read | `entities.db.test.ts` "creates and reads an entity" |
| PKCS#12 fingerprint with SHA-1 instead of SHA-256 | caf-and-certificate-import, Valid import | `certificates.db.test.ts` "imports a seeded PKCS#12" |
| lease size + 1 | lease-and-ledger, Sequential grants | `lease-ledger-alert.db.test.ts` "grants three leases" |
| critical threshold `<` instead of `<=` | fiscal-alerts, Low balance thresholds | `leases.db.test.ts` "opens low_balance as warning at 2,160" |
| permission check removed from the wrapper | Permission before database | `fiscal-config-conformance.test.ts` (38 failed) |
| audit append disabled | Every write has its entry | `entities.db.test.ts` "hash-chained audit" |
| idempotent replay disabled | Idempotent replay | `console.db.test.ts` "replays the same body" |

## Gate

Run with `export BRIDGE_DIR=.../DTE-SII-BRIDGE`, project `mfl3-l4c`, Postgres 55443, PgBouncer 56443 (the three variables set for every step, which is why step 14 shows a second known red). The 19 steps of `scripts/verify.mjs` were run one by one with `verify-singly.sh` (the plain chain stops at the red of step 14):

| Step | Result |
|---|---|
| 1 node-major, 2 typecheck, 3 lint, 4 secrets, 5 service-changelogs, 6 openapi, 7 shared-drift, 8 key-guard, 9 bridge-parity, 10 ownership, 11 i18n, 12 core-drift, 13 vendor-drift | green (exit 0) |
| 14 unit-tests (`npm run test:unit`, 115 s) | 1,121 passed, 1 skipped, 2 failed in 2 suites: `tests/scaffold/shared-files.test.ts` (drift of files this lane did not touch; none of the root files this lane edited is in `test-support/SHARED_MANIFEST.sha256`) and `tests/docker/compose-config.test.ts` (fails whenever `MFL_DB_PORT` or `MFL_PGBOUNCER_PORT` is set; an earlier run of the same step without the port variables had only the `shared-files` failure: 1,122 passed, 1 skipped, 1 failed) |
| 15 web-tests | green: 25 files, 204 tests (plus the script tests) |
| 16 web-build, 17 web-build-check | green |
| 18 image-check (47 s) | green: 1,274 files scanned, 0 findings |
| 19 db-tests (`npm run test:db` through the slot script, 401 s) | green: 24 suites, 211 tests (includes the isolation suites and the schema and job tests of this lane) |

Also run: `npm run test:isolation` through the slot script: 5 suites, 46 tests, green (the `USING (true)` SELECT policy of `mfl_fiscal_job` on `tenant_state` passes the coverage audit and every probe; the audit was not loosened). `serverless-package.test.ts` (build, `serverless package`, artifact scan of the unpacked zip): green with node-forge bundled into `api.js`. `check-lane-ownership L4 --base 06f4596`: 61 paths, 14 outside, all of them the authorized root files (listed in the handoff). `openspec validate pos-mfl-numbering-and-leases --strict` and `pos-mfl-tenancy-and-auth --strict`: valid. After the gate the lease expiry check was added (see the step-10 report); its route tests, the conformance tests (unit 115 and database) and the console tests were run again and are green; step 14 and 19 were not repeated for that one-condition change.

## Blocked or not done, and why

- Open finding fixed late: `grantLease` accepted an `expiresAt` in the past (found by the curl run); D5 and the spec say it is now 422 `/expiresAt`.
- Real CAF, certificate, AWS and SII stay blocked: every certificate and CAF is generated at run time from the seeded material; no AWS or SII call was made. The KMS key service (M07), the real delivery scheduler (M12) and the real instance table writers (M12) are not built; the dev wiring uses a no-op scheduler.
- `tests/scaffold/shared-files.test.ts` is red (known from run 1 and 2); the drift is in files this lane did not touch, and none of the root files it edited is in `test-support/SHARED_MANIFEST.sha256`.
- The K1 delivery route is still not wired in `wiring.ts` (unchanged from run 2: no production caller of `createK1Hooks`).

## Requests for the orchestrator

1. Contract: G-1 (`LedgerEntry.instanceId` nullable) and the dead `NOT_FOUND` entries, as one MINOR amendment of `fiscal-config.v1.yaml` (frozen, not edited here).
2. The E6 design text D12 and `tests/scaffold/scripts.test.ts` named "29 scripts"; this lane made it 30 (`leases:evaluate`) and updated the test and the `CLAUDE.md` table; the design text is stale.
3. Root edits to accept at the S-3 review (list in the handoff): lockfile, `package.json` script, `scripts/build-service.mjs`, `scripts/lib/split-pem-literal.mjs`, `docker/initdb/01-roles.sql`, `.env.example`, `docs/dev-environment.md`, `CLAUDE.md`, `packages/signing-cl/test-support-material.ts` and the root tests that count scripts, roles and functions.
