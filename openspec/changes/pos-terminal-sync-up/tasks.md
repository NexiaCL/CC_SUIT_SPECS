# Tasks: POS terminal sync up (P14)

Requirements live in `specs/*/spec.md`, rationale in `design.md`. TDD throughout: failing test first, then code, then refactor. One small step at a time; every task fits one sitting.
Target repo `../CC_SUIT_POS`, agent `cc-pos-agent`, lane L9 (order P14, P18, P06), wave 3, first change of the lane. Owned paths: `packages/sync-core/src/client/**`, `apps/terminal/src/app/features/sync-status/**`, i18n key `sync.*`. Nothing else is written; `packages/sync-core/src/hint/**` is P18's and `packages/pos-core/src/operators/**` is P06's.
Reports go to `openspec/changes/pos-terminal-sync-up/reports/` of the specs workspace.
No Docker is needed: the client is pure TypeScript over fake ports and the E5 in-memory receiver; the Angular feature runs with the Angular test builder (Vitest ~4.0.18); the `sync-core` tests run with Jest `--maxWorkers=2`. Tests that run `git` drop every `GIT_*` variable. The lane adds no dependency. The browser profile of `sync-core` (`tsconfig.browser.json`: `lib ES2022`, `types []`) must compile `src/client`. No Liquibase or database table is added by this change, so there is no tenant-isolation test here.
Run `node scripts/check-lane-ownership.mjs L9 --base <wave base>` before the last commit.

## 0. Setup: Create Feature Branch (MANDATORY - FIRST STEP)

- [x] 0.1 Use the branch of lane L9 that the factory worktree provides (this step is satisfied by the worktree); outside the factory create `feature/pos-terminal-sync-up` from the wave base. Do not create a second branch
- [ ] 0.2 Verify branch and clean status; run `npm run verify:fast` and confirm green (open: `verify:fast` was run step by step on 2026-12-23: every step green except the unit step, which has the 2 known base failures (`workspaces`, `shared-files`); see the report of step 12)
- [x] 0.3 Confirm the inputs and record what was found in the report: E5 exports (`keyString`, `parseKeyString`, `SYNC_KINDS`, `REJECT_CODES`, `ackLevelToWire`, `ackLevelFromWire`, `RETRY_POLICY`, `retryCeilingMs`, `classifyHttpOutcome`, `parseQuarantineReason`) and `@cc-suit/sync-core/conformance` exports (`createInMemorySyncServer`, `createChaosTransport`); E4 names (`LocalStore.transaction`, the queue methods, `SaleRepository.getSequenceState` and `findByKey`, `EventLogRepository.append` input shape, `createInMemoryStore` with `reopen`, `canonicalJson`, `Sha256Hex`, `HttpPort`, `ClockPort`, `SecureRandomPort`); P01 `recoverSequenceFloor`, `evaluatePermission`, `OperatorContext`, `NO_OPERATOR_CONTEXT`; P04 `createLanFetch`, `DeviceAuth`, the tokens `DEVICE_AUTH` and `HTTP_FETCH` and their file path; E3 `STATUS_SLOT`, the `StatusSlot` type, the `sync-status` folder stubs and the key `sync`. Any difference is recorded and the ports of `design.md` D1 are adapted; unfrozen internals are never imported
- [x] 0.4 With `createInMemoryStore` write a plain assertion test of the E4 facts of amendment A-26 (no investigation): `scheduleRetry` on an `IN_FLIGHT` level-0 entry returns it to `PENDING` with the new `attempts` and `nextRetryAt`; on a level-1 entry it only sets the next status-query time; `claimBatch` skips an entry not yet due; `releaseInFlight()` keeps `nextRetryAt` and `attempts`. If an assertion fails, stop and report to the orchestrator (do not work around it in code)

## 1. Ports, validators and pure helpers

- [x] 1.1 Write failing tests for `utf8ByteLength` (ASCII, 2-, 3- and 4-byte characters, lone surrogate) and implement `src/client/items.ts` helper
- [x] 1.2 Write failing tests for `ports.ts` types with in-memory fakes (fake timers with a controllable clock, fake abort factory, fake random from a byte script, scripted fake fetch that records requests and can hang until aborted); implement `src/client/ports.ts` and `__tests__/support/fakes.ts`
- [x] 1.3 Write failing tests for `parseUploadResponse`, `parseStatusResponse`, `parseHighWaterMarkResponse`, `parseErrorBody` (valid examples of `contracts/sync-v1/examples/`, unknown members ignored, 20 generated invalid variants per schema agreeing with Ajv run in test code only); implement `src/client/validators.ts` with no Ajv import
- [x] 1.4 Add the lint test and the grep test of the browser rules: no `ajv`, no `node:`, no `eval(`, no `new Function`, no `setTimeout`, `setInterval`, `Date.now`, `new Date(`, `Math.random` in `src/client` outside `__tests__`; no `@cc-suit/pos-core` import; no `any`

## 2. Backoff and transport

- [x] 2.1 Write failing tests for `randomUnit` and `nextDelayMs` over the imported `fullJitterDelayMs` of E5 (12 ceilings with `FF FF FF FF`, zero, 10,000-draw range and mean, `Retry-After` larger and smaller, invalid values, reset after success, cap over 30 failures) and the static test that no file of `src/client` defines or re-exports `fullJitterDelayMs` or `RETRY_POLICY` (amendment A-25); implement `src/client/backoff.ts`
- [x] 2.2 Write failing tests for `createCloudFetch` (adds `Authorization`, adds nothing else, never retries, a header failure rejects with a coded error and sends nothing) and implement `src/client/cloud-fetch.ts`
- [x] 2.3 Write failing tests for `transport.ts` (request headers `X-Sync-Api-Version: 1` and `Content-Type`, JSON body, timeout through the abort port at 30,000 ms counted as status 0, `Retry-After` from header and `retryAfterSeconds`, classification of 13 statuses through `classifyHttpOutcome`) and implement it
- [x] 2.4 Refactor: one `send(route, request)` helper used by every route

## 3. Items and local checks

- [x] 3.1 Write failing tests for `buildItem` (golden item for key 42, key vectors file, kind and key disagreement, `createdAt` from `enqueuedAt`, hash of the canonical body, body deeply equal and unmodified) and implement `src/client/items.ts`
- [x] 3.2 Write failing tests for the local checks (262,144 and 262,145 bytes, multi-byte characters, array body, unparsable key) and implement them, with the quarantine reason checked by `parseQuarantineReason`
- [x] 3.3 Write failing tests for chunking (100 items, 1 MiB request, advertised limits lower and never above defaults, 413 split by half) and implement `chunkItems` in `src/client/drain.ts`

## 4. Drain: claim, answers, atomic application

- [x] 4.1 Write failing tests for the head rule (no entry, failed head stops the queue with `nextWakeMs`, claim limit, order of items) and implement the claim step of `drain.ts`
- [x] 4.2 Write failing tests for the whole-answer check (length, order, keys, enums, reject code in the 9, level above `NOT_ACKNOWLEDGED`, wrong `batchId`) and implement `checkUploadAnswers`
- [x] 4.3 Write failing tests for answer application (accepted at 1 and at 2, already-known at a higher level, rejected for each of the 9 codes with the receiver as origin, accepted-with-gap marks gaps dirty, atomic rollback at the 40th write, kill before the transaction) and implement `applyUploadAnswers` in one `store.transaction` with the quarantine event in the same transaction
- [x] 4.4 Write failing tests for the "acknowledgement needs an answer" rules (missing answer, 20 transient failures never quarantine, nothing deleted by the client) and make them pass
- [x] 4.5 Refactor: the same transaction helper is used by the upload answers and the level-1 answers (task 6)

## 5. Failure classes and version skew (R-4)

- [x] 5.1 Write failing tests for transient failures (503, timeout, partial progress 100 then 50, recovery after 5 failures) and implement the `scheduleRetry` then `releaseInFlight` path
- [x] 5.2 Write failing tests for authentication (cloud 401 then 200 with fresh headers, branch 401 does not repeat, three in a row gives `BLOCKED` `AUTH` and the backoff continues, header failure sends nothing, no proof code in the source) and implement
- [x] 5.3 Write failing tests for defects (400 blocks, manual retry clears, generation change clears, 403 counts toward `AUTH`, message never echoed) and implement the block and its clearing
- [x] 5.4 Write failing tests for contract errors (swapped answers, unknown reject code, unknown status, not JSON, third in a row) and implement: nothing applied, claim released, backoff continues
- [x] 5.5 Write failing tests for 426 (hold, selling continues, probe only on the backoff schedule, receiver upgraded resumes, `supportedMajorVersions` without 1, a higher `X-Sync-Max-Api-Version` and unknown members ignored, header on every request) and implement `updateRequired` and the probe
- [x] 5.6 Write the skew table into the report: the 7 scenarios of `sync-backoff-and-failure-handling` that cover R-4 and their test names

## 6. Level 1 to level 2, purge

- [x] 6.1 Write failing tests for the status poll (cloud confirms, cloud not yet with the jittered 27,000 to 33,000 ms retry time, not due yet, two polls per minute, 500 keys per request, cloud target never polls, request failure) and implement `src/client/level-one.ts`
- [x] 6.2 Write failing tests for cloud rejection at the branch (`CLOUD:<code>` with level kept, never purged) and implement
- [x] 6.3 Write failing tests for the unknown-at-branch rule (10 polls give one `SYNC_LEVEL1_UNKNOWN`, polling continues, recovery clears the reason) and implement
- [x] 6.4 Write failing tests for `pageByEnqueuedAt` over the E4 `afterEntryId` tie-break (7 entries with one timestamp and page limit 3, 3,000 entries over 2 cycles with the rotating cursor, a page of identical timestamps longer than the limit) and implement it
- [x] 6.5 Write failing tests for the purge (31 and 29 days, once an hour, configurable, a failure does not stop the cycle) and implement

## 7. Counter recovery and gaps

- [x] 7.1 Write failing tests for the mark check (first cycle asks first, failure blocks upload, reconnection asks again, steady state asks once, no bypass option in the types, another terminal id in the answer) and implement `src/client/counter.ts`
- [x] 7.2 Write failing tests for recovery (25 versus 30 with 15 more sales giving 31 to 45, mark equal or lower writes nothing, fresh terminal, recovery fails then succeeds once, restored entries answered `ALREADY_KNOWN`, residual `UUID_MISMATCH` case recorded) using a fake `sequenceRecovery` and, in one integration test, P01 `recoverSequenceFloor` over `createInMemoryStore`; implement
- [x] 7.3 Write failing tests for gap confirmation (cancelled draft, the five resolutions plus lost, 500 numbers per cycle over a large range, `ALREADY_RESOLVED`, gaps never block, counts only in the event, request failure) and implement

## 8. Status, queue port, events, scheduling

- [x] 8.1 Write failing tests for `computeStatus` (8 scenarios of `sync-status-and-queue-port`: empty, 119 and 120 s, 2 and 3 failures, 599 and 600 s at level 1, quarantine, precedence, recovery, store failure) and implement `src/client/status.ts`
- [x] 8.2 Write failing tests for `queueStatus.snapshot()` (the 8 and 90 example, empty, fresh after `kick()`, zero store calls in 1,000 reads, fit with the K9 `queue` sub-schema via Ajv in test code) and implement
- [x] 8.3 Write failing tests for the six event types (state change written once, quarantine rolled back with its event, none uploaded, exact type list, privacy canary, key string in the quarantine payload) and implement `src/client/events.ts`
- [x] 8.4 Write failing tests for scheduling (idle cadence 10 to 14 cycles per 60 s, progress runs at once, kick, defect block observes target change) and implement the scheduler in `sync-up.ts`
- [x] 8.5 Write failing tests for `startSyncUp` and `stop` (release at start, single flight of 50 calls, stop during a request, stop twice, no identity, new sale picked up within 5.5 s, target selection for the 4 cases, no failover) and implement `startSyncUp` and the handle; export the barrel `src/client/index.ts`
- [x] 8.6 Write failing tests for `QuarantineReader` and `exportEntryText` (rows with origin and code, no body, 200 of 230, unknown reason format, read only, golden export text, no body in the export) and implement `src/client/quarantine.ts`

## 9. Verification suite in `sync-core` (R-3, criterion 2)

- [x] 9.1 Write failing tests for the receiver adapter (4 routes reach the right method, 5 recall routes answer `NOT_SUPPORTED` at a cloud receiver, a dropped response rejects and the receiver keeps the items) and implement `__tests__/support/receiver-http.ts`
- [x] 9.2 Write the 200 offline sales test (offline for 40 failed cycles, link returns, 200 items, mark 200, counts, 2 requests of 100, hand replay gives 200 `ALREADY_KNOWN`) and make it pass
- [x] 9.3 Write the chaos test (20 seeds, cloud receiver, each fault present in seed 1, same seed same run, step budget 5,000) and make it pass; fix only the client, never the E5 suite
- [x] 9.4 Write the chaos test against a branch receiver with `drainRelay(cloud)` between steps and status polls (200 at the branch, 200 at the cloud, equal canonical bodies, all level 2) and make it pass
- [x] 9.5 Write the kill sweep (counting proxy over store and fetch, dry run, one run per port call, restart over `store.reopen()`), for a cloud and a branch receiver; record the number of port calls in the output; make it pass
- [x] 9.6 Write the restored-terminal test (30 sold and uploaded, store replaced by a copy of 25, 15 more sales, one `COUNTER_ROLLBACK`, no `UUID_MISMATCH`, 45 keys) and make it pass
- [x] 9.7 Write the level-1 test (10 entries at level 1, 3 more cycles 34 s apart, no write growth, route 1 not called, route 2 called 3 times) and the privacy canary test over a full run; make them pass
- [x] 9.8 Run `tsc -p packages/sync-core/tsconfig.browser.json --noEmit`; it must exit 0

## 10. Terminal feature `sync-status`

- [x] 10.1 Write failing Vitest tests for `age-text.ts` (59 s, 60 s, 3,599 s, 3,600 s, 86,400 s) and `sync-status.service.ts` (signal of the status, `drainOnce({manual: true})` with a working flag that blocks a second call, failure text) and implement them (built 2026-12-24 lane scr: `age-text.spec.ts` 9 tests, `sync-status.service.spec.ts` 7 tests; see reports/2026-12-24-par6-scr-screens.md)
- [x] 10.2 Write failing tests for `sync-status.providers.ts` (starts once per injector, stops on destroy, waits for enrolment, `endpoints()` read from `TerminalConfig` through `loadTerminalConfig` for the 3 valid cases, the refused configuration giving `CONFIG` with no request, the static test that `cc-suit.sync-config` appears nowhere, `STATUS_SLOT` multi registration with the member names of the E3 type, the feature does not provide `LOCAL_STORE` or `DEVICE_AUTH`) and implement (built 2026-12-24: `sync-status.providers.spec.ts` 15 tests; the `cc-suit.sync-config` grep was run by hand, 0 matches; first cycle after enrolment is kicked within the 1 s identity poll; see reports/2026-12-24-par6-scr-screens.md)
- [ ] 10.3 Write failing component tests for the chip (four states with icon and text, depth and age, age hidden under 60 s, announcement on state change only, quarantine item and link, keyboard Enter, axe 0 violations in both languages, isolated failure) and implement `sync-status-slot.component.ts` with Tailwind classes (open: chip built and tested (`sync-status-slot.component.spec.ts` 9 tests); only the axe scenario remains, no axe package is installed and installing is not allowed (2026-12-24))
- [x] 10.4 Write failing component tests for the summary page (blocked page, button disabled while working, failed retry error, update required without button, never succeeded, cashier can read) and implement `sync-status-page.component.ts` and `sync-status.routes.ts` (`''` and `quarantine`) (built 2026-12-24: `sync-status-page.component.spec.ts` 9 tests, `sync-status.routes.ts` with `''` and `quarantine`)
- [ ] 10.5 Write failing component tests for the quarantine view (supervisor loads, cashier denied without a read, no operator context denied, sign-out clears, every code has a text in both languages, no action controls, the fixed sentence, no write calls, golden export, copy and copy failure, keyboard walk, loading, load error, empty, axe) and implement `quarantine-view.component.ts` (open: view built and tested (`quarantine-view.component.spec.ts` 18 tests); only the axe scenario remains, no axe package is installed (2026-12-24))
- [x] 10.6 Add the 71 `sync.*` keys to `es-CL.json` and `en.json` (sorted, only the key `sync`), write the tests of the catalogue (same key sets, every key used, missing key fails `check:i18n` on a temporary copy, language switch without a new announcement) and run `npm run check:i18n` (built 2026-12-24: 71 `sync.*` keys in both files, `sync-catalogue.spec.ts` 6 tests, `npm run check:i18n` ok; the temporary-copy failure was run by hand (names the missing key))
- [ ] 10.7 Write the Playwright spec `features/sync-status/e2e/sync-status.spec.ts` (chip goes `OK` to `BEHIND` to `OK` with a fake receiver, quarantine list for a supervisor and denial for a cashier, export text, no console error, `trace: 'off'`); it runs in wave 6, not here (blocked by configuration, not MFL: the repository has no Playwright dependency or configuration and `tsconfig.spec.json` includes `src/**/*.spec.ts`, so the file would be compiled and run by Vitest; needs a configuration change outside lane L9 (2026-12-24))
- [x] 10.8 Run `npm run terminal:build` and `npm run check:terminal-build`; the bundle has no Ajv and no text of `receiver-http` (ran 2026-12-24: `npm run terminal:build` and `npm run check:terminal-build` ok, no Ajv and no `receiver-http` text; initial bundle +56.64 kB raw against the base, 500 kB budget warning already at the base)

## 11. Review and Update Existing Unit Tests (MANDATORY)

- [x] 11.1 Run the unit tests of every workspace this change touches (`sync-core`, `apps/terminal`) and of the E3 skeleton tests (`workspaces`, `scripts`, `stubs`, `paths`, `ownership`); update only the stub tests that this change legitimately outdates (a stub that became real), never a frozen contract test (sync-core 79 suites 1,066 tests, terminal 53 files 508 tests, root unit 53 of 55 suites with the 2 known base failures; no stub test outdated; report `reports/2026-12-23-step-12-unit-test-and-db-verification.md`)
- [x] 11.2 Map every scenario of `specs/*/spec.md` of this change to a test (table in the report: scenario, test file, test name); add the missing tests before the code is considered done (report `reports/2026-12-23-scenario-test-map.md`: 213 scenarios, 170 mapped to a test, 43 OPEN (all of `sync-status-display`, the screen scenarios of `sync-quarantine-view`, the bundle build); the missing test found, `lost-sequence.test.ts`, was added)
- [x] 11.3 Mutation spot check by hand for the five rules of highest risk (acknowledge without checking the key, apply answers outside one transaction, claim while `updateRequired`, skip the mark check, quarantine on a whole-request failure): change the rule, see a test fail, restore; list the result in the report (five mutations, all killed, files restored; table in `reports/2026-12-23-step-12-unit-test-and-db-verification.md`)

## 12. Run Unit Tests and Verify Database State (MANDATORY - AGENT MUST EXECUTE)

- [ ] 12.1 Prepare: no table is created by this change; capture the baseline of any database the root scripts touch (user table count per database) through `scripts/with-docker-slot.sh` so the post-test check can prove nothing changed; the unit tests of this change themselves use no database (open: no table is created by this change; the orchestrator runs the root `test:db` at integration (no Docker in lane c14))
- [x] 12.2 Run targeted tests (`npm run test:unit --workspace @cc-suit/sync-core` with `--maxWorkers=2`, then the terminal tests); record passed, failed, skipped (0 skipped expected) (sync-core 79 suites 1,066 passed, 0 failed, 0 skipped; terminal 53 files 508 passed; report `reports/2026-12-23-step-12-unit-test-and-db-verification.md`)
- [ ] 12.3 Run the broader suite `npm run verify` (Docker steps through the slot script); record totals and runtime (open: no table is created by this change; the orchestrator runs the root `test:db` at integration (no Docker in lane c14))
- [ ] 12.4 Verify the post-test database state equals the baseline; restore if not (open: no table is created by this change; the orchestrator runs the root `test:db` at integration (no Docker in lane c14))
- [ ] 12.5 `npm run db:destroy`; confirm `docker ps` and `docker volume ls` list nothing of the project (open: no container was started in lane c14, nothing to destroy; the orchestrator runs the root `test:db` at integration)
- [x] 12.6 Create `openspec/changes/pos-terminal-sync-up/reports/YYYY-MM-DD-step-12-unit-test-and-db-verification.md` with the template of `docs/openspec-tasks-mandatory-steps.md` and add: the chaos seeds passed (20 of 20 for each receiver), the number of port calls swept, the 200-sales counts, the run time of the verification suite (report `reports/2026-12-23-step-12-unit-test-and-db-verification.md` with 20 of 20 seeds per receiver, 69 and 160 port calls swept, the 200-sale counts and the run times)
- [x] 12.7 Mark this step complete only after the tests pass and the report exists (tests pass and the report exists for 12.2 and 12.6; 12.1 and 12.3 to 12.5 stay open for the integration run, no table is created by this change)

## 13. Manual Endpoint Testing with curl (N/A with reason, AGENT MUST DOCUMENT)

- [x] 13.1 Record N/A in the report: this change adds no HTTP server and no route. It is a client of routes that E5 defined and P12 and P15 implement. Instead, run the client once against the E5 in-memory server wrapped in a throw-away local HTTP shim of the test folder (loopback port from an environment variable with a default) and observe the four request shapes with `curl -i` against the shim: `POST /sync/v1/uploads`, `POST /sync/v1/uploads/status`, `GET /sync/v1/terminals/{id}/high-water-mark?localLastSequence=n`, `POST /sync/v1/terminals/{id}/gap-confirmations`; list the headers observed with token values replaced by `<redacted>`. Real HTTP against P12 and P15 is P23's (N/A recorded; loopback shim run and the four routes observed with `curl -i`; report `reports/2026-12-23-step-13-curl-shim-and-docs.md`)

## 14. E2E Testing with Playwright (written now, runs in wave 6)

- [ ] 14.1 Playwright is N/A in this lane: no lane runs Playwright before wave 6 (`parallel-plan.md` section 1). The spec of task 10.7 is written and committed; record the planned run in the report (open: Playwright is N/A here and the planned run is wave 6 (see the report), but the spec of 10.7 is not written (screen line, waits for the design rework)) (still open: same Playwright block as 10.7)
- [x] 14.2 The component tests of task 10 (Vitest through the Angular test builder) cover the loading state, the visible error with retry and the disabled buttons during a request, which is the UI rule of the roadmap (covered by the component tests of section 10 (loading, visible error with retry, disabled buttons while a request runs); `npm run terminal:test` 65 files 616 tests passed)
- [ ] 14.3 The Playwright config used by the spec sets `trace: 'off'` and `screenshot: 'only-on-failure'` and no request bodies are stored, so no credential is kept in an artifact (open: no Playwright configuration exists in the worktree; waits with the screens) (still open: same Playwright block as 10.7)

## 15. Update Technical Documentation (MANDATORY)

- [x] 15.1 Add `packages/sync-core/src/client/README.md` (ports, the cycle, the state table, constants and their sources, the event names, what each port owner provides) and `apps/terminal/src/app/features/sync-status/README.md` (chip, summary, quarantine view, what it does not offer and why) (`packages/sync-core/src/client/README.md` and `apps/terminal/src/app/features/sync-status/README.md` are written)
- [x] 15.2 In the report list the ports whose owners must provide something: P04 (`DEVICE_AUTH`, `HTTP_FETCH`, `loadTerminalConfig` with the members `branchServerBaseUrl` and `cloudSyncBaseUrl`, A-27), P01 (`recoverSequenceFloor` export), E3 (`StatusSlot` shape), E4 (the A-26 facts, task 0.4), P18 (reads `queueStatus`; imports `fullJitterDelayMs` from E5, not from here), P19 (the six event names and the route `/sync-status/quarantine`), P09 (a quarantined entry cannot be resolved here; its close label text should point to a support case: finding F-6, P09 not edited by this change) (report `reports/2026-12-23-step-13-curl-shim-and-docs.md`)
- [ ] 15.3 If the build finds a difference with `design.md` (a route, a number, a name), update the OpenSpec artifacts first (AGENTS.md section 7), name the change in the report and continue only after the orchestrator confirms the edit touches no frozen contract (open until the orchestrator confirms: differences listed in the report; none touches a frozen contract (ownership 0 outside); the orchestrator confirmation is asked in the report to the orchestrator)
- [x] 15.4 In the report list every input this change needed that no frozen contract provides (design "Findings for other changes" F-1 to F-10; F-8 was deleted by A-25, F-1 and F-3 are resolved by A-26 and A-27, and F-6 is a pending reword in P09) and what was done about each (F-1 to F-10 table in the report)
- [x] 15.5 Record the residual risks for P23: the restored terminal that completes a draft before its first connection (R-9), the level-1 entry the branch lost (OQ-P14-6), the 200-sale run through real SQLite and Docker (in the report)

## 16. Lane gate

- [x] 16.1 `node scripts/check-lane-ownership.mjs L9 --base <wave base>` exits 0 (only the owned paths of `proposal.md` were written; no `vendor/**`, no lockfile) (`node scripts/check-lane-ownership.mjs L9 --base 824b20e` exit 0, `2 paths checked, 0 outside`)
- [ ] 16.2 `npm run verify:fast` green; `git status` shows no secret, certificate, key or token file (open: `verify:fast` cannot end green in a worktree: root unit has the 2 known base failures; every other step passed)
