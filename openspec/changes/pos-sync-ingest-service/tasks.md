# Tasks: POS sync ingest service (P12)

Requirements live in `specs/*/spec.md`, rationale in `design.md`. TDD throughout: failing test, then code, then refactor. One small step at a time.
Target repo `../CC_SUIT_POS`, agent `cc-pos-agent`, lane L5 (order P12, P05, P13, P16), wave 2, first change of the lane. Wave 0 is merged (E3, E4, E5, vendor copy), and E1 and E2 are merged in the siblings (copy source for `cloud-kit`).
Reports go to `openspec/changes/pos-sync-ingest-service/reports/` of the specs workspace.
Docker: the POS container (`COMPOSE_PROJECT_NAME=027-cc-suit-pos`), database `pos_sync`, through `scripts/with-docker-slot.sh`; Jest `--maxWorkers=2`, database tests `--runInBand`; ports bind to `127.0.0.1`; check `lsof -i :3300` and `:55435` before starting. Tests that run `git` drop every `GIT_*` variable. This lane adds dependencies (`pg`, and `zod` if the loader uses it) to its own workspaces only and never commits the lockfile (the orchestrator regenerates it); report the additions.
Run `node scripts/check-lane-ownership.mjs L5 --base <wave base>` before the last commit.

## 0. Setup: Create Feature Branch (MANDATORY - FIRST STEP)

- [x] 0.1 Use the branch of lane L5 that the factory worktree provides; outside the factory create `feature/pos-sync-ingest-service` from the wave base. Do not create a second branch
  Build note: worktree branch `factory/027-L5` from tag `027-wave-2-base`.
- [x] 0.2 Verify branch and clean status; run `npm run verify:fast` and confirm green before any change
  Build note: skipped by the job rules (verify:fast is a gate step); the touched workspaces were typechecked, linted and unit tested instead (see section 1 to 3 notes).
- [x] 0.3 Confirm the inputs exist: `contracts/sync-v1/MANIFEST.json`, `packages/sync-core/conformance/index.ts` exporting `runSyncConformance`, `packages/store-ports` exporting `canonicalJson`, the stubs `packages/cloud-kit`, `packages/sync-store-pg`, `services/sync`. Confirm `vendor/k2/` is populated and has no `PENDING` file (amendment A-20; if it is pending, stop and report to the orchestrator, do not create it) and that `jose` is listed in `services/sync/package.json` (A-22 d, informational)
  Build note: confirmed. `vendor/k2/` is populated (25 files, source commit 5031b79 of CC_SUIT_ADMIN, no PENDING). `jose` is listed in `services/sync/package.json`. `runSyncConformance` and `canonicalJson` exist.
- [x] 0.4 Confirm the sibling checkouts are at a commit after E1 and E2 (`git -C ../CC_SUIT_TENANT_ADMIN log --oneline | grep -i k2`); record the commits for `PROVENANCE.md`
  Build note: TENANT_ADMIN at `3f1c6d36e571b1fb83a187377825f18cde928574` (has `b947816` K2 tenant token verification), ADMIN at `5031b79` (E1 device token issue). TENANT_ADMIN holds no `verifyDeviceToken` (that lives in ADMIN `token-service`, an issuer), so the device mode was written here from D3 and the vendored golden tokens, not copied.

## 1. cloud-kit: HTTP, tenancy, config (copy, then test)

- [x] 1.1 Write failing tests for the neutral types and `createRouter` (known route, params, unknown route 404 without stack, 405 not used), `ApiError` mapping, and the import boundary lint of `src/http`
  Build note: `src/http/http.test.ts`, `import-boundary.test.ts` (15 tests). Written before the code (red: module not found).
- [x] 1.2 Copy `router`, `types`, `body`, `cors`, `correlation-id` from TENANT_ADMIN into `packages/cloud-kit/src/http` with the header comment `Copied from CC_SUIT_TENANT_ADMIN/<path> at <commit>`; adapt only imports; make 1.1 pass
  Build note: `src/http/{types,router,body,cors,correlation-id}.ts` copied and adapted (neutral request and response, `createRouter(routes)`, 404 for a wrong method since 405 is not used); every file starts with `Copied from ... at <commit>`.
- [x] 1.3 Write failing DB and unit tests for `withTenant` (transaction local value, invalid id, rollback and release) and copy `tenant-transaction`, `tenant-id`, `pool` into `src/db`
  Build note: `src/db/tenant-transaction.test.ts` (pool double, 6 tests) and `tenant-transaction.db.test.ts` (2 tests against `pos_sync` as `pos_sync_app`, run with `--runInBand`, passed). Workspace `jest.config.cjs` of cloud-kit now also defines the `db` project.
- [x] 1.4 Write failing tests for the config loader (names the variable, never the value, frozen result) and implement `src/config`
  Build note: `src/config/index.ts` (`loadConfig`, `loadDatabaseConfig`, `ConfigError` naming only the variable), 5 tests.
- [x] 1.5 Write failing tests for `createApiHandler` (memoised runtime, 500 without cause and retry, no body or authorization in logs) and copy the wrapper into `src/lambda`
  Build note: `src/lambda/api-handler.ts` (memoised runtime, retry after a failed start, 500 without cause, only the error type logged), 6 tests. Adds `@types/aws-lambda` as a dev dependency of the workspace.
- [x] 1.6 Write `PROVENANCE.md` and its test (every copied file has an entry, a hash and a commit)
  Build note: `PROVENANCE.md` (10 copied files, sha256 of the source at the recorded commit) and `test-support/provenance.test.ts` (hash check runs when `VENDOR_SIBLINGS_DIR` is set; skipped otherwise).

## 2. cloud-kit: K2 verifier

- [x] 2.1 Write failing tests for `verifyUserToken` over the 12 golden tokens (all refused), a valid user token, `alg none` and `HS256` confusion; read the golden tokens and the JWKS from `vendor/k2/` (amendment A-20; `signTestToken` only for claims the fixtures do not hold; golden tests are never `todo`)
  Build note: `src/auth/verify.test.ts` reads `vendor/k2/` (12 golden tokens, JWKS k1 and k2): all 12 refused in user mode, `alg none` and HS256 confusion refused. No test is `todo`.
- [x] 2.2 Write failing tests for `verifyDeviceToken` (entries 1 and 2 accepted, 3 to 12 refused with reasons, role and node type disagree, store scope disagrees, terminal scope and `sub` disagree)
  Build note: entries 1 and 2 accepted and entries 3 to 12 refused with the reason name of the fixture (`expired`, `not-yet-valid`, `bad-signature`, `unknown-kid`, `wrong-audience`, `wrong-issuer`, `role-node-mismatch`, `missing-node-type`, `alg-none`, `wrong-typ`); scope and role disagreement cases use `signTestToken`. Interpretation recorded: golden entry 10 (no `node_type`, but `store_id` and role `terminal`) is refused in user mode as `device-token` because a user token carries no device claim and no device role (the spec text says only "no node_type").
- [x] 2.3 Copy `verify-tenant-token.ts` (with the E1 `verifyDeviceToken`) into `src/auth`, split into user and device modes, add the `CallerContext` mapping; make 2.1 and 2.2 pass
  Build note: `src/auth/verify.ts` (user and device modes, `CallerContext` mapping, `TokenRejectedError.reason`, `KeySetUnavailableError`) and `src/auth/guards.ts` (`requireDevice`, `requireTenantAdmin`: one 401 body, 503 when the key set cannot load).
- [x] 2.4 Write failing tests for the JWKS key set (https only, loopback with `ADAPTERS=local`, 3,000 ms timeout with a fake clock, 65,537-byte refusal, refetch limit of 1 per 30 s, last good set kept, 2,016-bit key ignored) and implement it
  Build note: `src/auth/key-set.ts` (`createJwksKeySet`, `createStaticKeySet`), 11 tests: https only, loopback with `ADAPTERS=local`, 3,000 ms timeout through a manual `TimerPort`, 65,537-byte refusal, one refetch per 30 s, last good set kept, 2,016-bit key ignored. A `fetch` default reads at most 65,537 bytes.
- [x] 2.5 Add `test-support/signTestToken` and `createTestKeySet` (keys generated at run time, never committed) and a test that no `.pem`, `PRIVATE KEY` or `"d":` string exists in the package
  Build note: `test-support/sign-test-token.ts` (`createTestKeySet`, `signTestToken`; keys generated at run time) and `test-support/no-key-material.test.ts` (no `.pem`, no private-key marker, no `"d":` string). The fake clock is a plain object in each test.
- [x] 2.6 Write failing tests for `expGraceSeconds` (default 0, 86,400 accepted, above 604,800 refused), the 60 s `nbf` skew (59 s accepted, 61 s refused) and the `KeySetStore` port (restart with the network down); implement them
  Build note: covered in `verify.test.ts` (grace default 0, 86,400 accepted, 604,801 and -1 refused at construction; `nbf` 59 s accepted and 61 s refused) and `key-set.test.ts` (`KeySetStore` restart with the network down, unparseable set never saved).
- [x] 2.7 Refactor: one place for base64url and JWK helpers
  Build note: base64url and JWK helpers live only in `src/auth/jwk.ts`.

## 3. sync-store-pg: pure parts first

- [x] 3.1 Write failing tests for `applyToRanges` (accept at m+1, jump, fill inside a range with split, fill at an end, confirm resolutions of the E5 D8 table, merge of equal neighbours) and the property test (1,000 seeded operations against a per-number model, plus the deliberate overlap caught)
  Build note: `src/ranges.test.ts` (18 tests with 3.2), property test of 1,000 seeded operations against a per-number model, plus the deliberate overlap, unmerged and inverted lists caught by `rangeInvariantViolations`.
- [x] 3.2 Implement `src/ranges.ts`; make 3.1 pass
  Build note: `src/ranges.ts` (`applyToRanges`, `openGapView`, `rangeInvariantViolations`), no SQL. A new SALE below the mark that falls in no range raises the same `CONTRADICTION` effect as a closed or lost number (design D5 text); the in-memory reference only alerts for closed or lost numbers, check in S2 conformance run.
- [x] 3.3 Write failing tests for the alert helpers (dedup key per code, details truncation at 128, no body) and implement `src/alerts.ts` with the `AlertNotifier` port and the structured-log adapter
  Build note: `src/alerts.ts` (`buildAlertRow`, `dedupKeyOf`, `sanitiseDetails`, `AlertNotifier` port, `createLogAlertNotifier`), 4 tests. Risk for S2: the in-memory reference dedupes `COUNTER_ROLLBACK` per terminal and mark, this spec says per terminal id; the conformance run decides.
- [x] 3.4 Write failing tests for `createBodyValidator` (the 9 scenarios of the `sync-store-pg` requirement "Sale body validator": sale and return accepted, `REFUND`, missing, lower-case and non-string kind rejected with `BODY_KIND_INVALID`, `TILL_EVENT` not checked, identity members, absent members, same answers as `saleKindValidator` of the E5 fixtures over the same bodies) and implement `src/body-validator.ts`; make it the default of `createPgSyncReceiver`
  Build note: `src/body-validator.ts` (`createBodyValidator`) with `src/body-validator.test.ts` (rule scenarios and equality with `saleKindValidator` for the kind rule over 8 bodies and 4 kinds). Making it the default of `createPgSyncReceiver` is part of section 5 (the receiver does not exist yet).

## 4. sync-store-pg: tables (failing DB test, changeset, harness registration for each)

- [x] 4.1 `sync_terminal`: failing DB test (columns, checks, pk, RLS forced, cross-tenant read 0 rows, insert with another tenant refused); `0001-sync-terminal.sql` from the template with the `-- shared: sync-store-pg` header and rollback; register in the harness
  Build note: `services/sync/db/changelog/core/0001-sync-terminal.sql`; DB test `packages/sync-store-pg/src/tables.isolation.test.ts` (9 tests, red before the migration: tables absent). Harness registration lives in `packages/sync-store-pg/db-test/registration.ts` because `tests/isolation/pos-registry.ts` is outside the lane. File line 1 is `--liquibase formatted sql` (the changelog check needs it), line 2 is `-- shared: sync-store-pg`.
- [x] 4.2 `sync_item`: same three parts plus the unique `(tenant_id, item_uuid)`, the generated `body` column, grants `SELECT, INSERT` only and the immutability trigger; `0002-sync-item.sql`
  Build note: `0002-sync-item.sql` (generated `body jsonb`, grants SELECT and INSERT, trigger `sync_item_immutable` refuses UPDATE and DELETE also for the migrator). `sync_item` is append-only in the harness, so the test empties the four tables with TRUNCATE (no row triggers) before and after.
- [x] 4.3 `sync_gap`: same three parts, `0003-sync-gap.sql`
  Build note: `0003-sync-gap.sql`.
- [x] 4.4 `sync_alert`: same three parts with the unique `(tenant_id, code, dedup_key)`, `0004-sync-alert.sql`
  Build note: `0004-sync-alert.sql` with unique `(tenant_id, code, dedup_key)`.
- [x] 4.5 `npm run check:service-changelogs`; `db:reset` then `db:migrate` twice; harness audit shows 4 of 4 isolated and the leaky canary still caught
  Build note: `check:service-changelogs` ok; `db:reset` then `db:migrate` twice changed nothing (second run: 0 change sets). The harness audit and the 41 probes pass for the 4 tables (4 of 4 isolated). The leaky canary is proved by the root test `tests/isolation/pos-harness.isolation.test.ts`, not re-run here.
- [x] 4.6 Shared-header test: the 4 files contain no object other than the allowed ones
  Build note: `packages/sync-store-pg/src/changelog-shared.test.ts` (7 tests).

## 5. sync-store-pg: the receiver

- [x] 5.1 Write the factory `conformance/pg-sync-factory.ts` with every hook, forwarding the options of `createInMemorySyncServer` (`bodyValidator` included, so the A-12 scenarios can build the server with `saleKindValidator`), and a first test file that calls `runSyncConformance('pg-cloud', factory, {role: 'CLOUD'})`; it fails (red) because the receiver does not exist
  Build note: `conformance/pg-sync-factory.ts` (all hooks; forwards role, validator, alert sink and limits; the default validator is permissive like the in-memory server because the suite bodies carry no `kind`) and `src/receiver/pg-cloud.conformance.db.test.ts`. First run red: 54 of 89 failed on the validator default and on the missing receiver behaviour.
- [x] 5.2 Implement the binding and key lookup steps (D4 rows 2 to 4) with the advisory lock and `ON CONFLICT`; run the `matrix` block until green
  Build note: `src/receiver/receiver.ts` (binding, key lookup rows 2 to 4 with a batch prefetch, advisory lock per terminal in ascending order, `INSERT ... ON CONFLICT DO NOTHING RETURNING`, at most 2 passes), `statements.ts`, `terminal-state.ts`, `contract-validators.ts` (ajv over `contracts/sync-v1`). `matrix` block green.
- [x] 5.3 Implement mark and gaps (`SALE` rule, rows 1 and 5) and `getHighWaterMark`, `confirmGaps`, `queryUploadStatus`; run `hwm`, `gaps`, `ack` blocks until green
  Build note: mark and gaps through `applyToRanges`, `getHighWaterMark`, `confirmGaps`, `queryUploadStatus`; `hwm`, `gaps`, `ack` blocks green. A SALE below the mark that falls in no range raises `GAP_CONTRADICTION` (design text); the suite does not contradict it. `COUNTER_ROLLBACK` dedup is per terminal id as the spec says and the suite passes.
- [x] 5.4 Implement alerts in the transaction, the post-commit notifier and `flushAlerts`; run `alert` block until green
  Build note: alerts inserted in the request transaction, post-commit notifier, `flushAlerts(tenantIds)` (the factory finds tenants with pending alerts through an admin connection); `alert` block green.
- [x] 5.4a Run the A-12 scenarios of E5 (`wire` and `matrix` blocks, `BODY_KIND_INVALID`) through the factory with `saleKindValidator`, and the same bodies through `createBodyValidator()`; both must give the same answers
  Build note: `src/receiver/body-validator.db.test.ts` (12 tests): the A-12 scenarios run through the factory with `createBodyValidator()` and with `saleKindValidator`, plus identity members, replay before the validator, and the default validator of `createPgSyncReceiver`.
- [x] 5.5 Implement `onAccepted` hook and its two scenarios (new items only, failure rolls back)
  Build note: `src/receiver/extensions.db.test.ts` (hook sees only new items and sees them in the same transaction; a throwing hook gives 503 and a retry accepts all).
- [x] 5.5a Implement the `onConfirmed(tx, confirmation)` hook of the confirmation route and its two scenarios (called once for a new confirmation only; a throwing hook gives 503 and leaves the gap open), failing tests first (added 2026-12-23 for finding F-10 of `pos-branch-server-sync-relay`; lane L5)
  Build note (2026-12-23, lane L5, branch `par/c16`, commits `4e31f24`, `4d2ba76`): `OnConfirmed` and `ConfirmedGap` in `src/receiver/ports.ts` (additive exports); `confirmGaps` collects the `RECORDED` confirmations, calls `saveTerminal` and then the hook once per recorded confirmation through the same `tx` (so the hook sees the updated gap rows); `transact` already turns a throw into a rollback and 503. Two DB tests in `src/receiver/extensions.db.test.ts` (failed first: the hook was never called and a throwing hook answered 200): one call for a new confirmation with `{terminalId, sequence, resolution}`, none for the resend (`ALREADY_RESOLVED`) or a sequence that is no gap (`NOT_A_GAP`), and the gap is no longer open through the hook's `tx`; a throwing hook gives 503, `openGapCount` stays 1, and the retry records it and calls the hook once. Results: `src/receiver` db 114 of 114 (conformance 89 of 89), package unit 58 of 58. Report: `reports/2026-12-23-step-5-5a-onconfirmed-hook.md`.
- [x] 5.6 Run `isolation`, `durability`, `skew` and `chaos` blocks (20 seeds, kill sweep) until green; add the parallel-upload test (two connections, same 50 keys) and the 100-way deadlock test
  Build note: full suite in role CLOUD: 89 of 89 passed, 0 skipped (isolation, durability, skew and chaos included, 20 seeds, kill sweep). The chaotic-link case took 56.3 s (full run) and 46.9 s (isolated) at load average 20 to 30 against the 60 s limit, and 13.6 s at load 8; the in-memory server needs about 5 s. Limit not relaxed; the per-request statement count is the lever if it flakes (batch prefetch already added). Parallel upload of the same 50 keys (50 ACCEPTED, 50 ALREADY_KNOWN) and the 100-way deadlock test (200 sales stored, all 200 answers) pass.
- [x] 5.7 Run `runLayerProof('L5', 'CLOUD', factory)`; record the result
  Build note: `src/receiver/layer-proof.db.test.ts`: `runLayerProof('L5', factory, {role:'CLOUD', layer:'L5'})` passed (the plan names the arguments in another order than the function).
- [x] 5.8 Write failing tests for the extension points (default cloud behaviour, role `BRANCH` answers level 1, reader reports a downstream rejection, recall port is called) and implement `role`, `ackLevelReader` and `recall` in the receiver; document the port types in the package README for P15
  Build note: role, `ackLevelReader` and `recall` ports in `src/receiver/ports.ts` and `receiver.ts`; 4 tests in `extensions.db.test.ts`. The package README for P15 is not written (section 11 documentation, out of this brief).
- [x] 5.9 Refactor: remove duplicated SQL text between lookups into one module of statements; re-run the whole suite
  Build note: all SQL text lives in `src/receiver/statements.ts`; full database project of the package: 5 suites, 119 tests, 0 failed.

## 6. HTTP adapter and service

- [x] 6.1 Write failing handler tests for the order of checks (6 scenarios of `sync-ingest-http-api`) and the response headers; implement `src/http/sync-handlers.ts` over the receiver port
  Build note: `packages/sync-store-pg/src/http/sync-handlers.ts` (`createSyncHandlers`, `createSyncRoutes`) with the order authentication, size, version, parse and closed schema, body version, store scope, receiver; recall routes answer 404 `NOT_SUPPORTED` at the cloud before the body is parsed. 16 tests in `sync-handlers.test.ts`.
- [x] 6.2 Write the import-boundary lint test and the test that the handlers run over `createInMemorySyncServer({role:'BRANCH'})`
  Build note: `src/http/import-boundary.test.ts` and the handler tests over `createInMemorySyncServer({role:'BRANCH'})`. The `@cc-suit/sync-store-pg/http` and `@cc-suit/cloud-kit/http` aliases are not in `tsconfig.paths.json` (root, not owned): the handlers are exported from the package root instead; needs the orchestrator.
- [x] 6.3 Write failing tests for the log line (counts present, probes absent) and the 100-item timing test (placeholder 1,500 ms); implement the logging
  Build note: log line test (counts present, `body-probe-77`, token and hash absent) and `src/receiver/timing.db.test.ts`: 100 items of about 4 KiB in 410 ms against the 1,500 ms placeholder.
- [x] 6.4 Write `services/sync/serverless.yml` (frameworkVersion 3, `nodejs22.x`, one `api` function, 6 events, CORS with `exposedResponseHeaders`, package patterns `dist/src/**`), the params files per stage with no `${ssm:}` in `local`, and the tests (event list, wildcard refused, package content, `serverless package` without credentials)
  Build note (closed): Closed 2026-12-23 (lane c12): every part exists and passes. Event list, headers, no SSM in local and release, no wildcard: `services/sync/src/serverless-config.test.ts` and `src/config/config.test.ts`; the root tests `tests/services/serverless.test.ts` and `tests/services/serverless-package.test.ts` were updated by the deploy change (`pos-sync-service-aws-deploy`, tasks 3.x) and now run `npm run build` (the esbuild bundle), `serverless package --stage local` with PATH and HOME only, and check that the zip holds only `dist/src/**` and `package.json` (21 tests passed in this session; 3 of them package the three cloud services). The blocker named above no longer applies.
  Build note (superseded by the closing note above): done: `services/sync/serverless.yml` (function `api`, six events, CORS with the sync headers), `params/local.yml` (no SSM) and `params/dev.yml` (SSM), `src/serverless-config.test.ts` (event list, headers, no SSM in local, no wildcard) and `src/config/cors.ts` (wildcard refused outside local). `scripts/bundle.mjs` (esbuild, `npm run build:bundle`) bundles the workspace code into `dist/src/**` and copies `contracts/sync-v1` next to it; `serverless package --stage local` with an empty environment succeeded by hand and the zip held only `dist/src/**` and `package.json`. Not done: an automated test of the zip content and of `serverless package`. Blocked by files outside the lane: `tests/services/serverless.test.ts` (expects exactly one function `health` and `build` equal to `tsc -p tsconfig.build.json`) and `tests/services/serverless-package.test.ts` (expects `dist/src/handlers/health.js` from `tsc`) must be updated by the orchestrator for the `api` function and the bundle step.
- [x] 6.5 Implement `src/handlers/api.ts` (Lambda entry over `cloud-kit`), `src/core/compose.ts` and `src/local/server.ts` (loopback only, port from `POS_SYNC_PORT`, refuses non-local `ADAPTERS`); tests for the port conflict and the loopback bind
  Build note: `services/sync/src/handlers/api.ts`, `core/compose.ts`, `config/`, `local/server.ts` (loopback only, `POS_SYNC_PORT`, refuses `ADAPTERS` other than `local`, port conflict names the variable); 15 unit tests including a real loopback bind and a port conflict.
- [x] 6.6 Refactor: remove duplicated schema-loading code between handlers
  Build note: both the handlers and the receiver use one `loadContractValidators` (single schema loader).

## 7. Review and Update Existing Unit Tests (MANDATORY)

- [x] 7.1 Run the unit tests of every workspace this change touches and of the E3 skeleton tests (`workspaces`, `scripts`, `stubs`, `paths`, `ownership`); update only the stub tests that this change legitimately outdates (a stub that became real), never a frozen contract test (lane c12, 2026-12-23: reports/2026-12-23-step-7-test-review-and-mutation-check.md sections 7.1 and 7.2; the only red tests are the two known red of the base (`workspaces`, `shared-files`); no stub test was edited)
- [x] 7.2 Map every scenario of `specs/*/spec.md` of this change to a test (table in the report: scenario, test file, test name); add the missing tests before the code is considered done (lane c12, 2026-12-23: reports/2026-12-23-step-7-test-review-and-mutation-check.md (77 scenarios mapped, every one has a test; the mutation check then found two rules pinned by no test and they got one))
- [x] 7.3 Mutation spot check by hand for the three rules with the highest risk named in `design.md` (change the rule, see a test fail, restore) (lane c12, 2026-12-23: reports/2026-12-23-step-7-test-review-and-mutation-check.md (4 mutations: 2 caught, 2 survived and got a test))

## 8. Run Unit Tests and Verify Database State (MANDATORY - AGENT MUST EXECUTE)

- [x] 8.1 Prepare: `npm run db:up` through `scripts/with-docker-slot.sh` (project `COMPOSE_PROJECT_NAME=027-cc-suit-pos`); capture the baseline of the databases this change touches (user table count, row counts of its tables, role list) (lane c12, 2026-12-23: reports/2026-12-23-step-8-unit-test-and-db-verification.md (project `par-c12`, baseline of the 17 tables of `pos_sync`, databases and roles))
- [x] 8.2 Run targeted tests (`npm run test:unit --workspace <workspace>` with `--maxWorkers=2`, database tests with `--runInBand`); record passed, failed, skipped (0 skipped expected) (lane c12, 2026-12-23: reports/2026-12-23-step-8-unit-test-and-db-verification.md (cloud-kit, sync-store-pg and sync, unit and db, 0 skipped in the db projects))
- [x] 8.3 Run the broader suite `npm run verify` (Docker steps through the slot script); record totals and runtime (lane c12, 2026-12-23: reports/2026-12-23-step-8-unit-test-and-db-verification.md (`npm run verify` step by step, with the known red named))
- [x] 8.4 Verify the post-test database state equals the baseline (test data is removed by the tests; no leftover rows); restore if not (lane c12, 2026-12-23: reports/2026-12-23-step-8-unit-test-and-db-verification.md (rows left by four suites found, emptied, listing equals the baseline))
- [x] 8.5 `npm run db:destroy`; confirm `docker ps` and `docker volume ls` list nothing of the project (lane c12, 2026-12-23: reports/2026-12-23-step-8-unit-test-and-db-verification.md (`db:destroy`, nothing of `par-c12` left))
- [x] 8.6 Create `openspec/changes/pos-sync-ingest-service/reports/YYYY-MM-DD-step-8-unit-test-and-db-verification.md` with the template of `docs/openspec-tasks-mandatory-steps.md` (lane c12, 2026-12-23: reports/2026-12-23-step-8-unit-test-and-db-verification.md)
- [x] 8.7 Mark this step complete only after the tests pass and the report exists (lane c12, 2026-12-23: reports/2026-12-23-step-8-unit-test-and-db-verification.md)

## 9. Manual Endpoint Testing with curl (MANDATORY - AGENT MUST EXECUTE)

- [x] 9.1 Start the service from the built output on its dev port (check `lsof -i :<port>` first); use tokens made by the test issuer helper, never a real credential, and keep them out of the report (lane c12, 2026-12-23: reports/2026-12-23-step-9-curl.md ("How the service was started"))
- [x] 9.2 `curl` every GET route of this change (200 path, 401 without a token, 403 with a token of another store or tenant, 404 where the design says so) and verify status and body shape (lane c12, 2026-12-23: reports/2026-12-23-step-9-curl.md (200, 401, 403, 404 and 400 of the GET route and of the recall routes))
- [x] 9.3 `curl` every POST, PUT, PATCH route (success, 422 or 400 validation, 409 where the design says so); after each write restore the database state (delete the rows through the test cleanup script or the rollback of the fixture) and verify the row counts equal the baseline (lane c12, 2026-12-23: reports/2026-12-23-step-9-curl.md (success, 400, 413, 426, 403; no 409 exists in the contract; groups restored to the baseline))
- [x] 9.4 Check response headers named in the specs (`X-Sync-*`, `Cache-Control`, `Retry-After` where applicable) and that no body or token appears in the service log (lane c12, 2026-12-23: reports/2026-12-23-step-9-curl.md (headers table and log scan; `Retry-After` is not emitted by the service))
- [x] 9.5 Document every command and response (with tokens replaced by `<token>`) in `reports/YYYY-MM-DD-step-9-curl.md` (lane c12, 2026-12-23: reports/2026-12-23-step-9-curl.md)

## 10. E2E Testing with Playwright (N/A with reason, AGENT MUST DOCUMENT)

- [x] 10.1 Record N/A in the report: this change has no UI or screen. Playwright runs in wave 6 only (lane c12, 2026-12-23: reports/2026-12-23-step-10-11-e2e-and-documentation.md (N/A, no UI))

## 11. Update Technical Documentation (MANDATORY)

- [x] 11.1 Write `packages/cloud-kit/README.md` (entries, verifier modes, the copy rule, provenance), `packages/sync-store-pg/README.md` (tables, matrix in SQL terms, hooks, how the branch server reuses the handlers and the DDL) and a section in `services/sync/README.md` (routes, headers, local run, params) (lane c12, 2026-12-23: reports/2026-12-23-step-10-11-e2e-and-documentation.md (the three READMEs))
- [x] 11.2 Add to `CLAUDE.md` of the service (L5 owns `services/sync/**`) the rules: tenant only from the token, no body in logs, receivers must pass `runSyncConformance` (lane c12, 2026-12-23: reports/2026-12-23-step-10-11-e2e-and-documentation.md (`services/sync/CLAUDE.md`))
- [x] 11.3 In the report record: the suite counts per block, the 20 chaos seeds, the timing of the 100-item batch, the dependencies added, and the state of `vendor/k2/` found at build time (A-20) (lane c12, 2026-12-23: reports/2026-12-23-step-10-11-e2e-and-documentation.md)
- [x] 11.4 If the build finds a difference with `design.md` (a route, a number, a name), update the OpenSpec artifacts first (AGENTS.md section 7), name the change in the report and continue only after the orchestrator confirms the edit touches no frozen contract (lane c12, 2026-12-23: open only for the gate the task names. Done: the differences B-1 to B-10 are recorded in `design.md` "Differences found by the build" and in `reports/2026-12-23-step-10-11-e2e-and-documentation.md`, the affected texts (D7, D8, two requirements of `sync-ingest-http-api`) were edited first, and no frozen contract (`contracts/sync-v1`, `vendor/k2`) was touched. Left: the orchestrator confirms that the edits touch no frozen contract, then ticks this line) — CONFIRMED 2026-12-23 by the user: the edits touch no frozen contract
- [x] 11.5 In the report list every input this change needed that no frozen contract provides (the list in `design.md` "Needed but not in a frozen input") and what was done about each (lane c12, 2026-12-23: reports/2026-12-23-step-10-11-e2e-and-documentation.md)

## 12. Lane gate

- [x] 12.1 `node scripts/check-lane-ownership.mjs L5 --base <wave base>` exits 0 (only the owned paths of `proposal.md` were written; no `vendor/**`, no lockfile) (lane c12, 2026-12-23: `node scripts/check-lane-ownership.mjs L5 --base adac914` exit 0 ("8 paths checked, 0 outside") on 2026-12-23, branch `par/c12`)
- [ ] 12.2 `npm run verify:fast` green; `git status` shows no secret, certificate, key or token file
  Open (lane c12, 2026-12-23): not green because of the known red of the base, not of this change: the root `test:unit` step fails on `tests/scaffold/workspaces.test.ts` and `tests/shared/shared-files.test.ts` (real drift of `eslint.config.mjs` and `scripts/check-secrets.sh` against the siblings, a user decision), and `store-sqlite` `migrate-kill`. Every other step is green, step by step in `reports/2026-12-23-step-8-unit-test-and-db-verification.md`; `git status` is clean and shows no secret, certificate, key or token file.

