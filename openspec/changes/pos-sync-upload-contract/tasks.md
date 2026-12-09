# Tasks: POS sync upload contract (E5)

Requirements live in `specs/*/spec.md`, rationale in `design.md`. TDD throughout: failing test, then code, then refactor. One small step at a time.
Target repo `../CC_SUIT_POS`, agent `cc-pos-agent`, lane 0A, wave 0, after E3 `pos-terminal-scaffold` is merged into the lane branch. Lane order is E3, E4, E5, so E4 is merged before this change starts; tasks marked **(needs E4)** use `@cc-suit/store-ports` and need no wait.
Reports go to `openspec/changes/pos-sync-upload-contract/reports/` of the specs workspace.
Scenario ids: every scenario whose title starts with `[block]` becomes a conformance test with the id `<block>.<kebab-case title>` and is listed in `CONFORMANCE_TEST_IDS`. Scenarios without a bracket are contract tests (plain Jest files next to the code).
Fixtures of `specs/sync-wire-contract` live in `packages/sync-core/conformance/fixtures.ts`.
No Docker is needed except the final `verify`, which goes through `scripts/with-docker-slot.sh`. Jest runs with `--maxWorkers=2`. Tests that run `git` drop every `GIT_*` variable.
Run `node scripts/check-lane-ownership.mjs 0A --base <wave base>` before the last commit. Files written only in the paths of `proposal.md` "Owned paths".

## 0. Setup: Create Feature Branch (MANDATORY - FIRST STEP)

- [x] 0.1 Use the branch of lane 0A that the factory worktree provides (E3 is already merged there); outside the factory create `feature/pos-sync-upload-contract` from the E3 branch. Do not create a second branch.
- [x] 0.2 Verify branch and clean status; run `npm run verify:fast` and confirm it is green before any change
- [x] 0.3 Confirm the E3 skeleton: `packages/sync-core/{package.json,tsconfig.json,jest.config.cjs,src/index.ts}` exist, `ajv` and `ajv-formats` resolve, `contracts/` exists, `tsconfig.paths.json` has `@cc-suit/sync-core` Build note: `contracts/` did not exist after E3; it is created by section 2 (`contracts/sync-v1`). `tsconfig.paths.json` already had `@cc-suit/sync-core` and `@cc-suit/sync-core/conformance`.

## 1. Runtime constants of the contract (`packages/sync-core/src/contract`)

- [x] 1.1 Write failing tests for `keyString` and `parseKeyString`: the 81-character vector, the 106-character longest vector, the 6 malformed inputs, the kind list of 4
- [x] 1.2 Implement `src/contract/{kinds,key}.ts`; make 1.1 pass
- [x] 1.3 Write failing tests for `REJECT_CODES` (9, with `BODY_KIND_INVALID`), `SALE_BODY_KINDS` (2), `ERROR_CODES` (10), `ALERT_CODES` (7), `ALERT_SEVERITY` table; implement `src/contract/{codes,alerts}.ts` Build note: `ERROR_CODES` and `ERROR_HTTP_STATUS` live in `codes.ts` as this task says (the capability text names `errors.ts`; `errors.ts` holds `ContractError` with the codes `INVALID_KEY` and `INVALID_ARGUMENT`).
- [x] 1.4 Write failing tests for `ackLevelToWire` and `ackLevelFromWire` (3 vectors both ways, 2 invalid) and `nextAckLevel` (4 cases); implement `src/contract/ack.ts`
- [x] 1.5 Write failing tests for `quarantineReason` and `parseQuarantineReason` (the 20 strings, 4 refused); implement `src/contract/quarantine.ts`
- [x] 1.6 Write failing tests for `RETRY_POLICY`, `retryCeilingMs` (12 ceilings, 2 invalid), `fullJitterDelayMs` (fixed random source, 4 vectors, A-25) and `classifyHttpOutcome` (13 inputs); implement `src/contract/{retry,http-outcome}.ts` Build note: `classifyHttpOutcome` also maps 408 to `TRANSIENT`, any other 5xx to `TRANSIENT` and any other non-200 to `DEFECT` (the 13 listed inputs are tested). `fullJitterDelayMs` refuses a random source outside [0, 1) with `INVALID_ARGUMENT`.
- [x] 1.7 Write the limits file `src/contract/limits.ts` (100, 1,048,576, 262,144, 500, 100, 20, 900, 30 seconds status poll) and a test that `routes.json` and the schemas read the same numbers (the test fails until 2.x exists; keep it pending until task 2.7) Build note: the limits object is `SYNC_LIMITS` (11 numbers: the 8 listed plus `suspendedSummaryMaxBytes` 4096, `suspendedListMax` 200, `messageMaxChars` 200). The pending test is `limits-contract.test.ts`, written and green in 2.7 (no skipped test is left).
- [x] 1.8 Write the TypeScript types of D4 to D8 and D12 (`UploadItem`, `UploadRequest`, `Answer`, `UploadResponse`, `StatusAnswer`, `HighWaterMarkResponse`, `GapConfirmation`, `ClaimOutcome`, `SyncAlert`, `CallerContext`, `SyncReply<T>`); compile-only test with object literals Build note: `StatusResponse`, `GapConfirmationRequest`, `GapConfirmationResponse`, `SuspendedSale*`, `ClaimRequest`, `ErrorBody` are typed too. `JsonValue`, `Uuid` and `IsoTimestamp` are redefined in `types.ts` because `src/contract` imports nothing.
- [x] 1.9 Add `tsconfig.browser.json` (`lib: ["ES2022"]`, `types: []`), the restricted-import lint fixture for `node:*` and `ajv`, and the barrel `src/contract/index.ts`; add `export * from './contract'` to `packages/sync-core/src/index.ts` (pre-create `src/client/index.ts` and `src/hint/index.ts` as empty barrels exported from the root barrel so lane L9 never edits the root barrel; see OQ-E5-13 and finding 8) Build note: lint block `browserSafeBlock('sync-core', ..., 'src/contract')` added to `eslint.boundaries.config.mjs` (bans `node:*`, Node built-ins, `ajv`, `ajv-formats`, `@cc-suit/*` and `../*` in `src/contract`; test files and `*test-support.ts` are exempt). `ownership.json` got `packages/sync-core/src/{client,hint}/index.ts` and `packages/sync-core/tsconfig.browser.json` for lane 0A (commit dadce1b).
- [x] 1.10 **(needs E4)** Type-level test: `AckLevel` equals `UploadEntry['ackLevel']`; an `UploadEntry` built with `keyString` output compiles; `enqueue` of `createInMemoryStore` accepts it
- [x] 1.11 Refactor: remove duplicated regex literals (UUID, hash, timestamp) into one file

## 2. Schemas, examples, manifest and checker (`contracts/sync-v1`)

- [x] 2.1 Write the failing test of `scripts/check-sync-contract.mjs` with a fixture of one valid and one invalid schema and example; implement the script skeleton (Ajv `strict: true`, draft-07, formats)
- [x] 2.2 Write `routes.json` (9 operations) and the failing route test; make it pass
- [x] 2.3 Write the schemas in this order, each with its valid examples first as failing tests: `error`, `upload-request`, `upload-response`, `status-request`, `status-response`, `high-water-mark-response`, `gap-confirmation-request`, `gap-confirmation-response`, `suspended-sale-publish`, `suspended-sale-list`, `claim-request`, `claim-response`, `alert`, `duplicate-layers` (14); every object closed Build note (defaults taken): `gap-confirmation-response` lists its per-number results in `answers`; the answer of `publishSuspendedSale` is a `suspended-sale-list` holding the stored entry; `release` and `complete` send `claim-request` and answer `claim-response` (outcome `RELEASED` or `COMPLETED`); `duplicate-layers` is `{layers: [8 entries]}` and its example is illustrative (the registry file is task 12.x). `examples/expectations.json` (extra file, in the manifest) names the keyword of each invalid example. `$id` is `urn:cc-suit:pos:sync-v1:<name>`. The checker also enforces that every object with `properties` is closed.
- [x] 2.4 Write the 13 invalid examples named in `specs/sync-wire-contract` and the test that each fails with its keyword
- [x] 2.5 Write `vectors/keys.json` (key strings, hashes of three canonical bodies computed independently in the test, ack level mapping) and the test that `src/contract` reproduces every vector
- [x] 2.6 Write the failing test of the propagation budget (A-13): `src/contract` reproduces every row of `contracts/sync-v1/propagation-budget.vectors.json` (5 `propagationBudget` rows, 3 `maxTerminalPollSeconds` rows, the invalid inputs with `RangeError` naming the term); write the vector file from design D16, then implement `src/contract/propagation-budget.ts` (`propagationBudget`, `maxTerminalPollSeconds`, `PROPAGATION_TARGET_SECONDS`, no import) and export it from the barrel; make the test pass Build note: `propagationBudget` and `maxTerminalPollSeconds` also validate `targetSeconds` (RangeError naming it); the vector file holds 20 invalid rows for the first function and 16 for the second.
- [x] 2.7 Make the limits test of 1.7 pass (schemas `maxItems` 100, 500, 100, 20 equal the constants); write the test that `ERROR_CODES` equals the enum of `error.schema.json`
- [x] 2.8 Write `MANIFEST.json` generation (`node scripts/check-sync-contract.mjs --write-manifest`) and the manifest drift test (one byte changed gives exit 1 naming the file)
- [x] 2.9 Add `check:sync-contract` to `verify` through the existing root script `check:ports` chain if E3 defined it that way; otherwise report to the orchestrator that a root script name is needed (the root script list of E3 is fixed at 27 names and root files are orchestrator-owned after E3). Default: run the checker from the `sync-core` workspace test so `npm run test:unit` covers it Build note: `check:sync-contract` is not a root script (27 names are fixed). The checker runs inside `npm run test:unit` (`check-sync-contract.test.ts` runs the command line on the real folder). The shared loader is `scripts/sync-contract-lib.cjs` (+ `.d.cts`), used by `scripts/check-sync-contract.mjs` and by the tests (task 2.10).
- [x] 2.10 Refactor: shared example loader between the checker and the tests

## 3. In-memory server skeleton and harness (`packages/sync-core/conformance`)

- [x] 3.1 Write `fixtures.ts` (tenants, stores, terminals, UUID helper `u(n)`, default body, callers, batch builder with correct `bodySha256` via the `canonicalJson` of `src/contract`; the validator `saleKindValidator` built on `SALE_BODY_KINDS` (A-12); the hash uses WebCrypto typed through a minimal local interface, no `any`) Build note: `src/contract` is browser-safe and imports nothing, so it has no `canonicalJson`; `fixtures.ts` uses `canonicalJson` and `defaultSha256Hex` (WebCrypto, typed through a minimal local interface) of `@cc-suit/store-ports`, the function design D4 names. Extra fixtures: `T3`, `bodyHash`, `bodyWithCanonicalBytes`.
- [x] 3.2 Write the failing tests `Server implements every operation`, `Server is deterministic`, `Server reads no clock and no randomness`; implement the server skeleton: per-tenant state, `SyncReply`, request validation with the schemas, version header handling (`skew` scenarios), error bodies without echo Build note (defaults taken): every receiver method is `(caller, request: SyncRequest)` with `SyncRequest {headers, params?, query?, body?, bodyBytes?}`; the nine handlers are placeholders (`conformance/in-memory-server/operations.ts`) that throw naming the task that replaces them; order of the prechecks is version (400 or 426), role (404 `NOT_SUPPORTED`), byte size (413), schema (400). The option `validateResponses` and the error `CONTRACT_VIOLATION` are NOT in the skeleton: task 4.5 owns them (`handlerOverrides` is the test seam for mutants). Server state is a `ServerStore` (undo log, one writer at a time) that can be passed in to share data.
- [x] 3.3 Implement `runSyncConformance` with the blocks registered and an empty id list; write the harness tests (every id once, deleted id caught, shuffled seeds 1 and 2, missing hook message). Blocks of later groups are registered but listed in a temporary skip list that task 12.1 must empty (the test in 12.1 fails while the list is not empty) Build note: the factory is `(setup: ServerSetup) => server` (`ServerSetup` = role, `bodyValidator`, `alertSink`, `limits`); a scenario gets the default server and a `build(setup)` for more (a validator, a cloud peer); `PENDING_BLOCKS` lists all 11 blocks until task 12.1; `conformance/**/*.test.ts` runs in the unit project through `packages/sync-core/jest.config.cjs`.
- [x] 3.4 Implement `failNextCommit`, `restart`, `storedCount`, `storedWriteCount`, `setNow`, `alerts`, `flushAlerts` hooks with failing tests first (commit failure leaves nothing; restart keeps data) Build note: all hooks are asynchronous (a PostgreSQL adapter needs it); `storedCount(kind, tenantId?)` and `alerts(tenantId?)` sum or list all tenants when the tenant is omitted; `claimLedger` and `drainRelay` are optional and arrive with 9.3 and 6.3.

## 4. Upload, answers, limits (block `wire`)

- [x] 4.1 Write the failing `wire` scenarios: one answer per item in order; rejections do not fail the request; one hundred items; one hundred and one; request over the byte limit; item body at the limit; same key twice in one batch; new batch id with same keys Build note: red run first (14 failures, `uploadBatch is implemented by task 4.2`). The 100-items mark check and the status checks of unavailable and unsupported-major were added in 7.1 and 6.2 (they need those operations).
- [x] 4.2 Implement `uploadBatch` for rows 1 and 2 only (new key stored, replay known) and the size checks; make 4.1 pass
- [x] 4.3 Write the failing `wire` scenarios for scope: wrong store, terminal for another terminal, branch for its terminals, body validator hook, the 7 `SALE` body kind scenarios of A-12 (sale and return accepted, other value, missing, lower-case and non-string rejected with `BODY_KIND_INVALID`, `TILL_EVENT` not checked, return gap, return replay and changed kind), errors do not echo input, unavailable leaves nothing behind; implement the scope checks, the validator hook and `saleKindValidator` Build note: the scenarios `A return uses the same gap rules` and `Return replay and changed kind` need row 5 and row 2 with another body; they were written in 8.1 (ids stay in the `wire` block). `saleKindValidator` already existed from 3.1. Sequences of the scope and limit scenarios are chosen so no gap appears (for example 1, 3 too large, 2).
- [x] 4.4 Write the failing `skew` scenarios (unsupported major, header and body disagree, max version header, claim routes at the cloud); implement Build note: these scenarios were green on the first run because the skeleton of 3.2 already handles versions; a mutation (version check and max header removed) made 3 of them fail, then it was restored.
- [x] 4.5 Add the response validation against the schemas (`validateResponses`) and the scenarios `Every answer of the suite validates` and `CONTRACT_VIOLATION` Build note: `validateResponses` defaults to true; a 200 or a 409 of `claimSuspendedSale` is checked against the route schema, any other status against `error`. `ContractViolationError` carries `CONTRACT_VIOLATION`.

## 5. Acceptance matrix rows 2 to 4 and the alerts (blocks `matrix`, `alert`)

- [x] 5.1 Write the failing row 1 and kind scenarios (new key accepted, every kind has the same rows); implement the key and UUID indexes per tenant
- [x] 5.2 Write the failing row 2 scenarios (replay, batch of fifty, same key another body, key order, concurrent uploads of the same keys); implement the body comparison and `KEY_REUSED_DIFFERENT_PAYLOAD` Build note: the same key with another body also answers a stored-body check by replaying the original (still `ALREADY_KNOWN`).
- [x] 5.3 Write the failing row 3 scenarios (mismatch, restored terminal, both rows apply); implement `UUID_MISMATCH` with `alsoUuidReused`
- [x] 5.4 Write the failing row 4 scenarios (another sequence, another terminal, across kinds, no trace after a rejected key); implement `UUID_REUSED_DIFFERENT_KEY`
- [x] 5.5 Write the failing evaluation order scenarios (size before hash, hash before row 3, row 2 before the validator, validator stores nothing, body kind failure stores nothing); reorder the checks to match
- [x] 5.6 Write the failing alert scenarios (one alert for 50 replays, no secrets, severity table, sink failure with `flushAlerts`); implement the `AlertSink` port, the dedupe key and the redelivery
- [x] 5.7 Write the failing store-binding scenario; implement the first-accepted binding and `TERMINAL_STORE_MISMATCH` Build note: `BR2` was added to the fixtures. The binding is created by the first accepted item of any kind.
- [x] 5.8 Write the failing isolation scenarios (4); implement the tenant partition and check that nothing reads a tenant from a body Build note: the scenario `Marks and status are per tenant` was added in 7.1 (needs mark and status); a contract test checks that no request schema has a tenant member and no handler reads a tenant from a request.

## 6. Ack levels and status (block `ack`)

- [x] 6.1 Write the failing `ack` scenarios for levels by role, level on replay after relay, not acknowledged before commit, restart; implement the level in answers
- [x] 6.2 Write the failing status query scenarios (unknown and known, other UUID unknown with no alert, 500 and 501 keys, other terminal's keys); implement `queryUploadStatus`
- [x] 6.3 Write the failing relay scenarios (`Relay is byte-faithful`, `Relay uses the same contract`, `Relay drains in order`, `Relay retries after a cloud outage`, `Cloud refusal reaches the terminal through the branch`); implement `drainRelay` Build note (default taken): `build()` of the case context accepts `role` so a branch scenario can build a `CLOUD` peer; `drainRelay(cloud: SyncReceiver)` is an optional hook, present at role BRANCH only, with `relayNodeId` option. A rejected-by-cloud item keeps its level and is not sent again; a status answer for it carries the level the branch holds. `Relay drains in order` and `Relay retries after a cloud outage` are contract tests in `in-memory-server.test.ts`.
- [x] 6.4 **(needs E4)** Write the failing quarantine scenarios (stored unchanged by the queue port, quarantine after a branch acknowledgement keeps the level, answer to action mapping); implement `actionFor` in `conformance/client-helpers.ts`

## 7. High-water mark and counter recovery (block `hwm`)

- [x] 7.1 Write the failing `hwm` scenarios (unknown terminal, follows accepted sales, other kinds do not move it, never falls, scope, invalid local counter); implement `getHighWaterMark`
- [x] 7.2 Write the failing rollback scenarios (alert once per mark, no alert when not behind); implement `COUNTER_ROLLBACK`
- [x] 7.3 **(needs E4)** Write the failing scenarios `Counter is raised above the mark` (including the fault on the second write) and `Higher of two marks`; implement `recoverCounter` and `effectiveMark` in `client-helpers.ts` Build note: signature differs from the spec text: `recoverCounter(store, {terminalId, mark, localLast, at, eventId})` (the raise needs the terminal id and the event needs an id); it writes nothing when `localLast >= mark`.

## 8. Gaps (block `gaps`) and matrix rows 5 and 6

- [x] 8.1 Write the failing gap scenarios in order: gap on a jump, late arrival fills, gap on the first sale, large jump stays small (range storage), twenty ranges at most; implement the range set per (tenant, terminal) Build note (default taken): the gap member of an answer lists the first 20 OPEN ranges of the terminal and the total number of OPEN numbers (D8). A number confirmed `LOST` or `CLOSED` that arrives later is a `GAP_CONTRADICTION`.
- [x] 8.2 Write the failing confirmation scenarios (cancelled and quarantined and not completed, pending arrives later, closed contradicted, lost, not a gap, other kinds have no gaps); implement `confirmGaps` and the alerts `GAP_CONTRADICTION` and `LOST_SEQUENCE`
- [x] 8.3 **(needs E4)** Write the failing scenario `Gap resolution from the terminal's rows`; implement `resolutionFor` Build note: `resolutionFor(store, terminalId, sequence)` takes the terminal id; a completed sale with no queue entry throws `INVALID_ARGUMENT`.
- [x] 8.4 Write the failing matrix scenarios of row 5 and row 6 and the `Matrix table is complete` test (`ACCEPTANCE_MATRIX` with 6 rows and their test ids); implement `matrix.ts`

## 9. Recall claim (block `recall`)

- [x] 9.1 Write the failing publish and list scenarios (6); implement `publishSuspendedSale` and `listSuspendedSales` (role `BRANCH`, 404 `NOT_SUPPORTED` at `CLOUD`)
- [x] 9.2 Write the failing claim scenarios (first claim wins with the 10:00 and 10:15 numbers, same claim extends, fifty simultaneous, lease boundary at 10:14:59.999 and 10:15:00.000, body names another terminal, unknown sale, list shows the claim); implement `claimSuspendedSale` with `now` from the options Build note: a live claim whose lease ends at the instant `now` reads `EXPIRED` (the lease is `[claimedAt, leaseExpiresAt)`); lease arithmetic is in `in-memory-server/iso-time.ts` without `new Date(`.
- [x] 9.3 Write the failing release and complete scenarios (5) and the restart and tenant scenarios (2); implement `releaseClaim`, `completeClaim`, `claimLedger` Build note: `claimLedger()` is an optional hook at role BRANCH; state is computed at the clock of the receiver. `release` and `complete` use the path `claimId`.
- [x] 9.4 Write the README section `Recall: offline limit` (two rules and the residual risk) and the docs test Build note: `contracts/sync-v1/README.md` is created with this section only; 12.3 completes it. `MANIFEST.json` was regenerated.

## 10. Chaos transport and reference driver (block `chaos`)

- [ ] 10.1 **(needs E4)** Write the failing scenario `Two hundred offline sales over a clean link` and the reference driver (`conformance/reference-driver.ts`: create completed sales through `SaleRepository`, enqueue with `keyString`, `claimBatch`, upload, `markAcknowledged`, `scheduleRetry` on transient failure, `releaseInFlight` at start, level 1 entries left unclaimed by `claimBatch`, listed with `ackLevel: 1` and polled by status query on their `scheduleRetry` time, `quarantine` on `REJECTED`); make it pass
- [ ] 10.2 Write the chaos transport tests (seeded generator is deterministic; each fault type happens at least once in seed 1) and implement `createChaosTransport`
- [ ] 10.3 Write the failing chaotic link scenario over seeds 1 to 20, then fix the driver until 20 of 20 pass; if a seed fails, record the seed in the report and fix the cause, never the seed list
- [ ] 10.4 Write the failing `Kill at every await` scenario (dry run counts the awaits; one run per await point) and make it pass
- [ ] 10.5 Write the failing `Two hops`, `Restored terminal during a run`, `A restore without the counter rule is caught` and `Level one entries are polled, not re-uploaded` scenarios and make them pass
- [ ] 10.6 Record the measured number of await points of the kill sweep and the run time in the report

## 11. Mutants and self-test

- [ ] 11.1 Write the failing self-test harness that runs the suite against a mutant and compares the failed ids with its manifest
- [ ] 11.2 Implement the 8 mutants one by one under `conformance/mutants/` by decorating the in-memory server, each with its manifest of ids (table of `specs/sync-conformance-suite`); a mutant is done when the self-test names exactly the manifest ids as failed (extra failures allowed, missing ones not)
- [ ] 11.3 Write the tests `Mutants are not bundled` and `Mutants live outside src`

## 12. Close the conformance suite and the registry

- [ ] 12.1 Empty the temporary skip list of 3.3; run the full suite in both roles; make the `Ids match the specifications` script pass with `SPEC_ROOT` set to the specs workspace
- [ ] 12.2 Write `duplicate-layers.json`, the schema, and the failing registry tests (eight layers, text equals section 6.10, proofs exist, pending layers name their proof, a proved layer without proof fails, role check with `runLayerProof`); make them pass. **(needs E4)** for the L2 ids; until then the L2 resolution test is pending
- [ ] 12.3 Write `contracts/sync-v1/README.md` (routes table, kinds and key table, answer table, error table, version rules, `Duplicate protection layers`, `Recall: offline limit`) and the docs tests
- [ ] 12.4 Write `packages/sync-core/README.md` (adapter contract, 11 blocks, hooks, role option, `cannot ship`) and the hooks-equal test; time the run and record it (under 60 seconds)
- [ ] 12.5 Regenerate `MANIFEST.json` (it now lists `propagation-budget.vectors.json`); run `node scripts/check-sync-contract.mjs` and confirm exit 0

## 13. Review and Update Existing Unit Tests (MANDATORY)

- [ ] 13.1 Confirm the E3 tests still pass (`workspaces`, `scripts`, `stubs`, `paths`, `ownership`); update the stub test of `sync-core` only where this change legitimately adds files; if E4 is already merged confirm its conformance still passes
- [ ] 13.2 Map every scenario of the six `specs/*/spec.md` to a test in the report (table: scenario, test file, test name or id); add the missing ones
- [ ] 13.3 Mutation spot check by hand: change row 3 to answer `ALREADY_KNOWN`, change `>` to `>=` in the gap rule, return level 2 from the branch, drop the tenant in the key index; the suite fails each time; restore

## 14. Run Unit Tests and Verify Database State (MANDATORY - AGENT MUST EXECUTE)

- [ ] 14.1 Prepare: `npm run db:up` through the slot script; capture the baseline of the 3 application databases (0 user tables, 4 roles). This change creates no table; the check proves it
- [ ] 14.2 Run targeted tests: `npm run test:unit --workspace @cc-suit/sync-core`, then the check script; record passed, failed, skipped (0 skipped expected)
- [ ] 14.3 Run the broader suite `npm run verify` (Docker steps through the slot script, `--maxWorkers=2`, `--runInBand` for db); record totals and runtime
- [ ] 14.4 Verify the post-test database state equals the baseline; restore if not
- [ ] 14.5 `npm run db:destroy`; confirm no container, volume or image of the project remains
- [ ] 14.6 Create `openspec/changes/pos-sync-upload-contract/reports/YYYY-MM-DD-step-14-unit-test-and-db-verification.md` (template of `docs/openspec-tasks-mandatory-steps.md`) with the counts: conformance ids registered per role, mutants caught (8 of 8), chaos seeds passed (20 of 20), kill points swept, run time
- [ ] 14.7 Mark this step complete only after tests pass and the report exists

## 15. Manual Endpoint Testing with curl (N/A with reason, AGENT MUST DOCUMENT)

- [ ] 15.1 Record N/A in the report: this change adds no HTTP endpoint, handler or server. The 9 operations are typed methods of an in-memory receiver and JSON Schemas; HTTP adapters are P12 (cloud) and P15 (branch). Run `curl -i http://127.0.0.1:3303/healthz` once after the build to prove the E3 branch server image still answers 200 (start it through `scripts/compose.sh --profile branch` and the slot script, stop it afterwards). P12 and P15 run curl against `POST /sync/v1/uploads` with the examples of `contracts/sync-v1/examples/` in their own changes

## 16. E2E Testing with Playwright MCP (N/A with reason, AGENT MUST DOCUMENT)

- [ ] 16.1 Record N/A in the report: no UI or screen is changed; the sync status display is P14 and the supervisor quarantine view is P14 and P19. Playwright runs from wave 6 (`parallel-plan.md` section 1) and traces must not hold credentials

## 17. Update Technical Documentation (MANDATORY)

- [ ] 17.1 Add to `CLAUDE.md` of the repository (lane 0A owns it) one paragraph: "The sync wire contract is `contracts/sync-v1`; a receiver passes `runSyncConformance`; the key is `kind:terminalId:sequence:uuid`; a relay never creates a key", and run the CLAUDE.md test of E3
- [ ] 17.2 Update `design.md` of this change if the build found a difference (a code, a number, a route), documents first (AGENTS.md section 7)
- [ ] 17.3 In the report list the contracts or inputs this change needed that no frozen input provides: the 8 findings of `design.md` "Needed but not in a frozen input" (status query because the K9 acknowledgement has no per-key data, terminal to store binding, event log keys for non-sale kinds, fiscal key derivation format, LAN authentication (resolved by E1 D13), alert destination, E4 queue semantics at level 1 (resolved in E4), subpath aliases (resolved in E3)), with what was done about each
- [ ] 17.4 In the report state the OQ-E5-1 finding (five rows in 6.3, six in the plan) and that the build order is E3, E4, E5

## 18. Phase A gate input

- [ ] 18.1 `node scripts/check-lane-ownership.mjs 0A --base <wave base>` exits 0
- [ ] 18.2 E5 conformance green on the in-memory server in both roles (gate item of `parallel-plan.md` section 3.1); hand over to the reviewer of the skeleton
