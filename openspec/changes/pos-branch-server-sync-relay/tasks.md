# Tasks: POS branch server sync relay (P15)

Requirements live in `specs/*/spec.md`, rationale in `design.md`. TDD throughout: failing test, then code, then refactor. One small step at a time.
Target repo `../CC_SUIT_POS`, agent `cc-pos-agent`, lane L10 (order P15, P17), wave 3. P12 and P05 are merged (wave 2). Owned paths: `services/branch-server/**` only; `src/server.ts` and `src/http/neutral.ts` stay byte-identical to E3.
Reports go to `openspec/changes/pos-branch-server-sync-relay/reports/` of the specs workspace.
Docker: the POS container, database `pos_branch`, through `scripts/with-docker-slot.sh` (`COMPOSE_PROJECT_NAME=027-cc-suit-pos`); Jest `--maxWorkers=2`, database tests `--runInBand`; ports bind to `127.0.0.1`, check `lsof -i :3303` and `:55435`; the lane has `worktreeDeps: install` because it adds `pg` to its own workspace. Tests that run `git` drop every `GIT_*` variable. TLS test certificates are generated at run time with `openssl` into a temporary directory, never committed.
Run `node scripts/check-lane-ownership.mjs L10 --base <wave base>` before the last commit.

## 0. Setup: Create Feature Branch (MANDATORY - FIRST STEP)

- [ ] 0.1 Use the branch of lane L10 that the factory worktree provides; outside the factory create `feature/pos-branch-server-sync-relay` from the wave base. Do not create a second branch
- [ ] 0.2 Verify branch and clean status; run `npm run verify:fast` and confirm green
- [ ] 0.3 Confirm the inputs: P12 exports (`createPgSyncReceiver` with `role`, `ackLevelReader`, `recall`, `onAccepted`; `createSyncHandlers`; cloud-kit `verifyDeviceToken` with `expGraceSeconds`; key set store port), `vendor/k4` (canonical, schema, mock client), `vendor/k2/` populated with no `PENDING` file (A-20; if pending, stop and report, do not create it), `jose` listed in `services/branch-server/package.json` (A-22 d), the E3 master and `ranges.json` of the branch server (folders `core` and `relay`, A-21) and the root scripts `db:migrate` and `check:service-changelogs` covering `pos_branch` and `services/branch-server`, the E3 shell files and their hashes (record `server.ts` and `neutral.ts` hashes for the unchanged test), and the P04 names `registerLanKey` and `recoverLanAuth` (A-2, informational: this change only documents them)
- [ ] 0.4 Run `npm run check:image` once to prove the E3 shell still passes before any change

## 1. Configuration, runtime and TLS

- [ ] 1.1 Write failing tests for the config loader additions (`BRANCH_TLS_MODE`, `BRANCH_TLS_CERT_FILE`, `BRANCH_TLS_KEY_FILE`, `LAN_TOKEN_GRACE_SECONDS` range and errors that name the variable only, `BRANCH_DB_*`, `K2_JWKS_URL`, `K2_ISSUER`, `K2_TOKEN_URL`, `CLOUD_SYNC_URL`, `MASTER_FEED_URL`, `BRANCH_IDENTITY_FILE`, `K4_POLL_SECONDS`, `K4_PAGE_RETENTION_HOURS`, `CONFIG_POLL_SECONDS`, `RELAY_INTERVAL_MS`, `RELAY_RETENTION_DAYS`) and implement them in `src/config.ts`
- [ ] 1.2 Write failing tests for `spkiPin` (known certificate against the openssl pipeline, 43 characters) and implement `src/tls/pin.ts` and the `print-pin` script
- [ ] 1.3 Write failing tests for the four TLS modes (pinned client connects, wrong pin refuses, plain mode serves only `/healthz`, `required` exits naming the variable, `off` refused in production) and implement the `main.ts` switch; add the grep test for `requestCert`, `rejectUnauthorized`, `ca:` and the unchanged-file hashes of `server.ts` and `neutral.ts`
- [ ] 1.4 Add `src/runtime.ts` (`setRuntime`, `getRuntime`) and the registrar list in `src/extensions/index.ts`; test that a fake runtime reaches a probe registrar
- [ ] 1.5 `npm run check:image` still passes (plain health with no TLS variables)

## 2. Database folder (failing DB test, changeset, harness registration for each group)

- [ ] 2.1 Write the failing layout test (15 changeset files, 4 in `core`, 11 in `relay`, numbers inside the E3 ranges, ids equal to file names, rollbacks present, no other folder) and the failing range-violation test through the root `npm run check:service-changelogs`; no master, no `ranges.json` and no checker script are written (A-21)
- [ ] 2.2 `scripts/copy-shared-ddl.mjs` and the 4 files `core/0001` to `0004`; the parity test and the drift test
- [ ] 2.3 Relay tables: failing DB tests, then `relay/0200-relay-item.sql`, `0201-relay-confirmation.sql`, `0202-relay-cloud-mark.sql` from the tenant template with rollbacks; harness registration
- [ ] 2.4 Feed tables `relay/0203-k4-page.sql`, `0204-k4-state.sql`; claims `relay/0205-suspended-sale.sql`, `0206-suspended-sale-claim.sql` (partial unique index); LAN `relay/0207-lan-device-key.sql` (check refusing `d`); config `relay/0208-operator-snapshot-cache.sql`, `0209-device-revocation.sql`, `0210-jwks-cache.sql`; each with the three-part test
- [ ] 2.5 Idempotence and rollback tests through the root `npm run db:migrate` (second run applies 0 changesets; rollback of `0210` and re-apply gives the same schema); harness audit shows 15 of 15 isolated and the leaky canary still caught
- [ ] 2.6 Application role test (no `CREATE TABLE`, no UPDATE or DELETE on `sync_item`)

## 3. LAN authentication

- [ ] 3.1 Write the test helpers: a P-256 device key and proof builder, a token builder with `cnf.jkt`, a TLS certificate helper
- [ ] 3.2 Write failing tests for `verifyProof` (the thumbprint of the E1 fixture key computed with `jose` equals the fixture `jkt`, header and payload exactness, `typ` and `aud` of the LAN proof, `iat` window 59 and 61 s, `ath`, `htm`, `htu`, `bh`, signature P1363, exchange proof refused) against the E1 example `device-lan-proof.json`; implement `src/lan/proof.ts` with `jose` `compactVerify` and `calculateJwkThumbprint` (no hand-written JWS or thumbprint code)
- [ ] 3.3 Write failing tests for the 12 uniform failures and the reason codes; implement `src/lan/auth.ts` (seven steps, uniform body, reason logged, capacity 50,000 `jti` entries)
- [ ] 3.4 Write failing tests for the grace boundary (1893542999, 1893543000, 1893543001), zero grace, `nbf` skew 60 s; wire `expGraceSeconds` of cloud-kit
- [ ] 3.5 Write failing tests and implement `PUT /lan/v1/device-keys/self` (body member `devicePublicKey`, the old member `publicKey` refused 400, first registration then use, thumbprint mismatch 422 `DEVICE_KEY_MISMATCH`, `d` refused 422 `DEVICE_KEY_REJECTED`, idempotent, before registration the uniform 401 with internal reason `KEY_UNKNOWN`)
- [ ] 3.6 Write failing tests and implement the revocation check with the 1 s cache and key deletion on refresh
- [ ] 3.7 Log hygiene scan over the 12 cases and a success (no token, proof, `d`, key file content)
- [ ] 3.8 JWKS persistence: implement the key set store port over `jwks_cache`; test restart with the cloud down still verifies
- [ ] 3.9 Write failing tests for the origin allow-list (listed origin preflight and real request headers, unlisted origin, `*` refused, default closed) and implement it in the LAN layer
- [ ] 3.10 Refactor: one base64url and hashing helper module

## 4. Ingest, recall and high-water mark

- [ ] 4.1 Write the conformance factory `tests/conformance/pg-branch-factory.ts` with all hooks and `drainRelay` and the test file calling `runSyncConformance('pg-branch', factory, {role: 'BRANCH'})` (red)
- [ ] 4.1a Write failing tests for the A-12 behaviour at the branch (`BODY_KIND_INVALID` for `REFUND` and a missing `kind`, a return accepted at level 1 with its relay row, quarantine string `BRANCH:BODY_KIND_INVALID` accepted by `parseQuarantineReason`)
- [ ] 4.2 Compose the receiver with `onAccepted` (relay row in the same transaction), `ackLevelReader` and the shared handlers behind `lanAuth`; run blocks `wire`, `matrix`, `ack`, `hwm`, `gaps` until green
- [ ] 4.3 Implement the PostgreSQL recall (tables, lease 900 s, partial unique index) and run the `recall` block; add the 20-round parallel claim test and the lease expiry test
- [ ] 4.4 Implement the cloud mark lookup (1,500 ms timeout, 60 s cache, `relay_cloud_mark`) and its four scenarios
- [ ] 4.5 Run `isolation`, `alert`, `durability`, `skew`, `chaos` (20 seeds, 200 sales to 200 records at the branch and the in-memory cloud) and the L4 layer proof
- [ ] 4.6 Add the cloud-outage test (3,600 simulated seconds, 120 sales, depth and oldest age, drain afterwards)
- [ ] 4.7 Refactor: remove duplicated statement text between the receiver and the relay worker

## 5. Cloud relay and identity

- [ ] 5.1 Write failing tests for the identity file (mode check, non-extractable import, no log) and the token manager (proof schema from the E1 fixture, renewal at 480 s, stale proof correction, revoked state, exchange failure backoff); implement `src/identity/**`
- [ ] 5.2 Write failing tests for the relay request builder (byte equality for a `SALE` and a `RETURN` body, no read of `kind`, order per terminal, limits 100 and 1,048,576 and the cloud headers, 250 pending gives 100, 100, 50, 30 items of 60,000 bytes gives 17 per request) and implement `src/extensions/relay/builder.ts`
- [ ] 5.3 Write failing tests for each outcome row of D8 (partial success, 503 twice, Retry-After, 401 renewal, 426 hold, 413 split, 403 defect, restart with `IN_FLIGHT`) and implement the worker with the E5 backoff constants and an injectable random
- [ ] 5.4 Write failing tests and implement the confirmation relay (`relay_confirmation`, 100 per request, delivery after a cloud outage)
- [ ] 5.5 Expose `queueStats()` (depth, oldest age), `relayState()` (`update_required`, `relay_defect`, `credential_invalid`) on the runtime for P17; unit tests
- [ ] 5.6 Refactor: the retry and backoff helpers in one module

## 6. Feed and config relay

- [ ] 6.1 Write failing tests for the K4 puller with the fixtures and mock master (verbatim body, bad hash twice then good, three bad stop, `hasMore` continues without wait, kill between page and cursor, reset through snapshot pages, 426) and implement `src/extensions/feed/puller.ts`
- [ ] 6.2 Write failing tests for serving (hit, miss with master up using the branch token, miss with the master down in under 2,200 ms, 426 pass-through, head from state, store mismatch, mock terminal client equality) and implement `src/extensions/feed/routes.ts`
- [ ] 6.3 Write failing tests and implement page retention (the 4-page scenario)
- [ ] 6.4 Write failing tests and implement `ConfigPuller` for the operator snapshot (conditional pull, served from cache with the same ETag, cloud down, none yet) and the revocation list (since, paging 200 then 50, lifted entries, key deletion)
- [ ] 6.5 Clock drift warning test (7 s warns, 4 s does not)
- [ ] 6.6 Refactor: one HTTP client wrapper with timeout and size cap used by the cloud, master and token clients

## 7. Review and Update Existing Unit Tests (MANDATORY)

- [ ] 7.1 Run the unit tests of every workspace this change touches and of the E3 skeleton tests (`workspaces`, `scripts`, `stubs`, `paths`, `ownership`); update only the stub tests that this change legitimately outdates (a stub that became real), never a frozen contract test
- [ ] 7.2 Map every scenario of `specs/*/spec.md` of this change to a test (table in the report: scenario, test file, test name); add the missing tests before the code is considered done
- [ ] 7.3 Mutation spot check by hand for the three rules with the highest risk named in `design.md` (change the rule, see a test fail, restore)

## 8. Run Unit Tests and Verify Database State (MANDATORY - AGENT MUST EXECUTE)

- [ ] 8.1 Prepare: `npm run db:up` through `scripts/with-docker-slot.sh` (project `COMPOSE_PROJECT_NAME=027-cc-suit-pos`); capture the baseline of the databases this change touches (user table count, row counts of its tables, role list)
- [ ] 8.2 Run targeted tests (`npm run test:unit --workspace <workspace>` with `--maxWorkers=2`, database tests with `--runInBand`); record passed, failed, skipped (0 skipped expected)
- [ ] 8.3 Run the broader suite `npm run verify` (Docker steps through the slot script); record totals and runtime
- [ ] 8.4 Verify the post-test database state equals the baseline (test data is removed by the tests; no leftover rows); restore if not
- [ ] 8.5 `npm run db:destroy`; confirm `docker ps` and `docker volume ls` list nothing of the project
- [ ] 8.6 Create `openspec/changes/pos-branch-server-sync-relay/reports/YYYY-MM-DD-step-8-unit-test-and-db-verification.md` with the template of `docs/openspec-tasks-mandatory-steps.md`
- [ ] 8.7 Mark this step complete only after the tests pass and the report exists

## 9. Manual Endpoint Testing with curl (MANDATORY - AGENT MUST EXECUTE)

- [ ] 9.1 Start the branch server from the built output on port 3303 with a generated test certificate, `BRANCH_TLS_MODE=auto`, a test identity file (mode 0600) and fake cloud and master processes (check `lsof -i :3303` first); use `curl --pinnedpubkey sha256//<pin as base64>` so the pin check is exercised; use tokens made by the test issuer helper, never a real credential, and keep them out of the report
- [ ] 9.2 `curl` every GET route of this change (200 path, 401 without a token, 403 with a token of another store or tenant, 404 where the design says so) and verify status and body shape
- [ ] 9.3 `curl` every POST, PUT, PATCH route (success, 422 or 400 validation, 409 where the design says so); after each write restore the database state (delete the rows through the test cleanup script or the rollback of the fixture) and verify the row counts equal the baseline
- [ ] 9.4 Check response headers named in the specs (`X-Sync-*`, `Cache-Control`, `Retry-After` where applicable) and that no body or token appears in the service log
- [ ] 9.5 Document every command and response (with tokens replaced by `<token>`) in `reports/YYYY-MM-DD-step-9-curl.md`

## 10. E2E Testing with Playwright (N/A with reason, AGENT MUST DOCUMENT)

- [ ] 10.1 Record N/A in the report: this change has no UI or screen. Playwright runs in wave 6 only

## 11. Update Technical Documentation (MANDATORY)

- [ ] 11.1 Write `services/branch-server/README.md` (TLS modes and pin, LAN routes, authentication chain, device key registration, identity file, relay, K4 page relay, config relay, database and migrations, variables table)
- [ ] 11.2 Write `services/branch-server/docs/lan-api.md` with the route table of design D5 and the client rules for the terminal lanes (the route `PUT /lan/v1/device-keys/self` with body `{devicePublicKey}` is called only through P04 `registerLanKey`, `recoverLanAuth` and `createLanFetch` (A-1, A-2); keep the LAN base URL and the pin)
- [ ] 11.3 In the report list the needs for the orchestrator: `check:image` TLS-awareness if wanted, whether `vendor/k2/` was populated at build time (A-20), the terminal LAN base URL (finding F-4)
- [ ] 11.4 If the build finds a difference with `design.md` (a route, a number, a name), update the OpenSpec artifacts first (AGENTS.md section 7), name the change in the report and continue only after the orchestrator confirms the edit touches no frozen contract
- [ ] 11.5 In the report list every input this change needed that no frozen contract provides (the list in `design.md` "Needed but not in a frozen input") and what was done about each

## 12. Lane gate

- [ ] 12.1 `node scripts/check-lane-ownership.mjs L10 --base <wave base>` exits 0 (only the owned paths of `proposal.md` were written; no `vendor/**`, no lockfile)
- [ ] 12.2 `npm run verify:fast` green; `git status` shows no secret, certificate, key or token file

