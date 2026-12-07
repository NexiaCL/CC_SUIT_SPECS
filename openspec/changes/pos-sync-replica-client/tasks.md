# Tasks: POS replica client (P03)

Requirements live in `specs/*/spec.md`, rationale in `design.md`. Strict TDD: failing test, then code, then refactor. One small step at a time.
Target repo `../CC_SUIT_POS`, agent `cc-pos-agent`, lane L2, wave 1, after P02 is merged into the lane branch. Reports go to `openspec/changes/pos-sync-replica-client/reports/` of the specs workspace.
No Docker. Tests of `packages/replica-client` use Jest with `createInMemoryStore` and a scripted transport; terminal tests use Vitest through `ng test`. Jest runs with `--maxWorkers=2`. Tests that run `git` drop every `GIT_*` variable.
No real network is used. The vendored K4 files are read in tests only.

## 0. Setup: Create Feature Branch (MANDATORY - FIRST STEP)

- [ ] 0.1 Use the branch of lane L2 that the factory worktree provides (P02 is already merged there); outside the factory create `feature/pos-sync-replica-client` from the P02 branch. Do not create a second branch
- [ ] 0.2 Verify branch and clean status; run `npm run verify:fast` and confirm it is green before any change
- [ ] 0.3 Confirm `ReplicaCursorState.appliedSeq` and `HttpPort` exist in the E4 packages, `vendor/k4` has `contracts/k4/fixtures/*.json`, `contracts/k4/consumer/*.expect.json`, `tests/support/mock-terminal-client.ts` and `src/feed/canonical.ts`, and `npm run check:vendor-drift` passes

## 1. Package skeleton and hash

- [ ] 1.1 Write failing tests: `packages/replica-client` imports no `node:*`, `window`, `fetch`, `setTimeout`, `Date.now`; `tsc -p tsconfig.browser.json --noEmit` exits 0
- [ ] 1.2 Create `src/types.ts` (`FeedTransport`, `FeedResponse`, `SyncResult`, outcome union of 10, `ReplicaStatus`, `ReplicaPolicy`), make 1.1 pass
- [ ] 1.3 Write failing test: `pageHashOf(page)` equals the `contentHash` of every fixture page that has one, and equals the vendored `contentHashOf` for 20 generated pages
- [ ] 1.4 Implement `pageHashOf` over `canonicalJson` and `Sha256Hex`; make 1.3 pass

## 2. Apply rule (specs/replica-apply-rule)

- [ ] 2.1 Write the scripted transport helper in `tests/support/scripted-transport.ts` (queue of responses per route, request log) and failing tests for a delta page: version rule (records 1, stale 2), one transaction, cursor moves with the page, empty delta confirms freshness
- [ ] 2.2 Implement `applyPage` (validation, `putIfNewer` loop, `setCursorState` with `appliedSeq`) and `syncOnce` for delta pages; make 2.1 pass
- [ ] 2.3 Write the failing kill test (`failOnWriteNumber(n)` for n from 1 to 501, state equals before, rerun applies 500) and the retry test; make pass
- [ ] 2.4 Write failing tests for the hash retry bound (one bad page then good; four bad pages gives `HASH_FAILED` after 4 requests; no state change); implement `fetchVerified`; make pass
- [ ] 2.5 Write failing tests for the three-page snapshot (1,500 records, label 120, `DELTA` state), the resume after a kill at page 2, `appliedSeq` 0 and `NEVER_SYNCED` mid-snapshot on a first install and no `REPLICA_` record anywhere, and the restart when the token is refused; implement the snapshot path; make pass
- [ ] 2.6 Write failing tests for tombstones (30 upserts and 10 retires, `findBarcodes` skips retired) and make pass
- [ ] 2.7 Write failing tests for the reset (`CURSOR_TOO_OLD` never drops the count below 1,500; `CURSOR_AHEAD` lowers `appliedSeq` to 90; inner hash wrong); implement the snapshot reply path (the cursor state is overwritten, `appliedSeq` replaced by the label); make pass
- [ ] 2.8 Write failing tests for 426 and out-of-window pages (no state change, `updateRequired`, selling continues), `STORE_MISMATCH`, `INVALID_PAGE` (entry 300 with version 0), and the outcome mapping table (401, 403, 0, 408, 425, 429 with `Retry-After`, 500, 502, 503, 504, other); make pass
- [ ] 2.9 Write failing tests for coalescing (50 requests give 2 runs, `SYNC_IN_PROGRESS`) and implement `requestSync`; make pass
- [ ] 2.10 Write the failing differential test against the vendored `MockTerminalClient` (25 seeded histories of 12 steps: snapshot, deltas, replays, reordered pages, tombstones, stale page, reset); make pass; record the seed list in the report
- [ ] 2.11 Refactor: one place maps outcomes, one place builds results; no duplicated validation

## 3. HTTP transport (specs/replica-apply-rule, "HTTP transport rules")

- [ ] 3.1 Write failing tests with an injected fetch: the three URLs with encoding (`a%20b`, `c%2Fd`), the schema-version header, the `authorize` headers, the timeout (50 ms), the size cap (16,777,217 bytes gives status 0), a `storeId` that is not a UUID text is refused, no header or body in any log call
- [ ] 3.1a Write failing type tests that `FetchLike` is `HttpPort['fetch']` (global `fetch` and the `HttpPort` fake assign to it) and the static test that `packages/replica-client` holds no LAN proof string (`X-Device-Proof`, `k2-device-lan-pop+jwt`); declare `type FetchLike = HttpPort['fetch']` and the `Authorize` hook type
- [ ] 3.2 Implement `createHttpFeedTransport`; make pass
- [ ] 3.3 Write a contract test that serves the vendored fixtures through the HTTP transport and the client end to end (snapshot-page, delta-page, tombstone-page, snapshot-reply, error-response, head); make pass

## 4. Freshness (specs/replica-freshness-policy)

- [ ] 4.1 Write failing tests: level boundaries (0, 86,399, 86,400), block policy (172,799 and 172,800), never synced (empty, mid-snapshot), clock behind with `clockSkew`, `canSell` truth table, reason `REPLICA_TOO_OLD`
- [ ] 4.2 Implement `evaluateFreshness` and `status()`; make pass
- [ ] 4.3 Write failing tests for `checkHead` and `behind` (7, null, 0) and `report()` keys; implement; make pass

## 5. Terminal feature (specs/replica-status-and-wiring)

- [ ] 5.1 Write failing Vitest tests for `ReplicaStatusService` (no client, applied event, retry button disabled while running)
- [ ] 5.2 Implement the service and the `REPLICA_CLIENT` token; make pass
- [ ] 5.3 Write failing Vitest tests for the slot component (four levels with text and icon, age texts "just now", "1 minute", "2 hours", "2 days", update-required second line, loading state, failure with enabled retry, `role="status"`, `aria-live="polite"`, isolation when it throws)
- [ ] 5.4 Implement the component and register it on `STATUS_SLOT` in `replica-status.providers.ts`; add the `replica.*` keys to both catalogues (only the key `replica`); run `npm run check:i18n`; make pass
- [ ] 5.5 Write failing tests for `provideTerminalLocalStore` (browser gives a fake, native with fake plugin gives an encrypted store, native without encryption fails with `ENCRYPTION_REQUIRED` and does not fall back); implement it in `replica-status.providers.ts` over the export of P02; make pass
- [ ] 5.6 Run `npm run terminal:build` and `check:terminal-build`; confirm the cost module and the test-signer checks still pass and the bundle holds no `node:` import

## 6. Gate input

- [ ] 6.1 Run the mutation spot checks by hand: `>` to `>=` in the version rule, drop the hash check, clear the replica on reset; the suite fails each time; restore
- [ ] 6.2 Confirm `git diff --name-only` lists only paths of lane L2 (the key `replica` in the two catalogues is allowed by the lane check)

## 7. Review and Update Existing Unit Tests (MANDATORY)

- [ ] 7.1 Run the tests of every package this change touches and the terminal tests; fix any test that fails only because a signature or a name moved in this change (documents first: if the cause is a requirement, update the spec before the test)
- [ ] 7.2 Map every scenario of `specs/*/spec.md` to a test in the report (table: scenario, test file, test name); add the tests that are missing
- [ ] 7.3 Mutation spot check by hand on the rules this change adds (change one comparison, drop one guard, swap one constant); the suite must fail each time; restore

## 8. Run Unit Tests and Verify State (MANDATORY - AGENT MUST EXECUTE)

- [ ] 8.1 Prepare: no database is used by this change; record that fact. The Docker slot script is not needed
- [ ] 8.2 Run targeted tests: `npm run test:unit --workspace @cc-suit/replica-client`; record passed, failed, skipped (0 skipped expected)
- [ ] 8.3 Run targeted tests: `npm run terminal:test`; record passed, failed, skipped (0 skipped expected)
- [ ] 8.4 Run the broader suite `npm run verify:fast` (Jest `--maxWorkers=2`); run `npm run verify` through `scripts/with-docker-slot.sh` only if the lane has Docker allocated; record totals and runtime
- [ ] 8.5 Verify the post-test state equals the baseline (no change under `vendor/**`, no leftover process); restore if not
- [ ] 8.6 Create `openspec/changes/pos-sync-replica-client/reports/YYYY-MM-DD-step-8-unit-test-and-state-verification.md` from the template of `docs/openspec-tasks-mandatory-steps.md` with the counts and the scenario map of 7.2
- [ ] 8.7 Mark this step complete only after the tests pass and the report exists

## 9. Manual Endpoint Testing with curl (N/A with reason, AGENT MUST DOCUMENT)

- [ ] 9.1 Record N/A in the report: this change adds no HTTP endpoint or server. The transport is a client of the master's K4 routes, tested with an injected fetch and the vendored fixtures. Optional: if `../CC_SUIT_MAESTRA` is running locally (compose slot), run one `curl -i` against `GET /v1/stores/{storeId}/feed/head` with a development token and record the status; otherwise record that no master was available

## 10. E2E Testing with Playwright MCP (written here, run in P23)

- [ ] 10.1 List in the report the Playwright scenarios this change needs (one line per screen scenario, by name from `specs/*/spec.md`); write the spec files under `apps/terminal/e2e/` only if that folder is inside the lane's owned paths, otherwise leave them to P23. No lane runs Playwright before wave 6 (`parallel-plan.md` section 1)
- [ ] 10.2 Record in the report that the specs are written but not run, and that traces must not hold credentials (the PIN and the credential are never typed into a recorded step; use the fake enrolment)

## 11. Update Technical Documentation (MANDATORY)

- [ ] 11.1 Write `packages/replica-client/docs/replica-client.md` (inside the owned path): outcomes, the applied sequence in the cursor state, policy settings, how P07 and P15 assemble the client
- [ ] 11.2 Write `apps/terminal/src/app/features/replica-status/README.md`: token, slot, strings, store binding
- [ ] 11.3 Update `design.md` of this change if the build found a difference (a signature, a code, a number), documents first (AGENTS.md section 7), and name the change in the report

## 12. Lane gate

- [ ] 12.1 `node scripts/check-lane-ownership.mjs L2 --base <wave base>` exits 0; paste its output in the report
- [ ] 12.2 List in the report any contract, port or path this change needed that no S-1 contract or section 6 row provides (the "Still open" list of `design.md` section "Resolved by S-1 amendments and still open", updated with what the build found)
